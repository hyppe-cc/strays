// The live panel: a small window of the system's own material, over the Dock, that says what just landed.
// It shows what it is told and reports what was pressed. It never takes the focus from the app in front.
#if !__has_feature(objc_arc)
#error "strays_shelf.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <QuickLookThumbnailing/QuickLookThumbnailing.h>
#include <math.h>
#include "strays_bridge.h"
#include "strays_inside.h"

enum { PAD = 12, SIDE = 92, WORDS = 200, ROUND = 18, WIDE = PAD + SIDE + PAD + WORDS + PAD, HIGH = PAD + SIDE + PAD, RISE = 14 };
// The order of the words that strays_shelf_show gets.
enum { W_TITLE, W_NAME, W_NOTE, W_OPEN, W_SECOND, W_CLOSE, W_COUNT };

static void paint(NSView *v, void (^with)(void)) { [v.effectiveAppearance performAsCurrentDrawingAppearance:with]; }

// The words that matter less. The system's own second colour comes out almost as bright as the first on this material.
static NSColor *quiet(void) { return [NSColor.labelColor colorWithAlphaComponent:0.58]; }

static NSTextField *line_of(double size, NSFontWeight weight, NSColor *color, NSLineBreakMode cut) {
    NSTextField *t = [NSTextField labelWithString:@""];
    t.font = [NSFont systemFontOfSize:size weight:weight];
    t.textColor = color;
    t.lineBreakMode = cut;
    t.usesSingleLineMode = YES;
    return t;
}

// ---- Buttons ------------------------------------------------------------------------------

// The system's own buttons turn grey in a window without the focus, and this one never has it.
@interface StraysShelfButton : NSButton
@property BOOL strong, bare, over;
@property NSImageView *sign;
@property NSTextField *words;
@end
@implementation StraysShelfButton
+ (instancetype)strong:(BOOL)strong bare:(BOOL)bare act:(uint32_t)act target:(id)target {
    StraysShelfButton *b = [[self alloc] initWithFrame:NSZeroRect];
    b.strong = strong; b.bare = bare; b.tag = act;
    b.target = target; b.action = @selector(press:);
    b.title = @""; b.bordered = NO; b.wantsLayer = YES;
    b.refusesFirstResponder = YES;
    [b setButtonType:NSButtonTypeMomentaryChange];
    b.sign = [NSImageView new];
    b.sign.contentTintColor = strong ? NSColor.whiteColor : bare ? quiet() : NSColor.labelColor;
    b.words = line_of(11.5, NSFontWeightSemibold, strong ? NSColor.whiteColor : NSColor.labelColor, NSLineBreakByTruncatingTail);
    [b addSubview:b.sign];
    [b addSubview:b.words];
    return b;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (NSView *)hitTest:(NSPoint)p { return !self.hidden && NSPointInRect(p, self.frame) ? self : nil; }
// Puts its sign and its word in, and takes the width they need.
- (void)say:(NSString *)text sign:(NSString *)name {
    self.accessibilityLabel = text;
    NSImage *image = [[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil]
        imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:self.bare ? 10 : 11.5 weight:self.bare ? NSFontWeightBold : NSFontWeightSemibold]];
    self.sign.image = image;
    double w = ceil(image.size.width), h = ceil(image.size.height), high = self.frame.size.height;
    if (self.bare) {
        self.toolTip = text;
        self.sign.frame = NSMakeRect((self.frame.size.width - w) / 2, (high - h) / 2, w, h);
        return;
    }
    self.words.stringValue = text;
    NSSize t = self.words.fittingSize;
    self.sign.frame = NSMakeRect(10, (high - h) / 2, w, h);
    // A label keeps two points free on each side.
    self.words.frame = NSMakeRect(10 + w + 8 - 2, (high - t.height) / 2, ceil(t.width), t.height);
    [self setFrameSize:NSMakeSize(10 + w + 8 + ceil(t.width) - 4 + 10, high)];
}
- (void)tone {
    self.layer.cornerRadius = self.frame.size.height / 2;
    BOOL down = self.highlighted;
    paint(self, ^{
        NSColor *c = self.strong ? [NSColor.controlAccentColor colorWithAlphaComponent:down ? 0.7 : self.over ? 0.85 : 1]
            : [NSColor.labelColor colorWithAlphaComponent:down ? 0.20 : self.over ? 0.14 : self.bare ? 0 : 0.08];
        self.layer.backgroundColor = c.CGColor;
    });
}
- (void)highlight:(BOOL)on { [super highlight:on]; [self tone]; }
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; [self tone]; }
- (void)updateTrackingAreas {
    for (NSTrackingArea *t in self.trackingAreas) [self removeTrackingArea:t];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways owner:self userInfo:nil]];
    [super updateTrackingAreas];
}
- (void)mouseEntered:(NSEvent *)e { self.over = YES; [self tone]; }
- (void)mouseExited:(NSEvent *)e { self.over = NO; [self tone]; }
@end

// ---- The picture --------------------------------------------------------------------------

@interface StraysShelfPicture : NSView
@property NSPoint down;
@property BOOL held;
@property (copy) NSString *path;
@property int64_t stamp;
@property QLThumbnailGenerationRequest *asked;
@end
@implementation StraysShelfPicture
- (instancetype)initWithFrame:(NSRect)f {
    self = [super initWithFrame:f];
    self.wantsLayer = YES;
    self.layer.cornerRadius = 10;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.masksToBounds = YES;
    self.layer.borderWidth = 1;
    return self;
}
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    paint(self, ^{
        self.layer.borderColor = [NSColor.labelColor colorWithAlphaComponent:0.10].CGColor;
        self.layer.backgroundColor = [NSColor.labelColor colorWithAlphaComponent:0.06].CGColor;
    });
}
- (void)put:(id)image whole:(BOOL)whole {
    CATransition *soft = [CATransition animation];
    soft.duration = 0.15;
    [self.layer addAnimation:soft forKey:@"soft"];
    self.layer.contentsGravity = whole ? kCAGravityResizeAspect : kCAGravityResizeAspectFill;
    self.layer.contents = image;
}
- (void)show:(NSString *)path stamp:(int64_t)stamp {
    BOOL same = [path isEqualToString:self.path];
    if (same && stamp == self.stamp) return;
    if (self.asked) [QLThumbnailGenerator.sharedGenerator cancelRequest:self.asked];
    // The same file, further on its way: its old picture stays until the new one is there.
    if (!same) self.layer.contents = nil;
    self.path = path; self.stamp = stamp;
    QLThumbnailGenerationRequest *r = [[QLThumbnailGenerationRequest alloc] initWithFileAtURL:[NSURL fileURLWithPath:path] size:CGSizeMake(200, 200)
        scale:2 representationTypes:QLThumbnailGenerationRequestRepresentationTypeThumbnail];
    self.asked = r;
    [QLThumbnailGenerator.sharedGenerator generateBestRepresentationForRequest:r completionHandler:^(QLThumbnailRepresentation *rep, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.asked != r) return;
            self.asked = nil;
            if (rep) [self put:(__bridge id)rep.CGImage whole:NO];
            else if (!self.layer.contents) [self put:[NSWorkspace.sharedWorkspace iconForFile:path] whole:YES];
        });
    }];
}
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)mouseDown:(NSEvent *)e { self.down = e.locationInWindow; self.held = YES; }
- (void)mouseUp:(NSEvent *)e { if (self.held) strays_post(STRAYS_EV_SHELF, STRAYS_SHELF_OPEN, 0, nil); self.held = NO; }
// The files can be dragged out by their picture.
- (void)mouseDragged:(NSEvent *)e {
    if (!self.held || hypot(e.locationInWindow.x - self.down.x, e.locationInWindow.y - self.down.y) < 5) return;
    self.held = NO;
    strays_post(STRAYS_EV_DRAG, 0, 0, nil);
}
@end

// ---- The panel ----------------------------------------------------------------------------

// The thin line around it, over everything and in nobody's way.
@interface StraysShelfEdge : NSView
@end
@implementation StraysShelfEdge
- (NSView *)hitTest:(NSPoint)p { return nil; }
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    paint(self, ^{ self.layer.borderColor = [NSColor.labelColor colorWithAlphaComponent:0.14].CGColor; });
}
@end

@interface StraysShelfRoot : NSVisualEffectView
@property StraysShelfPicture *picture;
@property NSView *dot;
@property NSTextField *title, *name, *note;
@property StraysShelfButton *open, *second, *close;
@end
@implementation StraysShelfRoot
- (BOOL)isFlipped { return YES; }
- (instancetype)initWithFrame:(NSRect)f {
    self = [super initWithFrame:f];
    self.material = NSVisualEffectMaterialPopover;
    self.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    self.state = NSVisualEffectStateActive;
    // The mask also gives the shadow of the window its shape.
    NSImage *mask = [NSImage imageWithSize:NSMakeSize(ROUND * 2 + 1, ROUND * 2 + 1) flipped:NO drawingHandler:^BOOL(NSRect r) {
        [NSColor.blackColor set];
        [[NSBezierPath bezierPathWithRoundedRect:r xRadius:ROUND yRadius:ROUND] fill];
        return YES;
    }];
    mask.capInsets = NSEdgeInsetsMake(ROUND, ROUND, ROUND, ROUND);
    mask.resizingMode = NSImageResizingModeStretch;
    self.maskImage = mask;

    double x = PAD + SIDE + PAD;
    self.picture = [[StraysShelfPicture alloc] initWithFrame:NSMakeRect(PAD, PAD, SIDE, SIDE)];
    self.dot = [[NSView alloc] initWithFrame:NSMakeRect(x, 17, 6, 6)];
    self.dot.wantsLayer = YES;
    self.dot.layer.cornerRadius = 3;
    self.dot.layer.backgroundColor = NSColor.systemGreenColor.CGColor;
    self.title = line_of(11, NSFontWeightMedium, quiet(), NSLineBreakByTruncatingTail);
    self.name = line_of(13, NSFontWeightSemibold, NSColor.labelColor, NSLineBreakByTruncatingMiddle);
    self.note = line_of(11, NSFontWeightRegular, quiet(), NSLineBreakByTruncatingTail);
    self.title.frame = NSMakeRect(x + 12 - 2, 13, WORDS - 12 - 24, 14);
    self.name.frame = NSMakeRect(x - 2, 32, WORDS + 4, 16);
    self.note.frame = NSMakeRect(x - 2, 48, WORDS + 4, 14);
    self.open = [StraysShelfButton strong:YES bare:NO act:STRAYS_SHELF_OPEN target:self];
    self.second = [StraysShelfButton strong:NO bare:NO act:STRAYS_SHELF_AIRDROP target:self];
    self.close = [StraysShelfButton strong:NO bare:YES act:STRAYS_SHELF_CLOSE target:self];
    self.open.frame = self.second.frame = NSMakeRect(x, PAD + SIDE - 24, 0, 24);
    self.close.frame = NSMakeRect(x + WORDS - 8 - 11, 20 - 11, 22, 22);
    StraysShelfEdge *edge = [[StraysShelfEdge alloc] initWithFrame:self.bounds];
    edge.wantsLayer = YES;
    edge.layer.cornerRadius = ROUND;
    edge.layer.borderWidth = 1;
    for (NSView *v in @[self.picture, self.dot, self.title, self.name, self.note, self.open, self.second, self.close, edge]) [self addSubview:v];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways owner:self userInfo:nil]];
    return self;
}
- (void)press:(NSButton *)b { strays_post(STRAYS_EV_SHELF, (uint64_t)b.tag, 0, nil); }
- (void)mouseEntered:(NSEvent *)e { strays_post(STRAYS_EV_SHELF, STRAYS_SHELF_OVER, 1, nil); }
- (void)mouseExited:(NSEvent *)e { strays_post(STRAYS_EV_SHELF, STRAYS_SHELF_OVER, 0, nil); }
// Also asked for a click with Control. The menu itself comes from the other side.
- (NSMenu *)menuForEvent:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    strays_post(STRAYS_EV_RIGHT_CLICK, 0, (uint64_t)(fmax(p.x, 0) * 64) << 32 | (uint64_t)(fmax(p.y, 0) * 64), nil);
    return nil;
}
@end

static NSPanel *g_panel;
static BOOL g_out;       // on its way out, or not there
static NSPoint g_place;  // where it rests

NSWindow *strays_shelf_window(void) { return g_out ? nil : g_panel; }

static void make_panel(void) {
    g_panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, WIDE, HIGH) styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:YES];
    g_panel.releasedWhenClosed = NO;
    g_panel.level = NSStatusWindowLevel;
    g_panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorTransient;
    g_panel.hidesOnDeactivate = NO;
    g_panel.becomesKeyOnlyIfNeeded = YES;
    g_panel.opaque = NO;
    g_panel.backgroundColor = NSColor.clearColor;
    g_panel.hasShadow = YES;
    g_panel.animationBehavior = NSWindowAnimationBehaviorNone;
    g_panel.contentView = [[StraysShelfRoot alloc] initWithFrame:NSMakeRect(0, 0, WIDE, HIGH)];
    for (NSView *v in g_panel.contentView.subviews) [v viewDidChangeEffectiveAppearance];
    g_out = YES;
}

static NSPoint lower(void) { return NSMakePoint(g_place.x, g_place.y - (strays_less_motion() ? 0 : RISE)); }

static void glide(BOOL in) {
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *c) {
        c.duration = in ? 0.28 : 0.15;
        c.timingFunction = in ? [CAMediaTimingFunction functionWithControlPoints:0.23 :1 :0.32 :1] : [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
        g_panel.animator.alphaValue = in ? 1 : 0;
        NSPoint to = in ? g_place : lower();
        [g_panel.animator setFrame:NSMakeRect(to.x, to.y, WIDE, HIGH) display:YES];
    } completionHandler:^{
        // It may have come back meanwhile.
        if (!in && g_out) [g_panel orderOut:nil];
    }];
}

void strays_shelf_show(const uint8_t *words, uint64_t len, const uint8_t *path, uint64_t path_len, int64_t stamp, uint32_t look) {
    @autoreleasepool {
        NSArray<NSString *> *say = [strays_text(words, len) componentsSeparatedByString:@"\0"];
        NSString *file = strays_text(path, path_len);
        if (say.count < W_COUNT || !file.length) return;
        if (!g_panel) make_panel();
        StraysShelfRoot *root = (StraysShelfRoot *)g_panel.contentView;
        root.title.stringValue = say[W_TITLE];
        root.name.stringValue = root.name.toolTip = say[W_NAME];
        root.note.stringValue = say[W_NOTE];
        BOOL undo = look & STRAYS_SHELF_CAN_UNDO;
        root.second.tag = undo ? STRAYS_SHELF_UNDO : STRAYS_SHELF_AIRDROP;
        [root.open say:say[W_OPEN] sign:look & STRAYS_SHELF_PLAYS ? @"play.fill" : @"eye"];
        [root.second say:say[W_SECOND] sign:undo ? @"arrow.uturn.backward" : @"airplayaudio"];
        [root.close say:say[W_CLOSE] sign:@"xmark"];
        [root.second setFrameOrigin:NSMakePoint(NSMaxX(root.open.frame) + 6, NSMinY(root.open.frame))];
        for (StraysShelfButton *b in @[root.open, root.second, root.close]) [b tone];
        [root.picture show:file stamp:stamp];
        if (!g_out) return;

        g_out = NO;
        g_panel.ignoresMouseEvents = NO;
        if (!g_panel.visible) {
            // In the middle, over the Dock, of the screen the pointer is on.
            NSScreen *on = NSScreen.mainScreen;
            for (NSScreen *s in NSScreen.screens) if (NSMouseInRect(NSEvent.mouseLocation, s.frame, NO)) on = s;
            NSRect room = on.visibleFrame;
            g_place = NSMakePoint(round(NSMidX(room) - WIDE / 2.0), NSMinY(room) + 6);
            g_panel.alphaValue = 0;
            [g_panel setFrameOrigin:lower()];
            [g_panel orderFrontRegardless];
        }
        glide(YES);
        // A pointer that was there already does not enter.
        if (NSPointInRect(NSEvent.mouseLocation, NSMakeRect(g_place.x, g_place.y, WIDE, HIGH))) strays_post(STRAYS_EV_SHELF, STRAYS_SHELF_OVER, 1, nil);
    }
}

void strays_shelf_hide(void) {
    @autoreleasepool {
        if (!g_panel || g_out) return;
        g_out = YES;
        g_panel.ignoresMouseEvents = YES;
        glide(NO);
    }
}

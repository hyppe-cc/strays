// The welcome: fog comes over the desktop, stray files gather in it into the icon, then two short steps,
// then it clears and the main window is there. macOS runs every movement here, so nothing waits for the app's own loop.
// It holds no words and no rules: Blood sends the first and decides the second.
#if !__has_feature(objc_arc)
#error "strays_intro.m needs -fobjc-arc"
#endif
#import <AVFoundation/AVFoundation.h>
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <QuickLookThumbnailing/QuickLookThumbnailing.h>
#include <math.h>
#include "strays_bridge.h"
#include "strays_inside.h"

// The words, in the order Blood sends them. Then one "symbol/Name" for each folder, "+" first when it is live.
enum {
    T_TAGLINE, T_START, T_PRIVATE, T_SKIP, T_SOUND_ON, T_SOUND_OFF,
    T_ACCESS, T_ACCESS_WHY, T_ALLOW, T_LATER, T_OTHER, T_FOUND_ONE, T_FOUND, T_FOUND_MORE, T_NEXT,
    T_LIVE, T_LIVE_WHY, T_LIVE_HINT, T_OPEN, T_FOLDERS
};

static NSColor *hex(uint32_t c, double a) {
    return [NSColor colorWithSRGBRed:((c >> 16) & 255) / 255.0 green:((c >> 8) & 255) / 255.0 blue:(c & 255) / 255.0 alpha:a];
}
static NSColor *white(double a) { return hex(0xffffff, a); }
// What is written on the fog, which is pale: the dark green of trees in it.
static NSColor *ink(double a) { return hex(0x121B17, a); }
#define calm strays_less_motion

// ---- Motion -------------------------------------------------------------------------------

// Strong curves: the ones built into macOS are too weak to feel meant.
static CAMediaTimingFunction *ease_out(void) { return [CAMediaTimingFunction functionWithControlPoints:0.23 :1 :0.32 :1]; }
static CAMediaTimingFunction *ease_drawer(void) { return [CAMediaTimingFunction functionWithControlPoints:0.32 :0.72 :0 :1]; }

static void begin_after(CALayer *l, CAAnimation *a, double delay) {
    a.fillMode = kCAFillModeBackwards;
    if (delay > 0) a.beginTime = [l convertTime:CACurrentMediaTime() fromLayer:nil] + delay;
}

// Where it shows right now, so a new movement leaves from there and never jumps.
static id seen(CALayer *l, NSString *key) {
    CALayer *p = [l animationForKey:key] ? l.presentationLayer : nil;
    return [(p ?: l) valueForKeyPath:key];
}

// A spring that settles in about `time` seconds. Under Reduce Motion only opacity still takes time.
static void go(CALayer *l, NSString *key, id to, double time, double bounce, double delay) {
    id from = seen(l, key);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [l setValue:to forKeyPath:key];
    [CATransaction commit];
    if (calm() && ![key isEqualToString:@"opacity"]) { [l removeAnimationForKey:key]; return; }
    CASpringAnimation *a = [[CASpringAnimation alloc] initWithPerceptualDuration:time bounce:bounce];
    a.keyPath = key; a.fromValue = from; a.toValue = to;
    a.duration = a.settlingDuration;
    begin_after(l, a, calm() ? 0 : delay);
    [l addAnimation:a forKey:key];
}

static void set_still(void (^body)(void)) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    body();
    [CATransaction commit];
}

static void slide(NSView *v, NSString *axis, double from, double to, double time, double delay) {
    if (calm() || from == to) return;
    NSString *key = [@"transform.translation." stringByAppendingString:axis];
    CASpringAnimation *a = [[CASpringAnimation alloc] initWithPerceptualDuration:time bounce:0];
    a.keyPath = key; a.fromValue = @(from); a.toValue = @(to);
    a.duration = a.settlingDuration;
    begin_after(v.layer, a, delay);
    // It leaves for good when it does not end in its place.
    if (to != 0) { a.fillMode = kCAFillModeBoth; a.removedOnCompletion = NO; }
    [v.layer addAnimation:a forKey:key];
}

static void fade(NSView *v, double to, double time, double delay) {
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"];
    a.fromValue = seen(v.layer, @"opacity"); a.toValue = @(to);
    a.duration = time; a.timingFunction = ease_out();
    v.alphaValue = to;
    begin_after(v.layer, a, calm() ? 0 : delay);
    [v.layer addAnimation:a forKey:@"opacity"];
}

static void enter(NSView *v, double dx, double dy, double time, double delay) {
    v.hidden = NO;
    [v.layer removeAnimationForKey:@"transform.translation.x"];
    [v.layer removeAnimationForKey:@"transform.translation.y"];
    slide(v, @"x", dx, 0, time, delay);
    slide(v, @"y", dy, 0, time, delay);
    fade(v, 1, time * 0.8, delay);
}

// Everything leaves together, faster than it came.
static void leave(NSView *v, double dx) {
    if (v.hidden) return;
    slide(v, @"x", 0, dx, 0.3, 0);
    fade(v, 0, 0.18, 0);
}

// ---- Drawing ------------------------------------------------------------------------------

static NSImage *symbol(NSString *name, double size, NSFontWeight weight, NSColor *ink) {
    NSImage *raw = [[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil]
        imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:size weight:weight]];
    if (!raw) return nil;
    return [NSImage imageWithSize:raw.size flipped:NO drawingHandler:^BOOL(NSRect r) {
        [raw drawInRect:r];
        [ink set];
        NSRectFillUsingOperation(r, NSCompositingOperationSourceAtop);
        return YES;
    }];
}

static CALayer *box(double w, double h, double radius, NSColor *fill) {
    CALayer *l = [CALayer layer];
    l.bounds = CGRectMake(0, 0, w, h);
    l.cornerRadius = radius;
    l.cornerCurve = kCACornerCurveContinuous;
    l.backgroundColor = fill.CGColor;
    l.contentsScale = 2;
    return l;
}

static CAGradientLayer *shade(double w, double h, double radius, uint32_t a, uint32_t b) {
    CAGradientLayer *l = [CAGradientLayer layer];
    l.bounds = CGRectMake(0, 0, w, h);
    l.cornerRadius = radius;
    l.cornerCurve = kCACornerCurveContinuous;
    l.colors = @[(id)hex(a, 1).CGColor, (id)hex(b, 1).CGColor];
    l.startPoint = CGPointMake(0, 1); l.endPoint = CGPointMake(1, 0);
    return l;
}

static CALayer *mark(NSString *name, double size, NSFontWeight weight, NSColor *ink) {
    NSImage *im = symbol(name, size, weight, ink);
    CALayer *l = box(im.size.width, im.size.height, 0, nil);
    l.contents = [im layerContentsForContentsScale:4];
    return l;
}

static void drop_shadow(CALayer *l, double alpha, double blur, double down) {
    l.shadowColor = NSColor.blackColor.CGColor;
    l.shadowOpacity = (float)alpha; l.shadowRadius = blur; l.shadowOffset = CGSizeMake(0, -down);
}

typedef struct { __unsafe_unretained NSString *symbol; uint32_t from, to; } Kind;
static const Kind kinds[] = {
    {@"mountain.2.fill", 0xF6B66E, 0xE9707A}, {@"play.fill", 0x7FA8F0, 0x6E72E6}, {@"music.note", 0x86CBAE, 0x4E9F9A},
    {@"doc.richtext.fill", 0xF2938A, 0xD4556A}, {@"archivebox.fill", 0xDCC48E, 0xB58F58}, {@"camera.viewfinder", 0xBDA9EC, 0x8A70D2},
    {@"doc.text.fill", 0xA5BACB, 0x7089A2},
};
enum { K_PHOTO, K_VIDEO, K_MUSIC, K_PDF, K_ZIP, K_SHOT, K_TEXT };

// The icon is drawn on a grid of 1024. A card is made large and shrinks into it, so it stays sharp on the way.
static const double CARD_S = 0.4;

static CALayer *card(int kind) {
    double s = CARD_S;
    CALayer *c = box(330 * s, 400 * s, 40 * s, NSColor.whiteColor);
    drop_shadow(c, 0.24, 26 * s, 16 * s);
    CGPathRef edge = CGPathCreateWithRoundedRect(c.bounds, 40 * s, 40 * s, NULL);
    c.shadowPath = edge;
    CGPathRelease(edge);
    CAGradientLayer *art = shade(294 * s, 280 * s, 28 * s, kinds[kind].from, kinds[kind].to);
    art.position = CGPointMake(165 * s, (400 - 18 - 140) * s);
    CALayer *m = mark(kinds[kind].symbol, 108 * s, NSFontWeightBold, NSColor.whiteColor);
    m.position = CGPointMake(147 * s, 140 * s);
    [art addSublayer:m];
    [c addSublayer:art];
    CALayer *a = box(180 * s, 16 * s, 8 * s, hex(0, 0.13)), *b = box(115 * s, 16 * s, 8 * s, hex(0, 0.07));
    a.position = CGPointMake((24 + 90) * s, (30 + 16 + 13 + 8) * s);
    b.position = CGPointMake((24 + 57.5) * s, (30 + 8) * s);
    [c addSublayer:a]; [c addSublayer:b];
    c.allowsEdgeAntialiasing = YES;
    return c;
}

static CATransform3D pose(double degrees, double scale) {
    return CATransform3DScale(CATransform3DMakeRotation(-degrees * M_PI / 180, 0, 0, 1), scale, scale, 1);
}

// Fine grain keeps the large soft colours from showing bands.
static NSImage *grain(void) {
    static NSImage *tile;
    if (tile) return tile;
    enum { N = 256 };
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:N pixelsHigh:N bitsPerSample:8 samplesPerPixel:4
        hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:N * 4 bitsPerPixel:32];
    static uint8_t dice[N * N];
    arc4random_buf(dice, sizeof dice);
    for (int i = 0; i < N * N; i++) {
        uint8_t a = (dice[i] >> 1) / 14, v = dice[i] & 1 ? a : 0;  // premultiplied: white or black specks
        uint8_t *p = rep.bitmapData + i * 4;
        p[0] = p[1] = p[2] = v; p[3] = a;
    }
    tile = [[NSImage alloc] initWithSize:NSMakeSize(N / 2, N / 2)];
    [tile addRepresentation:rep];
    return tile;
}

// ---- Views --------------------------------------------------------------------------------

// A view that only holds layers, and lets every click through.
@interface StraysArt : NSView
@end
@implementation StraysArt
- (instancetype)initWithFrame:(NSRect)f {
    self = [super initWithFrame:f];
    self.layer = [CALayer layer];
    self.wantsLayer = YES;
    return self;
}
- (NSView *)hitTest:(NSPoint)p { return nil; }
- (BOOL)isAccessibilityElement { return NO; }
@end

// The one button that matters: a solid capsule that gives a little under the finger.
@interface StraysPill : NSButton
@property BOOL quiet;
@property (nonatomic) BOOL alone;  // it lies on the desktop, whatever that looks like, so it brings its own dark ground
@end
@implementation StraysPill
+ (instancetype)with:(NSString *)title quiet:(BOOL)quiet target:(id)target action:(SEL)action {
    StraysPill *b = [[self alloc] initWithFrame:NSZeroRect];
    b.quiet = quiet; b.target = target; b.action = action;
    b.bordered = NO;
    b.wantsLayer = YES;
    [b setButtonType:NSButtonTypeMomentaryChange];
    b.focusRingType = NSFocusRingTypeExterior;
    b.layer.cornerCurve = kCACornerCurveContinuous;
    if (!quiet) b.layer.backgroundColor = ink(1).CGColor;
    [b say:title];
    return b;
}
- (void)say:(NSString *)title {
    self.attributedTitle = [[NSAttributedString alloc] initWithString:title attributes:@{
        NSFontAttributeName: [NSFont systemFontOfSize:self.quiet ? 13 : 15 weight:self.quiet ? NSFontWeightMedium : NSFontWeightSemibold],
        NSForegroundColorAttributeName: self.quiet ? (self.alone ? white(0.92) : ink(0.80)) : white(0.97)}];
    self.accessibilityLabel = title;
}
- (void)setAlone:(BOOL)on { _alone = on; self.layer.backgroundColor = self.ground.CGColor; [self say:self.attributedTitle.string]; }
- (NSColor *)ground { return !self.quiet ? ink(1) : self.alone ? ink(0.52) : NSColor.clearColor; }
- (NSSize)room { NSSize s = self.attributedTitle.size; return NSMakeSize(ceil(s.width) + (self.quiet ? 24 : 56), self.quiet ? 28 : 44); }
- (void)setFrame:(NSRect)f { [super setFrame:f]; self.layer.cornerRadius = f.size.height / 2; }
- (NSRect)focusRingMaskBounds { return self.bounds; }
- (void)drawFocusRingMask { [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:self.bounds.size.height / 2 yRadius:self.bounds.size.height / 2] fill]; }
- (void)updateTrackingAreas {
    for (NSTrackingArea *t in self.trackingAreas) [self removeTrackingArea:t];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow owner:self userInfo:nil]];
    [super updateTrackingAreas];
}
- (void)tone:(CGColorRef)to {
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"backgroundColor"];
    a.fromValue = seen(self.layer, @"backgroundColor");
    a.duration = 0.14; a.timingFunction = ease_out();
    self.layer.backgroundColor = to;
    [self.layer addAnimation:a forKey:@"backgroundColor"];
}
- (void)mouseEntered:(NSEvent *)e { if (self.enabled) [self tone:!self.quiet ? hex(0x2C3A34, 1).CGColor : self.alone ? hex(0x121B17, 0.74).CGColor : ink(0.09).CGColor]; }
- (void)mouseExited:(NSEvent *)e { [self tone:self.ground.CGColor]; }
// Views turn around a corner, so the middle has to be brought there first.
- (void)press:(double)scale {
    if (calm()) return;
    double w = self.bounds.size.width / 2, h = self.bounds.size.height / 2;
    CATransform3D t = CATransform3DTranslate(CATransform3DScale(CATransform3DMakeTranslation(w, h, 0), scale, scale, 1), -w, -h, 0);
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform"];
    CALayer *now = [self.layer animationForKey:@"press"] ? self.layer.presentationLayer : self.layer;
    a.fromValue = [NSValue valueWithCATransform3D:now.transform];
    a.toValue = [NSValue valueWithCATransform3D:t];
    a.duration = scale < 1 ? 0.10 : 0.16; a.timingFunction = ease_out();
    if (scale < 1) { a.fillMode = kCAFillModeForwards; a.removedOnCompletion = NO; }
    [self.layer addAnimation:a forKey:@"press"];
}
- (void)mouseDown:(NSEvent *)e {
    if (!self.enabled) return;
    [self press:0.97];
    [super mouseDown:e];
    [self press:1];
}
@end

@interface StraysIntroWindow : NSWindow
@end

@interface StraysIntroRoot : NSView
@end

@interface StraysIntro : NSObject
@property StraysIntroWindow *window;
@property (weak) NSWindow *main;
@property NSArray<NSString *> *say;
@property NSApplicationPresentationOptions options;
@property int run;      // goes up when what was planned no longer counts
@property int step;     // 0 = welcome, 1 = access, 2 = live
@property BOOL settled, granted, closing, aside, counting;
@property NSView *stage;
@property StraysFog *fog;
@property NSView *grain;
@property CALayer *icon, *plate;
@property NSArray<CALayer *> *cards;
@property NSTextField *word, *tagline, *lock, *title1, *body1, *note1, *title2, *body2, *hint2;
@property StraysPill *start, *skip, *sound, *allow, *later, *open;
@property NSView *folders, *demo, *choices;
@property NSMutableArray<CALayer *> *ticks, *spots;
@property NSMutableArray<NSString *> *shown;
// What was found so far, whether or not it can be shown yet.
@property NSArray<NSString *> *samples;
@property uint64_t known;
@property NSMutableArray<NSSwitch *> *switches;
@property CALayer *demo_folder, *demo_panel, *demo_dot, *demo_mark;
@property CAGradientLayer *demo_art;
@property AVAudioPlayer *choir;
@property NSTimer *counter;
@property double count_now, count_to;
- (void)go;
- (void)settle;
- (void)finish;
@end

static StraysIntro *g_intro;

@implementation StraysIntroWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return YES; }
- (void)cancelOperation:(id)sender { [g_intro finish]; }
- (void)keyDown:(NSEvent *)e {
    if (e.keyCode == 53) { [g_intro finish]; return; }
    // Return, Space or Enter before the button is there: straight to it.
    if (e.keyCode == 36 || e.keyCode == 49 || e.keyCode == 76) { [g_intro settle]; return; }
    [super keyDown:e];
}
@end

@implementation StraysIntroRoot
- (void)mouseDown:(NSEvent *)e { [g_intro settle]; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
@end

static NSString *const kQuiet = @"introMuted";

@implementation StraysIntro

// Runs later, unless something else happened meanwhile.
- (void)after:(double)seconds do:(void (^)(void))body {
    int run = self.run;
    __weak StraysIntro *me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (me && me.run == run && !me.closing) body();
    });
}

- (NSTextField *)text:(NSString *)s size:(double)size weight:(NSFontWeight)w ink:(NSColor *)ink width:(double)width y:(double)y in:(NSView *)home {
    NSTextField *t = [NSTextField wrappingLabelWithString:s];
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
    p.alignment = NSTextAlignmentCenter;
    p.lineSpacing = size < 20 ? 3 : 0;
    // Large letters sit closer together.
    t.attributedStringValue = [[NSAttributedString alloc] initWithString:s attributes:@{
        NSFontAttributeName: [NSFont systemFontOfSize:size weight:w], NSForegroundColorAttributeName: ink,
        NSParagraphStyleAttributeName: p, NSKernAttributeName: @(size >= 28 ? -size * 0.02 : 0)}];
    t.selectable = NO;
    t.wantsLayer = YES;
    double h = ceil([t.cell cellSizeForBounds:NSMakeRect(0, 0, width, 1000)].height);
    // `y` is the top edge.
    t.frame = NSMakeRect(round((home.bounds.size.width - width) / 2), round(y - h), width, h);
    t.alphaValue = 0; t.hidden = YES;
    [home addSubview:t];
    return t;
}

- (StraysPill *)pill:(NSString *)s quiet:(BOOL)quiet y:(double)y wide:(double)least action:(SEL)action {
    StraysPill *b = [StraysPill with:s quiet:quiet target:self action:action];
    NSSize r = b.room;
    r.width = MAX(r.width, least);
    b.frame = NSMakeRect(round((self.stage.bounds.size.width - r.width) / 2), round(y - r.height), r.width, r.height);
    b.alphaValue = 0; b.hidden = YES;
    [self.stage addSubview:b];
    return b;
}

// ---- Building -----------------------------------------------------------------------------

- (void)build:(NSRect)frame {
    self.window = [[StraysIntroWindow alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    StraysIntroWindow *w = self.window;
    w.releasedWhenClosed = NO;
    w.backgroundColor = NSColor.clearColor;
    w.opaque = NO;
    w.hasShadow = NO;
    // Where there is no fog yet there is nothing to see, and a click there is still for the welcome.
    w.ignoresMouseEvents = NO;
    w.animationBehavior = NSWindowAnimationBehaviorNone;
    w.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorMoveToActiveSpace;
    w.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
    w.title = @"Strays";
    StraysIntroRoot *root = [[StraysIntroRoot alloc] initWithFrame:NSMakeRect(0, 0, frame.size.width, frame.size.height)];
    root.wantsLayer = YES;
    root.layer.masksToBounds = YES;
    root.layer.cornerCurve = kCACornerCurveContinuous;
    w.contentView = root;

    NSVisualEffectView *frost = [[NSVisualEffectView alloc] initWithFrame:root.bounds];
    frost.material = NSVisualEffectMaterialFullScreenUI;
    frost.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    frost.state = NSVisualEffectStateActive;
    frost.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    frost.alphaValue = 0;
    [root addSubview:frost];
    [self buildLight:root];
    self.fog.frost = frost;

    self.stage = [[NSView alloc] initWithFrame:root.bounds];
    self.stage.wantsLayer = YES;
    self.stage.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin;
    [root addSubview:self.stage];
    [self buildWelcome];
    [self buildAccess];
    [self buildLive];
    [self buildCorner];
}

// The fog, and a grain over it that comes once it is thick: before that it would lie on the desktop.
- (void)buildLight:(NSView *)root {
    StraysArt *field = [[StraysArt alloc] initWithFrame:root.bounds];
    self.fog = [[StraysFog alloc] initWithFrame:root.bounds];
    for (NSView *v in @[self.fog, field]) { v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [root addSubview:v]; }
    self.grain = field;
    field.alphaValue = calm() ? 0.45 : 0;
    CALayer *specks = [CALayer layer];
    specks.frame = field.bounds;
    specks.autoresizingMask = kCALayerWidthSizable | kCALayerHeightSizable;
    specks.backgroundColor = [NSColor colorWithPatternImage:grain()].CGColor;
    [field.layer addSublayer:specks];
}

- (void)spread:(double)seconds {
    [self.fog open:seconds];
    fade(self.grain, 0.45, seconds * 0.4, seconds * 0.3);
}

- (double)unit { return MIN(1, MIN(self.stage.bounds.size.width / 1100, self.stage.bounds.size.height / 760)); }

- (void)buildWelcome {
    double W = self.stage.bounds.size.width, H = self.stage.bounds.size.height, u = self.unit;
    double side = 168 * u, letters = 104 * u, gap = 8 * u;
    double top = H / 2 + 165 * u;

    // Under the icon, because it comes out from behind it.
    self.word = [self text:@"Strays" size:letters weight:NSFontWeightHeavy ink:ink(0.94) width:600 * u y:top in:self.stage];
    double word_w = ceil(self.word.attributedStringValue.size.width);
    double left = (W - (side + gap + word_w)) / 2;
    NSRect f = self.word.frame;
    self.word.alignment = NSTextAlignmentLeft;
    self.word.frame = NSMakeRect(left + side + gap, round(top - side / 2 - f.size.height / 2), word_w + 12, f.size.height);

    StraysArt *art = [[StraysArt alloc] initWithFrame:self.stage.bounds];
    [self.stage addSubview:art];
    double s = side / 1024;
    self.icon = box(side, side, 0, nil);
    self.icon.position = CGPointMake(left + side / 2, top - side / 2);
    [art.layer addSublayer:self.icon];
    // Large as the cards are, so it stays sharp too.
    double b = CARD_S;
    self.plate = box(824 * b, 824 * b, 186 * b, nil);
    CAGradientLayer *cream = shade(824 * b, 824 * b, 186 * b, 0xF7F4EE, 0xE6E0D4);
    cream.startPoint = CGPointMake(0.5, 1); cream.endPoint = CGPointMake(0.5, 0);
    cream.position = CGPointMake(412 * b, 412 * b);
    cream.borderWidth = 3 * b; cream.borderColor = white(0.6).CGColor;
    [self.plate addSublayer:cream];
    CGPathRef edge = CGPathCreateWithRoundedRect(self.plate.bounds, 186 * b, 186 * b, NULL);
    self.plate.shadowPath = edge;
    CGPathRelease(edge);
    drop_shadow(self.plate, 0.34, 30 * b, 18 * b);
    self.plate.position = CGPointMake(side / 2, side / 2);
    self.plate.transform = pose(0, s / b * 0.9);
    self.plate.opacity = 0;
    [self.icon addSublayer:self.plate];

    // Where each stray waits, as a part of the screen, how it lies and how large it is. The last three make the icon.
    static const struct { int kind; double x, y, turn, size; } strays[] = {
        {K_PDF, 0.335, 0.865, 7, 0.78}, {K_ZIP, 0.905, 0.445, -11, 0.84}, {K_SHOT, 0.655, 0.895, -8, 0.74},
        {K_TEXT, 0.275, 0.135, 12, 0.86}, {K_PHOTO, 0.715, 0.120, -13, 0.98}, {K_VIDEO, 0.075, 0.625, -6, 0.72},
        {K_MUSIC, 0.130, 0.325, 9, 0.92}, {K_VIDEO, 0.815, 0.735, 10, 1.04}, {K_PHOTO, 0.195, 0.760, -14, 1.12},
    };
    NSMutableArray *cards = [NSMutableArray array];
    CGPoint corner = CGPointMake(self.icon.position.x - side / 2, self.icon.position.y - side / 2);
    for (int i = 0; i < 9; i++) {
        CALayer *c = card(strays[i].kind);
        c.position = CGPointMake(W * strays[i].x - corner.x, H * strays[i].y - corner.y);
        c.transform = pose(strays[i].turn, strays[i].size);
        c.opacity = 0;
        c.zPosition = i + 1;
        [self.icon addSublayer:c];
        [cards addObject:c];
    }
    self.cards = cards;

    double y = top - side - 28 * u;
    self.tagline = [self text:self.say[T_TAGLINE] size:19 weight:NSFontWeightMedium ink:ink(0.84) width:620 y:y in:self.stage];
    y -= self.tagline.frame.size.height + 34 * u;
    self.start = [self pill:self.say[T_START] quiet:NO y:y wide:168 action:@selector(go)];
    self.lock = [self text:self.say[T_PRIVATE] size:12.5 weight:NSFontWeightMedium ink:ink(0.78) width:620 y:62 in:self.stage];
}

- (void)buildAccess {
    double H = self.stage.bounds.size.height, W = self.stage.bounds.size.width;
    double top = H / 2 + 158;
    self.title1 = [self text:self.say[T_ACCESS] size:36 weight:NSFontWeightBold ink:ink(0.94) width:820 y:top in:self.stage];
    self.body1 = [self text:self.say[T_ACCESS_WHY] size:15 weight:NSFontWeightMedium ink:ink(0.84) width:540 y:top - 56 in:self.stage];

    // The folders it is about. Each gets its check once macOS agrees.
    NSArray<NSString *> *names = [self.say subarrayWithRange:NSMakeRange(T_FOLDERS, self.say.count - T_FOLDERS)];
    NSUInteger n = MIN(names.count, 6u);
    double w = 100, gap = 12, h = 88;
    self.folders = [[NSView alloc] initWithFrame:NSMakeRect(round((W - (n * w + (n ? n - 1 : 0) * gap)) / 2), top - 56 - 58 - 20 - h, n * w + (n ? n - 1 : 0) * gap, h)];
    self.folders.wantsLayer = YES;
    self.folders.hidden = YES; self.folders.alphaValue = 0;
    [self.stage addSubview:self.folders];
    self.ticks = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) {
        NSRange cut = [names[i] rangeOfString:@"/"];
        if (cut.location == NSNotFound) continue;
        NSString *sign = [[names[i] substringToIndex:cut.location] stringByReplacingOccurrencesOfString:@"+" withString:@""], *name = [names[i] substringFromIndex:cut.location + 1];
        StraysArt *tile = [[StraysArt alloc] initWithFrame:NSMakeRect(i * (w + gap), 0, w, h)];
        tile.layer.backgroundColor = white(0.40).CGColor;
        tile.layer.cornerRadius = 16; tile.layer.cornerCurve = kCACornerCurveContinuous;
        CALayer *m = mark(sign, 22, NSFontWeightRegular, ink(0.90));
        m.position = CGPointMake(w / 2, h - 34);
        [tile.layer addSublayer:m];
        NSTextField *t = [NSTextField labelWithString:name];
        t.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
        t.textColor = ink(0.90);
        t.alignment = NSTextAlignmentCenter;
        t.lineBreakMode = NSLineBreakByTruncatingTail;
        t.frame = NSMakeRect(4, 13, w - 8, 16);
        [tile addSubview:t];
        CALayer *tick = box(20, 20, 10, hex(0x34C759, 1));
        CALayer *check = mark(@"checkmark", 10, NSFontWeightBold, NSColor.whiteColor);
        check.position = CGPointMake(10, 10);
        [tick addSublayer:check];
        tick.position = CGPointMake(w - 15, h - 15);
        tick.opacity = 0; tick.transform = pose(0, 0.6);
        [tile.layer addSublayer:tick];
        [self.ticks addObject:tick];
        [self.folders addSubview:tile];
    }

    // Room for the latest files, kept from the start so nothing shifts when they come.
    double strip = 7 * 72 + 6 * 10, line = NSMinY(self.folders.frame) - 24 - 72;
    StraysArt *found = [[StraysArt alloc] initWithFrame:NSMakeRect(round((W - strip) / 2), line, strip, 72)];
    [self.stage addSubview:found];
    self.spots = [NSMutableArray array];
    self.shown = [NSMutableArray array];
    for (int i = 0; i < 7; i++) {
        CALayer *l = box(72, 72, 10, white(0.40));
        l.position = CGPointMake(36 + i * 82, 36);
        l.masksToBounds = YES;
        l.contentsGravity = kCAGravityResizeAspectFill;
        l.opacity = 0; l.transform = pose(0, 0.9);
        [found.layer addSublayer:l];
        [self.spots addObject:l];
    }
    double base = H / 2 - 178;
    self.note1 = [self text:self.say[T_OTHER] size:13 weight:NSFontWeightMedium ink:hex(0x6B3A00, 1) width:560 y:line + 52 in:self.stage];
    self.allow = [self pill:self.say[T_ALLOW] quiet:NO y:base wide:200 action:@selector(askAccess)];
    self.later = [self pill:self.say[T_LATER] quiet:YES y:base - 54 wide:0 action:@selector(go)];
}

- (void)buildLive {
    double H = self.stage.bounds.size.height, W = self.stage.bounds.size.width;
    double top = H / 2 + 158;
    self.title2 = [self text:self.say[T_LIVE] size:36 weight:NSFontWeightBold ink:ink(0.94) width:820 y:top in:self.stage];
    self.body2 = [self text:self.say[T_LIVE_WHY] size:15 weight:NSFontWeightMedium ink:ink(0.84) width:540 y:top - 56 in:self.stage];

    // A small screen that shows what happens.
    double w = 372, h = 128;
    StraysArt *demo = [[StraysArt alloc] initWithFrame:NSMakeRect(round((W - w) / 2), top - 56 - 58 - 12 - h, w, h)];
    CAGradientLayer *back = shade(w, h, 16, 0x33456A, 0x6A4650);
    back.position = CGPointMake(w / 2, h / 2);
    back.borderWidth = 1; back.borderColor = white(0.14).CGColor;
    demo.layer.cornerRadius = 16; demo.layer.cornerCurve = kCACornerCurveContinuous;
    demo.layer.masksToBounds = YES;
    [demo.layer addSublayer:back];
    self.demo_folder = mark(@"folder.fill", 50, NSFontWeightRegular, hex(0x8FC3FF, 1));
    self.demo_folder.position = CGPointMake(92, 56);
    self.demo_folder.zPosition = 2;
    [demo.layer addSublayer:self.demo_folder];
    self.demo_dot = box(12, 12, 6, hex(0x34C759, 1));
    self.demo_dot.borderWidth = 2; self.demo_dot.borderColor = white(0.95).CGColor;
    self.demo_dot.position = CGPointMake(92 + 32, 56 + 23);
    self.demo_dot.zPosition = 3;
    [demo.layer addSublayer:self.demo_dot];
    // The floating panel in small.
    CALayer *panel = self.demo_panel = box(156, 52, 11, hex(0x1a1a1d, 0.97));
    drop_shadow(panel, 0.35, 10, 4);
    self.demo_art = shade(36, 36, 7, kinds[0].from, kinds[0].to);
    self.demo_art.position = CGPointMake(26, 26);
    self.demo_mark = box(20, 20, 0, nil);
    self.demo_mark.contentsGravity = kCAGravityResizeAspect;
    self.demo_mark.position = CGPointMake(18, 18);
    [self.demo_art addSublayer:self.demo_mark];
    [panel addSublayer:self.demo_art];
    CALayer *l1 = box(66, 5, 2.5, white(0.85));
    l1.position = CGPointMake(54 + 33, 38);
    [panel addSublayer:l1];
    NSArray *acts = @[@"eye", @"doc.on.doc", @"airplayaudio", @"folder"];
    for (NSUInteger i = 0; i < acts.count; i++) {
        CALayer *m = mark(acts[i], 9, NSFontWeightMedium, white(0.72));
        m.position = CGPointMake(61 + i * 23, 18);
        [panel addSublayer:m];
    }
    panel.position = CGPointMake(w + 100, 12 + 26);
    panel.zPosition = 4;
    [demo.layer addSublayer:panel];
    self.demo = demo;
    demo.hidden = YES; demo.alphaValue = 0;
    [self.stage addSubview:demo];

    // Real switches: this step sets something up.
    NSUInteger n = MIN(self.say.count - T_FOLDERS, 2u);
    double cw = 196, ch = 46, gap = 12;
    self.choices = [[NSView alloc] initWithFrame:NSMakeRect(round((W - (n * cw + gap)) / 2), NSMinY(demo.frame) - 18 - ch, n * cw + gap, ch)];
    self.choices.wantsLayer = YES;
    self.choices.hidden = YES; self.choices.alphaValue = 0;
    [self.stage addSubview:self.choices];
    self.switches = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) {
        NSString *raw = self.say[T_FOLDERS + i];
        BOOL live = [raw hasPrefix:@"+"];
        if (live) raw = [raw substringFromIndex:1];
        NSRange cut = [raw rangeOfString:@"/"];
        if (cut.location == NSNotFound) continue;
        NSString *name = [raw substringFromIndex:cut.location + 1];
        NSView *row = [[NSView alloc] initWithFrame:NSMakeRect(i * (cw + gap), 0, cw, ch)];
        row.wantsLayer = YES;
        row.layer.backgroundColor = white(0.40).CGColor;
        row.layer.cornerRadius = 13; row.layer.cornerCurve = kCACornerCurveContinuous;
        NSImageView *m = [NSImageView imageViewWithImage:symbol([raw substringToIndex:cut.location], 15, NSFontWeightRegular, ink(0.90))];
        m.frame = NSMakeRect(13, (ch - 22) / 2, 22, 22);
        [row addSubview:m];
        NSTextField *t = [NSTextField labelWithString:name];
        t.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
        t.textColor = ink(0.90);
        t.lineBreakMode = NSLineBreakByTruncatingTail;
        t.frame = NSMakeRect(43, (ch - 17) / 2, cw - 43 - 58, 17);
        [row addSubview:t];
        NSSwitch *sw = [NSSwitch new];
        sw.controlSize = NSControlSizeSmall;
        NSSize z = sw.fittingSize;
        sw.frame = NSMakeRect(cw - z.width - 11, round((ch - z.height) / 2), z.width, z.height);
        sw.accessibilityLabel = name;
        sw.state = live ? NSControlStateValueOn : NSControlStateValueOff;
        [row addSubview:sw];
        [self.switches addObject:sw];
        [self.choices addSubview:row];
    }
    double base = H / 2 - 178;
    self.open = [self pill:self.say[T_OPEN] quiet:NO y:base wide:200 action:@selector(go)];
    self.hint2 = [self text:self.say[T_LIVE_HINT] size:12.5 weight:NSFontWeightMedium ink:ink(0.78) width:560 y:base - 60 in:self.stage];
}

- (void)buildCorner {
    double W = self.stage.bounds.size.width, H = self.stage.bounds.size.height;
    self.sound = [StraysPill with:@"" quiet:YES target:self action:@selector(flipSound)];
    self.sound.frame = NSMakeRect(W - 24 - 34, H - 24 - 34, 34, 34);
    self.sound.imagePosition = NSImageOnly;
    self.skip = [StraysPill with:self.say[T_SKIP] quiet:YES target:self action:@selector(finish)];
    NSSize r = self.skip.room;
    self.skip.frame = NSMakeRect(NSMinX(self.sound.frame) - 4 - r.width, H - 24 - 17 - r.height / 2, r.width, r.height);
    // They are there before the fog reaches them, over whatever is on the desktop.
    for (StraysPill *b in @[self.sound, self.skip]) { b.alphaValue = 0; b.hidden = YES; b.alone = YES; [self.stage addSubview:b]; }
    [self dressSound];
}

// ---- Sound --------------------------------------------------------------------------------

- (BOOL)muted { return [NSUserDefaults.standardUserDefaults boolForKey:kQuiet]; }

- (void)dressSound {
    NSString *name = self.say[self.muted ? T_SOUND_ON : T_SOUND_OFF];
    self.sound.image = symbol(self.muted ? @"speaker.slash.fill" : @"speaker.wave.2.fill", 13, NSFontWeightMedium, white(0.92));
    self.sound.toolTip = name;
    self.sound.accessibilityLabel = name;
}

- (void)flipSound {
    [NSUserDefaults.standardUserDefaults setBool:!self.muted forKey:kQuiet];
    [self.choir setVolume:self.muted ? 0 : 0.6f fadeDuration:0.3];
    [self dressSound];
}

- (void)sing {
    NSURL *file = [NSBundle.mainBundle URLForResource:@"intro-choir" withExtension:@"m4a"];
    if (!file || self.aside) return;
    self.choir = [[AVAudioPlayer alloc] initWithContentsOfURL:file error:NULL];
    self.choir.volume = self.muted ? 0 : 0.6f;
    [self.choir play];
}

// ---- The welcome --------------------------------------------------------------------------

- (void)play {
    double s = self.icon.bounds.size.width / 1024;
    [self sing];
    [self.fog begin];
    if (calm()) { [self gather:s]; [self speak]; self.settled = YES; return; }
    CGPoint middle = CGPointMake(self.icon.bounds.size.width / 2, self.icon.bounds.size.height / 2);
    // They turn up one by one, sooner and sooner, and keep drifting outwards a little.
    static const double when[] = {0.42, 0.31, 0.50, 0.26, 0.38, 0.55, 0.20, 0.10, 0.00};
    for (int i = 0; i < 9; i++) {
        CALayer *c = self.cards[i];
        CGPoint to = c.position;
        double dx = to.x - middle.x, dy = to.y - middle.y, far = MAX(hypot(dx, dy), 1);
        CATransform3D rest = c.transform;
        set_still(^{
            c.position = CGPointMake(to.x - dx / far * 34, to.y - dy / far * 34);
            c.transform = CATransform3DScale(rest, 0.9, 0.9, 1);
        });
        double delay = 0.30 + when[i];
        go(c, @"opacity", @1, 0.45, 0, delay);
        go(c, @"position", [NSValue valueWithPoint:to], 2.2, 0, delay);
        go(c, @"transform", [NSValue valueWithCATransform3D:rest], 0.8, 0, delay);
    }
    enter(self.skip, 0, 0, 0.5, 0.5);
    enter(self.sound, 0, 0, 0.5, 0.5);
    __weak StraysIntro *me = self;
    [self after:1.75 do:^{ [me gather:s]; }];
    // The photo lands, and the fog comes all the way.
    [self after:2.38 do:^{ [me spread:3.2]; }];
    [self after:2.60 do:^{ [me speak]; }];
}

// The strays find each other. The photo comes last and lands with a little life: it is the one on the icon that left the pile.
- (void)gather:(double)s {
    double b = CARD_S, side = self.icon.bounds.size.width;
    CGPoint mid = CGPointMake(side / 2, side / 2);
    go(self.plate, @"opacity", @1, 0.4, 0, 0.34);
    go(self.plate, @"transform", [NSValue valueWithCATransform3D:pose(0, s / b)], 0.6, 0, 0.34);
    static const double when[] = {0, 0.05, 0.09, 0.12, 0.145, 0.165};
    for (int i = 0; i < 6; i++) {
        CALayer *c = self.cards[i];
        go(c, @"position", [NSValue valueWithPoint:NSMakePoint(mid.x - 55 * s, mid.y - 25 * s)], 0.75, 0, when[i]);
        go(c, @"transform", [NSValue valueWithCATransform3D:pose(i % 2 ? -4 : 2, s / b * 0.92)], 0.75, 0, when[i]);
        // Into the pile, behind the ones that stay.
        go(c, @"opacity", @0, 0.24, 0, when[i] + 0.38);
    }
    static const struct { double x, y, turn, bounce, when; } home[] = {{-70, -40, -6, 0, 0.10}, {-40, -10, 3, 0, 0.18}, {120, 95, 16, 0.2, 0.32}};
    for (int i = 0; i < 3; i++) {
        CALayer *c = self.cards[6 + i];
        go(c, @"opacity", @1, 0.3, 0, 0);
        go(c, @"position", [NSValue valueWithPoint:NSMakePoint(mid.x + home[i].x * s, mid.y + home[i].y * s)], 0.8, home[i].bounce, home[i].when);
        go(c, @"transform", [NSValue valueWithCATransform3D:pose(home[i].turn, s / b)], 0.8, home[i].bounce, home[i].when);
    }
}

- (void)speak {
    enter(self.word, -self.icon.bounds.size.width * 0.42, 0, 0.8, 0);
    enter(self.tagline, 0, -10, 0.6, 0.36);
    enter(self.start, 0, -8, 0.55, 0.44);
    enter(self.lock, 0, 0, 0.6, 0.60);
    enter(self.skip, 0, 0, 0.4, 0);
    enter(self.sound, 0, 0, 0.4, 0);
    self.start.keyEquivalent = @"\r";
    self.settled = YES;
}

// Someone does not want to wait: everything goes to its place from wherever it is.
- (void)settle {
    if (self.settled || self.closing || self.step != 0) return;
    self.run++;
    [self gather:self.icon.bounds.size.width / 1024];
    [self spread:2.2];
    [self speak];
}

// ---- Steps --------------------------------------------------------------------------------

- (void)go {
    if (self.closing) return;
    if (!self.settled) { [self settle]; return; }
    if (self.step == 0) [self toAccess];
    else if (self.step == 1) [self toLive];
    else [self finish];
}

- (void)hideLater:(NSArray<NSView *> *)views {
    int step = self.step;
    __weak StraysIntro *me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 320 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (me.step == step) for (NSView *v in views) v.hidden = YES;
    });
}

- (void)toAccess {
    self.run++;
    // The files may be known already: then the title comes in saying so.
    if (self.count_to && !self.counting) [self countUp];
    self.step = 1;
    self.start.keyEquivalent = @"";
    // The name goes back behind the icon, and the icon leads the way.
    double small = 76 / self.icon.bounds.size.width, W = self.stage.bounds.size.width, H = self.stage.bounds.size.height;
    leave(self.word, -self.icon.bounds.size.width * 0.42);
    for (NSView *v in @[self.tagline, self.start, self.lock]) leave(v, -36);
    [self hideLater:@[self.word, self.tagline, self.start, self.lock]];
    go(self.icon, @"position", [NSValue valueWithPoint:NSMakePoint(W / 2, H / 2 + 158 + 62)], 0.55, 0, 0);
    go(self.icon, @"transform", [NSValue valueWithCATransform3D:CATransform3DMakeScale(small, small, 1)], 0.5, 0, 0);
    // The icon crosses where the title goes, so the words wait until it is past.
    enter(self.title1, 40, 0, 0.55, 0.26);
    enter(self.body1, 32, 0, 0.55, 0.30);
    enter(self.folders, 24, 0, 0.55, 0.34);
    enter(self.allow, 18, 0, 0.55, 0.38);
    self.allow.keyEquivalent = @"\r";
    if (self.granted) { [self celebrate:NO]; [self showSamples:0.75]; } else enter(self.later, 14, 0, 0.55, 0.41);
}

- (void)askAccess {
    if (self.closing) return;
    if (self.granted) { [self go]; return; }
    fade(self.note1, 0, 0.15, 0);
    strays_post(STRAYS_EV_INTRO, STRAYS_INTRO_ALLOW, 0, nil);
}

// macOS said yes: each folder gets its check, and the files start to show.
- (void)celebrate:(BOOL)live {
    double at = live ? 0.05 : 0.60, step = 0.07;
    for (CALayer *t in self.ticks) {
        go(t, @"opacity", @1, 0.25, 0, at);
        go(t, @"transform", [NSValue valueWithCATransform3D:CATransform3DIdentity], 0.4, 0.3, at);
        at += step; step *= 0.86;
    }
    [self swap:self.allow to:self.say[T_NEXT]];
    if (!self.later.hidden) { leave(self.later, 0); self.later.enabled = NO; }
}

- (void)swap:(StraysPill *)b to:(NSString *)title {
    CATransition *t = [CATransition animation];
    t.type = kCATransitionFade; t.duration = 0.18;
    [b.layer addAnimation:t forKey:@"words"];
    [b say:title];
}

- (void)rewrite:(NSTextField *)t to:(NSString *)s {
    NSMutableAttributedString *now = [t.attributedStringValue mutableCopy];
    [now replaceCharactersInRange:NSMakeRange(0, now.length) withString:s];
    t.attributedStringValue = now;
}

- (void)found:(uint64_t)count files:(NSArray<NSString *> *)files {
    self.samples = files;
    self.known = count;
    if (!self.granted || count == 0) return;
    BOOL first = self.count_to == 0;
    self.count_to = count;
    if (first) {
        // One title leaves before the other comes: two at once cannot be read.
        for (NSTextField *t in @[self.title1, self.body1]) fade(t, 0, 0.12, 0);
        __weak StraysIntro *me = self;
        [self after:0.13 do:^{ [me countUp]; }];
    }
    if (self.counting) [self countUp];
    [self showSamples:first ? 0.35 : 0];
}

// Their place is under the folders, so they wait until the folders are on screen.
- (void)showSamples:(double)wait {
    if (self.step != 1) return;
    for (NSString *path in self.samples) {
        if (self.shown.count >= self.spots.count) break;
        if ([self.shown containsObject:path]) continue;
        [self.shown addObject:path];
        [self picture:path in:self.spots[self.shown.count - 1] after:wait + 0.05 * self.shown.count];
    }
}

- (void)countUp {
    if (!self.counting) {
        self.counting = YES;
        // Digits of one width, so the number holds still while it grows.
        NSMutableAttributedString *now = [self.title1.attributedStringValue mutableCopy];
        [now addAttribute:NSFontAttributeName value:[NSFont monospacedDigitSystemFontOfSize:36 weight:NSFontWeightBold] range:NSMakeRange(0, now.length)];
        self.title1.attributedStringValue = now;
        [self rewrite:self.body1 to:self.say[T_FOUND_MORE]];
        if (self.step == 1) { fade(self.title1, 1, 0.25, 0); fade(self.body1, 1, 0.25, 0.04); }
    }
    if (calm()) self.count_now = self.count_to;
    [self tick];
    if (!self.counter && self.count_now != self.count_to) {
        self.counter = [NSTimer timerWithTimeInterval:1 / 60.0 target:self selector:@selector(tick) userInfo:nil repeats:YES];
        [NSRunLoop.mainRunLoop addTimer:self.counter forMode:NSRunLoopCommonModes];
    }
}

- (void)tick {
    double left = self.count_to - self.count_now;
    self.count_now = fabs(left) < 1 ? self.count_to : self.count_now + (left > 0 ? ceil(left * 0.11) : floor(left * 0.11));
    if (self.count_now == self.count_to) { [self.counter invalidate]; self.counter = nil; }
    NSString *n = [NSNumberFormatter localizedStringFromNumber:@(self.count_now) numberStyle:NSNumberFormatterDecimalStyle];
    [self rewrite:self.title1 to:[NSString stringWithFormat:@"%@ %@", n, self.say[self.count_now == 1 ? T_FOUND_ONE : T_FOUND]]];
}

- (void)picture:(NSString *)path in:(CALayer *)spot after:(double)delay {
    CFTimeInterval due = CACurrentMediaTime() + delay;
    QLThumbnailGenerationRequest *r = [[QLThumbnailGenerationRequest alloc] initWithFileAtURL:[NSURL fileURLWithPath:path] size:CGSizeMake(144, 144) scale:2
        representationTypes:QLThumbnailGenerationRequestRepresentationTypeThumbnail | QLThumbnailGenerationRequestRepresentationTypeIcon];
    [QLThumbnailGenerator.sharedGenerator generateBestRepresentationForRequest:r completionHandler:^(QLThumbnailRepresentation *rep, NSError *e) {
        if (!rep) return;
        id image = (__bridge id)rep.CGImage;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.step != 1) return;
            set_still(^{ spot.contents = image; });
            double wait = MAX(0, due - CACurrentMediaTime());
            go(spot, @"opacity", @1, 0.3, 0, wait);
            go(spot, @"transform", [NSValue valueWithCATransform3D:CATransform3DIdentity], 0.45, 0.15, wait);
        });
    }];
}

- (void)toLive {
    self.run++;
    self.step = 2;
    self.allow.keyEquivalent = @"";
    for (NSView *v in @[self.title1, self.body1, self.folders, self.allow, self.later]) leave(v, -36);
    if (!self.note1.hidden) leave(self.note1, -36);
    for (CALayer *l in self.spots) go(l, @"opacity", @0, 0.18, 0, 0);
    [self hideLater:@[self.title1, self.body1, self.folders, self.allow, self.later, self.note1]];
    enter(self.title2, 48, 0, 0.6, 0.06);
    enter(self.body2, 38, 0, 0.6, 0.11);
    enter(self.demo, 28, 0, 0.6, 0.16);
    enter(self.choices, 24, 0, 0.6, 0.20);
    enter(self.open, 20, 0, 0.6, 0.23);
    enter(self.hint2, 0, 0, 0.6, 0.30);
    self.open.keyEquivalent = @"\r";
    __weak StraysIntro *me = self;
    [self after:calm() ? 0 : 0.45 do:^{ [me showArrival:0]; }];
}

// A file falls into the folder, and the panel says so. Again every few seconds, with another kind of file.
- (void)showArrival:(int)round {
    static const int turns[] = {K_PHOTO, K_PDF, K_VIDEO};
    int kind = turns[round % 3];
    double w = self.demo.bounds.size.width;
    set_still(^{
        self.demo_art.colors = @[(id)hex(kinds[kind].from, 1).CGColor, (id)hex(kinds[kind].to, 1).CGColor];
        self.demo_mark.contents = [symbol(kinds[kind].symbol, 14, NSFontWeightBold, NSColor.whiteColor) layerContentsForContentsScale:4];
    });
    if (calm()) { set_still(^{ self.demo_panel.position = CGPointMake(w - 78 - 12, 38); }); return; }
    CALayer *c = card(kind);
    c.position = CGPointMake(92, 190);
    c.transform = pose(-12, 0.34);
    c.zPosition = 1;
    [self.demo.layer addSublayer:c];
    __weak StraysIntro *me = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        go(c, @"position", [NSValue valueWithPoint:NSMakePoint(92, 66)], 0.6, 0, 0);
        go(c, @"transform", [NSValue valueWithCATransform3D:pose(0, 0.26)], 0.6, 0, 0);
        go(c, @"opacity", @0, 0.2, 0, 0.42);
    });
    // The folder answers as the file lands, and the panel comes from its edge of the screen.
    [self after:0.38 do:^{
        CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
        a.values = @[@1, @1.08, @1]; a.keyTimes = @[@0, @0.35, @1]; a.duration = 0.42;
        a.timingFunctions = @[ease_out(), [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]];
        [me.demo_folder addAnimation:a forKey:@"answer"];
        CAKeyframeAnimation *d = [a copy];
        d.values = @[@1, @1.45, @1];
        [me.demo_dot addAnimation:d forKey:@"answer"];
        go(me.demo_panel, @"position", [NSValue valueWithPoint:NSMakePoint(w - 78 - 12, 38)], 0.5, 0.12, 0.12);
    }];
    [self after:3.9 do:^{ [c removeFromSuperlayer]; go(me.demo_panel, @"position", [NSValue valueWithPoint:NSMakePoint(w + 100, 38)], 0.35, 0, 0); }];
    [self after:5.2 do:^{ [me showArrival:round + 1]; }];
}

- (void)answer:(int)state {
    if (state == 1) {
        self.granted = YES;
        if (self.step == 1) [self celebrate:YES];
        // Some files may have been known before.
        [self found:self.known files:self.samples];
    } else if (state == 2 && self.step == 1) {
        enter(self.note1, 0, -6, 0.4, 0);
    }
    if (!self.closing && !self.aside) [self.window makeKeyAndOrderFront:nil];
}

// ---- Into the app -------------------------------------------------------------------------

- (void)finish {
    if (self.closing) return;
    self.closing = YES;
    self.run++;
    [self.counter invalidate]; self.counter = nil;
    uint64_t live = 0;
    for (NSUInteger i = 0; i < self.switches.count; i++) if (self.switches[i].state == NSControlStateValueOn) live |= 1ull << i;
    strays_post(STRAYS_EV_INTRO, self.step == 2 ? STRAYS_INTRO_DONE : STRAYS_INTRO_SKIPPED, live, nil);
    [self.choir setVolume:0 fadeDuration:0.8];
    if (!self.aside) NSApp.presentationOptions = self.options;

    NSWindow *w = self.window, *main = self.main;
    fade(self.stage, 0, 0.16, 0);
    fade(self.grain, 0, 0.5, 0);
    BOOL still = calm();
    // The app is there already, and takes every click while the last of the fog leaves.
    main.alphaValue = 0;
    [main orderWindow:NSWindowBelow relativeTo:w.windowNumber];
    w.ignoresMouseEvents = YES;
    if (!self.aside) [main makeKeyWindow];
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *c) {
        c.duration = still ? 0.25 : 0.4;
        c.timingFunction = ease_out();
        main.animator.alphaValue = 1;
    } completionHandler:nil];
    double away = still ? 0.25 : 2.4;
    if (still) [NSAnimationContext runAnimationGroup:^(NSAnimationContext *c) { c.duration = away; w.animator.alphaValue = 0; } completionHandler:nil];
    else [self.fog clear:away];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((away + 0.05) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        main.alphaValue = 1;
        [self.fog end];
        [w orderOut:nil];
        [w close];
        if (!self.aside) [main makeKeyAndOrderFront:nil];
        if (g_intro == self) g_intro = nil;
    });
}

@end

// ---- For Blood ----------------------------------------------------------------------------

void strays_intro_veil(uint64_t host) { strays_window(host).alphaValue = 0; }

void strays_intro_show(uint64_t host, const uint8_t *words, uint64_t len, uint32_t granted, uint32_t aside) {
    @autoreleasepool {
        NSWindow *main = strays_window(host);
        NSArray<NSString *> *say = strays_list(words, len);
        if (g_intro || !main || say.count < T_FOLDERS) { main.alphaValue = 1; return; }
        StraysIntro *me = g_intro = [StraysIntro new];
        me.main = main; me.say = say; me.granted = granted != 0; me.aside = aside != 0;
        NSScreen *screen = main.screen ?: NSScreen.mainScreen;
        NSRect frame = screen.frame;
        // A test run keeps out of the way: a common screen size, and all but a corner of it out of sight.
        // Or it is shown whole on the other screen, over everything there, while people go on working on this one.
        if (aside == 2) {
            for (NSScreen *s in NSScreen.screens) if (s != NSScreen.screens.firstObject) frame = s.frame;
            [main setFrameOrigin:NSMakePoint(NSMidX(frame) - main.frame.size.width / 2, NSMidY(frame) - main.frame.size.height / 2)];
        } else if (aside) frame = NSMakeRect(NSMaxX(NSScreen.screens.firstObject.frame) - 24, NSMinY(NSScreen.screens.firstObject.frame) + 40, 1440, 900);
        [me build:frame];
        if (!aside) {
            me.options = NSApp.presentationOptions;
            NSApp.presentationOptions = NSApplicationPresentationHideDock | NSApplicationPresentationHideMenuBar;
        }
        me.window.alphaValue = 0;
        if (aside == 2) { me.window.level = NSStatusWindowLevel + 1; [me.window orderFrontRegardless]; }
        else [me.window makeKeyAndOrderFront:nil];
        [me.window makeFirstResponder:me.window.contentView];
        if (!aside) [NSApp activateIgnoringOtherApps:YES];
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *c) {
            c.duration = 0.5;
            c.timingFunction = ease_out();
            me.window.animator.alphaValue = 1;
            main.animator.alphaValue = 0;
        } completionHandler:nil];
        // Once the layers are on screen: before that there is nowhere to move from.
        dispatch_async(dispatch_get_main_queue(), ^{ if (!me.closing) [me play]; });
    }
}

void strays_intro_answer(int32_t state) { [g_intro answer:state]; }

void strays_intro_found(uint64_t count, const uint8_t *paths, uint64_t len) {
    @autoreleasepool { [g_intro found:count files:strays_list(paths, len)]; }
}

void strays_intro_press(int32_t which) {
    if (which == -2) { [g_intro finish]; return; }
    if (which >= 0) { if ((NSUInteger)which < g_intro.switches.count) [g_intro.switches[which] performClick:nil]; return; }
    if (g_intro.step == 1) [g_intro askAccess]; else [g_intro go];
}

NSWindow *strays_intro_window(void) { return g_intro.window; }

// ---- The app menu -------------------------------------------------------------------------

@interface StraysWelcome : NSObject
@end
@implementation StraysWelcome
- (void)show:(NSMenuItem *)item { strays_post(STRAYS_EV_INTRO, STRAYS_INTRO_AGAIN, 0, nil); }
@end

@interface StraysSettings : NSObject
@end
@implementation StraysSettings
- (void)show:(NSMenuItem *)item { strays_post(STRAYS_EV_SETTINGS, 0, 0, nil); }
@end

void strays_settings_item(const uint8_t *title, uint64_t len) {
    @autoreleasepool {
        static StraysSettings *settings;
        NSMenu *menu = NSApp.mainMenu.itemArray.firstObject.submenu;
        if (settings || !menu) return;
        settings = [StraysSettings new];
        NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:strays_text(title, len) action:@selector(show:) keyEquivalent:@","];
        it.target = settings;
        NSInteger at = MIN(1, menu.numberOfItems);
        [menu insertItem:it atIndex:at];
        [menu insertItem:NSMenuItem.separatorItem atIndex:at];
    }
}

void strays_welcome_item(const uint8_t *title, uint64_t len) {
    @autoreleasepool {
        static StraysWelcome *again;
        NSMenu *menu = NSApp.mainMenu.itemArray.firstObject.submenu;
        if (again || !menu) return;
        again = [StraysWelcome new];
        NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:strays_text(title, len) action:@selector(show:) keyEquivalent:@""];
        it.target = again;
        [menu insertItem:it atIndex:MIN(1, menu.numberOfItems)];
    }
}

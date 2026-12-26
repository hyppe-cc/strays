// The menus of Strays: dark, with an icon for each choice and the keys that do the same. Unlike those of macOS
// they do not hold up the app, so whatever moves in the window goes on moving.
#if !__has_feature(objc_arc)
#error "strays_menu.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include "strays_bridge.h"
#include "strays_inside.h"

static const double ROUND = 12, TAIL = 8, TAIL_W = 18, ICON_W = 22, SIDE_IN = 10, WIDEST = 340, EDGE_GAP = 8;

// ---- What it offers -----------------------------------------------------------------------

@interface StraysChoice : NSObject
@property unichar kind;  // "." a command, "!" a greyed one, "+" a checked one, "-" a line, ">" one with more beside it
@property NSString *icon, *keys, *title;
@property NSInteger ix;
@property NSMutableArray<StraysChoice *> *more;
@property double y, h;
@end
@implementation StraysChoice
- (BOOL)can { return self.kind != '-' && self.kind != '!'; }
@end

// Each is a letter for its kind, its icon, its keys and its title, with "\x1f" between them.
static NSArray<StraysChoice *> *read_items(NSArray<NSString *> *items) {
    NSMutableArray<StraysChoice *> *all = [NSMutableArray array], *into = all;
    NSInteger ix = 0;
    for (NSString *raw in items) {
        StraysChoice *c = [StraysChoice new];
        c.kind = [raw characterAtIndex:0];
        c.ix = ix++;
        if (c.kind == '<') { into = all; continue; }
        NSArray<NSString *> *part = [[raw substringFromIndex:1] componentsSeparatedByString:@"\x1f"];
        c.icon = part.count > 2 ? part[0] : @"";
        c.keys = part.count > 2 ? part[1] : @"";
        c.title = part.count > 2 ? [[part subarrayWithRange:NSMakeRange(2, part.count - 2)] componentsJoinedByString:@" "] : part[0];
        [into addObject:c];
        if (c.kind == '>') into = c.more = [NSMutableArray array];
    }
    // No line at an end, nor two in a row.
    for (NSMutableArray<StraysChoice *> *list in [@[all] arrayByAddingObjectsFromArray:[[all valueForKey:@"more"] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF != %@", NSNull.null]]])
        for (NSInteger i = (NSInteger)list.count - 1; i >= 0; i--)
            if (list[(NSUInteger)i].kind == '-' && (i == 0 || i == (NSInteger)list.count - 1 || list[(NSUInteger)i - 1].kind == '-')) [list removeObjectAtIndex:(NSUInteger)i];
    return all;
}

@class StraysMenuRows;
@interface StraysMenu : NSObject
@property (weak) NSWindow *over;
@property NSPanel *main, *side;
@property StraysMenuRows *rows, *more;  // `more` is what the lit one has beside it
@property BOOL roomy;
@property double born;
@property NSPoint from, now, was;  // where it opened, where the pointer is, and where it came from
@property (copy) void (^done)(NSInteger);
- (void)point:(StraysMenuRows *)rows at:(NSInteger)i;
- (void)take:(StraysMenuRows *)rows at:(NSInteger)i;
- (void)key:(NSEvent *)e;
- (void)end:(NSInteger)ix;
@end
static StraysMenu *g_menu;

// ---- Its rows -----------------------------------------------------------------------------

@interface StraysMenuLine : NSAccessibilityElement
@property (weak) StraysMenuRows *rows;
@property NSInteger at;
@end

@interface StraysMenuRows : NSView
@property NSArray<StraysChoice *> *all;
@property (weak) StraysMenu *owner;
@property (nonatomic) NSInteger lit;  // or -1
@property NSArray<StraysMenuLine *> *lines;
@property BOOL icons;
@property double tall;
@end

// Dark or light, as the space is.
static BOOL g_pale;
static NSColor *ink(double alpha) { return [NSColor colorWithWhite:g_pale ? 0 : 1 alpha:alpha]; }
static NSColor *g_glow;  // what lies under the lit one

static NSFont *font_of(BOOL roomy) { return [NSFont systemFontOfSize:13 weight:roomy ? NSFontWeightSemibold : NSFontWeightMedium]; }
static NSDictionary *words(BOOL roomy, double alpha) {
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
    p.lineBreakMode = NSLineBreakByTruncatingMiddle;
    return @{NSFontAttributeName: font_of(roomy), NSForegroundColorAttributeName: ink(alpha), NSParagraphStyleAttributeName: p};
}
static NSDictionary *key_words(void) {
    return @{NSFontAttributeName: [NSFont systemFontOfSize:12 weight:NSFontWeightMedium], NSForegroundColorAttributeName: ink(g_pale ? 0.5 : 0.42), NSKernAttributeName: @2};
}
static NSImage *sign(NSString *name, double size, NSFontWeight weight, double alpha) {
    NSImageSymbolConfiguration *c = [[NSImageSymbolConfiguration configurationWithPointSize:size weight:weight]
        configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[ink(alpha)]]];
    return [[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil] imageWithSymbolConfiguration:c];
}
static void draw_middle(NSImage *image, double x, double y) {
    NSSize z = image.size;
    [image drawInRect:NSMakeRect(x - z.width / 2, y - z.height / 2, z.width, z.height) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
}

@implementation StraysMenuRows
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (instancetype)initWith:(NSArray<StraysChoice *> *)all menu:(StraysMenu *)menu {
    if (!(self = [super initWithFrame:NSZeroRect])) return nil;
    self.all = all; self.owner = menu; _lit = -1;
    BOOL roomy = menu.roomy;
    double y = 0, w = 0;
    NSMutableArray *lines = [NSMutableArray array];
    for (StraysChoice *c in all) if (c.icon.length) self.icons = YES;
    for (StraysChoice *c in all) {
        c.y = y;
        c.h = c.kind == '-' ? (roomy ? 17 : 11) : (roomy ? 38 : 28);
        y += c.h;
        if (c.kind == '-') continue;
        double end = c.keys.length ? 26 + ceil([c.keys sizeWithAttributes:key_words()].width) : c.kind == '+' || c.kind == '>' ? 34 : 0;
        w = fmax(w, ceil([c.title sizeWithAttributes:words(roomy, 1)].width) + 2 + end);
        StraysMenuLine *line = [StraysMenuLine new];
        line.rows = self; line.at = (NSInteger)lines.count;
        [lines addObject:line];
    }
    // By their place among all of them.
    NSInteger k = 0;
    for (NSUInteger i = 0; i < all.count; i++) if (all[i].kind != '-') ((StraysMenuLine *)lines[(NSUInteger)k++]).at = (NSInteger)i;
    self.lines = lines;
    self.tall = y;
    self.frame = NSMakeRect(0, 0, fmin(fmax(w + 2 * SIDE_IN + [self text_x] - SIDE_IN, roomy ? 184 : 170), WIDEST), y);
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect owner:self userInfo:nil]];
    return self;
}
- (double)text_x { return SIDE_IN + (self.icons ? ICON_W + (self.owner.roomy ? 10 : 8) : 0); }
- (NSRect)rect:(NSInteger)i { StraysChoice *c = self.all[(NSUInteger)i]; return NSMakeRect(0, c.y, self.bounds.size.width, c.h); }
- (NSInteger)at:(NSPoint)p {
    if (!NSPointInRect(p, self.bounds)) return -1;
    for (NSUInteger i = 0; i < self.all.count; i++) if (p.y >= self.all[i].y && p.y < self.all[i].y + self.all[i].h) return self.all[i].can ? (NSInteger)i : -1;
    return -1;
}
- (NSInteger)under:(NSPoint)screen {
    if (!self.window || !NSPointInRect(screen, self.window.frame)) return -1;
    return [self at:[self convertPoint:[self.window convertPointFromScreen:screen] fromView:nil]];
}
- (void)setLit:(NSInteger)i {
    if (i == _lit) return;
    _lit = i;
    self.needsDisplay = YES;
    if (i >= 0) {
        [self scrollRectToVisible:[self rect:i]];
        NSAccessibilityPostNotification(self, NSAccessibilityFocusedUIElementChangedNotification);
    }
}
- (void)drawRect:(NSRect)dirty {
    BOOL roomy = self.owner.roomy;
    double wide = self.bounds.size.width;
    for (NSUInteger i = 0; i < self.all.count; i++) {
        StraysChoice *c = self.all[i];
        double mid = c.y + c.h / 2;
        if (c.kind == '-') {
            [ink(g_pale ? 0.12 : 0.2) setFill];
            NSRectFillUsingOperation(NSMakeRect(4, round(mid), wide - 8, 1), NSCompositingOperationSourceOver);
            continue;
        }
        double a = c.kind == '!' ? 0.32 : 0.96;
        if ((NSInteger)i == self.lit) {
            [g_glow setFill];
            [[NSBezierPath bezierPathWithRoundedRect:[self rect:(NSInteger)i] xRadius:roomy ? 8 : 6 yRadius:roomy ? 8 : 6] fill];
        }
        if (c.icon.length) {
            double x = SIDE_IN + ICON_W / 2;
            NSImage *image = sign(c.icon, roomy ? 16 : 13.5, NSFontWeightMedium, a);
            if (image) draw_middle(image, x, mid); else {
                NSAttributedString *face = [[NSAttributedString alloc] initWithString:c.icon attributes:@{NSFontAttributeName: [NSFont systemFontOfSize:roomy ? 16 : 14]}];
                NSSize z = face.size;
                [face drawAtPoint:NSMakePoint(x - z.width / 2, mid - z.height / 2)];
            }
        }
        double end = wide - SIDE_IN;
        if (c.keys.length) {
            NSSize z = [c.keys sizeWithAttributes:key_words()];
            // The space after the last one is not seen.
            [c.keys drawAtPoint:NSMakePoint(end - z.width + 2, mid - z.height / 2) withAttributes:key_words()];
            end -= z.width + 12;
        } else if (c.kind == '+' || c.kind == '>') {
            draw_middle(sign(c.kind == '+' ? @"checkmark" : @"chevron.right", c.kind == '+' ? 11 : 10, NSFontWeightSemibold, c.kind == '+' ? 0.9 : 0.5), end - 6, mid);
            end -= 24;
        }
        NSDictionary *look = words(roomy, a);
        double h = [c.title sizeWithAttributes:look].height;
        [c.title drawInRect:NSMakeRect([self text_x], mid - h / 2, end - [self text_x], h) withAttributes:look];
    }
}
- (void)mouseMoved:(NSEvent *)e {
    self.owner.now = [self.window convertPointToScreen:e.locationInWindow];
    [self.owner point:self at:[self at:[self convertPoint:e.locationInWindow fromView:nil]]];
}
- (void)mouseEntered:(NSEvent *)e { [self mouseMoved:e]; }
- (void)mouseDragged:(NSEvent *)e { [self mouseMoved:e]; }
- (void)rightMouseDragged:(NSEvent *)e { [self mouseMoved:e]; }
- (void)mouseExited:(NSEvent *)e { [self.owner point:self at:-1]; }
- (void)mouseDown:(NSEvent *)e { [self mouseMoved:e]; }
- (void)rightMouseDown:(NSEvent *)e { [self mouseMoved:e]; }
- (void)mouseUp:(NSEvent *)e { [self.owner take:self at:[self at:[self convertPoint:e.locationInWindow fromView:nil]]]; }
- (void)rightMouseUp:(NSEvent *)e { [self mouseUp:e]; }
- (void)keyDown:(NSEvent *)e { [self.owner key:e]; }

- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilityMenuRole; }
- (NSArray *)accessibilityChildren { return self.lines; }
- (id)accessibilityFocusedUIElement {
    for (StraysMenuLine *l in self.lines) if (l.at == self.lit) return l;
    return self;
}
@end

@implementation StraysMenuLine
- (StraysChoice *)what { return self.rows.all[(NSUInteger)self.at]; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilityMenuItemRole; }
- (NSString *)accessibilityLabel { return self.what.title; }
- (NSString *)accessibilityHelp { return self.what.keys.length ? self.what.keys : nil; }
- (id)accessibilityParent { return self.rows; }
- (id)accessibilityValue { return self.what.kind == '+' ? @"✓" : nil; }
- (BOOL)isAccessibilityEnabled { return self.what.can; }
- (BOOL)isAccessibilityFocused { return self.rows.lit == self.at; }
- (NSRect)accessibilityFrame { return self.rows.window ? [self.rows.window convertRectToScreen:[self.rows convertRect:[self.rows rect:self.at] toView:nil]] : NSZeroRect; }
- (BOOL)accessibilityPerformPress { [self.rows.owner take:self.rows at:self.at]; return YES; }
@end

// ---- Its window ---------------------------------------------------------------------------

@interface StraysMenuPanel : NSPanel
@property BOOL keys;
@end
@implementation StraysMenuPanel
- (BOOL)canBecomeKeyWindow { return self.keys; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

// The dark ground, with a tail that points at the button it came from.
@interface StraysMenuGround : NSView
@property double tail;  // where it points, from the left; negative without one
@property BOOL down;    // it points down
@property NSColor *fill;
@end
@implementation StraysMenuGround
- (void)drawRect:(NSRect)dirty {
    NSRect r = self.bounds;
    if (self.tail >= 0) { r.size.height -= TAIL; if (self.down) r.origin.y += TAIL; }
    r = NSInsetRect(r, 0.5, 0.5);
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:ROUND yRadius:ROUND];
    [self.fill setFill];
    NSColor *rim = ink(0.14);
    if (self.tail < 0) { [p fill]; [rim setStroke]; [p stroke]; return; }
    double x = self.tail, y = self.down ? NSMinY(r) : NSMaxY(r), to = self.down ? -(TAIL - 0.5) : TAIL - 0.5, in = self.down ? 1 : -1;
    NSBezierPath *t = [NSBezierPath bezierPath];
    [t moveToPoint:NSMakePoint(x - TAIL_W / 2, y)];
    [t curveToPoint:NSMakePoint(x, y + to) controlPoint1:NSMakePoint(x - TAIL_W / 4, y) controlPoint2:NSMakePoint(x - TAIL_W / 6, y + to)];
    [t curveToPoint:NSMakePoint(x + TAIL_W / 2, y) controlPoint1:NSMakePoint(x + TAIL_W / 6, y + to) controlPoint2:NSMakePoint(x + TAIL_W / 4, y)];
    [p fill];
    [rim setStroke];
    [p stroke];
    // Over the rim, so that it opens into the tail.
    NSBezierPath *whole = [t copy];
    [whole lineToPoint:NSMakePoint(x + TAIL_W / 2, y + in)];
    [whole lineToPoint:NSMakePoint(x - TAIL_W / 2, y + in)];
    [whole closePath];
    [NSGraphicsContext.currentContext setCompositingOperation:NSCompositingOperationCopy];
    [whole fill];
    [NSGraphicsContext.currentContext setCompositingOperation:NSCompositingOperationSourceOver];
    [t stroke];
}
@end

static NSRect screen_at(NSPoint p) {
    for (NSScreen *s in NSScreen.screens) if (NSMouseInRect(p, s.frame, NO)) return s.visibleFrame;
    return NSScreen.mainScreen.visibleFrame;
}

@implementation StraysMenu
// A window for these rows. `tail` is where its tail points, from its left, or negative.
- (NSPanel *)panel:(StraysMenuRows *)rows at:(NSPoint)origin height:(double)high tail:(double)tail down:(BOOL)down {
    double pad = self.roomy ? 8 : 6, w = rows.frame.size.width + 2 * pad, h = high + 2 * pad, extra = tail >= 0 ? TAIL : 0;
    StraysMenuPanel *win = [[StraysMenuPanel alloc] initWithContentRect:NSMakeRect(origin.x, origin.y, w, h + extra)
        styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    win.releasedWhenClosed = NO;
    win.opaque = NO;
    win.backgroundColor = NSColor.clearColor;
    win.hasShadow = YES;
    win.hidesOnDeactivate = NO;
    win.animationBehavior = NSWindowAnimationBehaviorNone;
    win.acceptsMouseMovedEvents = YES;
    win.appearance = [NSAppearance appearanceNamed:g_pale ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua];
    win.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorTransient;
    StraysMenuGround *ground = [[StraysMenuGround alloc] initWithFrame:NSMakeRect(0, 0, w, h + extra)];
    ground.tail = tail; ground.down = down;
    NSColor *tone = strays_shell_color(), *under = g_pale ? [NSColor colorWithSRGBRed:0.984 green:0.98 blue:0.988 alpha:1] : [NSColor colorWithSRGBRed:0.063 green:0.055 blue:0.071 alpha:1];
    ground.fill = [(tone ? [under blendedColorWithFraction:0.08 ofColor:tone] : under) colorWithAlphaComponent:0.97];
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(pad, pad + (down ? extra : 0), w - 2 * pad, high)];
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = rows.tall > high;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.verticalScrollElasticity = rows.tall > high ? NSScrollElasticityAutomatic : NSScrollElasticityNone;
    scroll.horizontalScrollElasticity = NSScrollElasticityNone;
    scroll.documentView = rows;
    [rows scrollPoint:NSZeroPoint];
    [ground addSubview:scroll];
    win.contentView = ground;
    win.level = MAX(self.over.level, NSPopUpMenuWindowLevel);
    return win;
}

static void come(NSPanel *win, double dy) {
    if (strays_less_motion()) return;
    NSRect to = win.frame;
    win.alphaValue = 0;
    [win setFrameOrigin:NSMakePoint(to.origin.x, to.origin.y - dy)];
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *c) {
        c.duration = 0.16;
        c.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.23 :1 :0.32 :1];
        win.animator.alphaValue = 1;
        [win.animator setFrame:to display:YES];
    } completionHandler:nil];
}
static void leave(NSPanel *win) {
    if (!win) return;
    win.ignoresMouseEvents = YES;
    [win.parentWindow removeChildWindow:win];
    if (strays_less_motion()) { [win orderOut:nil]; return; }
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *c) { c.duration = 0.1; win.animator.alphaValue = 0; } completionHandler:^{ [win orderOut:nil]; }];
}

// `at` is on the screen. As a button it gets the menu above or below it; as a point, beside it.
- (void)open:(NSRect)at button:(BOOL)button {
    self.born = CACurrentMediaTime();
    self.from = NSEvent.mouseLocation;
    NSRect room = NSInsetRect(screen_at(NSMakePoint(NSMidX(at), NSMidY(at))), EDGE_GAP, EDGE_GAP);
    double pad = self.roomy ? 8 : 6, w = self.rows.frame.size.width + 2 * pad, high = fmin(self.rows.tall, room.size.height - 2 * pad - TAIL), h = high + 2 * pad;
    double x, y, tail = -1, rise;
    BOOL up = NO;
    if (button) {
        NSRect win = self.over.frame;
        // Over what is low in the window, and under what is high.
        up = NSMidY(at) < NSMidY(win);
        if (up ? NSMaxY(at) + 2 + h + TAIL > NSMaxY(room) : NSMinY(at) - 2 - h - TAIL < NSMinY(room)) up = !up;
        x = fmax(at.size.width > 60 ? NSMidX(at) - w / 2 : NSMidX(at) - w + 26, NSMinX(win) + EDGE_GAP);
        x = fmin(fmax(x, NSMinX(room)), NSMaxX(room) - w);
        y = up ? NSMaxY(at) + 2 : NSMinY(at) - 2 - h - TAIL;
        y = fmin(fmax(y, NSMinY(room)), NSMaxY(room) - h - TAIL);
        tail = fmin(fmax(NSMidX(at) - x, ROUND + TAIL_W / 2), w - ROUND - TAIL_W / 2);
        rise = up ? 5 : -5;
    } else {
        x = at.origin.x + 1;
        if (x + w > NSMaxX(room)) x = at.origin.x - 1 - w;
        x = fmin(fmax(x, NSMinX(room)), NSMaxX(room) - w);
        y = fmin(fmax(at.origin.y - h + pad, NSMinY(room)), NSMaxY(room) - h);
        rise = -4;
    }
    self.main = [self panel:self.rows at:NSMakePoint(x, y) height:high tail:tail down:up];
    ((StraysMenuPanel *)self.main).keys = YES;
    come(self.main, rise);
    [self.over addChildWindow:self.main ordered:NSWindowAbove];
    [self.main makeKeyAndOrderFront:nil];
    [self.main makeFirstResponder:self.rows];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(lost:) name:NSWindowDidResignKeyNotification object:self.main];
    if (self.over) [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(lost:) name:NSWindowWillCloseNotification object:self.over];
}
- (void)lost:(NSNotification *)n { [self end:-1]; }

- (void)shut {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    leave(self.side);
    self.side = nil; self.more = nil;
}
// Shows what the lit one has beside it, or puts away what another one had.
- (void)unfold {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(unfold) object:nil];
    StraysChoice *c = self.rows.lit >= 0 ? self.rows.all[(NSUInteger)self.rows.lit] : nil;
    if (self.more && self.more.all == c.more) return;
    [self shut];
    if (!c.more.count) return;
    self.more = [[StraysMenuRows alloc] initWith:c.more menu:self];
    NSRect row = [self.main convertRectToScreen:[self.rows convertRect:[self.rows rect:self.rows.lit] toView:nil]];
    NSRect room = NSInsetRect(screen_at(NSMakePoint(NSMidX(row), NSMidY(row))), EDGE_GAP, EDGE_GAP);
    double pad = self.roomy ? 8 : 6, w = self.more.frame.size.width + 2 * pad, high = fmin(self.more.tall, room.size.height - 2 * pad), h = high + 2 * pad;
    double x = NSMaxX(self.main.frame) - 2;
    if (x + w > NSMaxX(room)) x = NSMinX(self.main.frame) - w + 2;
    double y = fmin(fmax(NSMaxY(row) + pad - h, NSMinY(room)), NSMaxY(room) - h);
    self.side = [self panel:self.more at:NSMakePoint(fmax(x, NSMinX(room)), y) height:high tail:-1 down:NO];
    come(self.side, 0);
    [self.main addChildWindow:self.side ordered:NSWindowAbove];
}
- (void)point:(StraysMenuRows *)rows at:(NSInteger)i {
    if (g_menu != self) return;
    if (rows == self.more) { [NSObject cancelPreviousPerformRequestsWithTarget:self]; rows.lit = i; return; }
    NSPoint p = self.now;
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    if (!self.more) {
        self.was = p;
        rows.lit = i;
        if (i >= 0 && rows.all[(NSUInteger)i].more) [self performSelector:@selector(unfold) withObject:nil afterDelay:0.08 inModes:@[NSRunLoopCommonModes]];
        return;
    }
    // A hand moves in small steps to all sides: only a few points tell where it goes.
    BOOL far = hypot(p.x - self.was.x, p.y - self.was.y) >= 5, there = far && [self heads:p];
    if (far) self.was = p;
    // On a line or off the menu it stays as it is.
    if (i < 0 || i == rows.lit) return;
    if (far && !there) { rows.lit = i; [self unfold]; return; }
    // On the way to what is beside it the pointer crosses other rows. They count if it rests there.
    [self performSelector:@selector(settle) withObject:nil afterDelay:0.18 inModes:@[NSRunLoopCommonModes]];
}
// Whether the pointer, going on as it does, reaches what the lit one has beside it.
- (BOOL)heads:(NSPoint)p {
    NSRect to = self.side.frame;
    double edge = NSMidX(to) > NSMidX(self.main.frame) ? NSMinX(to) : NSMaxX(to), dx = p.x - self.was.x, left = edge - p.x;
    if (dx * left <= 0) return NO;
    double y = p.y + (p.y - self.was.y) / dx * left;
    return y > NSMinY(to) - 30 && y < NSMaxY(to) + 30;
}
- (void)settle {
    NSInteger i = [self.rows under:self.now];
    if (i < 0) return;
    self.rows.lit = i;
    [self unfold];
}
- (void)take:(StraysMenuRows *)rows at:(NSInteger)i {
    if (g_menu != self || i < 0 || !rows.all[(NSUInteger)i].can) return;
    if (rows.all[(NSUInteger)i].kind == '>') { rows.lit = i; [self unfold]; return; }
    [self end:rows.all[(NSUInteger)i].ix];
}

- (void)step:(StraysMenuRows *)rows by:(NSInteger)by {
    NSInteger n = (NSInteger)rows.all.count, i = rows.lit < 0 && by < 0 ? n : rows.lit;
    for (NSInteger k = 0; k < n; k++) {
        i = (i + by + n) % n;
        if (rows.all[(NSUInteger)i].can) break;
    }
    if (i >= 0 && i < n && rows.all[(NSUInteger)i].can) rows.lit = i;
}
- (void)key:(NSEvent *)e {
    if (g_menu != self) return;
    // With something lit beside it, the keys are there.
    StraysMenuRows *on = self.more && self.more.lit >= 0 ? self.more : self.rows;
    BOOL more = on == self.rows && on.lit >= 0 && on.all[(NSUInteger)on.lit].more.count;
    switch (e.keyCode) {
        case 53: [self end:-1]; return;
        case 125: case 126: if (on == self.rows) [self shut]; [self step:on by:e.keyCode == 125 ? 1 : -1]; return;
        case 115: case 119: on.lit = -1; [self step:on by:e.keyCode == 115 ? 1 : -1]; return;
        case 123: if (on == self.more) { on.lit = -1; [self shut]; } return;
        case 124: if (more) { [self unfold]; [self step:self.more by:1]; } return;
        case 36: case 76: case 49:
            if (more) { [self unfold]; [self step:self.more by:1]; } else [self take:on at:on.lit];
            return;
    }
    if (e.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl)) return;
    // A letter goes to the next one that starts with it.
    NSString *ch = e.charactersIgnoringModifiers;
    if (!ch.length) return;
    NSInteger n = (NSInteger)on.all.count;
    for (NSInteger k = 1; k <= n; k++) {
        NSInteger i = (MAX(on.lit, -1) + k) % n;
        StraysChoice *c = on.all[(NSUInteger)i];
        if (c.can && [c.title rangeOfString:ch options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch | NSAnchoredSearch].location == 0) { on.lit = i; return; }
    }
}

- (void)end:(NSInteger)ix {
    if (g_menu != self) return;
    // Nothing else may hold on to it, and there is more to do.
    __attribute__((objc_precise_lifetime)) StraysMenu *me = self;
    (void)me;
    g_menu = nil;
    [NSNotificationCenter.defaultCenter removeObserver:self];
    BOOL had = self.main.keyWindow;
    [self shut];
    leave(self.main);
    // The keyboard goes back to where it was. The live panel never had it.
    if (had && self.over.canBecomeMainWindow) [self.over makeKeyWindow];
    if (self.done) self.done(ix);
}
@end

// ---- Presses elsewhere ---------------------------------------------------------------------

// Whether an event only had to do with the menu that is open: a press outside closes it and does nothing else.
// Each window that watches the mouse asks this first. The same event may be asked about more than once.
BOOL strays_menu_eats(NSEvent *e) {
    static NSEvent *last;
    static BOOL verdict, eating;
    if (e == last) return verdict;
    last = e;
    verdict = NO;
    BOOL down = e.type == NSEventTypeLeftMouseDown || e.type == NSEventTypeRightMouseDown || e.type == NSEventTypeOtherMouseDown;
    if (down) eating = NO;
    if (eating && (e.type == NSEventTypeLeftMouseDragged || e.type == NSEventTypeLeftMouseUp)) {
        if (e.type == NSEventTypeLeftMouseUp) eating = NO;
        return verdict = YES;
    }
    StraysMenu *m = g_menu;
    if (!m || e.window == m.main || (m.side && e.window == m.side)) return NO;
    if (down) {
        [m end:-1];
        // The right button asks for another menu.
        if (e.type != NSEventTypeLeftMouseDown || e.modifierFlags & NSEventModifierFlagControl) return NO;
        eating = YES;
        return verdict = YES;
    }
    // The button that opened it may still be down: letting go over a choice takes it.
    BOOL up = e.type == NSEventTypeRightMouseUp || e.type == NSEventTypeLeftMouseUp;
    if (!up && e.type != NSEventTypeRightMouseDragged && e.type != NSEventTypeLeftMouseDragged) return NO;
    NSPoint p = NSEvent.mouseLocation;
    if (hypot(p.x - m.from.x, p.y - m.from.y) < 4 && CACurrentMediaTime() - m.born < 0.5) return NO;
    StraysMenuRows *on = m.more && [m.more under:p] >= 0 ? m.more : m.rows;
    NSInteger i = [on under:p];
    m.now = p;
    if (up) [m take:on at:i]; else if (i >= 0) [m point:on at:i];
    return NO;
}

// A press in another app.
void strays_menu_away(void) { [g_menu end:-1]; }

void strays_menu_open(NSWindow *over, NSRect at, BOOL button, BOOL roomy, NSArray<NSString *> *items, void (^done)(NSInteger)) {
    static NSArray *watches;
    if (!watches) {
        id here = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown | NSEventMaskLeftMouseDragged
                | NSEventMaskRightMouseDragged | NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp handler:^NSEvent *(NSEvent *e) { return strays_menu_eats(e) ? nil : e; }];
        // Over the live panel another app may be the active one.
        id away = [NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown handler:^(NSEvent *e) { strays_menu_away(); }];
        watches = @[here, away];
    }
    [g_menu end:-1];
    g_pale = strays_shell_light();
    StraysMenu *m = [StraysMenu new];
    m.over = over; m.roomy = roomy; m.done = done;
    m.rows = [[StraysMenuRows alloc] initWith:read_items(items) menu:m];
    if (!m.rows.lines.count) { if (done) done(-1); return; }
    NSColor *tone = strays_shell_color(), *over_it = [NSColor colorWithSRGBRed:!g_pale green:!g_pale blue:!g_pale alpha:1];
    g_glow = [(tone ? [tone blendedColorWithFraction:g_pale ? 0.2 : 0.45 ofColor:over_it] : over_it) colorWithAlphaComponent:tone ? 0.32 : g_pale ? 0.08 : 0.16];
    g_menu = m;
    [m open:at button:button];
    [NSNotificationCenter.defaultCenter postNotificationName:@"StraysMenuOpened" object:nil];
}

// With `w`, the rectangle is a button that the menu points at; without, it opens at that point. Points from the top left.
// What is chosen comes as STRAYS_EV_MENU. Answers the number of this menu.
uint64_t strays_menu(uint64_t host, const uint8_t *items, uint64_t len, float x, float y, float w, float h, uint32_t roomy) {
    @autoreleasepool {
        static uint64_t number;
        uint64_t no = ++number;
        NSWindow *win = host ? strays_window(host) : strays_shelf_window();
        void (^done)(NSInteger) = ^(NSInteger ix) { strays_post(STRAYS_EV_MENU, host, no << 32 | (uint64_t)(ix + 1), nil); };
        if (!win) { done(-1); return no; }
        double top = win.contentView.bounds.size.height;
        NSRect at = [win convertRectToScreen:NSMakeRect(x, top - y - h, w, h)];
        strays_menu_open(win, at, w > 0, roomy != 0, strays_list(items, len), done);
        return no;
    }
}

// ---- For tests -----------------------------------------------------------------------------

NSWindow *strays_menu_window(BOOL side) { return side ? g_menu.side : g_menu.main; }
// Lights the one at this place, lines included, and shows what it has beside it. Then takes it.
void strays_menu_try(NSInteger i, BOOL take) {
    StraysMenu *m = g_menu;
    if (!m || i < 0 || i >= (NSInteger)m.rows.all.count) return;
    if (take) { [m take:m.rows at:i]; if (g_menu == m) [m end:-1]; return; }
    m.rows.lit = i;
    [m unfold];
}

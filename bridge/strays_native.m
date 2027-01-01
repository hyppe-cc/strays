// Native controls and views that lie over the canvas: the bar above the files, and the PDF view.
#if !__has_feature(objc_arc)
#error "strays_native.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <PDFKit/PDFKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <math.h>
#include "strays_bridge.h"
#include "strays_inside.h"

// The canvas `ui` draws on: the first view with a Metal layer.
NSView *strays_canvas_of(NSWindow *win) {
    for (NSView *v in win.contentView.subviews) if ([v.layer isKindOfClass:NSClassFromString(@"CAMetalLayer")]) return v;
    return win.contentView;
}

static void focus_canvas(NSWindow *win) { [win makeFirstResponder:strays_canvas_of(win)]; }

static NSHashTable<NSView *> *g_leaving;

// On its way out, or out already.
static BOOL is_gone(NSView *v) { return v.hidden || [g_leaving containsObject:v]; }

BOOL strays_over_native(NSWindow *win, NSPoint p) {
    NSView *root = win.contentView, *canvas = strays_canvas_of(win);
    NSUInteger from = [root.subviews indexOfObject:canvas];
    if (from == NSNotFound) return NO;
    NSPoint at = [root convertPoint:p fromView:nil];
    if (strays_covered(root, at)) return NO;
    for (NSUInteger i = from + 1; i < root.subviews.count; i++) {
        NSView *v = root.subviews[i];
        // The canvas has a second layer for tooltips, and the drop view covers everything without taking clicks.
        // By its frame: macOS answers "nothing here" for the parts of a control that it leaves empty.
        if (is_gone(v) || [v.layer isKindOfClass:NSClassFromString(@"CAMetalLayer")] || [v isKindOfClass:NSClassFromString(@"StraysDrop")]) continue;
        if (NSPointInRect(at, v.frame)) return YES;
    }
    return NO;
}

// ---- The bar ------------------------------------------------------------------------------

// macOS tracks a slider in a loop of its own, and the files behind it would only change size at the end.
// This one follows each event as it comes.
@interface StraysSlider : NSSlider
@end
@implementation StraysSlider
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (BOOL)acceptsFirstResponder { return NO; }
- (NSView *)hitTest:(NSPoint)p { return !self.hidden && NSPointInRect(p, self.frame) ? self : nil; }
- (void)follow:(NSEvent *)e {
    double knob = self.knobThickness, w = self.bounds.size.width - knob;
    double x = [self convertPoint:e.locationInWindow fromView:nil].x - knob / 2;
    self.doubleValue = w > 0 ? MIN(1, MAX(0, x / w)) : 0;
    [self sendAction:self.action to:self.target];
}
- (void)mouseDown:(NSEvent *)e { [self follow:e]; }
- (void)mouseDragged:(NSEvent *)e { [self follow:e]; }
- (void)mouseUp:(NSEvent *)e {}
@end

// Its choices show in a menu of our own.
@interface StraysSort : NSPopUpButton
@end
@implementation StraysSort
- (void)drop {
    static NSString *const ICONS[] = {@"clock", @"clock.arrow.circlepath", @"internaldrive", @"textformat"};
    NSMutableArray *say = [NSMutableArray array];
    // The first item is the button itself.
    for (NSMenuItem *it in self.itemArray)
        if (it != self.itemArray.firstObject) [say addObject:[NSString stringWithFormat:@"%@%@\x1f\x1f%@", it.state == NSControlStateValueOn ? @"+" : @".", it.tag < 4 ? ICONS[it.tag] : @"", it.title]];
    [self highlight:YES];
    __weak StraysSort *me = self;
    strays_menu_open(self.window, [self.window convertRectToScreen:[self convertRect:self.bounds toView:nil]], YES, NO, say, ^(NSInteger i) {
        [me highlight:NO];
        if (i >= 0) [me.menu performActionForItemAtIndex:i + 1];
    });
}
- (void)mouseDown:(NSEvent *)e { if (self.enabled) [self drop]; }
- (void)performClick:(id)sender { [self drop]; }
- (void)keyDown:(NSEvent *)e { if (e.keyCode == 49 || e.keyCode == 125) [self drop]; else [super keyDown:e]; }
- (BOOL)accessibilityPerformPress { [self drop]; return YES; }
- (BOOL)accessibilityPerformShowMenu { [self drop]; return YES; }
@end

// Under a button of the bar: a hairline, and as little shadow as the panels have. Without it the bar is flat greys on a flat ground.
@interface StraysBarPlate : NSView
@end
@implementation StraysBarPlate
- (NSView *)hitTest:(NSPoint)p { return nil; }
- (BOOL)isAccessibilityElement { return NO; }
- (instancetype)initWithFrame:(NSRect)r {
    if (!(self = [super initWithFrame:r])) return nil;
    self.wantsLayer = YES;
    self.layer.masksToBounds = NO;
    self.layer.borderWidth = 1;
    self.layer.shadowColor = NSColor.blackColor.CGColor;
    self.layer.shadowRadius = 1.5;
    self.hidden = YES;
    return self;
}
- (void)tone {
    BOOL pale = strays_shell_light();
    self.layer.backgroundColor = [NSColor colorWithWhite:1 alpha:pale ? 1 : 0.03].CGColor;
    self.layer.borderColor = [NSColor colorWithWhite:pale ? 0 : 1 alpha:pale ? 0.10 : 0.09].CGColor;
    self.layer.shadowOpacity = pale ? 0.10 : 0.30;
    self.layer.shadowOffset = CGSizeMake(0, self.superview.isFlipped ? 1 : -1);
}
// Half a point more than the button on each side, so that the line lies around it.
- (void)lie:(NSRect)at {
    self.frame = NSInsetRect(at, -0.5, -0.5);
    self.layer.cornerRadius = self.frame.size.height / 2;
    CGPathRef p = CGPathCreateWithRoundedRect(self.bounds, self.layer.cornerRadius, self.layer.cornerRadius, NULL);
    self.layer.shadowPath = p;
    CGPathRelease(p);
}
@end

@interface StraysBar : NSObject <NSSearchFieldDelegate>
@property NSMapTable<NSView *, StraysBarPlate *> *plates;
@property NSSearchField *search;
@property NSSegmentedControl *layout, *media, *items;
@property NSString *media_name;
@property StraysSlider *size;
@property NSPopUpButton *sort;
@property NSButton *select;
@property NSString *start, *done;
@property uint32_t has;      // the parts that are there, see strays_bar_set
@property BOOL tight, small;  // what has no room, see g_fit
@end
static StraysBar *g_bar;

@implementation StraysBar
- (void)controlTextDidChange:(NSNotification *)n {
    strays_post(STRAYS_EV_BAR, STRAYS_BAR_SEARCH, 0, [self.search.stringValue dataUsingEncoding:NSUTF8StringEncoding]);
}
- (BOOL)control:(NSControl *)c textView:(NSTextView *)t doCommandBySelector:(SEL)sel {
    if (sel == @selector(cancelOperation:)) {
        if (self.search.stringValue.length) { self.search.stringValue = @""; [self controlTextDidChange:nil]; }
    } else if (sel != @selector(insertNewline:) && sel != @selector(moveDown:) && sel != @selector(insertTab:)) {
        return NO;
    }
    focus_canvas(c.window);  // the arrows walk the files again
    return YES;
}
- (void)pickLayout:(NSSegmentedControl *)c { strays_post(STRAYS_EV_BAR, STRAYS_BAR_VIEW, (uint64_t)c.selectedSegment, nil); }
- (void)pickItem:(NSSegmentedControl *)c {
    // Whether it is lit is for its plugin to say.
    NSInteger i = c.selectedSegment;
    if (i < 0) return;
    [c setSelected:![c isSelectedForSegment:i] forSegment:i];
    strays_post(STRAYS_EV_BAR, STRAYS_BAR_ITEM, (uint64_t)i, nil);
}
- (void)pickSize:(NSSlider *)c { strays_post(STRAYS_EV_BAR, STRAYS_BAR_SIZE, (uint64_t)llround(c.doubleValue * 65536), nil); }
- (void)pickSelect:(NSButton *)c { strays_post(STRAYS_EV_BAR, STRAYS_BAR_SELECT, c.state == NSControlStateValueOn, nil); }
- (void)pickMedia:(NSSegmentedControl *)c { strays_post(STRAYS_EV_BAR, STRAYS_BAR_MEDIA, [c isSelectedForSegment:0], nil); }
- (void)pickSort:(NSMenuItem *)c { strays_post(STRAYS_EV_BAR, STRAYS_BAR_SORT, (uint64_t)c.tag, nil); }
@end

BOOL strays_bar_shown(NSWindow *win) { return g_bar && !is_gone(g_bar.search) && g_bar.search.window == win; }

// A grey for a dark window, and one for a light one.
static NSColor *by_look(double dark, double dark_alpha, double light, double light_alpha) {
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *a) {
        BOOL pale = [[a bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameAqua];
        return [NSColor colorWithWhite:pale ? light : dark alpha:pale ? light_alpha : dark_alpha];
    }];
}
// The text of what people press, and of what they read: 13 points, as on the canvas.
static NSFont *strays_font(BOOL strong) { return [NSFont systemFontOfSize:13 weight:strong ? NSFontWeightSemibold : NSFontWeightMedium]; }
static NSImage *symbol(NSString *name, NSString *label) { return [NSImage imageWithSystemSymbolName:name accessibilityDescription:label]; }

// Pins `v` to the top of the window, centred on the line `mid` points below it.
static double g_room, g_left;  // what the panels at the right of the files take, and where the bar starts
static double g_cover;  // how far a floating sidebar lies over everything
static void (^g_fit)(void);
static BOOL g_thin;  // the files are, and only the search has room, here from the top left
static NSRect g_thin_at;
void strays_bar_room(float left, float room) { if (g_room != room || g_left != left) { g_room = room; g_left = left; if (g_fit) g_fit(); } }

// With little room it is only a sign, and its name is for VoiceOver and the pointer.
static void strays_bar_select(StraysBar *b) {
    NSString *name = b.select.state == NSControlStateValueOn ? b.done : b.start;
    b.select.title = b.small ? @"" : name;
    b.select.image = b.small ? symbol(@"checkmark.circle", nil) : nil;
    b.select.imagePosition = b.small ? NSImageOnly : NSNoImage;
    b.select.toolTip = b.small ? name : nil;
    b.select.accessibilityLabel = name;
}
enum { BAR_SEARCH = 1, BAR_VIEWS = 2, BAR_MEDIA = 4, BAR_SORT = 8, BAR_SELECT = 16, BAR_SIZE = 32 };
// What is there, has room, and is not under a floating sidebar.
static void strays_bar_show(StraysBar *b) {
    void (^at_once)(NSView *) = ^(NSView *v) { strays_at_once(v, NO); StraysBarPlate *p = [b.plates objectForKey:v]; if (p) strays_at_once(p, NO); };
    void (^fade)(NSView *, BOOL) = ^(NSView *v, BOOL on) {
        StraysBarPlate *p = [b.plates objectForKey:v];
        if (on) [p lie:v.frame];
        strays_fade(v, on);
        if (p) strays_fade(p, on);
    };
    NSView *views[6] = {b.search, b.layout, b.media, b.sort, b.select, b.size};
    for (int i = 0; i < 6; i++) {
        // The panel beside thin files lies where they were, so they do not fade there.
        if (i && g_thin) { at_once(views[i]); continue; }
        BOOL on = (b.has >> i & 1) && views[i].frame.origin.x >= g_cover && (i == 0 || !g_thin);
        fade(views[i], on && !(i == 5 && b.tight));
    }
    if (g_thin) at_once(b.items);
    else fade(b.items, b.has && b.items.segmentCount && !g_thin && b.items.frame.origin.x >= g_cover);
}

static void place_in_bar(NSView *root, NSView *v, double x, double w, double mid, BOOL right) {
    double h = v.fittingSize.height;
    v.frame = NSMakeRect(right ? root.bounds.size.width - x - w : x, root.bounds.size.height - mid - round(h / 2), w, h);
    v.autoresizingMask = NSViewMinYMargin | (right ? NSViewMinXMargin : NSViewMaxXMargin);
    [root addSubview:v];
}

void strays_bar_make(uint64_t host, const uint8_t *labels, uint64_t len, float left, float right, float mid) {
    @autoreleasepool {
        NSView *root = strays_window(host).contentView;
        NSArray<NSString *> *say = strays_list(labels, len);
        if (g_bar || !root || say.count < 10) return;
        double right_edge = right;
        g_left = left;
        StraysBar *b = g_bar = [StraysBar new];

        b.search = [NSSearchField new];
        b.search.placeholderString = say[0];
        b.search.delegate = b;
        b.search.controlSize = NSControlSizeLarge;
        b.search.font = strays_font(NO);
        place_in_bar(root, b.search, left, 210, mid, NO);

        // On means selecting: it turns blue and offers the way out.
        b.start = say[5]; b.done = say[6];
        b.select = [NSButton buttonWithTitle:b.done target:b action:@selector(pickSelect:)];
        [b.select setButtonType:NSButtonTypePushOnPushOff];
        b.select.controlSize = NSControlSizeLarge;
        b.select.font = strays_font(YES);
        double select_w = b.select.fittingSize.width;
        b.select.title = b.start;
        select_w = ceil(MAX(select_w, b.select.fittingSize.width));
        place_in_bar(root, b.select, right, select_w, mid, YES);
        right += select_w + 10;

        b.sort = [[StraysSort alloc] initWithFrame:NSZeroRect pullsDown:YES];
        b.sort.controlSize = NSControlSizeLarge;
        b.sort.font = strays_font(YES);
        [b.sort addItemWithTitle:say[4]];
        b.sort.itemArray[0].image = symbol(@"arrow.up.arrow.down", nil);
        for (NSUInteger i = 9; i < say.count; i++) {
            NSMenuItem *it = [b.sort.menu addItemWithTitle:say[i] action:@selector(pickSort:) keyEquivalent:@""];
            it.target = b; it.tag = (NSInteger)(i - 9);
        }
        double sort_w = ceil(b.sort.fittingSize.width);
        place_in_bar(root, b.sort, right, sort_w, mid, YES);
        right += sort_w + 10;

        // A switch of one part, lit as the grid or the list beside it.
        b.media_name = say[7];
        b.media = [NSSegmentedControl segmentedControlWithLabels:@[b.media_name] trackingMode:NSSegmentSwitchTrackingSelectAny target:b action:@selector(pickMedia:)];
        b.media.controlSize = NSControlSizeLarge;
        b.media.font = strays_font(YES);
        // Alone on a light ground, white would not show.
        b.media.selectedSegmentBezelColor = by_look(1, 0.24, 0, 0.2);
        [b.media setImage:symbol(@"photo.on.rectangle", nil) forSegment:0];
        [b.media setToolTip:say[8] forSegment:0];
        b.media.accessibilityLabel = b.media_name;
        double media_w = ceil(b.media.fittingSize.width);
        [b.media setLabel:@"" forSegment:0];
        double media_least = ceil(b.media.fittingSize.width);
        [b.media setLabel:b.media_name forSegment:0];
        place_in_bar(root, b.media, right, media_w, mid, YES);

        // The ways to see the files, and what plugins put beside them. Which they are is said later, see strays_bar_parts.
        b.layout = [NSSegmentedControl segmentedControlWithImages:@[] trackingMode:NSSegmentSwitchTrackingSelectOne target:b action:@selector(pickLayout:)];
        b.items = [NSSegmentedControl segmentedControlWithImages:@[] trackingMode:NSSegmentSwitchTrackingSelectAny target:b action:@selector(pickItem:)];
        for (NSSegmentedControl *c in @[b.layout, b.items]) {
            c.controlSize = NSControlSizeLarge;
            // Blue is for what is picked and for the one thing to do. White on a light bar did not say which is on.
            c.selectedSegmentBezelColor = by_look(1, 0.24, 0, 0.2);
            place_in_bar(root, c, right + media_w + 10, 40, mid, YES);
            c.hidden = YES;
        }

        b.size = [StraysSlider sliderWithValue:0 minValue:0 maxValue:1 target:b action:@selector(pickSize:)];
        b.size.continuous = YES;
        b.size.trackFillColor = by_look(1, 0.6, 0, 0.45);
        b.size.toolTip = say[3];
        b.size.accessibilityLabel = say[3];
        place_in_bar(root, b.size, right + media_w + 74, 110, mid, YES);
        b.plates = [NSMapTable strongToStrongObjectsMapTable];
        for (NSView *v in @[b.select, b.sort, b.media, b.layout, b.items]) {
            StraysBarPlate *p = [[StraysBarPlate alloc] initWithFrame:v.frame];
            [root addSubview:p positioned:NSWindowBelow relativeTo:v];
            [b.plates setObject:p forKey:v];
        }
        strays_bar_tone();

        // As tall as the others, so a press just above or below the track still takes it.
        NSRect f = b.size.frame;
        b.size.frame = NSInsetRect(f, 0, (f.size.height - b.media.frame.size.height) / 2);

        // With less room the search gives way first, and then, one after the other, the names of Media Only and of the order,
        // the slider, and the name of Select. Beside a wide panel there is little more than half of the window.
        double edge = right_edge, step = 10;
        double sort_least = ceil(b.sort.cell.cellSize.height + 22), select_least = 44;
        NSString *sort_name = say[4];
        // Static, as a block takes no array along.
        static double sorts[2], medias[2], selects[2];
        sorts[0] = sort_w; sorts[1] = sort_least;
        medias[0] = media_w; medias[1] = media_least;
        selects[0] = select_w; selects[1] = select_least;
        g_fit = ^{
            StraysBar *b = g_bar;
            double all = root.bounds.size.width - g_room;
            // From the right: those that are not there leave no gap.
            NSView *views[5] = {b.select, b.sort, b.media, b.items, b.layout};
            BOOL there[5] = {(b.has & BAR_SELECT) != 0, (b.has & BAR_SORT) != 0, (b.has & BAR_MEDIA) != 0, b.items.segmentCount > 0, (b.has & BAR_VIEWS) != 0};
            double widths[5] = {0};
            BOOL slides = (b.has & BAR_SIZE) != 0;
            int less = 0;
            double search = 0;
            for (; less <= 4; less++) {
                widths[0] = selects[less > 3]; widths[1] = sorts[less > 1]; widths[2] = medias[less > 0];
                widths[3] = there[3] ? ceil(b.items.fittingSize.width) : 0; widths[4] = there[4] ? ceil(b.layout.fittingSize.width) : 0;
                double block = edge + 16 - step;
                for (int i = 0; i < 5; i++) if (there[i]) block += widths[i] + step;
                if (slides && less <= 2) block += 14 + 110;
                search = all - block - g_left;
                if (search >= (less < 4 ? 130 : 0)) break;
            }
            less = MIN(less, 4);
            NSString *name = less > 0 ? @"" : b.media_name;
            if (![[b.media labelForSegment:0] isEqualToString:name]) [b.media setLabel:name forSegment:0];
            b.sort.itemArray[0].title = less > 1 ? @"" : sort_name;
            b.sort.imagePosition = less > 1 ? NSImageOnly : NSImageLeading;
            b.small = less > 3;
            strays_bar_select(b);
            double x = all - edge;
            for (int i = 0; i < 5; i++) {
                // One that leaves fades where it was.
                if (!there[i]) continue;
                NSRect f = views[i].frame;
                f.size.width = widths[i];
                f.origin.x = x - widths[i];
                views[i].frame = f;
                x = f.origin.x - step;
            }
            NSRect z = b.size.frame;
            z.origin.x = x + step - 14 - z.size.width;
            b.size.frame = z;
            b.tight = less > 2;
            NSRect s = b.search.frame;
            s.size.width = g_thin ? g_thin_at.size.width : MIN(210, MAX(90, search));
            s.origin.x = g_thin ? g_thin_at.origin.x : g_left;
            s.origin.y = root.bounds.size.height - (g_thin ? g_thin_at.origin.y + s.size.height : mid + round(s.size.height / 2));
            b.search.frame = s;
            strays_bar_show(b);
        };
        root.postsFrameChangedNotifications = YES;
        [NSNotificationCenter.defaultCenter addObserverForName:NSViewFrameDidChangeNotification object:root queue:nil usingBlock:^(NSNotification *n) { g_fit(); }];
        g_fit();
    }
}

BOOL strays_less_motion(void) {
#ifndef STRAYS_RELEASE
    if (getenv("STRAYS_CALM")) return YES;  // to try it without changing the system
#endif
    return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
}

uint32_t strays_calm(void) { return strays_less_motion(); }

static double g_wait = 0.05;
// What goes along with a panel that slides out, and where it was before.
static NSMapTable<NSView *, NSValue *> *g_slides[2];
static BOOL g_going[2];

static void stop_slide(NSView *v) { for (int n = 0; n < 2; n++) [g_slides[n] removeObjectForKey:v]; }

void strays_at_once(NSView *v, BOOL in) {
    stop_slide(v);
    [g_leaving removeObject:v];
    [v.layer removeAnimationForKey:@"strays"];
    if (v.hidden == in) v.hidden = !in;
}

// Each turn of the loop says it, so both move by one clock.
void strays_leaves(uint32_t side, uint32_t on, float x, float y) {
    int n = side & 1;
    g_going[n] = on;
    for (NSView *v in g_slides[n].keyEnumerator.allObjects) {
        if (!on) { strays_at_once(v, NO); continue; }
        NSPoint was = [g_slides[n] objectForKey:v].rectValue.origin;
        [v setFrameOrigin:NSMakePoint(was.x + x, was.y + (v.superview.isFlipped ? y : -y))];
    }
}

void strays_leave(NSView *v, uint32_t side) {
    int n = side & 1;
    if (!g_going[n]) { strays_fade(v, NO); return; }
    if (is_gone(v)) return;
    if (!g_leaving) g_leaving = [NSHashTable weakObjectsHashTable];
    [g_leaving addObject:v];
    if (!g_slides[n]) g_slides[n] = [NSMapTable weakToStrongObjectsMapTable];
    [g_slides[n] setObject:[NSValue valueWithRect:v.frame] forKey:v];
}

// It comes and goes with what the canvas fades under it. Coming in it waits a moment, because the canvas draws a little later.
void strays_fade(NSView *v, BOOL in) {
    if (is_gone(v) == !in) return;
    if (!g_leaving) g_leaving = [NSHashTable weakObjectsHashTable];
    [v.layer removeAnimationForKey:@"strays"];
    if (!in) {
        [g_leaving addObject:v];
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"];
        a.fromValue = @1;
        a.toValue = @0;
        a.duration = 0.14;
        a.fillMode = kCAFillModeForwards;
        a.removedOnCompletion = NO;
        a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [v.layer addAnimation:a forKey:@"strays"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            if (![g_leaving containsObject:v]) return;
            [g_leaving removeObject:v];
            v.hidden = YES;
            [v.layer removeAnimationForKey:@"strays"];
        });
        return;
    }
    stop_slide(v);
    [g_leaving removeObject:v];
    v.hidden = NO;
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"];
    a.fromValue = @0;
    a.toValue = @1;
    a.duration = 0.16;
    a.beginTime = CACurrentMediaTime() + g_wait;
    a.fillMode = kCAFillModeBackwards;
    a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [v.layer addAnimation:a forKey:@"strays"];
}

void strays_bar_thin(uint32_t on, float x, float top, float w) {
    // Where the panel is that slides out, they wait until most of it is gone.
    if (g_thin && !on) g_wait = 0.17;
    g_thin = on;
    g_thin_at = NSMakeRect(x, top, w, 0);
    if (g_fit) g_fit();
    g_wait = 0.05;
}

void strays_bar_tone(void) { for (StraysBarPlate *p in g_bar.plates.objectEnumerator) [p tone]; }

void strays_bar_parts(const uint8_t *views, uint64_t views_len, const uint8_t *items, uint64_t items_len) {
    @autoreleasepool {
        if (!g_bar) return;
        NSSegmentedControl *both[2] = {g_bar.layout, g_bar.items};
        NSArray<NSString *> *says[2] = {strays_list(views, views_len), items_len ? strays_list(items, items_len) : @[]};
        for (int n = 0; n < 2; n++) {
            NSSegmentedControl *c = both[n];
            c.segmentCount = (NSInteger)says[n].count;
            for (NSUInteger i = 0; i < says[n].count; i++) {
                NSString *one = says[n][i];
                BOOL lit = n && [one hasPrefix:@"+"];
                NSArray<NSString *> *part = [(n ? [one substringFromIndex:1] : one) componentsSeparatedByString:@"\x1f"];
                NSString *name = part.count > 1 ? part[1] : @"";
                [c setImage:symbol(part[0], name) ?: symbol(@"puzzlepiece.extension", name) forSegment:(NSInteger)i];
                [c setToolTip:name forSegment:(NSInteger)i];
                if (n) [c setSelected:lit forSegment:(NSInteger)i];
            }
        }
        // They were made empty, which macOS 27 gives no height: drawn whole, but no press found them.
        for (int n = 0; n < 2; n++) {
            NSRect f = both[n].frame;
            double h = both[n].segmentCount ? both[n].fittingSize.height : f.size.height;
            both[n].frame = NSMakeRect(f.origin.x, round(NSMidY(g_bar.media.frame) - h / 2), f.size.width, h);
        }
        if (g_fit) g_fit();
    }
}

// ---- Under a floating sidebar -------------------------------------------------------------

BOOL strays_covered(NSView *v, NSPoint p) { return g_cover > 0 && p.x < g_cover; }
void strays_cover_view(NSView *v) {
    if (!v) return;
    double from = g_cover - v.frame.origin.x;
    if (from <= 0) { if (v.layer.mask) v.layer.mask = nil; return; }
    [CATransaction begin];
    CATransaction.disableActions = YES;
    CALayer *m = v.layer.mask ?: [CALayer layer];
    m.backgroundColor = NSColor.blackColor.CGColor;
    m.frame = CGRectMake(from, 0, MAX(v.bounds.size.width - from, 0), v.bounds.size.height);
    if (!v.layer.mask) v.layer.mask = m;
    [CATransaction commit];
}
static void strays_pdf_cover(void);
void strays_cover(float to) {
    g_cover = to;
    if (g_bar) strays_bar_show(g_bar);
    strays_pdf_cover();
    strays_reader_cover();
    strays_code_cover();
}

// `has` is a bit for each part that is there, the search first. Without it the whole bar is away.
void strays_bar_set(uint32_t has, uint32_t view, uint32_t selecting, uint32_t media, float size, uint32_t sort, const uint8_t *text, uint64_t len) {
    @autoreleasepool {
        StraysBar *b = g_bar;
        if (!b) return;
        NSWindow *win = b.search.window;
        if (!has && !is_gone(b.search) && [win.firstResponder isKindOfClass:NSView.class]
            && [(NSView *)win.firstResponder isDescendantOf:b.search]) focus_canvas(win);
        b.select.state = selecting ? NSControlStateValueOn : NSControlStateValueOff;
        strays_bar_select(b);
        BOOL turned = b.has != has;
        b.has = has;
        // While it goes away as a whole, everything keeps its place.
        if (turned && has && g_fit) g_fit(); else strays_bar_show(b);
        if ((NSInteger)view < b.layout.segmentCount) b.layout.selectedSegment = (NSInteger)view;
        [b.media setSelected:media == 1 forSegment:0];
        if (fabs(b.size.doubleValue - size) > 0.001) b.size.doubleValue = size;
        for (NSMenuItem *it in b.sort.itemArray) if (it.action) it.state = it.tag == sort ? NSControlStateValueOn : NSControlStateValueOff;
        NSString *now = strays_text(text, len);
        if (![b.search.stringValue isEqualToString:now]) b.search.stringValue = now;
    }
}

void strays_bar_focus(void) { [g_bar.search.window makeFirstResponder:g_bar.search]; }

// ---- PDF ----------------------------------------------------------------------------------

@interface StraysPaper : PDFView
@end
@implementation StraysPaper
- (NSView *)hitTest:(NSPoint)p { return strays_covered(self, p) ? nil : [super hitTest:p]; }
@end
static PDFView *g_pdf;
static void strays_pdf_cover(void) { strays_cover_view(g_pdf); }
// The ground of the viewer, see `ui/style.blood`.
void strays_pdf_tone(void) {
    g_pdf.backgroundColor = strays_shell_light() ? [NSColor colorWithSRGBRed:0xfb / 255.0 green:0xfa / 255.0 blue:0xfc / 255.0 alpha:1] : [NSColor colorWithSRGBRed:0x10 / 255.0 green:0x0e / 255.0 blue:0x12 / 255.0 alpha:1];
}
static NSString *g_pdf_path;

static void focus_pdf(void) { [g_pdf.window makeFirstResponder:g_pdf.documentView ?: g_pdf]; }

// The whole width of the page, but in a wide window no larger than is good to read.
static void fit_pdf(void) {
    g_pdf.autoScales = g_pdf.scaleFactorForSizeToFit <= 1.5;
    if (!g_pdf.autoScales) g_pdf.scaleFactor = 1.5;
}

BOOL strays_moves_page(NSEvent *e) {
    if (e.modifierFlags & NSEventModifierFlagCommand) return NO;
    switch (e.keyCode) {
        case 125: case 126: case 115: case 116: case 119: case 121: return YES;  // up, down, Home, Page Up, End, Page Down
        default: return NO;
    }
}

static BOOL holds_keys(NSView *v, NSWindow *win) { return [win.firstResponder isKindOfClass:NSView.class] && [(NSView *)win.firstResponder isDescendantOf:v]; }

void strays_let_keys_go(NSView *v) { if (v.window && holds_keys(v, v.window)) focus_canvas(v.window); }

// Under a popover macOS 27 still has the window below it as the one for the keys. The toolkit takes those for the canvas before
// any monitor hears of them, and nothing could be typed in the popover. So they are given to it as they leave the queue,
// and as they are: accents of two keys only work with the events of macOS itself.
static __weak NSPopover *g_typing;

static BOOL popover_takes(NSEvent *e) {
    NSWindow *win = g_typing.shown ? g_typing.contentViewController.viewIfLoaded.window : nil;
    if (!win || e.window == win || (e.window && e.window != win.parentWindow)) return NO;
    NSResponder *to = win.firstResponder;
    if (e.type == NSEventTypeKeyUp) { [to keyUp:e]; return YES; }
    if (e.modifierFlags & NSEventModifierFlagCommand) {
        // The menus have the rest, as Quit.
        static const char *const DOES[] = {"cut:", "copy:", "paste:", "selectAll:"};
        NSString *one = e.charactersIgnoringModifiers;
        NSRange at = one.length == 1 ? [@"xcva" rangeOfString:one] : NSMakeRange(NSNotFound, 0);
        return at.location != NSNotFound && [to tryToPerform:sel_registerName(DOES[at.location]) with:nil];
    }
    [to keyDown:e];
    return YES;
}

void strays_popover_keys(NSPopover *pop) {
    g_typing = pop;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        SEL next = @selector(nextEventMatchingMask:untilDate:inMode:dequeue:);
        Method m = class_getInstanceMethod(NSApplication.class, next);
        typedef NSEvent *(*Next)(id, SEL, NSEventMask, NSDate *, NSRunLoopMode, BOOL);
        static Next was;
        was = (Next)method_getImplementation(m);
        method_setImplementation(m, imp_implementationWithBlock(^NSEvent *(id app, NSEventMask mask, NSDate *until, NSRunLoopMode mode, BOOL take) {
            NSEvent *e = was(app, next, mask, until, mode, take);
            // No event is what the loop also hears when the time is up.
            BOOL key = e && (e.type == NSEventTypeKeyDown || e.type == NSEventTypeKeyUp);
            return key && take && [mode isEqualToString:NSDefaultRunLoopMode] && popover_takes(e) ? nil : e;
        }));
    });
}

void strays_share_keys(NSView *v, BOOL (^wants)(NSEvent *e), void (^focus)(void)) {
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *e) {
        NSWindow *win = e.window;
        if (is_gone(v) || !win || !holds_keys(v, win) || wants(e)) return e;
        focus_canvas(win);
        [NSApp postEvent:e atStart:YES];
        // Then the arrows scroll the pages again.
        if (focus) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            if (!is_gone(v) && win.firstResponder == strays_canvas_of(win)) focus();
        });
        return nil;
    }];
}

// Keys the PDF view keeps while it has the focus: moving around, and copying selected words. The rest are the app's.
static BOOL pdf_wants(NSEvent *e) {
    if (e.modifierFlags & NSEventModifierFlagCommand)
        return [e.charactersIgnoringModifiers isEqualToString:@"c"] && g_pdf.currentSelection.string.length;
    return strays_moves_page(e);
}

int32_t strays_pdf_show(uint64_t host, const uint8_t *path, uint64_t len, int64_t stamp, uint32_t keys, float x, float y, float w, float h) {
    static int64_t was;
    @autoreleasepool {
        NSWindow *win = strays_window(host);
        NSView *root = win.contentView;
        if (!root) return -1;
        if (!g_pdf) {
            g_pdf = [[StraysPaper alloc] initWithFrame:NSMakeRect(0, 0, w, h)];
            g_pdf.wantsLayer = YES;
            g_pdf.hidden = YES;
            g_pdf.displayMode = kPDFDisplaySinglePageContinuous;
            strays_pdf_tone();
            g_pdf.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
            strays_share_keys(g_pdf, ^BOOL(NSEvent *e) { return pdf_wants(e); }, ^{ focus_pdf(); });
        }
        NSString *file = strays_text(path, len);
        BOOL same = [file isEqualToString:g_pdf_path], fresh = is_gone(g_pdf) || g_pdf.superview != root || !same;
        if (!same || stamp != was) {
            PDFDocument *doc = [[PDFDocument alloc] initWithURL:[NSURL fileURLWithPath:file]];
            if (!doc) return -1;
            g_pdf_path = file;
            // It was written again, so people go on at the page they were on.
            NSUInteger page = same && g_pdf.currentPage ? [g_pdf.document indexForPage:g_pdf.currentPage] : 0;
            g_pdf.document = doc;
            if (page && page < doc.pageCount) [g_pdf goToPage:[doc pageAtIndex:page]];
            was = stamp;
        }
        g_pdf.frame = NSMakeRect(x, root.bounds.size.height - y - h, w, h);
        strays_pdf_cover();
        if (g_pdf.superview != root) { [root addSubview:g_pdf]; strays_drop_front(); }
        // In the reader it ends at the round corners of its panel.
        g_pdf.layer.cornerRadius = keys ? 0 : SHELL_ROUND;
        g_pdf.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
        g_pdf.layer.masksToBounds = YES;
        strays_fade(g_pdf, YES);
        if (fresh) {
            fit_pdf();
            PDFPage *first = [g_pdf.document pageAtIndex:0];
            [g_pdf goToDestination:[[PDFDestination alloc] initWithPage:first atPoint:NSMakePoint(0, NSMaxY([first boundsForBox:g_pdf.displayBox]))]];
            if (keys) focus_pdf();
        }
        return 0;
    }
}

void strays_pdf_dim(BOOL on) { g_pdf.alphaValue = on ? 0.35 : 1; }

// `softly` when the viewer closes and fades with it. Another file must not show it through.
void strays_pdf_hide(uint32_t softly) {
    if (!g_pdf || is_gone(g_pdf)) {
        // It was fading, and another file takes its place.
        if (!softly) g_pdf.hidden = YES;
        return;
    }
    strays_let_keys_go(g_pdf);
    if (softly) strays_leave(g_pdf, 0); else g_pdf.hidden = YES;
    // The page stays while it fades, or slides out with its panel.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 320 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (!is_gone(g_pdf)) return;
        g_pdf.document = nil;
        g_pdf_path = nil;
    });
}

// 1 = closer, -1 = further, 0 = the whole width again.
void strays_pdf_zoom(int32_t way) {
    if (way > 0) [g_pdf zoomIn:nil]; else if (way < 0) [g_pdf zoomOut:nil]; else fit_pdf();
}

uint32_t strays_pdf_pages(uint32_t *at) {
    PDFDocument *doc = g_pdf.document;
    *at = doc && g_pdf.currentPage ? (uint32_t)[doc indexForPage:g_pdf.currentPage] + 1 : 0;
    return (uint32_t)doc.pageCount;
}

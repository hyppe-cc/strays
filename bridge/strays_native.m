// Native controls and views that lie over the canvas: the bar above the files, and the PDF view.
#if !__has_feature(objc_arc)
#error "strays_native.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <PDFKit/PDFKit.h>
#import <QuartzCore/QuartzCore.h>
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

@interface StraysBar : NSObject <NSSearchFieldDelegate>
@property NSSearchField *search;
@property NSSegmentedControl *layout, *media;
@property NSString *media_name;
@property StraysSlider *size;
@property NSPopUpButton *sort;
@property NSButton *select;
@property NSString *start, *done;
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
- (void)pickLayout:(NSSegmentedControl *)c { strays_post(STRAYS_EV_BAR, STRAYS_BAR_LAYOUT, (uint64_t)c.selectedSegment, nil); }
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

        b.layout = [NSSegmentedControl segmentedControlWithImages:@[symbol(@"square.grid.2x2", say[1]), symbol(@"list.bullet", say[2])]
            trackingMode:NSSegmentSwitchTrackingSelectOne target:b action:@selector(pickLayout:)];
        b.layout.controlSize = NSControlSizeLarge;
        // Blue is for what is picked and for the one thing to do.
        b.layout.selectedSegmentBezelColor = by_look(1, 0.24, 1, 0.95);
        [b.layout setToolTip:say[1] forSegment:0];
        [b.layout setToolTip:say[2] forSegment:1];
        double layout_w = ceil(b.layout.fittingSize.width);
        place_in_bar(root, b.layout, right + media_w + 10, layout_w, mid, YES);

        b.size = [StraysSlider sliderWithValue:0 minValue:0 maxValue:1 target:b action:@selector(pickSize:)];
        b.size.continuous = YES;
        b.size.trackFillColor = by_look(1, 0.6, 0, 0.45);
        b.size.toolTip = say[3];
        b.size.accessibilityLabel = say[3];
        place_in_bar(root, b.size, right + media_w + layout_w + 24, 110, mid, YES);
        // As tall as the others, so a press just above or below the track still takes it.
        NSRect f = b.size.frame;
        b.size.frame = NSInsetRect(f, 0, (f.size.height - b.layout.frame.size.height) / 2);

        // In a narrow window the search field gives way, more so where words are longer, and then the name of Media Only does.
        double beside = right + layout_w + 24 + 110 + 16;
        void (^fit)(void) = ^{
            double all = root.bounds.size.width;
            BOOL whole = all - beside - media_w - left >= 130;
            double own = whole ? media_w : media_least, block = beside + own;
            NSString *name = whole ? g_bar.media_name : @"";
            if (![[g_bar.media labelForSegment:0] isEqualToString:name]) [g_bar.media setLabel:name forSegment:0];
            NSRect m = g_bar.media.frame, l = g_bar.layout.frame, z = g_bar.size.frame;
            m.size.width = own;
            m.origin.x = all - right - own;
            l.origin.x = m.origin.x - 10 - l.size.width;
            z.origin.x = l.origin.x - 14 - z.size.width;
            g_bar.media.frame = m;
            g_bar.layout.frame = l;
            g_bar.size.frame = z;
            NSRect s = g_bar.search.frame;
            s.size.width = MIN(210, MAX(110, all - block - left));
            g_bar.search.frame = s;
        };
        root.postsFrameChangedNotifications = YES;
        [NSNotificationCenter.defaultCenter addObserverForName:NSViewFrameDidChangeNotification object:root queue:nil usingBlock:^(NSNotification *n) { fit(); }];
        fit();
    }
}

BOOL strays_less_motion(void) {
#ifndef STRAYS_RELEASE
    if (getenv("STRAYS_CALM")) return YES;  // to try it without changing the system
#endif
    return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
}

uint32_t strays_calm(void) { return strays_less_motion(); }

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
    [g_leaving removeObject:v];
    v.hidden = NO;
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"];
    a.fromValue = @0;
    a.toValue = @1;
    a.duration = 0.16;
    a.beginTime = CACurrentMediaTime() + 0.05;
    a.fillMode = kCAFillModeBackwards;
    a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [v.layer addAnimation:a forKey:@"strays"];
}

void strays_bar_set(uint32_t shown, uint32_t list, uint32_t selecting, uint32_t media, float size, uint32_t sort, const uint8_t *text, uint64_t len) {
    @autoreleasepool {
        StraysBar *b = g_bar;
        if (!b) return;
        NSWindow *win = b.search.window;
        if (!shown && !is_gone(b.search) && [win.firstResponder isKindOfClass:NSView.class]
            && [(NSView *)win.firstResponder isDescendantOf:b.search]) focus_canvas(win);
        for (NSView *v in @[b.search, b.layout, b.media, b.sort, b.select]) strays_fade(v, shown);
        b.select.state = selecting ? NSControlStateValueOn : NSControlStateValueOff;
        b.select.title = selecting ? b.done : b.start;
        // 2 is a tree, which has one look and one order.
        strays_fade(b.size, shown && !list);
        b.layout.enabled = b.sort.enabled = list != 2;
        b.layout.selectedSegment = list ? 1 : 0;
        // The Trash always shows all it has.
        b.media.enabled = media != 2;
        [b.media setSelected:media == 1 forSegment:0];
        if (fabs(b.size.doubleValue - size) > 0.001) b.size.doubleValue = size;
        for (NSMenuItem *it in b.sort.itemArray) if (it.action) it.state = it.tag == sort ? NSControlStateValueOn : NSControlStateValueOff;
        NSString *now = strays_text(text, len);
        if (![b.search.stringValue isEqualToString:now]) b.search.stringValue = now;
    }
}

void strays_bar_focus(void) { [g_bar.search.window makeFirstResponder:g_bar.search]; }

// ---- PDF ----------------------------------------------------------------------------------

static PDFView *g_pdf;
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
            g_pdf = [[PDFView alloc] initWithFrame:NSMakeRect(0, 0, w, h)];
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
        if (g_pdf.superview != root) [root addSubview:g_pdf];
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

// `softly` when the viewer closes and fades with it. Another file must not show it through.
void strays_pdf_hide(uint32_t softly) {
    if (!g_pdf || is_gone(g_pdf)) {
        // It was fading, and another file takes its place.
        if (!softly) g_pdf.hidden = YES;
        return;
    }
    strays_let_keys_go(g_pdf);
    if (softly) strays_fade(g_pdf, NO); else g_pdf.hidden = YES;
    // The page stays while it fades.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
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

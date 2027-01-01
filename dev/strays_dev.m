// Development only: real macOS events sent to our own window, and pictures of it. Only `STRAYS_SCRIPT` calls these.
#if !__has_feature(objc_arc)
#error "strays_dev.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <dlfcn.h>
#include "strays_dev.h"
#include "strays_inside.h"

#ifdef STRAYS_RELEASE
// What is released only has the names.
void strays_dev_press(uint64_t host, float x, float y, float to_x, float to_y, uint32_t mods) {}
void strays_dev_side(uint64_t host, uint32_t forward, float x) {}
void strays_dev_hover(uint64_t host, float x, float y) {}
void strays_dev_drop(uint64_t host, float x, float y, uint32_t mask, uint32_t go, const uint8_t *paths, uint64_t len) {}
void strays_dev_key(uint64_t host, const uint8_t *chars, uint64_t len, uint32_t code, uint32_t mods) {}
void strays_dev_compose(uint64_t host, const uint8_t *chars, uint64_t len) {}
void strays_dev_aside(uint64_t host) {}
void strays_dev_place(uint64_t host, float *x, float *y) {}
void strays_dev_shot(uint64_t host, const uint8_t *path, uint64_t len) {}
void strays_dev_film(uint64_t host, const uint8_t *path, uint64_t len, uint32_t count, uint32_t every) {}
void strays_dev_choose(uint64_t host, uint32_t item) {}
void strays_dev_next_menu(uint32_t item, const uint8_t *path, uint64_t len) {}
#else

extern void *blood_mac_nswindow(uint64_t host);

// 1 is the live panel, 2 the emoji picker, 3 the editor of a theme, and 4 the menu, while they show.
static NSWindow *dev_window(uint64_t host) { return host == 1 ? strays_shelf_window() : host == 2 ? strays_emoji_window() : host == 3 ? strays_theme_window() : host == 4 ? strays_menu_window(NO) : (__bridge NSWindow *)blood_mac_nswindow(host); }

static void dev_mouse(NSWindow *win, NSEventType type, NSPoint at, NSEventModifierFlags mods, NSInteger clicks) {
    NSEvent *e = [NSEvent mouseEventWithType:type location:at modifierFlags:mods timestamp:NSProcessInfo.processInfo.systemUptime
        windowNumber:win.windowNumber context:nil eventNumber:0 clickCount:clicks pressure:type == NSEventTypeLeftMouseUp ? 0 : 1];
    [NSApp postEvent:e atStart:NO];
}

// Presses at (x, y), moves to (to_x, to_y) when that is another point, and lets go. Points from the top left.
void strays_dev_press(uint64_t host, float x, float y, float to_x, float to_y, uint32_t mods) {
    NSWindow *win = dev_window(host);
    if (!win) return;
    double h = win.contentView.bounds.size.height;
    // A popover has a border around what it holds, for its arrow.
    NSPoint in = win.contentView.frame.origin, a = NSMakePoint(in.x + x, in.y + h - y), b = NSMakePoint(in.x + to_x, in.y + h - to_y);
    NSEventModifierFlags f = (mods & 1 ? NSEventModifierFlagCommand : 0) | (mods & 2 ? NSEventModifierFlagShift : 0) | (mods & 128 ? NSEventModifierFlagControl : 0);
    if (mods & 64) { dev_mouse(win, NSEventTypeLeftMouseDragged, a, f, 1); dev_mouse(win, NSEventTypeLeftMouseUp, a, f, 1); return; }
    dev_mouse(win, NSEventTypeMouseMoved, a, f, 0);
    if (mods & 16) { dev_mouse(win, NSEventTypeRightMouseDown, a, 0, 1); dev_mouse(win, NSEventTypeRightMouseUp, a, 0, 1); return; }
    // The real mouse stays out of a scripted drag. In a real one macOS has only one mouse to tell of.
    static id g_alone;
    if (!g_alone) g_alone = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMouseMoved | NSEventMaskLeftMouseDragged | NSEventMaskMouseEntered | NSEventMaskMouseExited handler:^NSEvent *(NSEvent *e) {
        return e.CGEvent && CGEventGetIntegerValueField(e.CGEvent, kCGEventSourceUnixProcessID) != getpid() ? nil : e;
    }];
    dev_mouse(win, NSEventTypeLeftMouseDown, a, f, 1);
    if (mods & 8) {
        // Slow enough to be filmed.
        for (int i = 1; i <= 40; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, i * 20 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            dev_mouse(win, NSEventTypeLeftMouseDragged, NSMakePoint(a.x + (b.x - a.x) * i / 40, a.y + (b.y - a.y) * i / 40), f, 1);
        });
        if (mods & 32) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ dev_mouse(win, NSEventTypeLeftMouseUp, b, f, 1); });
        return;
    }
    if (!NSEqualPoints(a, b)) {
        for (int i = 1; i <= 8; i++)
            dev_mouse(win, NSEventTypeLeftMouseDragged, NSMakePoint(a.x + (b.x - a.x) * i / 8, a.y + (b.y - a.y) * i / 8), f, 1);
    }
    if (!mods && NSEqualPoints(a, b)) {
        // As long as a finger takes.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 70 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ dev_mouse(win, NSEventTypeLeftMouseUp, b, f, 1); });
        return;
    }
    dev_mouse(win, NSEventTypeLeftMouseUp, b, f, 1);
    if (mods & 4) { dev_mouse(win, NSEventTypeLeftMouseDown, a, f, 2); dev_mouse(win, NSEventTypeLeftMouseUp, a, f, 2); }
}

void strays_dev_side(uint64_t host, uint32_t forward, float x) {
    NSWindow *win = dev_window(host);
    if (!win) return;
    // Only a CGEvent can carry the number of the button.
    NSEvent *plain = [NSEvent mouseEventWithType:NSEventTypeOtherMouseDown location:NSMakePoint(x, 100) modifierFlags:0
        timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:win.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
    CGEventRef raw = CGEventCreateCopy(plain.CGEvent);
    CGEventSetIntegerValueField(raw, kCGMouseEventButtonNumber, forward ? 4 : 3);
    NSEvent *e = [NSEvent eventWithCGEvent:raw];
    fprintf(stderr, "side button %ld at %.0f for window %ld of %ld\n", (long)e.buttonNumber, e.locationInWindow.x, (long)e.windowNumber, (long)win.windowNumber);
    [NSApp postEvent:e atStart:NO];
    CFRelease(raw);
}

void strays_dev_hover(uint64_t host, float x, float y) {
    NSWindow *win = dev_window(host);
    if (win) dev_mouse(win, NSEventTypeMouseMoved, NSMakePoint(x, win.contentView.bounds.size.height - y), 0, 0);
}

// What a view asks of a drag. macOS makes these only for the real mouse.
@interface StraysDevDrag : NSObject
@property NSPoint draggingLocation;
@property NSDragOperation draggingSourceOperationMask;
@property NSPasteboard *draggingPasteboard;
@property id draggingSource;
@end
@implementation StraysDevDrag
@end
// The view in front there that takes files, as macOS looks for it.
static NSView *dev_taker(NSView *v, NSPoint p) {
    if (v.hidden || !NSPointInRect([v convertPoint:p fromView:nil], v.bounds)) return nil;
    for (NSView *in in v.subviews.reverseObjectEnumerator) { NSView *found = dev_taker(in, p); if (found) return found; }
    return [v.registeredDraggedTypes containsObject:NSPasteboardTypeFileURL] ? v : nil;
}
void strays_dev_drop(uint64_t host, float x, float y, uint32_t mask, uint32_t go, const uint8_t *paths, uint64_t len) {
    NSWindow *win = dev_window(host);
    if (!win) return;
    StraysDevDrag *d = [StraysDevDrag new];
    d.draggingLocation = NSMakePoint(x, win.contentView.bounds.size.height - y);
    d.draggingSourceOperationMask = mask;
    d.draggingPasteboard = [NSPasteboard pasteboardWithUniqueName];
    NSMutableArray *urls = [NSMutableArray array];
    for (NSString *p in strays_list(paths, len)) [urls addObject:[NSURL fileURLWithPath:p]];
    [d.draggingPasteboard writeObjects:urls];
    NSView *to = dev_taker(win.contentView, d.draggingLocation);
    id<NSDraggingInfo> info = (id<NSDraggingInfo>)d;
    NSDragOperation op = [to draggingEntered:info];
    fprintf(stderr, "over %s: %lu\n", to ? object_getClassName(to) : "nothing", (unsigned long)op);
    if (!go) return;
    if (op != NSDragOperationNone) [to performDragOperation:info];
    if ([to respondsToSelector:@selector(draggingEnded:)]) [to draggingEnded:info];
    [d.draggingPasteboard releaseGlobally];
}

void strays_dev_key(uint64_t host, const uint8_t *chars, uint64_t len, uint32_t code, uint32_t mods) {
    NSWindow *win = dev_window(host);
    NSString *s = [[NSString alloc] initWithBytes:chars length:len encoding:NSUTF8StringEncoding];
    if (!win || !s) return;
    // With Command, the place of the key on the keyboard counts as well.
    static const char keys[] = "asdfhgzxcv\0bqweryt123465=97-80]ou[ip\0lj'k;\\,/nm.";
    if ((mods & 33) && !code && s.length == 1) for (int i = 0; i < (int)sizeof keys - 1; i++) if (keys[i] && keys[i] == [s characterAtIndex:0]) code = (uint32_t)i;
    // The named keys carry a letter of their own.
    if (code == 121) s = @"\uF72D"; else if (code == 124) s = @"\uF703"; else if (code == 125) s = @"\uF701"; else if (code == 36) s = @"\r";
    // While one of the popovers shows, its keys come from the window below, as macOS sends them.
    if ((host == 2 || host == 3) && win.parentWindow) win = win.parentWindow;
    else if (!mods && !code && [win.firstResponder isKindOfClass:NSTextView.class]) {
        [(NSTextView *)win.firstResponder insertText:s replacementRange:NSMakeRange(NSNotFound, 0)];
        return;
    }
    // Words go to the canvas letter by letter, as from a keyboard.
    if (!mods && !code && s.length > 1) {
        for (NSUInteger i = 0; i < s.length; i++) {
            NSString *one = [s substringWithRange:NSMakeRange(i, 1)];
            const char *at = memchr(keys, (int)[one.lowercaseString characterAtIndex:0], sizeof keys - 1);
            unsigned short place = (unsigned short)(at ? at - keys : [one isEqualToString:@" "] ? 49 : 0);
            // One after the other: where accents can be typed, the toolkit holds sixteen letters each turn and drops the rest.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 8 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
                for (int down = 1; down >= 0; down--)
                    [NSApp postEvent:[NSEvent keyEventWithType:down ? NSEventTypeKeyDown : NSEventTypeKeyUp location:NSZeroPoint modifierFlags:0
                        timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:win.windowNumber context:nil characters:one charactersIgnoringModifiers:one
                        isARepeat:NO keyCode:place] atStart:NO];
            });
        }
        return;
    }
    // With Control or Option, a keyboard sends other letters than the ones on its keys: these are what macOS makes of them.
    NSString *plain = s;
    if (mods & 96 && code) {
        CGEventRef c = CGEventCreateKeyboardEvent(NULL, (CGKeyCode)code, true);
        CGEventSetFlags(c, mods & 32 ? kCGEventFlagMaskControl : kCGEventFlagMaskAlternate);
        NSEvent *e = [NSEvent eventWithCGEvent:c];
        CFRelease(c);
        s = e.characters ?: s;
        plain = e.charactersIgnoringModifiers ?: plain;
    }
    for (int down = 1; down >= 0; down--) {
        [NSApp postEvent:[NSEvent keyEventWithType:down ? NSEventTypeKeyDown : NSEventTypeKeyUp location:NSZeroPoint
            modifierFlags:(mods & 1 ? NSEventModifierFlagCommand : 0) | (mods & 32 ? NSEventModifierFlagControl : 0) | (mods & 64 ? NSEventModifierFlagOption : 0) timestamp:NSProcessInfo.processInfo.systemUptime
            windowNumber:win.windowNumber context:nil characters:s charactersIgnoringModifiers:plain isARepeat:NO keyCode:(unsigned short)code] atStart:NO];
    }
}

// What an accent of two keys does. Events made by hand never get that far, in no app.
void strays_dev_compose(uint64_t host, const uint8_t *chars, uint64_t len) {
    NSView<NSTextInputClient> *v = (NSView<NSTextInputClient> *)dev_window(host).firstResponder;
    NSString *s = [[NSString alloc] initWithBytes:chars length:len encoding:NSUTF8StringEncoding];
    if (![v conformsToProtocol:@protocol(NSTextInputClient)]) { fprintf(stderr, "nothing to type in\n"); return; }
    NSRange none = NSMakeRange(NSNotFound, 0);
    [v setMarkedText:@"´" selectedRange:NSMakeRange(1, 0) replacementRange:none];
    NSRect at = [v firstRectForCharacterRange:NSMakeRange(0, 0) actualRange:NULL];
    NSRect in = [v.window convertRectFromScreen:at];
    fprintf(stderr, "composing in %s ", object_getClassName(v)); fprintf(stderr, "%d at %.0f %.0f\n", v.hasMarkedText, in.origin.x, v.window.contentView.bounds.size.height - NSMaxY(in));
    [v insertText:s replacementRange:none];
}

// Leaves only a corner of the window on screen, so a test run is not in anyone's way.
// From then on it tells of every move, and whether the pointer was on the bar's controls.
void strays_dev_aside(uint64_t host) {
    NSWindow *win = dev_window(host);
    [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidMoveNotification object:win queue:nil usingBlock:^(NSNotification *n) {
        NSPoint p = win.mouseLocationOutsideOfEventStream;
        fprintf(stderr, "moved to %.0f %.0f with the pointer at %.0f %.0f, over a control %d, movable %d, buttons %lu\n", win.frame.origin.x, win.frame.origin.y,
            p.x, win.contentView.bounds.size.height - p.y, strays_over_native(win, p), win.movable, (unsigned long)NSEvent.pressedMouseButtons);
    }];
    const char *here = getenv("STRAYS_HERE");  // stay in view, for a real mouse, or at X/Y/W/H for a recording
    double x, y, w, high;
    if (here && sscanf(here, "%lf/%lf/%lf/%lf", &x, &y, &w, &high) == 4) {
        // Only the first window gets that size. The others keep theirs, in the same corner.
        static BOOL sized;
        if (!sized) [win setFrame:NSMakeRect(x, y, w, high) display:YES]; else [win setFrameOrigin:NSMakePoint(x, y)];
        sized = YES;
    }
    if (here) return;
    NSRect screen = NSScreen.screens.firstObject.frame;
    [win setFrameOrigin:NSMakePoint(NSMaxX(screen) - 24, NSMinY(screen) + 80)];
}

void strays_dev_place(uint64_t host, float *x, float *y) {
    NSWindow *win = dev_window(host);
    fprintf(stderr, "movable %d zoomed %d ", win.movable, win.zoomed);
    *x = (float)win.frame.origin.x; *y = (float)win.frame.origin.y;
}

// A picture of the window as it looks on screen, material and native controls included. macOS lets an app do
// this with its own windows. The call left the headers, so it is looked up by name.
static void shoot_window(NSWindow *win, NSString *file) {
    @autoreleasepool {
        typedef CGImageRef (*Shoot)(CGRect, uint32_t, uint32_t, uint32_t);
        Shoot shoot = (Shoot)dlsym(RTLD_DEFAULT, "CGWindowListCreateImage");
        CGImageRef image = shoot ? shoot(CGRectNull, 8, (uint32_t)win.windowNumber, 1) : NULL;
        if (!image) return;
        [[[[NSBitmapImageRep alloc] initWithCGImage:image] representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:file atomically:YES];
        CGImageRelease(image);
    }
}

void strays_dev_shot(uint64_t host, const uint8_t *path, uint64_t len) {
    shoot_window(dev_window(host), [[NSString alloc] initWithBytes:path length:len encoding:NSUTF8StringEncoding]);
}

// Pictures of something that moves. Each carries the milliseconds since the first. They are only taken here, and saved
// elsewhere: saving is slow, and would hold up the very movement they show.
// `host` 0 is the welcome, and 1 the panel, which may still have to come: where it is gets printed too.
void strays_dev_film(uint64_t host, const uint8_t *path, uint64_t len, uint32_t count, uint32_t every) {
    static dispatch_queue_t saver;
    if (!saver) saver = dispatch_queue_create("strays.film", DISPATCH_QUEUE_SERIAL);
    NSString *file = [[NSString alloc] initWithBytes:path length:len encoding:NSUTF8StringEncoding];
    NSWindow *first = host == 1 ? nil : host ? dev_window(host) : strays_intro_window();
    CGImageRef (*shoot)(CGRect, uint32_t, uint32_t, uint32_t) = dlsym(RTLD_DEFAULT, "CGWindowListCreateImage");
    if (!shoot || (!first && host != 1)) return;
    double start = CACurrentMediaTime();
    __block uint32_t left = count;
    [NSRunLoop.mainRunLoop addTimer:[NSTimer timerWithTimeInterval:every / 1000.0 repeats:YES block:^(NSTimer *t) {
        if (left-- == 0) { [t invalidate]; return; }
        NSWindow *win = first ?: strays_shelf_window();
        if (!win) return;
        CGImageRef image = shoot(CGRectNull, 8, (uint32_t)win.windowNumber, 1 | 16);  // one pixel a point
        int ms = (int)((CACurrentMediaTime() - start) * 1000);
        if (host == 1) fprintf(stderr, "panel at %d ms: y %.0f, alpha %.2f\n", ms, win.frame.origin.y, win.alphaValue);
        if (!image) return;
        dispatch_async(saver, ^{
            [[[[NSBitmapImageRep alloc] initWithCGImage:image] representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
                writeToFile:[NSString stringWithFormat:@"%@-%05d.png", file, ms] atomically:YES];
            CGImageRelease(image);
        });
    }] forMode:NSRunLoopCommonModes];
}

// Chooses from the first native menu button: an open menu would hold the script.
void strays_dev_choose(uint64_t host, uint32_t item) {
    for (NSView *v in dev_window(host).contentView.subviews)
        if ([v isKindOfClass:NSPopUpButton.class]) { [((NSPopUpButton *)v).menu performActionForItemAtIndex:item]; return; }
}

// The next menu that opens gets its picture taken with this one lit, counting from 0 with the lines, and then it is chosen.
// What it has beside it is taken too, in a file that ends in "-side".
void strays_dev_next_menu(uint32_t item, const uint8_t *path, uint64_t len) {
    NSString *file = [[NSString alloc] initWithBytes:path length:len encoding:NSUTF8StringEncoding];
    __block id once = [NSNotificationCenter.defaultCenter addObserverForName:@"StraysMenuOpened" object:nil queue:nil usingBlock:^(NSNotification *n) {
        [NSNotificationCenter.defaultCenter removeObserver:once];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ strays_menu_try(item, NO); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 700 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            NSWindow *win = strays_menu_window(NO), *side = strays_menu_window(YES);
            NSRect f = win.frame;
            fprintf(stderr, "menu at %.0f %.0f, %.0f by %.0f, over a window at %.0f %.0f, key %d\n", f.origin.x, f.origin.y, f.size.width, f.size.height, win.parentWindow.frame.origin.x, win.parentWindow.frame.origin.y, win.keyWindow);
            if (file.length && win) shoot_window(win, file);
            if (file.length && side) shoot_window(side, [file.stringByDeletingPathExtension stringByAppendingString:@"-side.png"]);
            // 99 is a press in another app.
            if (item == 99) strays_menu_away(); else strays_menu_try(item, YES);
        });
    }];
}
#endif

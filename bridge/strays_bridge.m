#if !__has_feature(objc_arc)
#error "strays_bridge.m needs -fobjc-arc"
#endif
#import <AVFoundation/AVFoundation.h>
#import <Cocoa/Cocoa.h>
#import <CoreServices/CoreServices.h>
#import <ImageIO/ImageIO.h>
#import <QuickLookThumbnailing/QuickLookThumbnailing.h>
#import <ServiceManagement/ServiceManagement.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <pthread.h>
#include <pwd.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#include "strays_bridge.h"
#include "strays_inside.h"

extern void *blood_mac_nswindow(uint64_t host);

// ---- Helpers ------------------------------------------------------------------------------

NSString *strays_text(const uint8_t *p, uint64_t n) {
    if (!p || n == 0) return @"";
    return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @"";
}

NSArray<NSString *> *strays_list(const uint8_t *p, uint64_t n) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *s in [strays_text(p, n) componentsSeparatedByString:@"\0"]) if (s.length) [out addObject:s];
    return out;
}

static NSArray<NSURL *> *urls(const uint8_t *p, uint64_t n) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *s in strays_list(p, n)) [out addObject:[NSURL fileURLWithPath:s]];
    return out;
}

static uint64_t give(NSString *s, uint8_t *out, uint64_t cap) {
    NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
    if (!d || d.length > cap) return 0;
    memcpy(out, d.bytes, d.length);
    return d.length;
}

NSWindow *strays_window(uint64_t host) { return (__bridge NSWindow *)blood_mac_nswindow(host); }

// ---- Event queue --------------------------------------------------------------------------

@interface StraysEvent : NSObject
@property uint32_t kind;
@property uint64_t a, b;
@property NSData *payload;
@end
@implementation StraysEvent
@end

static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;
static NSMutableArray<StraysEvent *> *g_queue;
static NSUInteger g_head;
static StraysEvent *g_current;
static int g_pipe[2] = {-1, -1};

// Any thread.
void strays_post(uint32_t kind, uint64_t a, uint64_t b, NSData *payload) {
    StraysEvent *e = [StraysEvent new];
    e.kind = kind; e.a = a; e.b = b; e.payload = payload;
    pthread_mutex_lock(&g_mu);
    [g_queue addObject:e];
    pthread_mutex_unlock(&g_mu);
    uint8_t one = 1;
    (void)!write(g_pipe[1], &one, 1);  // full pipe: a wake is already pending
}

// Files and folders opened from Finder, dropped on the Dock icon, or named to the `stray` command.
// A running app gets no arguments, so the command asks for the main window by opening this file of the bundle as well.
static void on_open(id self, SEL sel, NSApplication *app, NSArray<NSURL *> *files) {
    NSString *mark = [NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"in-app"].stringByResolvingSymlinksInPath;
    NSMutableArray *paths = [NSMutableArray array];
    BOOL in_app = NO;
    for (NSURL *u in files) {
        if (!u.isFileURL) continue;
        if ([u.path.stringByResolvingSymlinksInPath isEqualToString:mark]) in_app = YES; else [paths addObject:u.path];
    }
    if (paths.count) strays_post(STRAYS_EV_OPEN, in_app, 0, [[paths componentsJoinedByString:@"\0"] dataUsingEncoding:NSUTF8StringEncoding]);
}

static int g_launch = -1;

// -1 = still starting, 1 = opened by itself, 0 = opened by macOS for something, such as showing a file.
int32_t strays_launched(void) { return g_launch; }

int32_t strays_start(void) {
    if (g_pipe[0] >= 0) return g_pipe[0];
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
        NSNumber *plain = n.userInfo[NSApplicationLaunchIsDefaultLaunchKey];
        g_launch = plain ? plain.boolValue : 1;
    }];
    if (pipe(g_pipe) != 0) return -1;
    for (int i = 0; i < 2; i++) {
        fcntl(g_pipe[i], F_SETFL, O_NONBLOCK);
        fcntl(g_pipe[i], F_SETFD, FD_CLOEXEC);
    }
    g_queue = [NSMutableArray array];
    // macOS hands over the first files while `ui` starts the app, before our own delegate can be in place.
    Class host = NSClassFromString(@"UiAppDelegate");
    if (host) class_addMethod(host, @selector(application:openURLs:), (IMP)on_open, "v@:@@");
    return g_pipe[0];
}

int32_t strays_next(uint32_t *kind, uint64_t *a, uint64_t *b, uint64_t *len) {
    @autoreleasepool {
        uint8_t sink[256];
        while (read(g_pipe[0], sink, sizeof sink) > 0) {}
        pthread_mutex_lock(&g_mu);
        g_current = nil;
        if (g_head < g_queue.count) {
            g_current = g_queue[g_head++];
            if (g_head == g_queue.count) { [g_queue removeAllObjects]; g_head = 0; }
        }
        pthread_mutex_unlock(&g_mu);
        if (!g_current) return 0;
        *kind = g_current.kind; *a = g_current.a; *b = g_current.b; *len = g_current.payload.length;
        return 1;
    }
}

uint64_t strays_payload(uint8_t *out, uint64_t cap) {
    NSData *d = g_current.payload;
    if (!d || d.length > cap) return 0;
    memcpy(out, d.bytes, d.length);
    return d.length;
}

// ---- File changes -------------------------------------------------------------------------

static FSEventStreamRef g_stream;
static dispatch_queue_t g_fs_queue;
static BOOL g_replaying;  // touched only on g_fs_queue

static void on_fs(ConstFSEventStreamRef s, void *info, size_t n, void *raw_paths,
                  const FSEventStreamEventFlags *flags, const FSEventStreamEventId *ids) {
    char **paths = raw_paths;
    const FSEventStreamEventFlags lost = kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped |
        kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagEventIdsWrapped | kFSEventStreamEventFlagRootChanged;
    @autoreleasepool {
        for (size_t i = 0; i < n; i++) {
            if (flags[i] & kFSEventStreamEventFlagHistoryDone) {
                g_replaying = NO;
                strays_post(STRAYS_EV_HISTORY_DONE, 0, ids[i], nil);
                continue;
            }
            uint64_t f = 0;
            if (flags[i] & kFSEventStreamEventFlagItemIsDir) f |= STRAYS_FS_DIR;
            if (flags[i] & (kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRenamed)) f |= STRAYS_FS_ARRIVED;
            if (g_replaying) f |= STRAYS_FS_REPLAY;
            if (flags[i] & lost) f |= STRAYS_FS_LOST | STRAYS_FS_DIR;
            strays_post(STRAYS_EV_FILE, f, ids[i], [NSData dataWithBytes:paths[i] length:strlen(paths[i])]);
        }
    }
}

int32_t strays_watch(const uint8_t *paths, uint64_t len, uint64_t since) {
    @autoreleasepool {
        if (g_stream) {
            FSEventStreamStop(g_stream);
            FSEventStreamInvalidate(g_stream);
            FSEventStreamRelease(g_stream);
            g_stream = NULL;
        }
        NSArray *roots = strays_list(paths, len);
        if (roots.count == 0) return 0;
        if (!g_fs_queue) g_fs_queue = dispatch_queue_create("sh.hyppe.strays.files", DISPATCH_QUEUE_SERIAL);
        dispatch_sync(g_fs_queue, ^{ g_replaying = since != 0; });
        FSEventStreamContext ctx = {0};
        g_stream = FSEventStreamCreate(NULL, on_fs, &ctx, (__bridge CFArrayRef)roots,
            since ? since : kFSEventStreamEventIdSinceNow, 0.05,
            kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer | kFSEventStreamCreateFlagWatchRoot);
        if (!g_stream) return -1;
        FSEventStreamSetDispatchQueue(g_stream, g_fs_queue);
        return FSEventStreamStart(g_stream) ? 0 : -1;
    }
}

// Event IDs only mean something in the journal they came from; a new disk starts another one.
uint64_t strays_journal(const uint8_t *path, uint64_t len, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        struct stat info;
        if (stat(strays_text(path, len).fileSystemRepresentation, &info) != 0) return 0;
        CFUUIDRef uuid = FSEventsCopyUUIDForDevice(info.st_dev);
        if (!uuid) return 0;
        NSString *s = CFBridgingRelease(CFUUIDCreateString(NULL, uuid));
        CFRelease(uuid);
        return give(s, out, cap);
    }
}

uint64_t strays_event_id(void) { return FSEventsGetCurrentEventId(); }

// ---- Thumbnails ---------------------------------------------------------------------------

static NSMutableDictionary<NSNumber *, QLThumbnailGenerationRequest *> *g_thumbs;  // UI thread only
static dispatch_queue_t g_pixels;

// Draws `img` as straight-alpha sRGB RGBA; `square` 1 crops the longer side around its centre, 2 keeps the top.
static NSMutableData *pixels_of(CGImageRef img, uint32_t px, uint32_t square, uint64_t *size) {
    double iw = CGImageGetWidth(img), ih = CGImageGetHeight(img);
    if (iw < 1 || ih < 1) return nil;
    double scale = square ? px / MIN(iw, ih) : MIN(1.0, px / MAX(iw, ih));
    size_t w = square ? px : (size_t)MAX(1, round(iw * scale)), h = square ? px : (size_t)MAX(1, round(ih * scale));
    NSMutableData *d = [NSMutableData dataWithLength:w * h * 4];
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c = CGBitmapContextCreate(d.mutableBytes, w, h, 8, w * 4, cs,
                                           (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!c) return nil;
    CGContextSetInterpolationQuality(c, kCGInterpolationHigh);
    double dw = iw * scale, dh = ih * scale;
    CGContextDrawImage(c, CGRectMake((w - dw) / 2, square == 2 ? h - dh : (h - dh) / 2, dw, dh), img);
    CGContextRelease(c);
    uint8_t *p = d.mutableBytes;
    for (size_t i = 0; i < w * h; i++, p += 4) {
        uint32_t al = p[3];
        if (al == 0 || al == 255) continue;
        for (int k = 0; k < 3; k++) p[k] = (uint8_t)MIN(255u, (p[k] * 255u + al / 2) / al);
    }
    *size = (uint64_t)w << 32 | h;
    return d;
}

// How large a picture or a video is shown at its full size, or nothing when macOS cannot tell. Any thread.
static CGSize own_size(NSURL *url) {
    // Reading a file that is still in iCloud would download it.
    struct stat info;
    if (stat(url.fileSystemRepresentation, &info) != 0 || (info.st_flags & SF_DATALESS)) return CGSizeZero;
    UTType *type = [UTType typeWithFilenameExtension:url.pathExtension];
    if ([type conformsToType:UTTypeImage]) {
        CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
        if (!src) return CGSizeZero;
        NSDictionary *p = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, CGImageSourceGetPrimaryImageIndex(src), NULL));
        CFRelease(src);
        double w = [p[(id)kCGImagePropertyPixelWidth] doubleValue], h = [p[(id)kCGImagePropertyPixelHeight] doubleValue];
        return [p[(id)kCGImagePropertyOrientation] intValue] >= 5 ? CGSizeMake(h, w) : CGSizeMake(w, h);
    }
    if ([type conformsToType:UTTypeMovie]) {
        AVAssetTrack *track = [[AVURLAsset assetWithURL:url] tracksWithMediaType:AVMediaTypeVideo].firstObject;
        if (!track) return CGSizeZero;
        CGRect r = CGRectApplyAffineTransform((CGRect){CGPointZero, track.naturalSize}, track.preferredTransform);
        return CGSizeMake(fabs(r.size.width), fabs(r.size.height));
    }
    return CGSizeZero;
}

void strays_shape(const uint8_t *path, uint64_t len, float *w, float *h) {
    @autoreleasepool {
        CGSize s = own_size([NSURL fileURLWithPath:strays_text(path, len)]);
        *w = (float)s.width; *h = (float)s.height;
    }
}

// UI thread. Quick Look refuses some videos above their own size, so a large preview that fails tries again smaller.
static void ask_thumb(uint64_t request, NSURL *url, uint32_t px, uint32_t square) {
    QLThumbnailGenerationRequest *r = [[QLThumbnailGenerationRequest alloc]
        initWithFileAtURL:url size:CGSizeMake(px, px) scale:1.0
        representationTypes:QLThumbnailGenerationRequestRepresentationTypeThumbnail];
    g_thumbs[@(request)] = r;
    [QLThumbnailGenerator.sharedGenerator generateBestRepresentationForRequest:r
        completionHandler:^(QLThumbnailRepresentation *rep, NSError *error) {
            if (!rep && px > 1024 && error.code != QLThumbnailErrorRequestCancelled) {
                dispatch_async(dispatch_get_main_queue(), ^{ ask_thumb(request, url, px / 2, square); });
                return;
            }
            dispatch_async(g_pixels, ^{
                @autoreleasepool {
                    uint64_t size = 0;
                    NSMutableData *d = rep ? pixels_of(rep.CGImage, px, square, &size) : nil;
                    if (d) {
                        CGSize own = own_size(url);
                        uint32_t tail[2] = {(uint32_t)own.width, (uint32_t)own.height};
                        [d appendBytes:tail length:sizeof tail];
                    }
                    strays_post(d ? STRAYS_EV_THUMB : STRAYS_EV_THUMB_FAILED, request, size, d);
                }
                dispatch_async(dispatch_get_main_queue(), ^{ [g_thumbs removeObjectForKey:@(request)]; });
            });
        }];
}

void strays_thumb(uint64_t request, const uint8_t *path, uint64_t len, uint32_t px, uint32_t square) {
    @autoreleasepool {
        if (!g_thumbs) {
            g_thumbs = [NSMutableDictionary dictionary];
            g_pixels = dispatch_queue_create("sh.hyppe.strays.pixels", DISPATCH_QUEUE_CONCURRENT);
        }
        ask_thumb(request, [NSURL fileURLWithPath:strays_text(path, len)], px, square);
    }
}

void strays_thumb_cancel(uint64_t request) {
    QLThumbnailGenerationRequest *r = g_thumbs[@(request)];
    if (r) [QLThumbnailGenerator.sharedGenerator cancelRequest:r];
}

// ---- Video and audio ----------------------------------------------------------------------

static AVPlayer *g_player;
static AVPlayerItemVideoOutput *g_video;
static CVPixelBufferRef g_frame;
static id g_ended;

void strays_play_close(void) {
    @autoreleasepool {
        [g_player pause];
        if (g_ended) [NSNotificationCenter.defaultCenter removeObserver:g_ended];
        g_ended = nil; g_player = nil; g_video = nil;
        if (g_frame) CVPixelBufferRelease(g_frame);
        g_frame = NULL;
    }
}

static BOOL g_muted;

int32_t strays_play_open(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        strays_play_close();
        AVPlayerItem *item = [AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:strays_text(path, len)]];
        g_video = [[AVPlayerItemVideoOutput alloc] initWithPixelBufferAttributes:@{
            (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
            (id)kCVPixelBufferMetalCompatibilityKey: @YES,
            (id)kCVPixelBufferIOSurfacePropertiesKey: @{},
        }];
        [item addOutput:g_video];
        g_player = [AVPlayer playerWithPlayerItem:item];
        g_player.muted = g_muted;
        g_ended = [NSNotificationCenter.defaultCenter addObserverForName:AVPlayerItemDidPlayToEndTimeNotification
            object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { strays_post(STRAYS_EV_PLAY_ENDED, 0, 0, nil); }];
        return 0;
    }
}

void strays_play_set(uint32_t playing) { if (playing) [g_player play]; else [g_player pause]; }

void strays_play_mute(uint32_t on) { g_muted = on != 0; g_player.muted = g_muted; }

void strays_play_seek(double seconds) {
    [g_player seekToTime:CMTimeMakeWithSeconds(seconds, 600) toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero];
}

static double seconds_of(CMTime t) { double s = CMTimeGetSeconds(t); return isfinite(s) ? s : 0; }

// -1 = nothing open or it cannot play, 0 = loading, 1 = ready.
int32_t strays_play_info(double *at, double *duration, uint32_t *w, uint32_t *h, uint32_t *playing) {
    @autoreleasepool {
        AVPlayerItem *item = g_player.currentItem;
        *at = 0; *duration = 0; *w = 0; *h = 0; *playing = 0;
        if (!item || item.status == AVPlayerItemStatusFailed) return -1;
        *at = seconds_of(g_player.currentTime);
        *duration = seconds_of(item.duration);
        *w = (uint32_t)item.presentationSize.width;
        *h = (uint32_t)item.presentationSize.height;
        *playing = g_player.rate != 0;
        return item.status == AVPlayerItemStatusReadyToPlay;
    }
}

uint64_t strays_play_frame(void) {
    @autoreleasepool {
        if (!g_video) return 0;
        CMTime t = [g_video itemTimeForHostTime:CACurrentMediaTime()];
        if (![g_video hasNewPixelBufferForItemTime:t]) return 0;
        CVPixelBufferRef next = [g_video copyPixelBufferForItemTime:t itemTimeForDisplay:NULL];
        if (!next) return 0;
        if (g_frame) CVPixelBufferRelease(g_frame);
        g_frame = next;
        return (uint64_t)(uintptr_t)g_frame;
    }
}

// ---- Pointer: right-click, menu, drag out -------------------------------------------------

static NSMutableDictionary<NSNumber *, id> *g_monitors;

static NSPoint g_down;
static BOOL g_may_drag;
static NSRect g_places[96];  // where files can be dragged from, and after it where a drag is for the app itself
static uint64_t g_place_count;
static BOOL is_own(NSPoint p) {
    for (uint64_t i = 1; i < g_place_count; i++) if (NSPointInRect(p, g_places[i])) return YES;
    return NO;
}
static BOOL g_on_strip;  // the press was on the empty part of the top strip
static const double STRIP_H = 52;

static uint64_t place(NSWindow *win, NSPoint p) {
    return (uint64_t)(p.x * 64) << 32 | (uint64_t)((win.contentView.bounds.size.height - p.y) * 64);
}

// macOS moves the window by itself and never says when it is done, so this looks at the button.
// `size` is what the window had. When macOS changes it under the finger it gets it back; what it does after the release,
// at an edge of the screen, is what people asked for.
static void lock_when_released(NSWindow *win, NSSize size, BOOL changed) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        NSSize now = win.frame.size;
        if (NSEvent.pressedMouseButtons & 1) { lock_when_released(win, size, !NSEqualSizes(now, size)); return; }
        win.movable = NO;
        if (!changed) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            NSRect f = win.frame;
            if (!NSEqualSizes(f.size, now) || NSEqualSizes(now, size)) return;
            [win setFrame:NSMakeRect(NSMidX(f) - size.width / 2, NSMaxY(f) - size.height, size.width, size.height) display:YES];
        });
    });
}

// Whether the window fills the screen, or a half or a quarter of it. macOS gives one that it put there its old size back
// as soon as it is dragged, so Strays moves those by itself.
static BOOL fills_part(NSWindow *win) {
    if (!win.screen || win.styleMask & NSWindowStyleMaskFullScreen) return NO;
    if (win.zoomed) return YES;
    NSRect f = win.frame, v = win.screen.visibleFrame;
    const double near = 12;  // macOS can leave a margin
    return (fabs(NSMinX(f) - NSMinX(v)) < near) + (fabs(NSMaxX(f) - NSMaxX(v)) < near) + (fabs(NSMinY(f) - NSMinY(v)) < near) + (fabs(NSMaxY(f) - NSMaxY(v)) < near) >= 2;
}
static BOOL g_carried;      // Strays moves the window
static NSPoint g_move_from, g_move_origin;
static NSPoint on_screen(NSEvent *e) {
    CGPoint p = e.CGEvent ? CGEventGetLocation(e.CGEvent) : CGPointZero;
    return e.CGEvent ? NSMakePoint(p.x, NSMaxY(NSScreen.screens.firstObject.frame) - p.y) : NSEvent.mouseLocation;
}
static void move_to(NSWindow *win, NSPoint at) {
    NSPoint to = NSMakePoint(g_move_origin.x + at.x - g_move_from.x, g_move_origin.y + at.y - g_move_from.y);
    // Its strip never goes under the menu bar, where nobody could take it again.
    for (NSScreen *s in NSScreen.screens) if (NSPointInRect(at, s.frame)) to.y = MIN(to.y, NSMaxY(s.visibleFrame) - win.frame.size.height);
    [win setFrameOrigin:to];
}

// 1 to 9 when a key is that number with only Control held, or 0. It goes by the place of the key, for some keyboards
// have the numbers under Shift, and with Control the letters of the event are others. Those of the keypad count too.
static int control_number(NSEvent *e) {
    NSEventModifierFlags all = NSEventModifierFlagControl | NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagShift;
    if ((e.modifierFlags & all) != NSEventModifierFlagControl) return 0;
    static const uint8_t KEYS[2][9] = {{18, 19, 20, 21, 23, 22, 26, 28, 25}, {83, 84, 85, 86, 87, 88, 89, 91, 92}};
    for (int i = 0; i < 9; i++) if (e.keyCode == KEYS[0][i] || e.keyCode == KEYS[1][i]) return i + 1;
    return 0;
}

int32_t strays_track_clicks(uint64_t host) {
    @autoreleasepool {
        if (!g_monitors) g_monitors = [NSMutableDictionary dictionary];
        if (g_monitors[@(host)]) return 0;
        // Those of windows that are gone.
        for (NSNumber *old in g_monitors.allKeys) {
            if (strays_window(old.unsignedLongLongValue)) continue;
            [NSEvent removeMonitor:g_monitors[old]];
            [g_monitors removeObjectForKey:old];
        }
        if (!strays_window(host)) return -1;
        // macOS moves a window by its top strip before a control there sees the press, the size slider included.
        // So it never does that here, and a drag that starts on the empty part of the strip asks for the move.
        strays_window(host).movable = NO;
        g_monitors[@(host)] = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskRightMouseDown | NSEventMaskLeftMouseDown | NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp | NSEventMaskMouseMoved | NSEventMaskMagnify | NSEventMaskOtherMouseDown | NSEventMaskSwipe | NSEventMaskKeyDown
            handler:^NSEvent *(NSEvent *e) {
                NSWindow *win = strays_window(host);
                if (!win || e.window != win) return e;
                if (e.type == NSEventTypeLeftMouseUp) {
                    // The one that lets go off to the side is our own.
                    if (!g_carried || e.locationInWindow.x == -100) return e;
                    g_carried = NO;
                    return nil;
                }
                if (g_carried && e.type == NSEventTypeLeftMouseDragged) { move_to(win, on_screen(e)); return nil; }
                if (e.type == NSEventTypeLeftMouseDown || e.type == NSEventTypeMouseMoved) g_carried = NO;
                // Over a native view the canvas hears nothing of the mouse, and a floating sidebar would stay.
                if (e.type == NSEventTypeMouseMoved) {
                    static BOOL over;
                    BOOL now = strays_over_native(win, e.locationInWindow);
                    if (now && !over) strays_post(STRAYS_EV_NEAR, 0, 0, nil);
                    over = now;
                    return e;
                }
                if (strays_menu_eats(e)) { g_may_drag = g_on_strip = NO; return nil; }
                if (e.type == NSEventTypeKeyDown) {
                    int n = control_number(e);
                    if (!n) return e;
                    if (!e.ARepeat) strays_post(STRAYS_EV_NUMBER, host, (uint64_t)n, nil);
                    return nil;
                }
                NSPoint p = e.locationInWindow;
                // The side buttons count over everything. Some drivers send a swipe instead of the button.
                if (e.type == NSEventTypeOtherMouseDown || e.type == NSEventTypeSwipe) {
                    BOOL swipe = e.type == NSEventTypeSwipe;
                    if (swipe ? e.deltaX == 0 : e.buttonNumber != 3 && e.buttonNumber != 4) return e;
                    BOOL forward = swipe ? e.deltaX < 0 : e.buttonNumber == 4;
                    strays_post(STRAYS_EV_SIDE, host, place(win, p), forward ? [NSData dataWithBytes:"1" length:1] : nil);
                    return nil;
                }
                if (e.type == NSEventTypeMagnify) {
                    if (strays_over_native(win, p)) return e;
                    NSString *by = [NSString stringWithFormat:@"%lld", llround((1 + e.magnification) * 65536)];
                    strays_post(STRAYS_EV_PINCH, host, place(win, p), [by dataUsingEncoding:NSUTF8StringEncoding]);
                    return e;
                }
                if (e.type == NSEventTypeLeftMouseDragged) {
                    if (g_on_strip && hypot(p.x - g_down.x, p.y - g_down.y) >= 3) {
                        g_on_strip = NO;
                        // macOS keeps the release to itself, so whatever was pressed is let go off to the side.
                        [NSApp postEvent:[NSEvent mouseEventWithType:NSEventTypeLeftMouseUp location:NSMakePoint(-100, -100) modifierFlags:0
                            timestamp:e.timestamp windowNumber:win.windowNumber context:nil eventNumber:0 clickCount:1 pressure:0] atStart:NO];
                        if (fills_part(win)) {
                            g_carried = YES;
                            g_move_from = on_screen(e);
                            g_move_origin = win.frame.origin;
                            return nil;
                        }
                        NSSize size = win.frame.size;
                        win.movable = YES;
                        [win performWindowDragWithEvent:e];
                        lock_when_released(win, size, NO);
                        return nil;
                    }
                    if (!g_may_drag || hypot(p.x - g_down.x, p.y - g_down.y) < 5) return e;
                    g_may_drag = NO;
                    strays_post(STRAYS_EV_DRAG, host, place(win, g_down), nil);
                    return e;
                }
                g_may_drag = g_on_strip = NO;
                double y = win.contentView.bounds.size.height - p.y;
                if (p.x < 0 || y < 0 || strays_over_native(win, p)) return e;
                if (e.type == NSEventTypeLeftMouseDown && !(e.modifierFlags & NSEventModifierFlagControl)) {
                    g_down = p;
                    BOOL main = strays_bar_shown(win);
                    NSPoint at = NSMakePoint(p.x, y);
                    g_on_strip = y < STRIP_H && !(main && is_own(at));
                    // A locked window ignores the double-click too. The viewer has buttons there, so not in it.
                    if (g_on_strip && e.clickCount == 2 && strays_bar_shown(win) && p.x > 80) {
                        g_on_strip = NO;
                        NSString *act = [NSUserDefaults.standardUserDefaults stringForKey:@"AppleActionOnDoubleClick"];
                        if ([act isEqualToString:@"Minimize"]) [win performMiniaturize:nil];
                        else if (![act isEqualToString:@"None"]) [win performZoom:nil];
                        return nil;
                    }
                    g_may_drag = !g_on_strip && (!main || !g_place_count || NSPointInRect(at, g_places[0]));
                    return e;
                }
                strays_post(STRAYS_EV_RIGHT_CLICK, host, place(win, p), e.type == NSEventTypeLeftMouseDown ? [NSData dataWithBytes:"c" length:1] : nil);
                return nil;
            }];
        return 0;
    }
}

@interface StraysDragSource : NSObject <NSDraggingSource>
@end
@implementation StraysDragSource
- (NSDragOperation)draggingSession:(NSDraggingSession *)s sourceOperationMaskForDraggingContext:(NSDraggingContext)c {
    // Link too: Transporter takes nothing without it. Never Move, so no other app takes a file away.
    NSDragOperation out = NSDragOperationCopy | NSDragOperationGeneric | NSDragOperationLink;
    return c == NSDraggingContextWithinApplication ? out | NSDragOperationMove : out;
}
@end

// Lies over the whole window, invisible to the mouse, and lights up the row that files are held over.
// It works by itself because the app's own loop stands still while macOS runs a drag.
// What a folder is for people: an app or a library of photos is one file.
static BOOL is_folder(NSURL *u) {
    NSNumber *dir = nil, *pack = nil;
    [u getResourceValue:&dir forKey:NSURLIsDirectoryKey error:NULL];
    [u getResourceValue:&pack forKey:NSURLIsPackageKey error:NULL];
    return dir.boolValue && !pack.boolValue;
}
static NSArray<NSURL *> *dropped_files(id<NSDraggingInfo> info) {
    return [info.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}];
}
static void keep_access(NSURL *url);

@interface StraysDrop : NSView
@property NSArray<NSValue *> *rows;
@property NSUInteger plain;  // the rows after these only take folders
@property NSArray<NSString *> *spots;  // the folders of the other places, and nine numbers for each
@property NSData *spans;
@property NSArray<NSString *> *held;  // the paths in the hand
@property BOOL folders;      // nothing but folders is held
@property NSInteger hot;     // a row, or after them one of the other places
@property BOOL close;        // to the edge at the left, or over the sidebar
@end
@implementation StraysDrop
- (BOOL)isFlipped { return YES; }
- (NSView *)hitTest:(NSPoint)p { return nil; }
- (void)light:(NSInteger)i {
    if (i == self.hot) return;
    self.hot = i;
    self.needsDisplay = YES;
}
// A floating sidebar comes for what is dropped on it too.
- (void)near:(BOOL)on {
    if (on == self.close) return;
    self.close = on;
    strays_post(STRAYS_EV_NEAR, on, 0, nil);
}
- (const float *)span:(NSUInteger)i { return (const float *)self.spans.bytes + i * 9; }
// A folder does not go into itself, and nothing moves to where it is.
- (BOOL)goes:(NSString *)to copy:(BOOL)copy {
    BOOL any = NO;
    for (NSString *p in self.held) {
        if ([to isEqualToString:p] || [to hasPrefix:[p stringByAppendingString:@"/"]]) return NO;
        if (copy || ![p.stringByDeletingLastPathComponent isEqualToString:to]) any = YES;
    }
    return any;
}
- (NSDragOperation)look:(id<NSDraggingInfo>)info {
    NSPoint p = [self convertPoint:info.draggingLocation fromView:nil];
    [self near:p.x <= (self.close ? 232 : 8)];
    // Option leaves only Copy, as do apps that keep their files.
    NSDragOperation can = info.draggingSourceOperationMask;
    NSDragOperation op = can & NSDragOperationMove ? NSDragOperationMove : can & NSDragOperationCopy ? NSDragOperationCopy : can & NSDragOperationGeneric;
    BOOL copy = op == NSDragOperationCopy;
    NSInteger at = -1;
    for (NSUInteger i = 0; i < (self.folders ? self.rows.count : MIN(self.plain, self.rows.count)); i++) if (NSPointInRect(p, self.rows[i].rectValue)) { at = (NSInteger)i; break; }
    // The Trash, the last that takes files, gets no copies.
    if (copy && at >= 0 && at + 1 == (NSInteger)self.plain) { if (can & NSDragOperationGeneric) op = NSDragOperationGeneric; else op = NSDragOperationNone; }
    if (at < 0) for (NSUInteger i = 0; i < self.spots.count; i++) {
        const float *s = [self span:i];
        if (!NSPointInRect(p, NSMakeRect(s[0], s[1], s[2], s[3]))) continue;
        if (!((uint32_t)s[8] & 2 && info.draggingSource) && [self goes:self.spots[i] copy:copy]) at = (NSInteger)(self.rows.count + i);
        break;
    }
    if (op == NSDragOperationNone) at = -1;
    [self light:at];
    return at < 0 ? NSDragOperationNone : op;
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)info {
    NSArray<NSURL *> *held = dropped_files(info);
    self.held = [held valueForKey:@"path"];
    self.folders = held.count > 0;
    for (NSURL *u in held) if (!is_folder(u)) { self.folders = NO; break; }
    return [self look:info];
}
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)info { return [self look:info]; }
- (void)draggingExited:(id<NSDraggingInfo>)info { [self light:-1]; [self near:NO]; }
- (void)draggingEnded:(id<NSDraggingInfo>)info { [self light:-1]; [self near:NO]; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)info {
    NSDragOperation op = [self look:info];
    if (op == NSDragOperationNone) return NO;
    NSArray<NSURL *> *files = dropped_files(info);
    BOOL dirs = NO;
    for (NSURL *u in files) if (is_folder(u)) { dirs = YES; break; }
    uint64_t how = (dirs ? STRAYS_DROP_DIRS : 0) | (op == NSDragOperationCopy ? STRAYS_DROP_COPY : 0);
    NSString *all = [[files valueForKey:@"path"] componentsJoinedByString:@"\0"];
    if (!all.length) return NO;
    NSInteger spot = self.hot - (NSInteger)self.rows.count;
    if (spot >= 0) {
        if (!dirs && (uint32_t)[self span:(NSUInteger)spot][8] & 4) how |= STRAYS_DROP_OPENS;
        strays_post(STRAYS_EV_DROP_IN, how, 0, [[@[self.spots[(NSUInteger)spot], all] componentsJoinedByString:@"\0"] dataUsingEncoding:NSUTF8StringEncoding]);
        return YES;
    }
    // One that stays in the sidebar has to open the next time too.
    if (self.hot >= (NSInteger)self.plain) for (NSURL *u in files) keep_access(u);
    strays_post(STRAYS_EV_DROP, (uint64_t)self.hot, how, [all dataUsingEncoding:NSUTF8StringEncoding]);
    return YES;
}
- (void)drawRect:(NSRect)dirty {
    NSInteger spot = self.hot - (NSInteger)self.rows.count;
    if (self.hot < 0 || spot >= (NSInteger)self.spots.count) return;
    NSRect at;
    BOOL line;
    if (spot >= 0) {
        const float *s = [self span:(NSUInteger)spot];
        at = NSMakeRect(s[4], s[5], s[6], s[7]);
        line = ((uint32_t)s[8] & 1) != 0;
    } else {
        at = self.rows[(NSUInteger)self.hot].rectValue;
        // The whole list is last, and gets a line around it: filled it would hide the names.
        line = (NSUInteger)self.hot >= self.plain && (NSUInteger)self.hot + 1 == self.rows.count;
    }
    if (line) {
        NSBezierPath *around = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(at, 2, 2) xRadius:8 yRadius:8];
        around.lineWidth = 2;
        [NSColor.systemBlueColor setStroke];
        [around stroke];
        return;
    }
    [[NSColor.systemBlueColor colorWithAlphaComponent:spot >= 0 ? 0.3 : 0.45] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:at xRadius:8 yRadius:8] fill];
}
@end

static StraysDrop *g_drop;
static StraysDrop *drop_on(uint64_t host) {
    NSView *root = strays_window(host).contentView;
    if (!root) return nil;
    if (!g_drop) {
        g_drop = [[StraysDrop alloc] initWithFrame:root.bounds];
        g_drop.hot = -1;
        g_drop.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        [g_drop registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
    }
    if (g_drop.superview != root) { g_drop.frame = root.bounds; [root addSubview:g_drop]; }
    return g_drop;
}
void strays_drop_front(void) {
    NSView *root = g_drop.superview;
    if (root && root.subviews.lastObject != g_drop) [root addSubview:g_drop positioned:NSWindowAbove relativeTo:nil];
}

void strays_drop_rows(uint64_t host, const float *spans, uint64_t len, uint64_t plain) {
    @autoreleasepool {
        StraysDrop *drop = drop_on(host);
        NSMutableArray *rows = [NSMutableArray array];
        for (uint64_t i = 0; i + 3 < len; i += 4) [rows addObject:[NSValue valueWithRect:NSMakeRect(spans[i], spans[i + 1], spans[i + 2], spans[i + 3])]];
        // What lights up is counted from the first row.
        if (rows.count != drop.rows.count) [drop light:-1];
        drop.rows = rows;
        drop.plain = plain;
    }
}

void strays_drop_places(uint64_t host, const float *spans, uint64_t len, const uint8_t *folders, uint64_t folders_len) {
    @autoreleasepool {
        StraysDrop *drop = drop_on(host);
        NSArray<NSString *> *to = len ? strays_list(folders, folders_len) : @[];
        if (to.count * 9 != len) to = @[];
        if (drop.hot >= (NSInteger)drop.rows.count) [drop light:-1];
        drop.spans = [NSData dataWithBytes:spans length:len * sizeof *spans];
        drop.spots = to;
        strays_drop_front();
    }
}

int32_t strays_confirm(const uint8_t *title, uint64_t title_len, const uint8_t *info, uint64_t info_len,
                       const uint8_t *ok, uint64_t ok_len, const uint8_t *cancel, uint64_t cancel_len) {
    @autoreleasepool {
        NSAlert *a = [NSAlert new];
        a.alertStyle = NSAlertStyleWarning;
        a.messageText = strays_text(title, title_len);
        a.informativeText = strays_text(info, info_len);
        [a addButtonWithTitle:strays_text(ok, ok_len)].hasDestructiveAction = YES;
        [a addButtonWithTitle:strays_text(cancel, cancel_len)].keyEquivalent = @"\033";
        return [a runModal] == NSAlertFirstButtonReturn;
    }
}

int32_t strays_choose(const uint8_t *title, uint64_t title_len, const uint8_t *info, uint64_t info_len, const uint8_t *names, uint64_t names_len) {
    @autoreleasepool {
        NSAlert *a = [NSAlert new];
        a.alertStyle = NSAlertStyleWarning;
        a.messageText = strays_text(title, title_len);
        a.informativeText = strays_text(info, info_len);
        NSArray<NSString *> *all = [strays_text(names, names_len) componentsSeparatedByString:@"\0"];
        for (NSString *name in all) {
            NSButton *b = [a addButtonWithTitle:name];
            if (name == all.lastObject) b.keyEquivalent = @"\033";
        }
        return (int32_t)([a runModal] - NSAlertFirstButtonReturn) + 1;
    }
}

// While its text is being typed, a field keeps Escape and Return to itself, and the buttons never hear of them.
@interface StraysNameField : NSTextField <NSTextFieldDelegate>
@end
@implementation StraysNameField
- (BOOL)control:(NSControl *)c textView:(NSTextView *)t doCommandBySelector:(SEL)sel {
    if (sel == @selector(cancelOperation:)) [NSApp stopModalWithCode:NSAlertSecondButtonReturn];
    else if (sel == @selector(insertNewline:)) [NSApp stopModalWithCode:NSAlertFirstButtonReturn];
    else return NO;
    return YES;
}
@end

uint64_t strays_ask_name(const uint8_t *title, uint64_t title_len, const uint8_t *info, uint64_t info_len, const uint8_t *value, uint64_t value_len,
                         const uint8_t *ok, uint64_t ok_len, const uint8_t *cancel, uint64_t cancel_len, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSAlert *a = [NSAlert new];
        a.messageText = strays_text(title, title_len);
        a.informativeText = strays_text(info, info_len);
        [a addButtonWithTitle:strays_text(ok, ok_len)];
        [a addButtonWithTitle:strays_text(cancel, cancel_len)].keyEquivalent = @"\033";
        StraysNameField *name = [[StraysNameField alloc] initWithFrame:NSMakeRect(0, 0, 230, 24)];
        name.delegate = name;
        name.stringValue = strays_text(value, value_len);
        a.accessoryView = name;
        [a layout];
        a.window.initialFirstResponder = name;  // with its text selected, ready to type over
        NSModalResponse did = [a runModal];
        [a.window orderOut:nil];
        return did == NSAlertFirstButtonReturn ? give(name.stringValue, out, cap) : 0;
    }
}

void strays_drag_places(const float *spans, uint64_t len) {
    g_place_count = MIN(len / 4, sizeof g_places / sizeof *g_places);
    for (uint64_t i = 0; i < g_place_count; i++) g_places[i] = NSMakeRect(spans[i * 4], spans[i * 4 + 1], spans[i * 4 + 2], spans[i * 4 + 3]);
}

int32_t strays_drag(uint64_t host, const uint8_t *paths, uint64_t len) {
    @autoreleasepool {
        static StraysDragSource *source;
        if (!source) source = [StraysDragSource new];
        NSWindow *win = host ? strays_window(host) : strays_shelf_window();
        NSEvent *now = NSApp.currentEvent;
        if (!win || !(NSEvent.pressedMouseButtons & 1)) return -1;
        NSPoint at = win.mouseLocationOutsideOfEventStream;
        NSEvent *e = now.type == NSEventTypeLeftMouseDragged || now.type == NSEventTypeLeftMouseDown ? now
            : [NSEvent mouseEventWithType:NSEventTypeLeftMouseDragged location:at modifierFlags:0
                timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:win.windowNumber context:nil
                eventNumber:0 clickCount:1 pressure:1];
        NSMutableArray *items = [NSMutableArray array];
        for (NSURL *u in urls(paths, len)) {
            if (access(u.fileSystemRepresentation, F_OK)) continue;  // a row can be of a file that is gone
            NSDraggingItem *it = [[NSDraggingItem alloc] initWithPasteboardWriter:u];
            NSImage *icon = [NSWorkspace.sharedWorkspace iconForFile:u.path];
            double off = 4.0 * MIN(items.count, 4u);
            [it setDraggingFrame:NSMakeRect(at.x - 32 + off, at.y - 32 - off, 64, 64) contents:icon];
            [items addObject:it];
        }
        if (!items.count) return -1;
        [win.contentView beginDraggingSessionWithItems:items event:e source:source];
        return 0;
    }
}

static NSString *real_home(void);
static atomic_int g_moving;  // files being moved right now

// ---- App life cycle -----------------------------------------------------------------------

// `ui` turns Quit into a request to close every window, which only hides ours. Quitting is safe at any
// moment: settings are saved as they change, and the next launch replays what the library missed.
@interface StraysAppDelegate : NSObject <NSApplicationDelegate>
@property id<NSApplicationDelegate> host;
@end
@implementation StraysAppDelegate
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)app {
    if (!strays_tty_leave()) return NSTerminateCancel;
    if (!atomic_load(&g_moving)) return NSTerminateNow;
    // A file is on its way to another disk: leave once it has arrived whole.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        while (atomic_load(&g_moving)) usleep(20000);
        CFRunLoopPerformBlock(CFRunLoopGetMain(), (__bridge CFArrayRef)@[NSModalPanelRunLoopMode, NSDefaultRunLoopMode], ^{
            [NSApp replyToApplicationShouldTerminate:YES];
        });
        CFRunLoopWakeUp(CFRunLoopGetMain());
    });
    return NSTerminateLater;
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    strays_post(STRAYS_EV_REOPEN, 0, 0, nil);
    return YES;
}
- (BOOL)respondsToSelector:(SEL)sel { return [super respondsToSelector:sel] || [self.host respondsToSelector:sel]; }
- (id)forwardingTargetForSelector:(SEL)sel { return self.host; }
@end

@interface StraysLogin : NSObject <NSMenuItemValidation>
@end
@implementation StraysLogin
- (BOOL)validateMenuItem:(NSMenuItem *)item {
    item.state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    return YES;
}
- (void)toggle:(NSMenuItem *)item {
    SMAppService *app = SMAppService.mainAppService;
    if (app.status == SMAppServiceStatusEnabled) {
        [app unregisterAndReturnError:NULL];
    } else if (![app registerAndReturnError:NULL] || app.status == SMAppServiceStatusRequiresApproval) {
        // macOS or the person turned it off before: only System Settings can turn it on again.
        [SMAppService openSystemSettingsLoginItems];
    }
}
@end

void strays_login_item(const uint8_t *title, uint64_t len) {
    @autoreleasepool {
        static StraysLogin *login;
        NSMenu *menu = NSApp.mainMenu.itemArray.firstObject.submenu;
        if (login || !menu) return;
        login = [StraysLogin new];
        NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:strays_text(title, len) action:@selector(toggle:) keyEquivalent:@""];
        it.target = login;
        NSInteger at = menu.numberOfItems > 1 ? 1 : menu.numberOfItems;
        [menu insertItem:it atIndex:at];
        [menu insertItem:NSMenuItem.separatorItem atIndex:at];
    }
}

// The kinds of file Preview opens.
static NSArray<UTType *> *preview_types(void) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *id in @[@"com.adobe.pdf", @"public.png", @"public.jpeg", @"public.heic", @"public.heif", @"public.tiff",
                           @"com.compuserve.gif", @"org.webmproject.webp", @"com.microsoft.bmp", @"public.avif", @"public.jpeg-xl"]) {
        UTType *t = [UTType typeWithIdentifier:id];
        if (t) [out addObject:t];
    }
    return out;
}

@interface StraysOpener : NSObject <NSMenuItemValidation>
@end
@implementation StraysOpener
- (BOOL)isOurs {
    for (UTType *t in @[UTTypePDF, UTTypePNG, UTTypeJPEG]) {
        NSURL *app = [NSWorkspace.sharedWorkspace URLForApplicationToOpenContentType:t];
        if (![[NSBundle bundleWithURL:app].bundleIdentifier isEqualToString:NSBundle.mainBundle.bundleIdentifier]) return NO;
    }
    return YES;
}
- (BOOL)validateMenuItem:(NSMenuItem *)item {
    item.state = self.isOurs ? NSControlStateValueOn : NSControlStateValueOff;
    return NSBundle.mainBundle.bundleIdentifier != nil;
}
// Choosing it again gives the files back to Preview.
- (void)toggle:(NSMenuItem *)item {
    NSURL *app = self.isOurs ? [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:@"com.apple.Preview"] : NSBundle.mainBundle.bundleURL;
    if (!app) return;
    __block BOOL told = NO;
    for (UTType *t in preview_types()) {
        [NSWorkspace.sharedWorkspace setDefaultApplicationAtURL:app toOpenContentType:t completionHandler:^(NSError *e) {
            if (!e || e.code == NSUserCancelledError) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (told) return;
                told = YES;
                strays_post(STRAYS_EV_NOT_DEFAULT, 0, 0, nil);
            });
        }];
    }
}
@end

void strays_opener_item(const uint8_t *title, uint64_t len) {
    @autoreleasepool {
        static StraysOpener *opener;
        NSMenu *menu = NSApp.mainMenu.itemArray.firstObject.submenu;
        if (opener || !menu) return;
        opener = [StraysOpener new];
        NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:strays_text(title, len) action:@selector(toggle:) keyEquivalent:@""];
        it.target = opener;
        [menu insertItem:it atIndex:MIN(2, menu.numberOfItems)];
    }
}

// How much room the screen has for a window.
void strays_screen(float *w, float *h) {
    NSRect r = NSScreen.mainScreen.visibleFrame;
    *w = (float)r.size.width; *h = (float)r.size.height;
}

void strays_own_app(void) {
    @autoreleasepool {
        static StraysAppDelegate *own;
        if (own || !NSApp) return;
        own = [StraysAppDelegate new];
        own.host = NSApp.delegate;
        NSApp.delegate = own;
        for (NSMenuItem *it in NSApp.mainMenu.itemArray.firstObject.submenu.itemArray) {
            if ([it.keyEquivalent isEqualToString:@"q"]) { it.target = NSApp; it.action = @selector(terminate:); }
        }
    }
}

void strays_activate(void) { [NSApp activateIgnoringOtherApps:YES]; }

// ---- Actions ------------------------------------------------------------------------------

int32_t strays_open(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSWorkspace *ws = NSWorkspace.sharedWorkspace;
        NSURL *file = [NSURL fileURLWithPath:strays_text(path, len)], *own = NSBundle.mainBundle.bundleURL;
        if (![[ws URLForApplicationToOpenURL:file].path isEqualToString:own.path]) return [ws openURL:file] ? 0 : -1;
        // Strays is the default for this kind of file, so another app is meant.
        for (NSURL *app in [ws URLsForApplicationsToOpenURL:file]) {
            if ([[NSBundle bundleWithURL:app].bundleIdentifier hasPrefix:@"sh.hyppe.strays"]) continue;
            [ws openURLs:@[file] withApplicationAtURL:app configuration:NSWorkspaceOpenConfiguration.configuration completionHandler:nil];
            return 0;
        }
        return -1;
    }
}

static NSString *app_name(NSURL *app) { return [NSFileManager.defaultManager displayNameAtPath:app.path].stringByDeletingPathExtension; }

static NSArray<NSURL *> *folder_openers(NSString *path) {
    NSMutableArray *out = [NSMutableArray array];
    // These say they open folders, but they pack them, import them, or are this app.
    NSArray *no = @[@"com.apple.archiveutility", @"com.apple.ibooksx"];
    for (NSURL *app in [NSWorkspace.sharedWorkspace URLsForApplicationsToOpenURL:[NSURL fileURLWithPath:path isDirectory:YES]]) {
        NSString *ident = [NSBundle bundleWithURL:app].bundleIdentifier.lowercaseString ?: @"";
        if (![no containsObject:ident] && ![app_name(app) isEqualToString:@"Strays"]) [out addObject:app];
    }
    return out;
}

uint64_t strays_folder_apps(const uint8_t *path, uint64_t len, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSMutableOrderedSet *names = [NSMutableOrderedSet orderedSet];
        for (NSURL *app in folder_openers(strays_text(path, len))) [names addObject:app_name(app)];
        [names sortUsingComparator:^(NSString *a, NSString *b) { return [a localizedStandardCompare:b]; }];
        NSData *all = [[names.array componentsJoinedByString:@"\0"] dataUsingEncoding:NSUTF8StringEncoding];
        if (all.length > cap) return 0;
        memcpy(out, all.bytes, all.length);
        return all.length;
    }
}

int32_t strays_open_in(const uint8_t *paths, uint64_t len, const uint8_t *app, uint64_t app_len) {
    @autoreleasepool {
        NSWorkspace *ws = NSWorkspace.sharedWorkspace;
        NSArray<NSURL *> *items = urls(paths, len);
        NSString *want = strays_text(app, app_len);
        NSURL *found = nil;
        // By the name people see, or by that of the file, which is the same in every language.
        for (NSURL *a in folder_openers(NSHomeDirectory())) {
            if ([app_name(a) localizedCaseInsensitiveCompare:want] && [a.lastPathComponent.stringByDeletingPathExtension caseInsensitiveCompare:want]) continue;
            found = a;
            break;
        }
        if (!found) found = [ws URLForApplicationWithBundleIdentifier:want];
        if (!found || !items.count) return -1;
        [ws openURLs:items withApplicationAtURL:found configuration:NSWorkspaceOpenConfiguration.configuration completionHandler:^(NSRunningApplication *a, NSError *e) {
            if (e) NSLog(@"Strays: could not open in %@: %@", found.lastPathComponent, e);
        }];
        return 0;
    }
}

// Finder's own Trash window. Without access to the folder macOS still shows it.
int32_t strays_open_trash(void) {
    @autoreleasepool {
        NSURL *trash = [[NSURL fileURLWithPath:real_home()] URLByAppendingPathComponent:@".Trash"];
        return [NSWorkspace.sharedWorkspace openURL:trash] ? 0 : -1;
    }
}

int32_t strays_open_folder(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSWorkspace *ws = NSWorkspace.sharedWorkspace;
        NSString *at = strays_text(path, len);
        BOOL dir = NO;
        if (![NSFileManager.defaultManager fileExistsAtPath:at isDirectory:&dir] || !dir || [ws isFilePackageAtPath:at]) return 0;
        // Not openURL: Strays opens folders too, and may be the app chosen for them.
        return [ws selectFile:nil inFileViewerRootedAtPath:at] ? 1 : 0;
    }
}

int32_t strays_open_url(const uint8_t *url, uint64_t len) {
    @autoreleasepool {
        NSURL *u = [NSURL URLWithString:strays_text(url, len)];
        return u && [NSWorkspace.sharedWorkspace openURL:u] ? 0 : -1;
    }
}

int32_t strays_airdrop(const uint8_t *paths, uint64_t len) {
    @autoreleasepool {
        NSArray *items = urls(paths, len);
        NSSharingService *s = [NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
        if (!s || ![s canPerformWithItems:items]) return -1;
        [NSApp activateIgnoringOtherApps:YES];  // the recipient picker needs the app in front
        [s performWithItems:items];
        return 0;
    }
}

static int32_t move_whole(NSString *a, NSString *b) {
    if (renamex_np(a.fileSystemRepresentation, b.fileSystemRepresentation, RENAME_EXCL) == 0) return 0;
    if (errno == EEXIST) return 1;
    if (errno != EXDEV && errno != ENOTSUP) return -1;
    // Another disk, or one that cannot promise not to overwrite: copy, then remove.
    NSError *e = nil;
    if ([NSFileManager.defaultManager moveItemAtPath:a toPath:b error:&e]) return 0;
    return e.code == NSFileWriteFileExistsError ? 1 : -1;
}

int32_t strays_move(const uint8_t *from, uint64_t from_len, const uint8_t *to, uint64_t to_len) {
    @autoreleasepool {
        NSString *a = strays_text(from, from_len), *b = strays_text(to, to_len);
        if (!a.length || !b.length) return -1;
        atomic_fetch_add(&g_moving, 1);
        int32_t did = move_whole(a, b);
        atomic_fetch_sub(&g_moving, 1);
        return did;
    }
}

// It is copied beside its place, under a name that nothing shows, and gets its own once it is whole.
static int32_t copy_whole(NSString *a, NSString *b) {
    struct stat st;
    if (lstat(b.fileSystemRepresentation, &st) == 0) return 1;
    NSString *part = [b.stringByDeletingLastPathComponent stringByAppendingPathComponent:[@".strays-copy-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    NSFileManager *fm = [NSFileManager new];
    int32_t did = [fm copyItemAtPath:a toPath:part error:NULL] ? move_whole(part, b) : -1;
    if (did != 0) [fm removeItemAtPath:part error:NULL];
    return did;
}

int32_t strays_copy(const uint8_t *from, uint64_t from_len, const uint8_t *to, uint64_t to_len) {
    @autoreleasepool {
        NSString *a = strays_text(from, from_len), *b = strays_text(to, to_len);
        if (!a.length || !b.length) return -1;
        atomic_fetch_add(&g_moving, 1);
        int32_t did = copy_whole(a, b);
        atomic_fetch_sub(&g_moving, 1);
        return did;
    }
}

int32_t strays_make_file(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSString *p = strays_text(path, len);
        if (!p.length) return -1;
        int fd = open(p.fileSystemRepresentation, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0644);
        if (fd < 0) return errno == EEXIST ? 1 : -1;
        close(fd);
        return 0;
    }
}

int32_t strays_make_folder(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSString *p = strays_text(path, len);
        if (!p.length) return -1;
        if (mkdir(p.fileSystemRepresentation, 0755) == 0) return 0;
        return errno == EEXIST ? 1 : -1;
    }
}

// Finder leaves a .DS_Store in folders it showed. With that gone, rmdir refuses anything that is not empty.
int32_t strays_drop_folder(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSString *p = strays_text(path, len);
        if (!p.length) return -1;
        NSArray *left = [NSFileManager.defaultManager contentsOfDirectoryAtPath:p error:NULL];
        if (left.count == 1 && [left[0] isEqualToString:@".DS_Store"]) unlink([p stringByAppendingPathComponent:left[0]].fileSystemRepresentation);
        return rmdir(p.fileSystemRepresentation) == 0 ? 0 : -1;
    }
}

// A link goes by itself, and never what it points to.
int32_t strays_erase(const uint8_t *path, uint64_t len, uint32_t folders) {
    @autoreleasepool {
        NSString *p = strays_text(path, len);
        struct stat st;
        if (!p.length || lstat(p.fileSystemRepresentation, &st) != 0) return -1;
        if (!S_ISDIR(st.st_mode)) return unlink(p.fileSystemRepresentation) == 0 ? 0 : -1;
        if (!folders) return -1;
        NSFileManager *fm = [NSFileManager new];
        if ([fm removeItemAtPath:p error:NULL]) return 0;
        // Some tools leave folders that cannot be written to, and then nothing in them can go.
        chmod(p.fileSystemRepresentation, st.st_mode | S_IRWXU);
        for (NSString *inside in [fm enumeratorAtPath:p]) {
            const char *at = [p stringByAppendingPathComponent:inside].fileSystemRepresentation;
            if (lstat(at, &st) == 0 && S_ISDIR(st.st_mode)) chmod(at, st.st_mode | S_IRWXU);
        }
        return [fm removeItemAtPath:p error:NULL] ? 0 : -1;
    }
}

uint64_t strays_trash(const uint8_t *path, uint64_t len, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSURL *to = nil;
        NSURL *from = [NSURL fileURLWithPath:strays_text(path, len)];
        if (![NSFileManager.defaultManager trashItemAtURL:from resultingItemURL:&to error:NULL]) return 0;
        return give(to.path ?: @"", out, cap);
    }
}

// ---- Folders and access -------------------------------------------------------------------

static NSString *const kGrants = @"folderBookmarks";
static NSMutableDictionary<NSString *, NSURL *> *g_grants;

static NSString *real_home(void) {
    struct passwd *pw = getpwuid(getuid());
    return pw && pw->pw_dir ? @(pw->pw_dir) : NSHomeDirectory();
}

uint64_t strays_resources(uint8_t *out, uint64_t cap) { @autoreleasepool { return give(NSBundle.mainBundle.resourcePath, out, cap); } }

uint64_t strays_home(uint8_t *out, uint64_t cap) { @autoreleasepool { return give(real_home(), out, cap); } }

uint64_t strays_support(uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSString *base = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
        NSString *dir = [base stringByAppendingPathComponent:NSBundle.mainBundle.bundleIdentifier ?: @"sh.hyppe.strays.blood.dev"];
        [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        return give(dir, out, cap);
    }
}

// Any thread: makes the wake descriptor readable without queueing an event.
void strays_wake(void) {
    uint8_t one = 1;
    (void)!write(g_pipe[1], &one, 1);
}

uint32_t strays_sandboxed(void) { return getenv("APP_SANDBOX_CONTAINER_ID") != NULL; }

// Reads the folder. The first try can make macOS show its privacy prompt.
int32_t strays_can_read(const uint8_t *path, uint64_t len) {
    @autoreleasepool { return [NSFileManager.defaultManager contentsOfDirectoryAtPath:strays_text(path, len) error:NULL] ? 1 : 0; }
}

static void remember(NSURL *url) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    NSData *mark = [url bookmarkDataWithOptions:strays_sandboxed() ? NSURLBookmarkCreationWithSecurityScope : 0
                 includingResourceValuesForKeys:nil relativeToURL:nil error:NULL];
    if (!mark) return;
    NSMutableDictionary *all = [([d dictionaryForKey:kGrants] ?: @{}) mutableCopy];
    all[url.path] = mark;
    [d setObject:all forKey:kGrants];
}

static void keep_access(NSURL *url) {
    if (!g_grants) g_grants = [NSMutableDictionary dictionary];
    if (g_grants[url.path]) return;
    g_grants[url.path] = url;
    remember(url);
}

uint64_t strays_pick_folder(const uint8_t *dir, uint64_t dir_len, const uint8_t *message, uint64_t message_len,
                            const uint8_t *prompt, uint64_t prompt_len, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSOpenPanel *p = [NSOpenPanel openPanel];
        p.canChooseDirectories = YES;
        p.canChooseFiles = NO;
        p.canCreateDirectories = YES;
        p.directoryURL = [NSURL fileURLWithPath:strays_text(dir, dir_len)];
        p.message = strays_text(message, message_len);
        p.prompt = strays_text(prompt, prompt_len);
        if ([p runModal] != NSModalResponseOK || !p.URL) return 0;
        if (!g_grants) g_grants = [NSMutableDictionary dictionary];
        g_grants[p.URL.path] = p.URL;
        remember(p.URL);
        return give(p.URL.path, out, cap);
    }
}

int32_t strays_has_grant(const uint8_t *path, uint64_t len) { return g_grants[strays_text(path, len)] != nil; }

// Remembers a folder macOS let us into because someone opened it with Strays, for the next launch.
void strays_keep_access(const uint8_t *path, uint64_t len) {
    @autoreleasepool {
        NSString *p = strays_text(path, len);
        if (!g_grants) g_grants = [NSMutableDictionary dictionary];
        if (!p.length || g_grants[p] || access(p.fileSystemRepresentation, R_OK) != 0) return;
        g_grants[p] = [NSURL fileURLWithPath:p isDirectory:YES];
        remember(g_grants[p]);
    }
}

// Strays 1.3 had the same bundle ID, so its settings are here too. They are only read.
uint64_t strays_old_list(const uint8_t *key, uint64_t key_len, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSArray<NSString *> *all = [NSUserDefaults.standardUserDefaults stringArrayForKey:strays_text(key, key_len)];
        return all.count ? give([all componentsJoinedByString:@"\0"], out, cap) : 0;
    }
}

// The folders someone let 1.3 into, so they are not asked again.
static void adopt_access(void) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    if ([d dictionaryForKey:kGrants]) return;
    NSMutableArray<NSData *> *old = [NSMutableArray array];
    for (NSString *key in @[@"pinnedFolderBookmarks", @"grantedFolderBookmarks"])
        for (id mark in [d dictionaryForKey:key].allValues) if ([mark isKindOfClass:NSData.class]) [old addObject:mark];
    NSData *scanned = [d dataForKey:@"scanFolderBookmark"];
    if (scanned) [old addObject:scanned];
    for (NSData *mark in old) {
        BOOL stale = NO;
        NSURL *u = [NSURL URLByResolvingBookmarkData:mark options:strays_sandboxed() ? NSURLBookmarkResolutionWithSecurityScope : 0
            relativeToURL:nil bookmarkDataIsStale:&stale error:NULL];
        if (!u || g_grants[u.path] || ([u startAccessingSecurityScopedResource] == NO && strays_sandboxed())) continue;
        g_grants[u.path] = u;
        remember(u);
    }
}

uint64_t strays_restore_access(void) {
    @autoreleasepool {
        if (!g_grants) g_grants = [NSMutableDictionary dictionary];
        adopt_access();
        NSDictionary<NSString *, NSData *> *all = [NSUserDefaults.standardUserDefaults dictionaryForKey:kGrants];
        for (NSString *path in all) {
            if (g_grants[path]) continue;
            BOOL stale = NO;
            NSURL *u = [NSURL URLByResolvingBookmarkData:all[path]
                options:strays_sandboxed() ? NSURLBookmarkResolutionWithSecurityScope : 0
                relativeToURL:nil bookmarkDataIsStale:&stale error:NULL];
            if (!u || ([u startAccessingSecurityScopedResource] == NO && strays_sandboxed())) continue;
            g_grants[path] = u;
            if (stale) remember(u);
        }
        return g_grants.count;
    }
}

int64_t strays_now(void) { return (int64_t)((NSDate.date.timeIntervalSince1970) * 1e9); }

// Local time over the years: from second `*from` on, clocks were `*offset` seconds ahead of UTC. 0 = no more changes.
int32_t strays_zone(uint32_t i, int64_t *from, int64_t *offset) {
    @autoreleasepool {
        static NSMutableArray<NSDate *> *turns;
        NSTimeZone *z = NSTimeZone.localTimeZone;
        if (!turns) {
            turns = [NSMutableArray arrayWithObject:[NSDate dateWithTimeIntervalSince1970:0]];
            for (NSDate *d; turns.count < 400 && (d = [z nextDaylightSavingTimeTransitionAfterDate:turns.lastObject]);) {
                [turns addObject:d];
                if (d.timeIntervalSinceNow > 0) break;
            }
        }
        if (i >= turns.count) return 0;
        *from = (int64_t)turns[i].timeIntervalSince1970;
        *offset = [z secondsFromGMTForDate:[turns[i] dateByAddingTimeInterval:1]];
        return 1;
    }
}

uint64_t strays_mac_name(uint8_t *out, uint64_t cap) {
    @autoreleasepool { return give(NSHost.currentHost.localizedName ?: @"", out, cap); }
}

uint64_t strays_language(uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        NSString *first = NSLocale.preferredLanguages.firstObject ?: @"en";
        return give([first componentsSeparatedByString:@"-"].firstObject, out, cap);
    }
}

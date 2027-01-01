// Terminals: asks the helper outside the sandbox for one, and reads and writes it here. See helper/strays_terminal.m.
#if !__has_feature(objc_arc)
#error "strays_tty.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <unistd.h>
#include "strays_bridge.h"
#include "strays_inside.h"
#import "strays_terminal.h"

// Each open terminal by its descriptor. The helper answers on a thread of its own, so this is only touched under its lock.
@interface StraysTty : NSObject
@property int32_t pid;
@property BOOL command;  // one thing runs in it, not a shell that waits for the next
@end
@implementation StraysTty
@end
static NSMutableDictionary<NSNumber *, StraysTty *> *g_ttys;
static NSXPCConnection *g_line;
static NSArray<NSString *> *g_words;
static NSMutableDictionary<NSNumber *, void (^)(BOOL, NSString *)> *g_asked;  // under the same lock

static void tell_end(int32_t pid, int32_t status) { strays_post(STRAYS_EV_TTY_END, (uint64_t)pid, (uint32_t)status, nil); }

@interface StraysTtyOwner : NSObject <StraysTerminalOwner>
@end
@implementation StraysTtyOwner
- (void)ended:(int32_t)pid status:(int32_t)status { tell_end(pid, status); }
- (void)moved:(int32_t)pid to:(NSString *)dir { strays_post(STRAYS_EV_TTY_DIR, (uint64_t)pid, 0, [dir dataUsingEncoding:NSUTF8StringEncoding]); }
- (void)asked:(int32_t)pid word:(NSString *)word to:(NSString *)to line:(int64_t)line reply:(void (^)(BOOL, NSString *))reply {
    static uint64_t last;
    uint64_t no;
    @synchronized (g_ttys) {
        if (!g_asked) g_asked = [NSMutableDictionary dictionary];
        no = ++last;
        g_asked[@(no)] = [reply copy];
    }
    strays_post(STRAYS_EV_ASKED, no, (uint64_t)pid, [[NSString stringWithFormat:@"%@%C%@%C%lld", word, (unichar)0, to, (unichar)0, line] dataUsingEncoding:NSUTF8StringEncoding]);
}
@end

// The helper is gone, and with it whoever could say how these ended.
static void all_ended(void) {
    @synchronized (g_ttys) { for (StraysTty *t in g_ttys.allValues) tell_end(t.pid, -1); }
}

static NSString *helper_name(void) { return [NSBundle.mainBundle.bundleIdentifier stringByAppendingString:@".terminal"]; }

uint32_t strays_tty_there(void) {
    @autoreleasepool {
        if (!NSBundle.mainBundle.bundleIdentifier) return 0;
        NSString *at = [NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"Contents/XPCServices/StraysTerminal.xpc"];
        return [NSFileManager.defaultManager fileExistsAtPath:at];
    }
}

static id<StraysTerminal> helper(void (^failed)(NSError *e)) {
    if (!g_ttys) g_ttys = [NSMutableDictionary dictionary];
    if (!g_line) {
        g_line = [[NSXPCConnection alloc] initWithServiceName:helper_name()];
        g_line.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol:@protocol(StraysTerminal)];
        g_line.exportedInterface = [NSXPCInterface interfaceWithProtocol:@protocol(StraysTerminalOwner)];
        g_line.exportedObject = [StraysTtyOwner new];
        NSString *team = strays_same_team();
        if (team) [g_line setCodeSigningRequirement:team];
        // The next message starts it again.
        g_line.interruptionHandler = ^{ all_ended(); };
        g_line.invalidationHandler = ^{
            all_ended();
            dispatch_async(dispatch_get_main_queue(), ^{ g_line = nil; });
        };
        [g_line resume];
    }
    return [g_line remoteObjectProxyWithErrorHandler:failed];
}

static void add_text(NSMutableData *all, NSString *name, NSData *text) {
    // No JSON holds one, and here it separates them.
    if (memchr(text.bytes, 0, text.length)) text = [NSData data];
    if (all.length) [all appendBytes:"" length:1];
    [all appendData:[name dataUsingEncoding:NSUTF8StringEncoding]];
    [all appendBytes:"" length:1];
    [all appendData:text];
}
static NSData *bytes_of(NSString *s) { return [s ?: @"" dataUsingEncoding:NSUTF8StringEncoding]; }

static void ask_plugins(void) {
    [helper(^(NSError *e) { fprintf(stderr, "plugins: %s\n", e.localizedDescription.UTF8String); }) plugins:^(NSDictionary<NSString *, NSData *> *own, NSDictionary<NSString *, NSData *> *others, NSDictionary<NSString *, NSArray<NSString *> *> *facts) {
        NSMutableData *all = [NSMutableData data];
        for (NSString *name in [own.allKeys sortedArrayUsingSelector:@selector(compare:)]) add_text(all, [@"/" stringByAppendingString:name], own[name]);
        for (NSString *name in [others.allKeys sortedArrayUsingSelector:@selector(compare:)]) add_text(all, name, others[name]);
        for (NSString *name in [facts.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
            NSArray<NSString *> *f = facts[name];
            add_text(all, name, bytes_of(f[0]));
            add_text(all, f[1], bytes_of(f[2]));
        }
        strays_post(STRAYS_EV_PLUGINS, 0, 2 * (own.count + others.count), all);
    }];
}

void strays_plugins(void) {
    static BOOL asked;
    if (asked || !strays_tty_there()) return;
    asked = YES;
    ask_plugins();
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) { ask_plugins(); }];
}

void strays_plugins_ask(void) { if (strays_tty_there()) ask_plugins(); }

void strays_plugin_fetch(uint64_t no, const uint8_t *from, uint64_t from_len, uint32_t git) {
    @autoreleasepool {
        void (^came)(NSString *, NSData *, NSString *, NSString *, NSString *) = ^(NSString *waiting, NSData *text, NSString *print, NSString *commit, NSString *why) {
            NSMutableData *all = [NSMutableData dataWithData:bytes_of(waiting)];
            NSData *whole = text.length && memchr(text.bytes, 0, text.length) ? NSData.data : text;
            for (NSData *d in @[whole, bytes_of(print), bytes_of(commit), bytes_of(why)]) { [all appendBytes:"" length:1]; [all appendData:d]; }
            strays_post(STRAYS_EV_PLUGIN_CAME, no, 0, all);
        };
        if (!strays_tty_there()) { came(@"", NSData.data, @"", @"", @"no helper"); return; }
        [helper(^(NSError *e) { came(@"", NSData.data, @"", @"", e.localizedDescription); }) fetchPlugin:strays_text(from, from_len) git:git != 0 reply:came];
    }
}

static void done(NSString *why) { strays_post(STRAYS_EV_PLUGIN_DONE, 0, 0, why.length ? bytes_of(why) : nil); }

void strays_plugin_settle(const uint8_t *waiting, uint64_t waiting_len, const uint8_t *plugin, uint64_t plugin_len, const uint8_t *print, uint64_t print_len, uint32_t keep) {
    @autoreleasepool {
        [helper(^(NSError *e) { if (keep) done(e.localizedDescription); }) settlePlugin:strays_text(waiting, waiting_len) as:strays_text(plugin, plugin_len) ?: @"" print:strays_text(print, print_len) ?: @"" keep:keep != 0
            reply:^(NSString *why) { if (keep) done(why); }];
    }
}

void strays_plugin_drop(const uint8_t *plugin, uint64_t len) {
    @autoreleasepool { [helper(^(NSError *e) { done(e.localizedDescription); }) dropPlugin:strays_text(plugin, len) reply:^(NSString *why) { done(why); }]; }
}

void strays_plugin_show(const uint8_t *plugin, uint64_t len, uint32_t own, uint32_t log) {
    @autoreleasepool { [helper(^(NSError *e) {}) showPlugin:strays_text(plugin, len) own:own != 0 log:log != 0]; }
}

void strays_tty_open(uint64_t no, const uint8_t *dir, uint64_t dir_len, const uint8_t *run, uint64_t run_len, const uint8_t *env, uint64_t env_len,
                     uint32_t rows, uint32_t cols) {
    @autoreleasepool {
        void (^failed)(NSString *) = ^(NSString *why) { strays_post(STRAYS_EV_TTY, no, 0, [why ?: @"" dataUsingEncoding:NSUTF8StringEncoding]); };
        if (!strays_tty_there()) { failed(@"no helper"); return; }
        NSMutableDictionary *more = [NSMutableDictionary dictionary];
        NSArray<NSString *> *pairs = env_len ? [strays_text(env, env_len) componentsSeparatedByString:@"\0"] : @[];
        for (NSUInteger i = 0; i + 1 < pairs.count; i += 2) more[pairs[i]] = pairs[i + 1];
        NSString *what = strays_text(run, run_len) ?: @"";
        [helper(^(NSError *e) { failed(e.localizedDescription); }) openIn:strays_text(dir, dir_len) run:what more:more rows:(uint16_t)rows cols:(uint16_t)cols
            reply:^(NSFileHandle *tty, int32_t pid, NSString *why) {
                // The handle closes its own.
                int fd = tty ? fcntl(tty.fileDescriptor, F_DUPFD_CLOEXEC, 3) : -1;
                if (fd < 0) { failed(why); return; }
                fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK);
                StraysTty *t = [StraysTty new];
                t.pid = pid;
                t.command = what.length > 0;
                @synchronized (g_ttys) { g_ttys[@(fd)] = t; }
                strays_post(STRAYS_EV_TTY, no, (uint64_t)pid << 32 | (uint32_t)fd, nil);
            }];
    }
}

void strays_link_open(uint64_t no, const uint8_t *plugin, uint64_t plugin_len, const uint8_t *program, uint64_t program_len, uint32_t own,
                      const uint8_t *print, uint64_t print_len) {
    @autoreleasepool {
        void (^failed)(NSString *) = ^(NSString *why) { strays_post(STRAYS_EV_LINK, no, 0, [why ?: @"" dataUsingEncoding:NSUTF8StringEncoding]); };
        if (!strays_tty_there()) { failed(@"no helper"); return; }
        [helper(^(NSError *e) { failed(e.localizedDescription); }) startPlugin:strays_text(plugin, plugin_len) program:strays_text(program, program_len) own:own != 0 print:strays_text(print, print_len) ?: @""
            reply:^(NSFileHandle *line, int32_t pid, NSString *why) {
                int fd = line ? fcntl(line.fileDescriptor, F_DUPFD_CLOEXEC, 3) : -1;
                if (fd < 0) { failed(why); return; }
                fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK);
                setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &(int){1}, sizeof(int));
                StraysTty *t = [StraysTty new];
                t.pid = pid;
                @synchronized (g_ttys) { g_ttys[@(fd)] = t; }
                strays_post(STRAYS_EV_LINK, no, (uint64_t)pid << 32 | (uint32_t)fd, nil);
            }];
    }
}

// ---- Pasting what is no text ----------------------------------------------------------------

static NSPasteboard *g_board;  // for test runs: one of their own, as what someone copied is none of their business
void strays_tty_copied(const uint8_t *paths, uint64_t len, uint32_t picture) {
    @autoreleasepool {
        g_board = [NSPasteboard pasteboardWithName:@"sh.hyppe.strays.test"];
        [g_board clearContents];
        NSMutableArray *all = [NSMutableArray array];
        for (NSString *path in [strays_text(paths, len) componentsSeparatedByString:@"\0"]) {
            if (picture) { NSImage *i = [[NSImage alloc] initWithContentsOfFile:path]; if (i) [all addObject:i]; } else [all addObject:[NSURL fileURLWithPath:path]];
        }
        [g_board writeObjects:all];
    }
}

// As Terminal does it: a backslash before all that means something to a shell.
static NSString *for_shell(NSString *path) {
    NSMutableString *out = [NSMutableString string];
    for (NSUInteger i = 0; i < path.length; i++) {
        unichar c = [path characterAtIndex:i];
        if (c < 0x80 && !isalnum(c) && !strchr("/._-+,:@%=", c)) [out appendString:@"\\"];
        [out appendFormat:@"%C", c];
    }
    return out;
}

// The files that were copied. Reading them is also what lets the sandbox open them.
static NSArray<NSString *> *copied_files(NSPasteboard *board) {
    NSMutableArray<NSString *> *paths = [NSMutableArray array];
    for (NSURL *u in [board readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}]) if (u.filePathURL.path) [paths addObject:u.filePathURL.path];
    return paths;
}
// The picture that was copied, as PNG on the main thread, or nil when it is none after all. NO = there is only text, or nothing.
static BOOL copied_picture(NSPasteboard *board, void (^came)(NSData *png)) {
    if (![NSImage canInitWithPasteboard:board]) return NO;
    // Tables and letters come with a picture of themselves, and then the words count. With a picture of a page the only
    // words are its address.
    NSString *text = [[board stringForType:NSPasteboardTypeString] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    BOOL address = [text rangeOfString:@"^(https?|data|blob):\\S+$" options:NSRegularExpressionSearch | NSCaseInsensitiveSearch].location != NSNotFound;
    if (text.length && !address) return NO;
    NSData *png = [board dataForType:NSPasteboardTypePNG];
    NSImage *image = png ? nil : [[NSImage alloc] initWithPasteboard:board];
    NSData *tiff = image.TIFFRepresentation;
    if (!png && !tiff) return NO;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ @autoreleasepool {
        NSData *all = png ?: [[NSBitmapImageRep imageRepWithData:tiff] representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        dispatch_async(dispatch_get_main_queue(), ^{ came(all.length ? all : nil); });
    } });
    return YES;
}

uint32_t strays_paste_in(const uint8_t *dir, uint64_t len, uint32_t scripted) {
    @autoreleasepool {
        NSPasteboard *board = scripted ? g_board : NSPasteboard.generalPasteboard;
        NSString *to = strays_text(dir, len);
        if (!board || !to.length) return 0;
        NSArray<NSString *> *files = copied_files(board);
        if (files.count) { strays_post(STRAYS_EV_PASTE_IN, 0, 0, bytes_of([[@[to] arrayByAddingObjectsFromArray:files] componentsJoinedByString:@"\0"])); return 1; }
        // As macOS names its screenshots: in order, and with nothing in it that a disk refuses.
        NSDateFormatter *f = [NSDateFormatter new];
        f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        f.dateFormat = @"yyyy-MM-dd HH.mm.ss";
        NSString *when = [f stringFromDate:NSDate.date];
        return copied_picture(board, ^(NSData *png) {
            // It waits in the folder of Strays, and then takes its place whole.
            NSString *at = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"strays-paste-%@.png", NSUUID.UUID.UUIDString]];
            BOOL wrote = [png writeToFile:at options:NSDataWritingAtomic error:nil];
            strays_post(STRAYS_EV_PASTE_IN, 1, 0, bytes_of([@[to, wrote ? at : @"", when] componentsJoinedByString:@"\0"]));
        });
    }
}

uint32_t strays_tty_paste(uint64_t no, uint32_t scripted) {
    @autoreleasepool {
        NSPasteboard *board = scripted ? g_board : NSPasteboard.generalPasteboard;
        if (!board) return 0;
        // Files go by their path, with a space after them for what comes next. As text they would only be names.
        NSMutableArray<NSString *> *paths = [NSMutableArray array];
        for (NSString *path in copied_files(board)) {
            // A name with the end of a line in it would be sent off half way.
            if ([path rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound) [paths addObject:for_shell(path)];
        }
        if (paths.count) { strays_post(STRAYS_EV_PASTED, no, 0, bytes_of([[paths componentsJoinedByString:@" "] stringByAppendingString:@" "])); return 1; }
        return copied_picture(board, ^(NSData *png) {
            void (^came)(NSString *) = ^(NSString *path) { strays_post(STRAYS_EV_PASTED, no, 1, path.length ? bytes_of([for_shell(path) stringByAppendingString:@" "]) : nil); };
            if (!png || !strays_tty_there()) { came(@""); return; }
            [helper(^(NSError *e) { came(@""); }) keepPicture:png reply:came];
        });
    }
}

void strays_path_find(uint64_t no, const uint8_t *paths, uint64_t len) {
    @autoreleasepool {
        void (^none)(void) = ^{ strays_post(STRAYS_EV_FOUND, no, 0, nil); };
        if (!strays_tty_there()) { none(); return; }
        [helper(^(NSError *e) { none(); }) findPath:[strays_text(paths, len) componentsSeparatedByString:@"\0"] reply:^(NSString *path, uint64_t at, BOOL folder) {
            strays_post(STRAYS_EV_FOUND, no, at << 1 | (folder ? 1 : 0), path.length ? bytes_of(path) : nil);
        }];
    }
}
void strays_path_bring(const uint8_t *path, uint64_t len) {
    @autoreleasepool { if (strays_tty_there()) [helper(^(NSError *e) {}) bringPath:strays_text(path, len)]; }
}

void strays_tty_answer(uint64_t no, uint32_t fine, const uint8_t *text, uint64_t len) {
    @autoreleasepool {
        void (^reply)(BOOL, NSString *);
        @synchronized (g_ttys) { reply = g_asked[@(no)]; [g_asked removeObjectForKey:@(no)]; }
        if (reply) reply(fine != 0, len ? strays_text(text, len) : @"");
    }
}

int64_t strays_tty_read(int32_t fd, uint8_t *out, uint64_t cap) {
    ssize_t n;
    do n = read(fd, out, cap); while (n < 0 && errno == EINTR);
    return n > 0 ? n : n < 0 && errno == EAGAIN ? 0 : -1;
}

int64_t strays_tty_write(int32_t fd, const uint8_t *bytes, uint64_t len) {
    ssize_t n;
    do n = write(fd, bytes, len); while (n < 0 && errno == EINTR);
    return n >= 0 ? n : errno == EAGAIN ? 0 : -1;
}

void strays_tty_size(int32_t fd, uint32_t rows, uint32_t cols, uint32_t width, uint32_t height) {
    struct winsize size = {.ws_row = (uint16_t)rows, .ws_col = (uint16_t)cols, .ws_xpixel = (uint16_t)width, .ws_ypixel = (uint16_t)height};
    ioctl(fd, TIOCSWINSZ, &size);
}

uint32_t strays_tty_busy(int32_t fd) {
    StraysTty *t = nil;
    @synchronized (g_ttys) { t = g_ttys[@(fd)]; }
    if (!t || t.command) return t != nil;
    pid_t front = tcgetpgrp(fd);
    return front > 0 && front != t.pid;
}

void strays_tty_look(int32_t pid) {
    @autoreleasepool { [helper(^(NSError *e) {}) look:pid]; }
}

void strays_tty_end(int32_t pid) {
    @autoreleasepool { [helper(^(NSError *e) {}) end:pid]; }
}

void strays_tty_close(int32_t fd) {
    @synchronized (g_ttys) { [g_ttys removeObjectForKey:@(fd)]; }
    close(fd);
}

void strays_tty_words(const uint8_t *words, uint64_t len) {
    @autoreleasepool { g_words = [strays_text(words, len) componentsSeparatedByString:@"\0"]; }
}

BOOL strays_tty_leave(void) {
    NSArray<NSNumber *> *open = nil;
    @synchronized (g_ttys) { open = g_ttys.allKeys; }
    BOOL busy = NO;
    for (NSNumber *fd in open) if (strays_tty_busy(fd.intValue)) busy = YES;
    // What people wrote is worth more than what runs, so that is what it says when there are both.
    BOOL wrote = strays_code_waiting() > 0;
    if ((!busy && !wrote) || g_words.count < 5) return YES;
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *a = [NSAlert new];
    a.alertStyle = NSAlertStyleWarning;
    a.messageText = g_words[0];
    a.informativeText = g_words[wrote ? 4 : 1];
    [a addButtonWithTitle:g_words[2]].hasDestructiveAction = YES;
    [a addButtonWithTitle:g_words[3]].keyEquivalent = @"\033";
    return [a runModal] == NSAlertFirstButtonReturn;
}

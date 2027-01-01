// The helper that starts terminals for Strays, outside the sandbox. macOS starts it when Strays first asks, and it ends with Strays.
// It knows of plugins only where they lie: Strays says what runs, and only for what a person chose.
#import <CommonCrypto/CommonDigest.h>
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include <fcntl.h>
#include <fts.h>
#include <glob.h>
#include <libproc.h>
#include <pwd.h>
#include <signal.h>
#include <spawn.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <util.h>
#include <xpc/xpc.h>
#import "strays_terminal.h"

static const NSUInteger MOST_TEXT = 64 * 1024;  // of one plugin.json
static const NSUInteger MOST_PLUGINS = 100;

@interface Shell : NSObject
@property int tty;  // -1 once let go
@property pid_t front;  // what was in front then
@property pid_t pid;
@property NSString *dir;  // where it was when anyone last looked
@property dispatch_source_t watch;
@property NSString *key;  // whoever says it runs in this terminal
@end
@implementation Shell
@end

static NSMutableDictionary<NSNumber *, Shell *> *g_shells;  // on the main queue, as all of this
static NSXPCConnection *g_owner;

// Everything in the terminal: what is in front, and the shell behind it.
static void send_all(Shell *s, int sig) {
    pid_t front = s.tty < 0 ? s.front : tcgetpgrp(s.tty);
    if (front > 0 && front != s.pid) killpg(front, sig);
    killpg(s.pid, sig);
}

// The kernel knows it whatever the shell is, and nobody has to set anything up in it. Links are resolved.
static NSString *where(pid_t pid) {
    struct proc_vnodepathinfo at;
    if (proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &at, sizeof at) != sizeof at || !*at.pvi_cdir.vip_path) return nil;
    return [NSFileManager.defaultManager stringWithFileSystemRepresentation:at.pvi_cdir.vip_path length:strlen(at.pvi_cdir.vip_path)];
}

static void hang_up(Shell *s) {
    send_all(s, SIGHUP);
    send_all(s, SIGCONT);  // what is stopped hears nothing until it goes on
    // Nobody reads it any more, and a program cannot end while what it said last waits to be read. Not even when killed.
    if (s.tty >= 0) {
        s.front = tcgetpgrp(s.tty);
        close(s.tty);
        s.tty = -1;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (g_shells[@(s.pid)] == s) send_all(s, SIGKILL);
    });
}

static void reap(Shell *s) {
    int how = 0;
    if (waitpid(s.pid, &how, WNOHANG) != s.pid) return;
    dispatch_source_cancel(s.watch);
    if (s.tty >= 0) close(s.tty);
    [g_shells removeObjectForKey:@(s.pid)];
    xpc_transaction_end();
    [g_owner.remoteObjectProxy ended:s.pid status:WIFSIGNALED(how) ? 128 + WTERMSIG(how) : WEXITSTATUS(how)];
}

// A language macOS has the rules for, or accents come out as question marks.
static NSString *language(void) {
    NSString *own = [NSString stringWithFormat:@"%@.UTF-8", [NSLocale.currentLocale.localeIdentifier componentsSeparatedByString:@"@"][0]];
    return [NSFileManager.defaultManager fileExistsAtPath:[@"/usr/share/locale" stringByAppendingPathComponent:own]] ? own : @"en_US.UTF-8";
}

static char **c_list(NSArray<NSString *> *of) {
    char **out = calloc(of.count + 1, sizeof *out);
    for (NSUInteger i = 0; i < of.count; i++) out[i] = strdup(of[i].UTF8String);
    return out;
}
static void free_list(char **l) {
    for (char **p = l; *p; p++) free(*p);
    free(l);
}

// ---- The API for what runs in a terminal ----------------------------------------------------
// `stray go` and the like come through a socket that only the person can open, with the key of the terminal they run in.
// Never by what a program prints: showing a file that someone downloaded must not move Strays.

static char g_door[sizeof(((struct sockaddr_un *)0)->sun_path)];
static const size_t MOST_ASKED = 16 * 1024;

static NSString *new_key(void) {
    unsigned char raw[24];
    arc4random_buf(raw, sizeof raw);
    NSMutableString *text = [NSMutableString string];
    for (size_t i = 0; i < sizeof raw; i++) [text appendFormat:@"%02x", raw[i]];
    return text;
}

static void answer(int fd, BOOL fine, NSString *text) {
    NSData *all = [[(fine ? @"0" : @"1") stringByAppendingString:text ?: @""] dataUsingEncoding:NSUTF8StringEncoding];
    const char *at = all.bytes;
    for (size_t left = all.length; left;) {
        ssize_t n = write(fd, at, left);
        if (n <= 0) break;
        at += n;
        left -= (size_t)n;
    }
    close(fd);
}

// Key, word, path and line, each with a NUL after it.
static void hear(int fd) {
    uid_t uid;
    gid_t gid;
    if (getpeereid(fd, &uid, &gid) != 0 || uid != getuid()) { close(fd); return; }
    struct timeval wait = {.tv_sec = 3};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &wait, sizeof wait);
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &wait, sizeof wait);
    // This fails when the other side is gone already, as a helper that sweeps is. An answer would then end this one, with all its terminals.
    if (setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &(int){1}, sizeof(int)) != 0) { close(fd); return; }
    NSMutableData *all = [NSMutableData data];
    int ends = 0;
    while (ends < 4 && all.length < MOST_ASKED) {
        char piece[1024];
        ssize_t n = read(fd, piece, sizeof piece);
        if (n <= 0) break;
        for (ssize_t i = 0; i < n; i++) ends += piece[i] == 0;
        [all appendBytes:piece length:(NSUInteger)n];
    }
    NSArray<NSString *> *parts = [[[NSString alloc] initWithData:all encoding:NSUTF8StringEncoding] componentsSeparatedByString:@"\0"];
    if (ends != 4 || parts.count != 5) { answer(fd, NO, @"not understood"); return; }
    dispatch_async(dispatch_get_main_queue(), ^{
        Shell *from = nil;
        for (Shell *s in g_shells.allValues) if (s.key && [s.key isEqualToString:parts[0]]) from = s;
        if (!from) { answer(fd, NO, @"this terminal is not one of Strays"); return; }
        // Whichever comes first, and only one of them.
        __block BOOL done = NO;
        void (^once)(BOOL, NSString *) = ^(BOOL fine, NSString *text) {
            dispatch_async(dispatch_get_main_queue(), ^{ if (!done) { done = YES; answer(fd, fine, text); } });
        };
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ once(NO, @"Strays does not answer"); });
        [[g_owner remoteObjectProxyWithErrorHandler:^(NSError *e) { once(NO, e.localizedDescription); }]
            asked:from.pid word:parts[1] to:parts[2] line:parts[3].longLongValue reply:^(BOOL fine, NSString *text) { once(fine, text); }];
    });
}

static void shut_door(void) {
    if (!*g_door) return;
    unlink(g_door);
    *strrchr(g_door, '/') = 0;
    rmdir(g_door);
    *g_door = 0;
}
// Those of helpers that were stopped before they could tidy up. Nobody listens there any more.
static void sweep_doors(const char *pattern) {
    glob_t all = {0};
    if (glob(pattern, 0, NULL, &all) == 0) for (size_t i = 0; i < all.gl_pathc; i++) {
        struct sockaddr_un at = {.sun_family = AF_UNIX};
        if (strlcpy(at.sun_path, all.gl_pathv[i], sizeof at.sun_path) >= sizeof at.sun_path) continue;
        int fd = socket(AF_UNIX, SOCK_STREAM, 0);
        if (fd >= 0 && connect(fd, (struct sockaddr *)&at, sizeof at) != 0 && errno == ECONNREFUSED) {
            unlink(at.sun_path);
            *strrchr(at.sun_path, '/') = 0;
            rmdir(at.sun_path);
        }
        if (fd >= 0) close(fd);
    }
    globfree(&all);
}
// Opened with the first terminal. Without it `stray` says that it does not work here, and all else does.
static void open_door(void) {
    static BOOL tried;
    if (tried) return;
    tried = YES;
    char dir[PATH_MAX];
    snprintf(dir, sizeof dir, "%s/strays.XXXXXX", NSTemporaryDirectory().stringByStandardizingPath.fileSystemRepresentation);
    char others[PATH_MAX];
    snprintf(others, sizeof others, "%s/strays.*/api", NSTemporaryDirectory().stringByStandardizingPath.fileSystemRepresentation);
    sweep_doors(others);
    struct sockaddr_un at = {.sun_family = AF_UNIX};
    if (strlen(dir) + strlen("/api") >= sizeof at.sun_path || !mkdtemp(dir)) return;
    snprintf(at.sun_path, sizeof at.sun_path, "%s/api", dir);
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0 || fcntl(fd, F_SETFD, FD_CLOEXEC) != 0 || bind(fd, (struct sockaddr *)&at, sizeof at) != 0 || chmod(at.sun_path, 0600) != 0 || listen(fd, 16) != 0) {
        if (fd >= 0) close(fd);
        unlink(at.sun_path);
        rmdir(dir);
        return;
    }
    strlcpy(g_door, at.sun_path, sizeof g_door);
    atexit(shut_door);
    static dispatch_source_t door;
    door = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)fd, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(door, ^{
        int who = accept(fd, NULL, NULL);
        if (who < 0) return;
        fcntl(who, F_SETFD, FD_CLOEXEC);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ @autoreleasepool { hear(who); } });
    });
    dispatch_resume(door);
}

static NSString *home(void) {
    struct passwd *me = getpwuid(getuid());
    return @(me ? me->pw_dir : "/");
}
// A build for tests has a folder of its own, written in its signed Info.plist. No other has this.
static NSString *trying(void) { return NSBundle.mainBundle.infoDictionary[@"StraysPlugins"]; }
static NSString *strays_home(void) { return trying() ?: [home() stringByAppendingPathComponent:@".config/strays"]; }
static NSString *plugins_at(BOOL own) {
    return [own ? NSBundle.mainBundle.resourcePath : strays_home() stringByAppendingPathComponent:@"plugins"];
}
// What is new waits here for a yes, on the same disk.
static NSString *waiting_at(void) { return [strays_home() stringByAppendingPathComponent:@"waiting"]; }

// The name of a folder, and nothing that leads elsewhere.
static BOOL is_name(NSString *s) {
    static NSCharacterSet *not_in;
    if (!not_in) not_in = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_."].invertedSet;
    return s.length && s.length <= 80 && ![s hasPrefix:@"."] && [s rangeOfCharacterFromSet:not_in].location == NSNotFound;
}

static const uint64_t MOST_BYTES = 200 * 1024 * 1024;  // of a plugin with all its files
static const NSUInteger MOST_FILES = 20000;

// To the Trash of the person, or for tests to a folder of their own.
static BOOL throw_away(NSString *path, NSError **e) {
    NSFileManager *fm = NSFileManager.defaultManager;
    if (!trying()) return [fm trashItemAtURL:[NSURL fileURLWithPath:path] resultingItemURL:nil error:e];
    NSString *bin = [trying() stringByAppendingPathComponent:@"trash"];
    [fm createDirectoryAtPath:bin withIntermediateDirectories:YES attributes:nil error:nil];
    return [fm moveItemAtPath:path toPath:[bin stringByAppendingPathComponent:NSUUID.UUID.UUIDString] error:e];
}

static int by_name(const FTSENT **a, const FTSENT **b) { return strcmp((*a)->fts_name, (*b)->fts_name); }
// Every file of a plugin with its name, as one number. nil when it is too large or cannot be read. What git keeps for itself never runs.
static NSString *walk_print(NSString *folder, BOOL deep) {
    char real[PATH_MAX];
    if (!realpath(folder.fileSystemRepresentation, real)) return nil;
    char *roots[] = {real, NULL};
    FTS *walk = fts_open(roots, FTS_PHYSICAL | FTS_NOCHDIR, by_name);
    if (!walk) return nil;
    CC_SHA256_CTX all;
    CC_SHA256_Init(&all);
    uint64_t bytes = 0;
    NSUInteger files = 0;
    BOOL fine = YES;
    size_t skip = strlen(real);
    for (FTSENT *e; fine && (e = fts_read(walk));) {
        if (e->fts_info == FTS_D && e->fts_level > 0 && !strcmp(e->fts_name, ".git")) { fts_set(walk, e, FTS_SKIP); continue; }
        if (e->fts_info == FTS_D || e->fts_info == FTS_DP || !strcmp(e->fts_name, ".DS_Store")) continue;
        if (e->fts_info == FTS_DNR || e->fts_info == FTS_ERR || e->fts_info == FTS_NS || ++files > MOST_FILES) { fine = NO; break; }
        const struct stat *st = e->fts_statp;
        CC_SHA256_Update(&all, e->fts_path + skip, (CC_LONG)strlen(e->fts_path + skip) + 1);
        uint32_t kind = st->st_mode & (S_IFMT | S_IXUSR);
        CC_SHA256_Update(&all, &kind, sizeof kind);
        if (!deep) {
            // Nobody can set when a file changed last, so this is enough to know that it is the same.
            CC_SHA256_Update(&all, &st->st_size, sizeof st->st_size);
            CC_SHA256_Update(&all, &st->st_ctimespec, sizeof st->st_ctimespec);
            CC_SHA256_Update(&all, &st->st_ino, sizeof st->st_ino);
            continue;
        }
        if (S_ISLNK(st->st_mode)) {
            char to[PATH_MAX];
            ssize_t n = readlink(e->fts_path, to, sizeof to);
            if (n < 0) { fine = NO; break; }
            CC_SHA256_Update(&all, to, (CC_LONG)n);
            continue;
        }
        if (!S_ISREG(st->st_mode) || (bytes += (uint64_t)st->st_size) > MOST_BYTES) { fine = NO; break; }
        CC_SHA256_Update(&all, &st->st_size, sizeof st->st_size);
        int fd = open(e->fts_path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
        if (fd < 0) { fine = NO; break; }
        static const size_t PIECE = 256 * 1024;
        void *piece = malloc(PIECE);
        ssize_t n;
        while ((n = read(fd, piece, PIECE)) > 0) CC_SHA256_Update(&all, piece, (CC_LONG)n);
        free(piece);
        close(fd);
        if (n < 0) fine = NO;
    }
    fts_close(walk);
    unsigned char out[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_Final(out, &all);
    if (!fine) return nil;
    NSMutableString *text = [NSMutableString string];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [text appendFormat:@"%02x", out[i]];
    return text;
}
// Read whole only when something of it changed. It is asked each time Strays comes to the front.
static NSString *print_of(NSString *folder) {
    static NSMutableDictionary<NSString *, NSArray<NSString *> *> *known;
    @synchronized (NSFileManager.class) {
        if (!known) known = [NSMutableDictionary dictionary];
        NSString *quick = walk_print(folder, NO);
        if (!quick) return nil;
        if ([known[folder][0] isEqual:quick]) return known[folder][1];
        NSString *whole = walk_print(folder, YES);
        // Written while it was read: next time then.
        if (!whole || ![walk_print(folder, NO) isEqual:quick]) return nil;
        known[folder] = @[quick, whole];
        return whole;
    }
}

// The one of the person first. That of macOS asks to install the tools of Apple when they are missing, so it is not tried.
static NSString *git_at(void) {
    for (NSString *at in @[@"/opt/homebrew/bin/git", @"/usr/local/bin/git", @"/Library/Developer/CommandLineTools/usr/bin/git", @"/Applications/Xcode.app/Contents/Developer/usr/bin/git"])
        if ([NSFileManager.defaultManager isExecutableFileAtPath:at]) return at;
    return nil;
}
// Runs git with nothing of a repository that could run by itself, and never asks for a password. nil when it fails, and `why` then.
static NSString *git(NSArray<NSString *> *words, NSString **why) {
    NSString *at = git_at();
    if (!at) { if (why) *why = @"no git"; return nil; }
    NSTask *t = [NSTask new];
    t.executableURL = [NSURL fileURLWithPath:at];
    NSMutableArray *all = [@[@"-c", @"core.hooksPath=/dev/null", @"-c", @"core.fsmonitor=false", @"-c", @"protocol.allow=never", @"-c", @"protocol.https.allow=always", @"-c", @"protocol.ssh.allow=always"] mutableCopy];
    if (trying()) [all addObjectsFromArray:@[@"-c", @"protocol.file.allow=always"]];
    t.arguments = [all arrayByAddingObjectsFromArray:words];
    NSMutableDictionary *env = [@{@"HOME": home(), @"PATH": @"/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin", @"LANG": @"en_US.UTF-8", @"GIT_TERMINAL_PROMPT": @"0",
        @"GIT_LFS_SKIP_SMUDGE": @"1", @"GIT_SSH_COMMAND": @"ssh -oBatchMode=yes", @"GIT_OPTIONAL_LOCKS": @"0"} mutableCopy];
    NSString *agent = NSProcessInfo.processInfo.environment[@"SSH_AUTH_SOCK"];
    if (agent) env[@"SSH_AUTH_SOCK"] = agent;
    t.environment = env;
    NSPipe *out = [NSPipe pipe], *err = [NSPipe pipe];
    t.standardOutput = out;
    t.standardError = err;
    t.standardInput = NSFileHandle.fileHandleWithNullDevice;
    if (![t launchAndReturnError:nil]) { if (why) *why = @"no git"; return nil; }
    dispatch_source_t late = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    dispatch_source_set_timer(late, dispatch_time(DISPATCH_TIME_NOW, 90 * NSEC_PER_SEC), DISPATCH_TIME_FOREVER, NSEC_PER_SEC);
    dispatch_source_set_event_handler(late, ^{ [t terminate]; });
    dispatch_resume(late);
    __block NSData *said = nil;
    dispatch_group_t both = dispatch_group_create();
    dispatch_group_async(both, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ said = [err.fileHandleForReading readDataToEndOfFile]; });
    NSData *text = [out.fileHandleForReading readDataToEndOfFile];
    dispatch_group_wait(both, DISPATCH_TIME_FOREVER);
    [t waitUntilExit];
    dispatch_source_cancel(late);
    if (t.terminationStatus != 0 || t.terminationReason != NSTaskTerminationReasonExit) {
        NSArray *lines = [[[NSString alloc] initWithData:said encoding:NSUTF8StringEncoding] ?: @"" componentsSeparatedByString:@"\n"];
        NSString *last = @"git failed";
        for (NSString *l in lines) if ([l hasPrefix:@"fatal:"] || [l hasPrefix:@"error:"]) last = l;
        if (why) *why = last;
        return nil;
    }
    return [[[NSString alloc] initWithData:text encoding:NSUTF8StringEncoding] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

static NSDictionary<NSString *, NSData *> *texts_in(NSString *root) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *name in [[NSFileManager.defaultManager contentsOfDirectoryAtPath:root error:nil] sortedArrayUsingSelector:@selector(compare:)]) {
        if (out.count == MOST_PLUGINS || [name hasPrefix:@"."]) continue;
        NSString *file = [[root stringByAppendingPathComponent:name] stringByAppendingPathComponent:@"plugin.json"];
        NSDictionary *facts = [NSFileManager.defaultManager attributesOfItemAtPath:file.stringByResolvingSymlinksInPath error:nil];
        if (![facts.fileType isEqual:NSFileTypeRegular] || facts.fileSize > MOST_TEXT) continue;
        NSData *text = [NSData dataWithContentsOfFile:file];
        if (text) out[name] = text;
    }
    return out;
}

// Watches one until it ends. macOS ends a helper that looks idle, and a quiet shell does.
static void keep(Shell *s) {
    s.watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)s.pid, DISPATCH_PROC_EXIT, dispatch_get_main_queue());
    dispatch_source_set_event_handler(s.watch, ^{ reap(s); });
    g_shells[@(s.pid)] = s;
    xpc_transaction_begin();
    dispatch_resume(s.watch);
}

@interface Helper : NSObject <StraysTerminal, NSXPCListenerDelegate>
@end
@implementation Helper

- (BOOL)listener:(NSXPCListener *)listener shouldAcceptNewConnection:(NSXPCConnection *)c {
    if (g_owner) return NO;
    // Not on the listener: one of a service crashes on it.
    NSString *team = strays_same_team();
    if (team) [c setCodeSigningRequirement:team];
    c.exportedInterface = [NSXPCInterface interfaceWithProtocol:@protocol(StraysTerminal)];
    c.exportedObject = self;
    c.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol:@protocol(StraysTerminalOwner)];
    c.invalidationHandler = ^{
        // Strays is gone, and nobody can see these any more.
        dispatch_async(dispatch_get_main_queue(), ^{
            shut_door();
            for (Shell *s in g_shells.allValues) hang_up(s);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (g_shells.count ? 3 : 0) * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ exit(0); });
        });
    };
    g_owner = c;
    [c resume];
    return YES;
}

- (void)openIn:(NSString *)dir run:(NSString *)run more:(NSDictionary<NSString *, NSString *> *)more rows:(uint16_t)rows cols:(uint16_t)cols
         reply:(void (^)(NSFileHandle *, int32_t, NSString *))reply {
    dispatch_async(dispatch_get_main_queue(), ^{
        struct passwd *me = getpwuid(getuid());
        BOOL folder = NO;
        if (!me || ![NSFileManager.defaultManager fileExistsAtPath:dir isDirectory:&folder] || !folder) { reply(nil, 0, @"no folder"); return; }
        NSString *shell = me->pw_shell && *me->pw_shell ? @(me->pw_shell) : @"/bin/zsh";
        NSMutableDictionary *env = [@{
            @"HOME": @(me->pw_dir), @"USER": @(me->pw_name), @"LOGNAME": @(me->pw_name), @"SHELL": shell, @"PWD": dir,
            @"PATH": @"/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin", @"TMPDIR": NSTemporaryDirectory(), @"LANG": language(),
            @"TERM": @"xterm-256color", @"COLORTERM": @"truecolor", @"TERM_PROGRAM": @"Strays",
        } mutableCopy];
        NSString *agent = NSProcessInfo.processInfo.environment[@"SSH_AUTH_SOCK"];
        if (agent) env[@"SSH_AUTH_SOCK"] = agent;
        [env addEntriesFromDictionary:more];
        // The `stray` of this Strays, after those that the person has.
        open_door();
        NSString *key = new_key();
        if (*g_door) { env[@"STRAYS_SOCKET"] = @(g_door); env[@"STRAYS_KEY"] = key; }
        NSString *app = NSBundle.mainBundle.bundlePath.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;
        env[@"PATH"] = [env[@"PATH"] stringByAppendingFormat:@":%@", [app stringByAppendingPathComponent:@"Resources/bin"]];
        NSMutableArray *pairs = [NSMutableArray array];
        for (NSString *k in env) [pairs addObject:[NSString stringWithFormat:@"%@=%@", k, env[k]]];
        // A login shell that also reads what an interactive one does: that is where people put their own folders in PATH.
        NSArray *words = run.length ? @[shell, @"-l", @"-i", @"-c", run] : @[[@"-" stringByAppendingString:shell.lastPathComponent], @"-i"];
        // Nothing may be allocated between fork and exec.
        char **argv = c_list(words), **envp = c_list(pairs);
        char *path = strdup(shell.fileSystemRepresentation), *at = strdup(dir.fileSystemRepresentation);
        struct winsize size = {.ws_row = rows, .ws_col = cols};
        int tty = -1;
        pid_t pid = forkpty(&tty, NULL, NULL, &size);
        if (pid == 0) {
            sigset_t none;
            sigemptyset(&none);
            sigprocmask(SIG_SETMASK, &none, NULL);
            for (int i = 1; i < NSIG; i++) signal(i, SIG_DFL);
            // Not `close`: macOS stops a program that closes some of its own.
            for (int fd = 3; fd < 1024; fd++) fcntl(fd, F_SETFD, FD_CLOEXEC);
            if (chdir(at) != 0) _exit(126);
            execve(path, argv, envp);
            _exit(127);
        }
        int failed = errno;
        free_list(argv);
        free_list(envp);
        free(path);
        free(at);
        if (pid < 0) { reply(nil, 0, @(strerror(failed))); return; }
        fcntl(tty, F_SETFD, FD_CLOEXEC);
        Shell *s = [Shell new];
        s.tty = tty;
        s.pid = pid;
        s.key = key;
        char real[PATH_MAX];
        s.dir = realpath(dir.fileSystemRepresentation, real) ? [NSFileManager.defaultManager stringWithFileSystemRepresentation:real length:strlen(real)] : dir;
        keep(s);
        reply([[NSFileHandle alloc] initWithFileDescriptor:tty closeOnDealloc:NO], pid, nil);
        reap(s);  // it may have ended before anyone watched
    });
}

- (void)findPath:(NSArray<NSString *> *)paths reply:(void (^)(NSString *, uint64_t, BOOL))reply {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ @autoreleasepool {
        uint64_t at = 0;
        for (NSString *path in paths) {
            struct stat is, link;
            // What is too long for a path is none. Asking for it the short way would throw, and end every terminal.
            char p[PATH_MAX];
            if (path.isAbsolutePath && [path getFileSystemRepresentation:p maxLength:sizeof p] && stat(p, &is) == 0 && lstat(p, &link) == 0) {
                // A link stays itself, and only the folders around it are followed.
                NSString *whole = path;
                char real[PATH_MAX];
                if (!S_ISLNK(link.st_mode) || S_ISDIR(is.st_mode)) { if (realpath(p, real)) whole = @(real); }
                else if ([path.stringByDeletingLastPathComponent getFileSystemRepresentation:p maxLength:sizeof p] && realpath(p, real)) whole = [@(real) stringByAppendingPathComponent:path.lastPathComponent];
                reply(whole, at, S_ISDIR(is.st_mode));
                return;
            }
            at++;
        }
        reply(@"", 0, NO);
    } });
}
- (void)bringPath:(NSString *)path {
    NSString *stray = [[NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"../../Resources/stray"] stringByStandardizingPath];
    NSTask *t = [NSTask new];
    t.executableURL = [NSURL fileURLWithPath:stray];
    t.arguments = @[@"-a", @"--", path];
    t.standardInput = t.standardOutput = t.standardError = NSFileHandle.fileHandleWithNullDevice;
    [t launchAndReturnError:nil];
}
- (void)keepPicture:(NSData *)png reply:(void (^)(NSString *))reply {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *dir = [NSTemporaryDirectory().stringByStandardizingPath stringByAppendingPathComponent:@"strays-pictures"];
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:nil];
    struct stat is;
    // Only one that is ours: whatever else has that name could lead elsewhere.
    if (lstat(dir.fileSystemRepresentation, &is) != 0 || !S_ISDIR(is.st_mode) || is.st_uid != getuid()) { reply(@""); return; }
    // A program read it long ago, or nobody wants it any more.
    for (NSString *name in [fm contentsOfDirectoryAtPath:dir error:nil]) {
        NSString *old = [dir stringByAppendingPathComponent:name];
        if ([name hasPrefix:@"picture-"] && [[fm attributesOfItemAtPath:old error:nil].fileModificationDate timeIntervalSinceNow] < -7 * 86400) [fm removeItemAtPath:old error:nil];
    }
    char path[PATH_MAX];
    snprintf(path, sizeof path, "%s/picture-XXXXXX.png", dir.fileSystemRepresentation);
    int fd = mkstemps(path, 4);
    if (fd < 0) { reply(@""); return; }
    NSFileHandle *to = [[NSFileHandle alloc] initWithFileDescriptor:fd closeOnDealloc:YES];
    if (![to writeData:png error:nil]) { unlink(path); reply(@""); return; }
    reply(@(path));
}
- (void)end:(int32_t)pid {
    dispatch_async(dispatch_get_main_queue(), ^{
        Shell *s = g_shells[@(pid)];
        if (s) hang_up(s);
    });
}

- (void)look:(int32_t)pid {
    dispatch_async(dispatch_get_main_queue(), ^{
        Shell *s = g_shells[@(pid)];
        NSString *now = s ? where(pid) : nil;
        if (!now || [now isEqualToString:s.dir]) return;
        s.dir = now;
        [g_owner.remoteObjectProxy moved:pid to:now];
    });
}

- (void)startPlugin:(NSString *)plugin program:(NSString *)program own:(BOOL)own print:(NSString *)print reply:(void (^)(NSFileHandle *, int32_t, NSString *))reply {
    dispatch_async(dispatch_get_main_queue(), ^{
        char real[PATH_MAX], root[PATH_MAX];
        NSString *folder = [plugins_at(own) stringByAppendingPathComponent:plugin];
        // Links are followed first: what runs lies in the folder that people looked at.
        if (!realpath(folder.fileSystemRepresentation, root) || !realpath([folder stringByAppendingPathComponent:program].fileSystemRepresentation, real)
            || strncmp(real, root, strlen(root)) != 0 || real[strlen(root)] != '/') { reply(nil, 0, @"no such program"); return; }
        // What people agreed to is what runs.
        if (!own && ![print_of(folder) isEqual:print]) { reply(nil, 0, @"its files changed"); return; }
        int ends[2];
        if (socketpair(AF_UNIX, SOCK_STREAM, 0, ends) != 0) { reply(nil, 0, @(strerror(errno))); return; }
        // Now, as it cannot be said any more once the plugin has ended.
        setsockopt(ends[0], SOL_SOCKET, SO_NOSIGPIPE, &(int){1}, sizeof(int));
        struct passwd *me = getpwuid(getuid());
        NSString *home = @(me ? me->pw_dir : "/");
        // The `stray` of this Strays comes first: a plugin talks with the one it runs in, whatever else is installed.
        NSString *app = NSBundle.mainBundle.bundlePath.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;
        NSString *path = [NSString stringWithFormat:@"%@:%@/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin", [app stringByAppendingPathComponent:@"Resources/bin"], home];
        char **argv = c_list(@[@(real)]);
        char **envp = c_list(@[[@"HOME=" stringByAppendingString:home], [@"USER=" stringByAppendingString:@(me ? me->pw_name : "")], [@"PATH=" stringByAppendingString:path],
            [@"TMPDIR=" stringByAppendingString:NSTemporaryDirectory()], [@"LANG=" stringByAppendingString:language()], @"PYTHONUNBUFFERED=1", @"PYTHONDONTWRITEBYTECODE=1", @"STRAYS_API=1"]);
        // What it says beside the line is for whoever writes it.
        NSString *logs = [home stringByAppendingPathComponent:@"Library/Logs/Strays"];
        [NSFileManager.defaultManager createDirectoryAtPath:logs withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *log = [logs stringByAppendingPathComponent:[plugin stringByAppendingPathExtension:@"log"]];
        posix_spawn_file_actions_t acts;
        posix_spawnattr_t how;
        posix_spawn_file_actions_init(&acts);
        posix_spawn_file_actions_adddup2(&acts, ends[1], 0);
        posix_spawn_file_actions_adddup2(&acts, ends[1], 1);
        posix_spawn_file_actions_addopen(&acts, 2, log.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0600);
        posix_spawn_file_actions_addchdir_np(&acts, root);
        posix_spawnattr_init(&how);
        sigset_t none, all;
        sigemptyset(&none);
        sigfillset(&all);
        posix_spawnattr_setsigmask(&how, &none);
        posix_spawnattr_setsigdefault(&how, &all);
        // Its own group, so it ends with all it started.
        posix_spawnattr_setflags(&how, POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF);
        pid_t pid = 0;
        int failed = posix_spawn(&pid, real, &acts, &how, argv, envp);
        posix_spawn_file_actions_destroy(&acts);
        posix_spawnattr_destroy(&how);
        free_list(argv);
        free_list(envp);
        close(ends[1]);
        if (failed) { close(ends[0]); reply(nil, 0, @(strerror(failed))); return; }
        Shell *s = [Shell new];
        s.tty = -1;
        s.pid = pid;
        keep(s);
        // Strays has its own end once this was handed over.
        reply([[NSFileHandle alloc] initWithFileDescriptor:ends[0] closeOnDealloc:YES], pid, nil);
        reap(s);
    });
}

- (void)plugins:(void (^)(NSDictionary<NSString *, NSData *> *, NSDictionary<NSString *, NSData *> *, NSDictionary<NSString *, NSArray<NSString *> *> *))reply {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSDictionary *others = texts_in(plugins_at(NO));
        NSMutableDictionary *facts = [NSMutableDictionary dictionary];
        for (NSString *name in others) {
            NSString *folder = [plugins_at(NO) stringByAppendingPathComponent:name];
            BOOL cloned = [NSFileManager.defaultManager fileExistsAtPath:[folder stringByAppendingPathComponent:@".git/config"]];
            NSString *from = cloned ? git(@[@"-C", folder, @"config", @"--local", @"--get", @"remote.origin.url"], NULL) : nil;
            NSString *commit = from ? git(@[@"-C", folder, @"rev-parse", @"HEAD"], NULL) : nil;
            facts[name] = @[print_of(folder) ?: @"", from ?: @"", commit ?: @""];
        }
        reply(texts_in(plugins_at(YES)), others, facts);
    });
}

- (void)fetchPlugin:(NSString *)from git:(BOOL)is_git reply:(void (^)(NSString *, NSData *, NSString *, NSString *, NSString *))reply {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *waiting = NSUUID.UUID.UUIDString, *to = [waiting_at() stringByAppendingPathComponent:waiting], *why = nil, *commit = @"";
        void (^no)(NSString *) = ^(NSString *what) { [fm removeItemAtPath:to error:nil]; reply(@"", NSData.data, @"", @"", what); };
        NSError *e = nil;
        if (![fm createDirectoryAtPath:waiting_at() withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:&e]) { no(e.localizedDescription); return; }
        if (is_git) {
            if ([from hasPrefix:@"-"]) { no(@"no such address"); return; }
            if (!git(@[@"clone", @"--quiet", @"--depth", @"1", @"--single-branch", @"--no-recurse-submodules", @"--template=", @"--", from, to], &why)) { no(why); return; }
            commit = git(@[@"-C", to, @"rev-parse", @"HEAD"], &why);
            if (!commit) { no(why); return; }
        } else {
            // Its size is known before anything is written.
            if (!walk_print(from, YES)) { no(@"too large, or it cannot be read"); return; }
            if (![fm copyItemAtPath:from.stringByResolvingSymlinksInPath toPath:to error:&e]) { no(e.localizedDescription); return; }
            // The copy is no longer that repository.
            [fm removeItemAtPath:[to stringByAppendingPathComponent:@".git"] error:nil];
        }
        NSString *file = [to stringByAppendingPathComponent:@"plugin.json"];
        NSDictionary *facts = [fm attributesOfItemAtPath:file error:nil];
        NSData *text = [facts.fileType isEqual:NSFileTypeRegular] && facts.fileSize <= MOST_TEXT ? [NSData dataWithContentsOfFile:file] : nil;
        if (!text) { no(@"no plugin.json"); return; }
        NSString *print = walk_print(to, YES);
        if (!print) { no(@"too large, or it cannot be read"); return; }
        reply(waiting, text, print, commit, @"");
    });
}

- (void)settlePlugin:(NSString *)waiting as:(NSString *)plugin print:(NSString *)print keep:(BOOL)keep reply:(void (^)(NSString *))reply {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!is_name(waiting)) { reply(@"no such plugin"); return; }
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *from = [waiting_at() stringByAppendingPathComponent:waiting], *to = [plugins_at(NO) stringByAppendingPathComponent:plugin];
        NSError *e = nil;
        if (!keep) { [fm removeItemAtPath:from error:nil]; reply(@""); return; }
        if (!is_name(plugin) || ![walk_print(from, YES) isEqual:print]) { [fm removeItemAtPath:from error:nil]; reply(@"its files changed"); return; }
        BOOL fine = [fm createDirectoryAtPath:plugins_at(NO) withIntermediateDirectories:YES attributes:nil error:&e];
        if (fine && [fm attributesOfItemAtPath:to error:nil]) fine = throw_away(to, &e);
        if (fine) fine = [fm moveItemAtPath:from toPath:to error:&e];
        if (!fine) [fm removeItemAtPath:from error:nil];
        reply(fine ? @"" : e.localizedDescription);
    });
}

- (void)dropPlugin:(NSString *)plugin reply:(void (^)(NSString *))reply {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSError *e = nil;
        BOOL fine = is_name(plugin) && throw_away([plugins_at(NO) stringByAppendingPathComponent:plugin], &e);
        reply(fine ? @"" : e.localizedDescription ?: @"no such plugin");
    });
}

- (void)showPlugin:(NSString *)plugin own:(BOOL)own log:(BOOL)log {
    if (!is_name(plugin)) return;
    NSString *file = log ? [home() stringByAppendingFormat:@"/Library/Logs/Strays/%@.log", plugin] : [plugins_at(own) stringByAppendingPathComponent:plugin];
    NSTask *t = [NSTask new];
    t.executableURL = [NSURL fileURLWithPath:@"/usr/bin/open"];
    // Whatever a log is called, it is read and never run.
    t.arguments = log ? @[@"-t", file] : @[@"-R", file];
    [t launchAndReturnError:nil];
}
@end

int main(void) {
    @autoreleasepool {
        g_shells = [NSMutableDictionary dictionary];
        static Helper *helper;
        helper = [Helper new];
        NSXPCListener *door = NSXPCListener.serviceListener;
        door.delegate = helper;
        [door resume];
    }
    return 0;
}

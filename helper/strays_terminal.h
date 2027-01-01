// What Strays and its helper say to each other. The helper is the part outside the sandbox: whatever Strays starts
// by itself gets its sandbox too, and a shell in there can read next to nothing.
#pragma once
#import <Foundation/Foundation.h>
#import <Security/Security.h>

@protocol StraysTerminal
// Starts the shell of the person in `dir`, or `run` in that shell. Answers the terminal, to read and to write, and the number
// of the process. Without a terminal, `why` is the reason.
- (void)openIn:(NSString *)dir run:(NSString *)run more:(NSDictionary<NSString *, NSString *> *)more rows:(uint16_t)rows cols:(uint16_t)cols
         reply:(void (^)(NSFileHandle *tty, int32_t pid, NSString *why))reply;
- (void)end:(int32_t)pid;
// Writes a copied picture where any program in a terminal can read it, and answers its path, or "". What is in the folder of
// Strays itself macOS keeps from others.
// Which of these is there first, by its place, and its path as the disk writes it, or "" when none is. The sandbox of
// Strays keeps it from looking itself.
- (void)findPath:(NSArray<NSString *> *)paths reply:(void (^)(NSString *path, uint64_t at, BOOL folder))reply;
// Opens a file or folder in the window of Strays, which lets its sandbox read it: what `stray -a` does.
- (void)bringPath:(NSString *)path;
- (void)keepPicture:(NSData *)png reply:(void (^)(NSString *path))reply;
// Asks where a shell is now. The owner hears of it only when it went somewhere else.
- (void)look:(int32_t)pid;
// Starts the program of a plugin, `program` inside its folder. Answers the line to it, which is its input and its output.
// One that did not come with Strays starts only while its files are those with this `print`, which people agreed to.
- (void)startPlugin:(NSString *)plugin program:(NSString *)program own:(BOOL)own print:(NSString *)print reply:(void (^)(NSFileHandle *line, int32_t pid, NSString *why))reply;
// What each plugin.json says, by the name of its folder: those that come with Strays, and those in the home folder.
// `facts` has for each of those its print, and the Git address and the commit it came from, or "".
- (void)plugins:(void (^)(NSDictionary<NSString *, NSData *> *own, NSDictionary<NSString *, NSData *> *others, NSDictionary<NSString *, NSArray<NSString *> *> *facts))reply;
// Copies a plugin from a folder or a Git address to where it waits for a yes. Nothing of it runs. `why` says what went wrong.
- (void)fetchPlugin:(NSString *)from git:(BOOL)git reply:(void (^)(NSString *waiting, NSData *text, NSString *print, NSString *commit, NSString *why))reply;
// The yes, which puts it in its place as `plugin`, or the no, which takes it away. One that was there goes to the Trash.
- (void)settlePlugin:(NSString *)waiting as:(NSString *)plugin print:(NSString *)print keep:(BOOL)keep reply:(void (^)(NSString *why))reply;
- (void)dropPlugin:(NSString *)plugin reply:(void (^)(NSString *why))reply;  // to the Trash
- (void)showPlugin:(NSString *)plugin own:(BOOL)own log:(BOOL)log;  // in Finder, or what it wrote
@end

@protocol StraysTerminalOwner
- (void)ended:(int32_t)pid status:(int32_t)status;  // as `exit` said, or 128 and the signal
- (void)moved:(int32_t)pid to:(NSString *)dir;
// Something in one of the terminals ran `stray go`, `stray open` or `stray context`.
- (void)asked:(int32_t)pid word:(NSString *)word to:(NSString *)to line:(int64_t)line reply:(void (^)(BOOL fine, NSString *text))reply;
@end

// Only code signed by the same team may talk to this one. nil when this is signed by nobody, as in a build without certificates.
static inline NSString *strays_same_team(void) {
    SecCodeRef me = NULL;
    SecStaticCodeRef still = NULL;
    CFDictionaryRef info = NULL;
    NSString *team = nil;
    if (SecCodeCopySelf(kSecCSDefaultFlags, &me) == errSecSuccess && SecCodeCopyStaticCode(me, kSecCSDefaultFlags, &still) == errSecSuccess
        && SecCodeCopySigningInformation(still, kSecCSSigningInformation, &info) == errSecSuccess)
        team = [((__bridge NSDictionary *)info)[(__bridge NSString *)kSecCodeInfoTeamIdentifier] copy];
    if (info) CFRelease(info);
    if (still) CFRelease(still);
    if (me) CFRelease(me);
    return team.length ? [NSString stringWithFormat:@"anchor apple generic and certificate leaf[subject.OU] = \"%@\"", team] : nil;
}

// The code that plugins show: a native text view over the canvas for each side, to scroll, select and search in, with the
// number of each line beside it and a ground under those that changed. What it says and which colours it has come from Blood.
#if !__has_feature(objc_arc)
#error "strays_code.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#include <math.h>
#include "strays_bridge.h"
#include "strays_inside.h"

enum { INK, DIM, NEW, GONE, NEW_MARK, GONE_MARK, RULE, CARD, LINK, INKS };
enum { SAME, IS_NEW, IS_GONE };

static NSColor *color_of(uint32_t c) {
    return [NSColor colorWithSRGBRed:(c >> 16 & 255) / 255.0 green:(c >> 8 & 255) / 255.0 blue:(c & 255) / 255.0 alpha:1];
}
static NSFont *code_font(double size) { return [NSFont monospacedSystemFontOfSize:size weight:NSFontWeightMedium]; }

@interface StraysListing : NSTextView <NSLayoutManagerDelegate, NSTextViewDelegate, NSTextStorageDelegate> {
@public
    BOOL _edits;           // people can type in it
    BOOL _filling;         // what changes now comes from Strays and not from people
    uint64_t _typed;       // how often something was typed, and how often when this text came in
    uint64_t _filled;
    uint64_t _page;
    NSMutableDictionary<NSNumber *, NSUndoManager *> *_undos;  // one for each page
    NSMutableDictionary<NSNumber *, NSString *> *_left;        // and its text when people went to another
    NSColor *_ink[INKS];
    NSUInteger *_starts;   // where each line starts, in letters of macOS
    uint32_t *_numbers;    // its number, or 0 for one that is gone
    uint8_t *_kinds;
    uint8_t *_cuts;        // lines are gone before it, one more than there are lines
    NSUInteger _count;     // none while it is formatted
    BOOL _formatted;
    // Where each colour ends, and which it is. They are given while drawing: a storage with a few hundred thousand of them
    // takes minutes to fill, as it moves all that follow for each.
    NSUInteger *_ends;
    uint32_t *_colors;
    NSUInteger _runs;
    NSMutableDictionary<NSNumber *, NSDictionary *> *_paints;
}
@end

static void code_resized(StraysListing *t);

// Beside the scroll view and not in it as a ruler: macOS lays the code under a ruler, where it shows when it is scrolled sideways.
@interface StraysListingNumbers : NSView {
@public
    __weak StraysListing *_text;
}
@end

@implementation StraysListing
- (void)dealloc { free(_starts); free(_numbers); free(_kinds); free(_cuts); free(_ends); free(_colors); }
- (NSDictionary *)layoutManager:(NSLayoutManager *)lay shouldUseTemporaryAttributes:(NSDictionary *)had forDrawingToScreen:(BOOL)screen
               atCharacterIndex:(NSUInteger)at effectiveRange:(NSRangePointer)range {
    if (!_runs || at >= _ends[_runs - 1]) return had;
    NSUInteger lo = 0, hi = _runs - 1;
    while (lo < hi) { NSUInteger mid = (lo + hi) / 2; if (_ends[mid] > at) hi = mid; else lo = mid + 1; }
    NSUInteger from = lo ? _ends[lo - 1] : 0;
    NSRange mine = NSMakeRange(from, _ends[lo] - from);
    if (range) *range = had.count ? NSIntersectionRange(*range, mine) : mine;
    NSDictionary *paint = _paints[@(_colors[lo])];
    if (!had.count) return paint;
    // What the search lights up keeps its own colours.
    NSMutableDictionary *both = [paint mutableCopy];
    [both addEntriesFromDictionary:had];
    return both;
}

// ---- Typing -------------------------------------------------------------------------------

// Lines and colours go along with every letter, here and at once: what the plugin says of the new text comes a moment later.
- (void)textStorage:(NSTextStorage *)store didProcessEditing:(NSTextStorageEditActions)what range:(NSRange)now changeInLength:(NSInteger)by {
    if (_filling || !_edits || !(what & NSTextStorageEditedCharacters)) return;
    NSUInteger from = now.location, was = from + now.length - by;  // what was there ended here
    for (NSUInteger i = 0; i < _runs; i++) {
        // What is typed at the end of a word has its colour.
        if (_ends[i] > was) _ends[i] += by;
        else if (_ends[i] >= from && (_ends[i] > from || from)) _ends[i] = NSMaxRange(now);
    }
    if (!_count) return;
    NSString *all = store.string;
    NSUInteger first = [self lineOf:from], next = first + 1, more = 0;
    while (next < _count && _starts[next] <= was) next++;
    for (NSUInteger i = from; i < NSMaxRange(now); i++) if ([all characterAtIndex:i] == '\n') more++;
    NSUInteger rest = _count - next, count = first + 1 + more + rest;
    NSUInteger *starts = calloc(count, sizeof *starts);
    uint32_t *numbers = calloc(count, sizeof *numbers);
    uint8_t *kinds = calloc(count, 1), *cuts = calloc(count + 1, 1);
    memcpy(starts, _starts, (first + 1) * sizeof *starts);
    memcpy(kinds, _kinds, first + 1);
    memcpy(cuts, _cuts, first + 1);
    NSUInteger at = first + 1;
    for (NSUInteger i = from; i < NSMaxRange(now); i++) if ([all characterAtIndex:i] == '\n') starts[at++] = i + 1;
    for (NSUInteger i = 0; i < rest; i++) starts[at + i] = _starts[next + i] + by;
    memcpy(kinds + at, _kinds + next, rest);
    memcpy(cuts + at, _cuts + next, rest + 1);
    for (NSUInteger i = 0; i < count; i++) numbers[i] = (uint32_t)i + 1;
    free(_starts); free(_numbers); free(_kinds); free(_cuts);
    _starts = starts; _numbers = numbers; _kinds = kinds; _cuts = cuts;
    _count = count;
}
- (void)didChangeText {
    [super didChangeText];
    if (_filling || !_edits) return;
    _typed++;
    strays_post(STRAYS_EV_TYPED, _page, _typed, [self.string dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:YES]);
    code_resized(self);
}
- (NSUndoManager *)undoManagerForTextView:(NSTextView *)v {
    if (!_edits) return nil;
    NSUndoManager *u = _undos[@(_page)];
    if (!u) u = _undos[@(_page)] = [NSUndoManager new];
    return u;
}
// Words only. A file that is dropped goes into the project, and macOS would type its path.
- (NSArray<NSPasteboardType> *)readablePasteboardTypes { return @[NSPasteboardTypeString]; }
- (void)updateDragTypeRegistration { [self unregisterDraggedTypes]; }
- (BOOL)readSelectionFromPasteboard:(NSPasteboard *)board type:(NSPasteboardType)type {
    NSString *text = [board stringForType:NSPasteboardTypeString];
    if (!text || !_edits) return NO;
    text = [[text stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"] stringByReplacingOccurrencesOfString:@"\r" withString:@"\n"];
    [self insertText:[text stringByReplacingOccurrencesOfString:@"\0" withString:@""] replacementRange:self.selectedRange];
    return YES;
}
// macOS offers keys with Command to the window in front only, and here they work in whichever has them.
- (void)keyDown:(NSEvent *)e {
    if (e.modifierFlags & NSEventModifierFlagCommand && [self performKeyEquivalent:e]) return;
    [super keyDown:e];
}
// The blank start of the line that holds `at`, up to there.
- (NSString *)indentAt:(NSUInteger)at {
    NSString *all = self.string;
    NSUInteger from = _count ? _starts[[self lineOf:at]] : 0, end = from;
    while (end < at && ([all characterAtIndex:end] == ' ' || [all characterAtIndex:end] == '\t')) end++;
    return [all substringWithRange:NSMakeRange(from, end - from)];
}
// One step in, as the file itself does it: a tab, or the fewest blanks that any line starts with.
- (NSString *)step {
    NSString *all = self.string;
    NSUInteger least = 0, looked = MIN(_count, 2000u);
    for (NSUInteger i = 0; i < looked; i++) {
        NSUInteger from = _starts[i], n = 0;
        if (from < all.length && [all characterAtIndex:from] == '\t') return @"\t";
        while (from + n < all.length && [all characterAtIndex:from + n] == ' ') n++;
        // A single one is the edge of a comment, and a line of blanks says nothing.
        if (n > 1 && from + n < all.length && [all characterAtIndex:from + n] != '\n' && (!least || n < least)) least = n;
    }
    return [@"" stringByPaddingToLength:least && least <= 8 ? least : 4 withString:@" " startingAtIndex:0];
}
- (void)insertNewline:(id)from {
    if (!_edits) return;
    [self insertText:[@"\n" stringByAppendingString:[self indentAt:self.selectedRange.location]] replacementRange:self.selectedRange];
}
// All the lines that are picked go one step in or out.
- (void)shiftLines:(BOOL)out {
    NSRange picked = self.selectedRange;
    NSUInteger first = [self lineOf:picked.location], last = [self lineOf:NSMaxRange(picked)];
    if (last > first && _starts[last] == NSMaxRange(picked)) last--;
    NSUInteger start = _starts[first], end = last + 1 < _count ? _starts[last + 1] : self.string.length;
    NSString *step = self.step, *was = [self.string substringWithRange:NSMakeRange(start, end - start)];
    NSMutableArray<NSString *> *lines = [[was componentsSeparatedByString:@"\n"] mutableCopy];
    for (NSUInteger i = 0; i <= last - first && i < lines.count; i++) {
        NSString *line = lines[i];
        if (!out) { if (line.length) lines[i] = [step stringByAppendingString:line]; continue; }
        NSUInteger n = 0;
        if ([line hasPrefix:@"\t"]) n = 1; else while (n < step.length && n < line.length && [line characterAtIndex:n] == ' ') n++;
        lines[i] = [line substringFromIndex:n];
    }
    NSString *now = [lines componentsJoinedByString:@"\n"];
    if ([now isEqualToString:was]) return;
    [self insertText:now replacementRange:NSMakeRange(start, end - start)];
    if (picked.length) [self setSelectedRange:NSMakeRange(start, now.length - ([now hasSuffix:@"\n"] ? 1 : 0))];
    else [self setSelectedRange:NSMakeRange(MAX(start, (NSUInteger)MAX((NSInteger)picked.location + (NSInteger)now.length - (NSInteger)was.length, 0)), 0)];
}
- (void)insertTab:(id)from {
    if (!_edits) return;
    NSRange picked = self.selectedRange;
    if (_count && picked.length && [self lineOf:picked.location] != [self lineOf:NSMaxRange(picked)]) { [self shiftLines:NO]; return; }
    [self insertText:self.step replacementRange:picked];
}
- (void)insertBacktab:(id)from { if (_edits && _count) [self shiftLines:YES]; }
// Escape gives the keys back to the files. Without this it would offer words.
- (void)cancelOperation:(id)from { strays_let_keys_go(self); }

- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)textView:(NSTextView *)v clickedOnLink:(id)link atIndex:(NSUInteger)i { strays_open_link(link); return YES; }

- (NSUInteger)lineOf:(NSUInteger)at {
    NSUInteger lo = 0, hi = _count;
    while (hi - lo > 1) { NSUInteger mid = (lo + hi) / 2; if (_starts[mid] <= at) lo = mid; else hi = mid; }
    return lo;
}
// Every line that touches this part of the view, with where it lies. One that wraps is one place.
- (void)linesIn:(NSRect)part each:(void (^)(NSUInteger line, double y, double h))each {
    if (!_count) return;
    NSLayoutManager *lay = self.layoutManager;
    double top = self.textContainerOrigin.y;
    NSRange glyphs = [lay glyphRangeForBoundingRect:NSOffsetRect(part, 0, -top) inTextContainer:self.textContainer];
    NSUInteger size = self.textStorage.length;
    NSUInteger from = size ? [lay characterIndexForGlyphAtIndex:MIN(glyphs.location, MAX(lay.numberOfGlyphs, 1u) - 1)] : 0;
    for (NSUInteger line = [self lineOf:from]; line < _count; line++) {
        NSRect r;
        if (_starts[line] >= size) {
            r = lay.extraLineFragmentRect;
            if (r.size.height <= 0) break;
        } else {
            NSUInteger end = line + 1 < _count ? _starts[line + 1] : size;
            NSRange g = [lay glyphRangeForCharacterRange:NSMakeRange(_starts[line], MAX(end - _starts[line], 1u)) actualCharacterRange:NULL];
            r = [lay lineFragmentRectForGlyphAtIndex:g.location effectiveRange:NULL];
            if (self.textContainer.widthTracksTextView) r = NSUnionRect(r, [lay lineFragmentRectForGlyphAtIndex:MAX(NSMaxRange(g), 1u) - 1 effectiveRange:NULL]);
        }
        double y = r.origin.y + top;
        if (y > NSMaxY(part)) break;
        each(line, y, r.size.height);
    }
}
- (void)drawViewBackgroundInRect:(NSRect)rect {
    [super drawViewBackgroundInRect:rect];
    [self linesIn:rect each:^(NSUInteger line, double y, double h) {
        if (self->_kinds[line] == SAME) return;
        [self->_ink[self->_kinds[line] == IS_NEW ? NEW : GONE] setFill];
        NSRectFill(NSMakeRect(0, y, self.bounds.size.width, h));
    }];
}
// Command-F searches in the code while it has the keyboard, and Command-G goes on. So do the keys of any text, with Command-S.
- (BOOL)performKeyEquivalent:(NSEvent *)e {
    NSString *key = e.charactersIgnoringModifiers.lowercaseString;
    BOOL command = (e.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask & ~NSEventModifierFlagShift & ~NSEventModifierFlagCapsLock) == NSEventModifierFlagCommand;
    if (command && ([key isEqualToString:@"f"] || [key isEqualToString:@"g"])) {
        NSResponder *first = self.window.firstResponder;
        if (![first isKindOfClass:NSView.class] || ![(NSView *)first isDescendantOf:self.enclosingScrollView]) return NO;
        NSMenuItem *it = [NSMenuItem new];
        it.tag = [key isEqualToString:@"f"] ? NSTextFinderActionShowFindInterface : e.modifierFlags & NSEventModifierFlagShift ? NSTextFinderActionPreviousMatch : NSTextFinderActionNextMatch;
        [self performTextFinderAction:it];
        return YES;
    }
    if (command && _edits && self.window.firstResponder == self) {
        BOOL shift = e.modifierFlags & NSEventModifierFlagShift;
        if ([key isEqualToString:@"s"] && !shift) { strays_post(STRAYS_EV_KEEP, _page, 0, nil); return YES; }
        if ([key isEqualToString:@"z"]) {
            NSUndoManager *u = self.undoManager;
            if (shift) { if (u.canRedo) [u redo]; } else if (u.canUndo) [u undo];
            return YES;
        }
        if ([key isEqualToString:@"x"]) { [self cut:nil]; return YES; }
        if ([key isEqualToString:@"c"]) { [self copy:nil]; return YES; }
        if ([key isEqualToString:@"v"]) { [self paste:nil]; return YES; }
        if ([key isEqualToString:@"a"]) { [self selectAll:nil]; return YES; }
    }
    return [super performKeyEquivalent:e];
}
@end

@implementation StraysListingNumbers
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
    StraysListing *text = _text;
    if (!text || !text->_count) return;
    // Not beside the search, which lies over the code.
    NSClipView *clip = text.enclosingScrollView.contentView;
    NSRect seen = [self convertRect:clip.bounds fromView:clip];
    dirty = NSIntersectionRect(dirty, NSMakeRect(0, seen.origin.y, self.bounds.size.width, seen.size.height));
    if (NSIsEmptyRect(dirty)) return;
    NSRectClip(dirty);
    double w = self.bounds.size.width, up = [self convertPoint:NSZeroPoint fromView:text].y;
    static NSFont *font;
    if (!font) font = code_font(11);
    [text linesIn:NSOffsetRect(NSMakeRect(0, dirty.origin.y, 1, dirty.size.height), 0, -up) each:^(NSUInteger line, double y, double h) {
        uint8_t kind = text->_kinds[line];
        if (kind != SAME) {
            [text->_ink[kind == IS_NEW ? NEW : GONE] setFill];
            NSRectFill(NSMakeRect(0, y + up, w, h));
            // A sign too, for whoever does not see the colours.
            [kind == IS_NEW ? @"+" : @"−" drawAtPoint:NSMakePoint(w - 13, y + up + 1) withAttributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: text->_ink[kind == IS_NEW ? NEW_MARK : GONE_MARK]}];
        }
        // Where lines are gone: a tick between two numbers, and not what they said.
        [text->_ink[GONE_MARK] setFill];
        if (text->_cuts[line]) NSRectFill(NSMakeRect(w - 14, y + up, 10, 2));
        if (line + 1 == text->_count && text->_cuts[line + 1]) NSRectFill(NSMakeRect(w - 14, y + up + h - 2, 10, 2));
        if (!text->_numbers[line]) return;
        NSString *no = [NSString stringWithFormat:@"%u", text->_numbers[line]];
        NSDictionary *how = @{NSFontAttributeName: font, NSForegroundColorAttributeName: text->_ink[DIM]};
        [no drawAtPoint:NSMakePoint(w - 18 - [no sizeWithAttributes:how].width, y + up + 1) withAttributes:how];
    }];
}
// The wheel over the numbers moves the code.
- (void)scrollWheel:(NSEvent *)e { [_text.enclosingScrollView scrollWheel:e]; }
@end

// The map at the right: the whole file in small letters, what changed in it, and a lens on the part that is in sight.
// A press goes there, and the lens can be dragged. A file too long for it moves along under the lens.
static const double MAP_W = 104, MAP_LINE = 2, MAP_LETTER = 1, MAP_LEFT = 8, MAP_EDGE = 5;
enum { MAP_MOST = 512 };  // letters of one line that are looked at
@interface StraysListingLens : NSView
@end
@implementation StraysListingLens
- (NSView *)hitTest:(NSPoint)p { return nil; }
@end

@interface StraysListingMap : NSView {
@public
    __weak StraysListing *_text;
    StraysListingLens *_lens;
    double _off;    // how far the map itself is scrolled
    double _grip;   // where in the lens it is held
    BOOL _over, _held;
}
- (void)follow;
@end

static double map_line_top(StraysListing *t, NSUInteger line);
static void map_scroll(StraysListing *t, double y);

@implementation StraysListingMap
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
// VoiceOver has the text itself.
- (BOOL)isAccessibilityElement { return NO; }
- (double)full { return _text ? _text->_count * MAP_LINE : 0; }
// Which line is under this point of the view, with how much of it is above.
- (double)lineAt:(double)y {
    StraysListing *t = _text;
    NSUInteger size = t.textStorage.length;
    if (!t->_count || !size) return 0;
    NSLayoutManager *lay = t.layoutManager;
    NSUInteger at = [t characterIndexForInsertionAtPoint:NSMakePoint(0, y)], line = [t lineOf:at];
    if (at >= size) return t->_count;
    // The lines may be those of a text that is only on its way.
    if (t->_starts[line] >= size) return line;
    // One that wraps has more than one place, and counts as a whole.
    NSUInteger first = [lay glyphIndexForCharacterAtIndex:t->_starts[line]];
    NSUInteger end = MIN(line + 1 < t->_count ? t->_starts[line + 1] : size, size);
    NSRect from = [lay lineFragmentRectForGlyphAtIndex:first effectiveRange:NULL];
    NSRect to = [lay lineFragmentRectForGlyphAtIndex:[lay glyphIndexForCharacterAtIndex:MAX(end, 1u) - 1] effectiveRange:NULL];
    double h = NSMaxY(to) - from.origin.y;
    return line + (h > 0 ? MIN(MAX((y - t.textContainerOrigin.y - from.origin.y) / h, 0), 1) : 0);
}
- (void)follow {
    StraysListing *t = _text;
    if (!t || self.hidden || !t->_count) return;
    NSRect seen = t.enclosingScrollView.contentView.bounds;
    double top = [self lineAt:seen.origin.y], end = MAX([self lineAt:NSMaxY(seen)], top + 1);
    double room = self.bounds.size.height, full = self.full, tall = MIN((end - top) * MAP_LINE, room);
    // Down to the end of the file the map comes to its own end.
    double rest = t->_count - (end - top), off = full > room && rest > 0 ? MIN(top / rest, 1) * (full - room) : 0;
    off = round(off * 2) / 2;
    if (off != _off) { _off = off; self.needsDisplay = YES; }
    _lens.frame = NSMakeRect(0, top * MAP_LINE - off, self.bounds.size.width, tall);
}
- (void)paintLens {
    _lens.layer.backgroundColor = [_text->_ink[INK] colorWithAlphaComponent:_held ? 0.24 : _over ? 0.18 : 0.11].CGColor;
}
- (void)drawRect:(NSRect)dirty {
    StraysListing *t = _text;
    if (!t || !t->_count) return;
    CGContextRef to = NSGraphicsContext.currentContext.CGContext;
    double w = self.bounds.size.width, room = self.bounds.size.height;
    static CTFontRef font;
    if (!font) font = (CTFontRef)CFBridgingRetain([NSFont monospacedSystemFontOfSize:MAP_LETTER / 0.6 weight:NSFontWeightBold]);
    NSString *all = t.textStorage.string;
    NSUInteger size = all.length, first = MAX(0, (dirty.origin.y + _off) / MAP_LINE), last = MIN(t->_count, (NSUInteger)ceil((NSMaxY(dirty) + _off) / MAP_LINE));
    NSUInteger most = MIN((NSUInteger)((w - MAP_LEFT - MAP_EDGE) / MAP_LETTER), MAP_MOST);
    unichar said[MAP_MOST], out[MAP_MOST];
    CGGlyph glyphs[MAP_MOST];
    CGPoint places[MAP_MOST];
    CGContextSaveGState(to);
    CGContextSetTextMatrix(to, CGAffineTransformMakeScale(1, -1));
    NSUInteger run = 0;
    if (first < last && t->_runs) {
        NSUInteger lo = 0, hi = t->_runs;
        while (lo < hi) { NSUInteger mid = (lo + hi) / 2; if (t->_ends[mid] > t->_starts[first]) hi = mid; else lo = mid + 1; }
        run = lo;
    }
    for (NSUInteger line = first; line < last; line++) {
        double y = line * MAP_LINE - _off;
        if (t->_kinds[line] != SAME) {
            [t->_ink[t->_kinds[line] == IS_NEW ? NEW : GONE] setFill];
            NSRectFill(NSMakeRect(0, y, w - MAP_EDGE, MAP_LINE));
            [t->_ink[t->_kinds[line] == IS_NEW ? NEW_MARK : GONE_MARK] setFill];
            NSRectFill(NSMakeRect(2, y, 2, MAP_LINE));
        }
        NSUInteger from = t->_starts[line], end = MIN(line + 1 < t->_count ? t->_starts[line + 1] : size, size);
        if (from >= end) continue;
        NSUInteger n = MIN(end - from, most), col = 0, have = 0;
        [all getCharacters:said range:NSMakeRange(from, n)];
        NSColor *ink = nil;
        for (NSUInteger i = 0; i <= n; i++) {
            while (run < t->_runs && t->_ends[run] <= from + i) run++;
            NSColor *now = i < n && run < t->_runs ? t->_paints[@(t->_colors[run])][NSForegroundColorAttributeName] : t->_ink[INK];
            if (have && (i == n || now != ink)) {
                CTFontGetGlyphsForCharacters(font, out, glyphs, have);
                CGContextSetFillColorWithColor(to, [ink colorWithAlphaComponent:0.8].CGColor);
                CTFontDrawGlyphs(font, glyphs, places, have, to);
                have = 0;
            }
            if (i == n || col >= most) { if (i < n) continue; break; }
            ink = now;
            unichar c = said[i];
            // Tabs are four wide, as in the code.
            if (c == '\t') { col += 4 - col % 4; continue; }
            if (c > ' ') { out[have] = c; places[have++] = CGPointMake(MAP_LEFT + col * MAP_LETTER, -(y + MAP_LINE - 0.4)); }
            col++;
        }
    }
    CGContextRestoreGState(to);
    [t->_ink[GONE_MARK] setFill];
    for (NSUInteger line = first; line <= last; line++) if (t->_cuts[line]) NSRectFill(NSMakeRect(2, line * MAP_LINE - _off - 0.5, 6, 1));
    // What changed in the whole file, also where the map does not reach now.
    double each = MIN(room / t->_count, MAP_LINE);
    for (NSUInteger line = 0; line <= t->_count; line++) {
        BOOL cut = t->_cuts[line];
        if (!cut && (line == t->_count || t->_kinds[line] == SAME)) continue;
        NSUInteger end = line + 1;
        while (!cut && end < t->_count && t->_kinds[end] == t->_kinds[line] && !t->_cuts[end]) end++;
        [t->_ink[cut && (line == t->_count || t->_kinds[line] == SAME) ? GONE_MARK : t->_kinds[line] == IS_NEW ? NEW_MARK : GONE_MARK] setFill];
        NSRectFill(NSMakeRect(w - 3, MIN(line * each, room - 2), 3, MAX((end - line) * each, 2)));
        line = end - 1;
    }
}
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *a in self.trackingAreas.copy) [self removeTrackingArea:a];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)e { _over = YES; [self paintLens]; }
- (void)mouseExited:(NSEvent *)e { _over = NO; [self paintLens]; }
- (void)mouseDown:(NSEvent *)e {
    StraysListing *t = _text;
    if (!t->_count) return;
    double y = [self convertPoint:e.locationInWindow fromView:nil].y;
    NSRect lens = _lens.frame;
    if (y < lens.origin.y || y > NSMaxY(lens)) {
        // The line that was pressed comes to the middle.
        NSUInteger line = MIN((NSUInteger)MAX((y + _off) / MAP_LINE, 0), t->_count - 1);
        map_scroll(t, MAX(0, map_line_top(t, line) - t.enclosingScrollView.contentSize.height / 2));
        [self follow];
        lens = _lens.frame;
    }
    _grip = MIN(MAX(y - lens.origin.y, 0), lens.size.height);
    _held = YES;
    [self paintLens];
}
- (void)mouseDragged:(NSEvent *)e {
    StraysListing *t = _text;
    if (!_held || !t->_count) return;
    double y = [self convertPoint:e.locationInWindow fromView:nil].y, way = MIN(self.full, self.bounds.size.height) - _lens.frame.size.height;
    if (way <= 0) return;
    double most = MAX(t.frame.size.height - t.enclosingScrollView.contentSize.height, 0);
    map_scroll(t, MIN(MAX((y - _grip) / way, 0), 1) * most);
}
- (void)mouseUp:(NSEvent *)e { _held = NO; [self paintLens]; }
- (void)scrollWheel:(NSEvent *)e { [_text.enclosingScrollView scrollWheel:e]; }
@end

// Around them: the numbers at the left, the map at the right, and the code with its scrollers in what is left.
@interface StraysListingBox : NSView
@end
@implementation StraysListingBox
- (NSView *)hitTest:(NSPoint)p { return strays_covered(self, p) ? nil : [super hitTest:p]; }
@end

@interface StraysListingScroll : NSScrollView
@end
@implementation StraysListingScroll
- (void)setScrollerStyle:(NSScrollerStyle)style { [super setScrollerStyle:NSScrollerStyleOverlay]; }
@end

// One for each side, as both can show code.
typedef struct { StraysListingBox *box; StraysListingScroll *scroll; StraysListing *text; StraysListingNumbers *numbers; StraysListingMap *map; NSTextStorage *store; uint64_t page; double side; BOOL maps; } CodePlace;
static CodePlace g_code[2];
static NSMutableDictionary<NSNumber *, NSNumber *> *g_at;  // how far each page was scrolled
static NSMutableDictionary<NSNumber *, NSValue *> *g_caret;  // and where people were writing in it

static BOOL code_wants(CodePlace *c, NSEvent *e) {
    // In the field of the search every key is its own.
    if (c->text.window.firstResponder != c->text) return YES;
    if (c->text->_edits) {
        // While people write, so is all but what the app does everywhere, such as Command-W and Control-1.
        NSString *key = e.charactersIgnoringModifiers.lowercaseString;
        if (e.modifierFlags & NSEventModifierFlagCommand) {
            switch (e.keyCode) { case 51: case 117: case 123: case 124: case 125: case 126: return YES; default: break; }  // deleting, and the arrows
            return key.length && [@"fgacxvzs" containsString:key];
        }
        if (e.modifierFlags & NSEventModifierFlagControl && key.length) return ![@"`123456789" containsString:key];
        return YES;
    }
    if (e.modifierFlags & NSEventModifierFlagCommand) {
        NSString *key = e.charactersIgnoringModifiers.lowercaseString;
        return [key isEqualToString:@"f"] || [key isEqualToString:@"g"] || [key isEqualToString:@"a"] || ([key isEqualToString:@"c"] && c->text.selectedRange.length);
    }
    return strays_moves_page(e);
}

static CodePlace *code_place(uint32_t which) {
    CodePlace *c = &g_code[which & 1];
    if (c->text) return c;
    if (!g_at) { g_at = [NSMutableDictionary dictionary]; g_caret = [NSMutableDictionary dictionary]; }
    StraysListingBox *box = c->box = [[StraysListingBox alloc] initWithFrame:NSMakeRect(0, 0, 300, 300)];
    box.wantsLayer = YES;
    box.hidden = YES;
    // It ends at the round corners of its panel.
    box.layer.cornerRadius = SHELL_ROUND;
    box.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    box.layer.masksToBounds = YES;
    StraysListingScroll *s = c->scroll = [[StraysListingScroll alloc] initWithFrame:box.bounds];
    s.drawsBackground = NO;
    s.hasVerticalScroller = s.hasHorizontalScroller = YES;
    s.autohidesScrollers = YES;
    s.scrollerStyle = NSScrollerStyleOverlay;
    c->store = [NSTextStorage new];
    NSLayoutManager *layout = [NSLayoutManager new];
    layout.allowsNonContiguousLayout = YES;
    [c->store addLayoutManager:layout];
    NSTextContainer *room = [[NSTextContainer alloc] initWithSize:NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX)];
    [layout addTextContainer:room];
    StraysListing *t = c->text = [[StraysListing alloc] initWithFrame:s.bounds textContainer:room];
    t.editable = NO;
    t.selectable = YES;
    t.drawsBackground = NO;
    t.textContainerInset = NSMakeSize(4, 8);
    t.verticallyResizable = YES;
    t.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    t.usesFindBar = YES;
    t.incrementalSearchingEnabled = YES;
    layout.delegate = t;
    t.delegate = t;
    c->store.delegate = t;
    // Code is written as it is typed.
    t.allowsUndo = YES;
    t->_undos = [NSMutableDictionary dictionary];
    t->_left = [NSMutableDictionary dictionary];
    t.automaticQuoteSubstitutionEnabled = t.automaticDashSubstitutionEnabled = t.automaticTextReplacementEnabled = NO;
    t.automaticSpellingCorrectionEnabled = t.continuousSpellCheckingEnabled = t.grammarCheckingEnabled = NO;
    t.automaticLinkDetectionEnabled = t.automaticDataDetectionEnabled = t.automaticTextCompletionEnabled = t.smartInsertDeleteEnabled = NO;
    t.inlinePredictionType = NSTextInputTraitTypeNo;
    if (@available(macOS 15.0, *)) t.writingToolsBehavior = NSWritingToolsBehaviorNone;
    // A colour of ours for links, and no line under them.
    t.linkTextAttributes = @{NSCursorAttributeName: NSCursor.pointingHandCursor};
    s.documentView = t;
    StraysListingNumbers *n = c->numbers = [[StraysListingNumbers alloc] initWithFrame:NSZeroRect];
    n->_text = t;
    n.clipsToBounds = YES;
    StraysListingMap *m = c->map = [[StraysListingMap alloc] initWithFrame:NSZeroRect];
    m->_text = t;
    m.clipsToBounds = YES;
    m.hidden = YES;
    m->_lens = [[StraysListingLens alloc] initWithFrame:NSZeroRect];
    m->_lens.wantsLayer = YES;
    [m addSubview:m->_lens];
    [box addSubview:s];
    [box addSubview:n];
    [box addSubview:m];
    // They go along when the code scrolls, and when the search comes in over it.
    s.contentView.postsBoundsChangedNotifications = s.contentView.postsFrameChangedNotifications = YES;
    for (NSNotificationName moved in @[NSViewBoundsDidChangeNotification, NSViewFrameDidChangeNotification])
        [NSNotificationCenter.defaultCenter addObserverForName:moved object:s.contentView queue:nil usingBlock:^(NSNotification *x) { n.needsDisplay = YES; [m follow]; }];
    strays_share_keys(box, ^BOOL(NSEvent *e) { return code_wants(c, e); }, ^{ [t.window makeFirstResponder:t]; });
    return c;
}

static double line_top(CodePlace *c, NSUInteger line) {
    if (line >= c->text->_count) return 0;
    if (c->text->_starts[line] >= c->store.length) {
        // The empty line at the end of what is being written.
        if (!line) return 0;
        [c->text.layoutManager ensureLayoutForTextContainer:c->text.textContainer];
        return c->text.layoutManager.extraLineFragmentRect.origin.y + c->text.textContainerOrigin.y;
    }
    // Until all above it is laid out, where it lies is a guess.
    [c->text.layoutManager ensureLayoutForCharacterRange:NSMakeRange(0, c->text->_starts[line] + 1)];
    NSUInteger g = [c->text.layoutManager glyphIndexForCharacterAtIndex:c->text->_starts[line]];
    return [c->text.layoutManager lineFragmentRectForGlyphAtIndex:g effectiveRange:NULL].origin.y + c->text.textContainerOrigin.y;
}
// The numbers take their column and the scroll view what is left. What wraps does so in that width, and a ground under a line
// reaches the end of the panel.
// In a narrow panel the code needs the room of the map.
static const double MAP_LEAST = 460;
// Formatted text has no numbers, and stays in the middle of a wide panel: longer lines are hard to follow.
static const double PROSE_MOST = 760;
static void fit_beside(CodePlace *c) {
    NSRect all = c->box.bounds;
    double side = c->text->_formatted ? 0 : c->side;
    c->numbers.hidden = c->text->_formatted;
    c->numbers.frame = NSMakeRect(0, 0, side, all.size.height);
    BOOL maps = c->maps && !c->text->_formatted && c->text->_count && all.size.width >= MAP_LEAST;
    c->map.hidden = !maps;
    c->map.frame = NSMakeRect(all.size.width - MAP_W, 0, MAP_W, all.size.height);
    c->scroll.frame = NSMakeRect(side, 0, MAX(all.size.width - side - (maps ? MAP_W : 0), 0), all.size.height);
    [c->scroll tile];
    double w = MAX(c->scroll.contentView.bounds.size.width, 1);
    BOOL wraps = c->text.textContainer.widthTracksTextView;
    NSSize edge = c->text->_formatted ? NSMakeSize(MAX(9, floor((w - PROSE_MOST) / 2)), 14) : NSMakeSize(4, 8);
    if (!NSEqualSizes(c->text.textContainerInset, edge)) c->text.textContainerInset = edge;
    // What can be written in is as high as its place, so a press under the last line lands in it.
    NSSize least = NSMakeSize(w, c->text->_edits ? c->scroll.contentView.bounds.size.height : 0);
    if (!NSEqualSizes(c->text.minSize, least)) c->text.minSize = least;
    if (c->text.frame.size.height < least.height) [c->text setFrameSize:NSMakeSize(c->text.frame.size.width, least.height)];
    if (wraps) c->text.textContainer.size = NSMakeSize(MAX(w - 2 * c->text.textContainerInset.width, 1), CGFLOAT_MAX);
    if (wraps ? c->text.frame.size.width != w : c->text.frame.size.width < w) [c->text setFrameSize:NSMakeSize(w, c->text.frame.size.height)];
    [c->map follow];
}
static void scroll_to(CodePlace *c, double y) {
    // What is above has to be laid out first, or it moves when it is.
    [c->text.layoutManager ensureLayoutForBoundingRect:NSMakeRect(0, 0, c->text.bounds.size.width, y + c->scroll.contentSize.height) inTextContainer:c->text.textContainer];
    [c->text sizeToFit];
    NSClipView *clip = c->scroll.contentView;
    [clip scrollToPoint:[clip constrainBoundsRect:(NSRect){{0, y}, clip.bounds.size}].origin];
    [c->scroll reflectScrolledClipView:clip];
    c->numbers.needsDisplay = YES;
    [c->map follow];
}
// What was typed can need more room for the numbers, and the map shows it too.
static void fit_numbers(CodePlace *c) {
    int digits = 1;
    for (NSUInteger x = c->text->_count; x >= 10; x /= 10) digits++;
    double side = 30 + 7 * MAX(digits, 3);
    if (side != c->side) { c->side = side; fit_beside(c); }
}
static void code_resized(StraysListing *t) {
    for (int i = 0; i < 2; i++) if (g_code[i].text == t) {
        fit_numbers(&g_code[i]);
        g_code[i].numbers.needsDisplay = g_code[i].map.needsDisplay = YES;
        t.needsDisplay = YES;
        [g_code[i].map follow];
    }
}
static double map_line_top(StraysListing *t, NSUInteger line) { for (int i = 0; i < 2; i++) if (g_code[i].text == t) return line_top(&g_code[i], line); return 0; }
static void map_scroll(StraysListing *t, double y) { for (int i = 0; i < 2; i++) if (g_code[i].text == t) scroll_to(&g_code[i], y); }
static double scrolled(CodePlace *c) { return c->scroll.contentView.bounds.origin.y; }

// `lines`: from which line, how many and what they are, three numbers each.
void strays_code_text(uint32_t which, uint64_t page, const uint8_t *path, uint64_t path_len, const uint8_t *text, uint64_t len, const uint32_t *runs, uint64_t n, const uint32_t *lines, uint64_t line_n,
                      const uint32_t *inks, uint64_t ink_count, const uint8_t *note, uint64_t note_len, uint32_t look, uint64_t seen) {
    @autoreleasepool {
        if (ink_count < INKS) return;
        CodePlace *c = code_place(which);
        StraysListing *t = c->text;
        BOOL same = c->page == page, formatted = look & 1, wraps = look & 2, edits = (look & 8) && !formatted && !note_len;
        // Something was typed that Strays has not heard of: this text is older, and the next one is on its way.
        if (same && t->_edits && t->_typed > t->_filled && seen < t->_typed) return;
        NSString *all = strays_text(text, len);
        // Only its colours are new, so nothing moves under whoever writes.
        BOOL stays = same && edits && t->_edits && wraps == t.textContainer.widthTracksTextView && [c->store.string isEqualToString:all];
        if (!stays) {
            if (t->_edits) { [t breakUndoCoalescing]; g_caret[@(c->page)] = [NSValue valueWithRange:t.selectedRange]; t->_left[@(c->page)] = [c->store.string copy]; }
            // What people did can only be undone in the text they did it in.
            if (![t->_left[@(page)] isEqualToString:all]) [t->_undos removeObjectForKey:@(page)];
            [t->_left removeObjectForKey:@(page)];
        }
        // The line at the top stays there, also when lines that are gone come in above it.
        uint32_t kept = 0;
        double off = 0;
        if (same && t->_count) {
            for (NSUInteger i = [t lineOf:[t characterIndexForInsertionAtPoint:NSMakePoint(0, scrolled(c) + 1)]]; i < t->_count; i++)
                if (t->_numbers[i]) { kept = t->_numbers[i]; off = scrolled(c) - line_top(c, i); break; }
        } else if (c->page) g_at[@(c->page)] = @(scrolled(c));
        // Without lines it stays as far down as it was.
        double down = same && !t->_count ? scrolled(c) : 0;
        c->page = page;
        t->_filling = YES;
        t->_page = page;
        t->_edits = edits;
        BOOL toned = !stays || ![t->_ink[INK] isEqual:color_of(inks[INK])];
        for (int i = 0; i < INKS; i++) t->_ink[i] = color_of(inks[i]);

        t->_formatted = formatted;
        c->maps = look & 4;
        if (!stays) {
            t.editable = edits;
            t.richText = formatted;
            t.insertionPointColor = t->_ink[INK];
            t.horizontallyResizable = !wraps;
            t.textContainer.widthTracksTextView = wraps;
            if (!wraps) t.textContainer.size = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
        }

        NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
        p.lineSpacing = 2;
        p.defaultTabInterval = 28;
        p.tabStops = @[];
        NSDictionary *plain = @{NSFontAttributeName: code_font(12), NSForegroundColorAttributeName: t->_ink[INK], NSParagraphStyleAttributeName: p};
        NSMutableAttributedString *say = stays ? nil : [[NSMutableAttributedString alloc] initWithString:all attributes:plain];
        // The runs count bytes, and the text of macOS counts in pairs of them.
        free(t->_ends); free(t->_colors);
        t->_ends = calloc(n / 2 + 1, sizeof *t->_ends);
        t->_colors = calloc(n / 2 + 1, sizeof *t->_colors);
        t->_runs = 0;
        t->_paints = [NSMutableDictionary dictionary];
        uint64_t at = 0;
        NSUInteger from = 0;
        for (uint64_t i = 0; i + 1 < n; i += 2) {
            uint64_t end = MIN(len, at + runs[i]);
            NSUInteger units = 0;
            for (uint64_t b = at; b < end; b++) if ((text[b] & 0xC0) != 0x80) units += text[b] >= 0xF0 ? 2 : 1;
            if (from + units > all.length) break;
            at = end;
            from += units;
            if (!units) continue;
            t->_ends[t->_runs] = from;
            t->_colors[t->_runs++] = runs[i + 1];
            if (!t->_paints[@(runs[i + 1])]) t->_paints[@(runs[i + 1])] = @{NSForegroundColorAttributeName: color_of(runs[i + 1])};
        }

        // Where each line starts, before the words under it.
        NSUInteger count = 1, size = all.length;
        for (uint64_t b = 0; b < len; b++) if (text[b] == '\n') count++;
        // The end of the last line is not a line of its own, but where people write they can go there.
        if (len && text[len - 1] == '\n' && !edits) count--;
        free(t->_starts); free(t->_numbers); free(t->_kinds); free(t->_cuts);
        t->_cuts = calloc(count + 1, 1);
        t->_starts = calloc(count, sizeof *t->_starts);
        t->_numbers = calloc(count, sizeof *t->_numbers);
        t->_kinds = calloc(count, 1);
        t->_count = count;
        NSUInteger line = 0, unit = 0;
        for (uint64_t b = 0; b < len && line + 1 < count; b++) {
            if ((text[b] & 0xC0) != 0x80) unit += text[b] >= 0xF0 ? 2 : 1;
            if (text[b] == '\n') t->_starts[++line] = MIN(unit, size);
        }
        for (uint64_t i = 0; i + 2 < line_n; i += 3) {
            if (!lines[i + 1] && lines[i + 2] == IS_GONE) t->_cuts[MIN(lines[i], count)] = 1;
            for (uint64_t k = lines[i]; k < (uint64_t)lines[i] + lines[i + 1] && k < count; k++) t->_kinds[k] = lines[i + 2] == IS_GONE ? IS_GONE : IS_NEW;
        }
        uint32_t no = 0;
        for (NSUInteger i = 0; i < count; i++) t->_numbers[i] = t->_kinds[i] == IS_GONE ? 0 : ++no;
        if (note_len) [say appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n\n" stringByAppendingString:strays_text(note, note_len)]
            attributes:@{NSFontAttributeName: [NSFont systemFontOfSize:12 weight:NSFontWeightMedium], NSForegroundColorAttributeName: t->_ink[DIM]}]];

        // Only words, so there is no line to count.
        if (!len && note_len) t->_count = 0;
        if (formatted) {
            t->_count = 0;
            fit_beside(c);
            const uint32_t those[] = {inks[INK], inks[DIM], inks[CARD], inks[LINK], inks[RULE]};
            NSAttributedString *made = strays_marked(all, strays_text(path, path_len), those, MAX(80, t.textContainer.size.width - 12));
            // Without it the text shows as it is.
            if (made) [say replaceCharactersInRange:NSMakeRange(0, all.length) withAttributedString:made];
            [c->store setAttributedString:say];
            [t setSelectedRange:NSMakeRange(0, 0)];
            scroll_to(c, same ? down : [g_at[@(page)] doubleValue]);
            t->_filling = NO;
            t.needsDisplay = YES;
            return;
        }

        int digits = 1;
        for (uint32_t x = no; x >= 10; x /= 10) digits++;
        c->side = 30 + 7 * MAX(digits, 3);
        fit_beside(c);
        if (stays) {
            if (toned) { [c->store addAttribute:NSForegroundColorAttributeName value:t->_ink[INK] range:NSMakeRange(0, c->store.length)]; t.typingAttributes = plain; t.insertionPointColor = t->_ink[INK]; }
            t->_filling = NO;
            t.needsDisplay = c->numbers.needsDisplay = c->map.needsDisplay = YES;
            [c->map paintLens];
            return;
        }
        [c->store setAttributedString:say];
        NSRange caret = edits ? [g_caret[@(page)] rangeValue] : NSMakeRange(0, 0);
        [t setSelectedRange:NSMaxRange(caret) <= c->store.length ? caret : NSMakeRange(c->store.length, 0)];
        t.typingAttributes = plain;
        t->_filled = t->_typed;
        double y = same ? 0 : [g_at[@(page)] doubleValue];
        if (kept) for (NSUInteger i = kept - 1; i < count; i++) if (t->_numbers[i] == kept) { y = line_top(c, i) + off; break; }
        c->map.needsDisplay = YES;
        [c->map paintLens];
        scroll_to(c, y);
        t->_filling = NO;
        t.needsDisplay = YES;
    }
}

// What people typed in pages that are not saved is asked for before Strays quits, see strays_tty_leave.
static uint32_t g_unsaved;
void strays_code_unsaved(uint32_t n) { g_unsaved = n; }
uint32_t strays_code_waiting(void) { return g_unsaved; }

// For test runs: types, as the keys would.
void strays_code_type(uint32_t which, const uint8_t *text, uint64_t len) {
    @autoreleasepool {
        StraysListing *t = code_place(which)->text;
        [t.window makeFirstResponder:t];
        NSString *say = strays_text(text, len);
        if ([say isEqualToString:@"<undo>"]) [t.undoManager undo];
        else if ([say isEqualToString:@"<redo>"]) [t.undoManager redo];
        else if ([say isEqualToString:@"<enter>"]) [t insertNewline:nil];
        else if ([say isEqualToString:@"<tab>"]) [t insertTab:nil];
        else if ([say isEqualToString:@"<back>"]) [t deleteBackward:nil];
        else if ([say isEqualToString:@"<all>"]) [t selectAll:nil];
        else if ([say isEqualToString:@"<out>"]) [t insertBacktab:nil];
        else if ([say isEqualToString:@"<end>"]) [t moveToEndOfDocument:nil];
        else if ([say isEqualToString:@"<save>"]) strays_post(STRAYS_EV_KEEP, t->_page, 0, nil);
        else [t insertText:say replacementRange:t.selectedRange];
    }
}

// Shows a line by its number, a third of the way down, and lights it up for a moment.
void strays_code_line(uint32_t which, uint32_t line) {
    @autoreleasepool {
        CodePlace *c = code_place(which);
        StraysListing *t = c->text;
        for (NSUInteger i = line ? line - 1 : 0; i < t->_count; i++) {
            if (t->_numbers[i] != line) continue;
            scroll_to(c, MAX(0, line_top(c, i) - c->scroll.contentSize.height / 3));
            NSUInteger end = i + 1 < t->_count ? t->_starts[i + 1] - 1 : c->store.length;
            NSRange r = NSMakeRange(t->_starts[i], end > t->_starts[i] ? end - t->_starts[i] : 0);
            [t setSelectedRange:r];
            return;
        }
    }
}

void strays_code_place(uint32_t which, uint64_t host, float x, float y, float w, float h, uint32_t softly) {
    @autoreleasepool {
        NSView *root = strays_window(host).contentView;
        if (!root) return;
        CodePlace *c = code_place(which);
        c->box.frame = NSMakeRect(x, root.bounds.size.height - y - h, w, h);
        fit_beside(c);
        strays_cover_view(c->box);
        if (c->box.superview != root) { [root addSubview:c->box]; strays_drop_front(); }
        c->numbers.needsDisplay = YES;
        // On a panel that slides in it is there from the start.
        if (softly) strays_fade(c->box, YES); else strays_at_once(c->box, YES);
    }
}

void strays_code_hide(uint32_t which, uint32_t softly) {
    CodePlace *c = &g_code[which & 1];
    if (!c->box || c->box.hidden) return;
    strays_let_keys_go(c->box);
    if (softly) strays_leave(c->box, which); else strays_at_once(c->box, NO);
}

void strays_code_cover(void) { for (int i = 0; i < 2; i++) strays_cover_view(g_code[i].box); }
void strays_code_dim(BOOL on) { for (int i = 0; i < 2; i++) g_code[i].box.alphaValue = on ? 0.35 : 1; }

// For test runs: how many lines there are, and the number of the one at the top.
uint32_t strays_code_state(uint32_t which, uint32_t *top) {
    CodePlace *c = &g_code[which & 1];
    *top = 0;
    if (!c->text || c->box.hidden) return 0;
    NSUInteger i = [c->text lineOf:[c->text characterIndexForInsertionAtPoint:NSMakePoint(0, scrolled(c) + 1)]];
    *top = i < c->text->_count ? c->text->_numbers[i] : 0;
    return (uint32_t)c->text->_count;
}

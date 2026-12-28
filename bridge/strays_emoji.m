// The emoji picker: a popover with a search and every emoji this macOS can draw. It knows nothing of what the emoji is for,
// so anything can use it: a view and a rectangle to point at, and a block that hears what was chosen.
#if !__has_feature(objc_arc)
#error "strays_emoji.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <CoreText/CoreText.h>
#include "strays_bridge.h"
#include "strays_inside.h"
#include "strays_emoji_data.h"

enum { COUNT = sizeof STRAYS_EMOJI / sizeof *STRAYS_EMOJI, GROUPS = 9, RECENT_MOST = 16 };
static const double WIDE = 330, HIGH = 340, CELL = 36, SIDE = 10, HEAD = 26;
static NSString *const RECENT = @"recentEmoji";

// In the order of T_: search, no icon, recent, then the name of each group.
enum { T_SEARCH, T_NONE, T_RECENT, T_GROUP };
static NSArray<NSString *> *g_say;
static BOOL g_spanish;

void strays_emoji_words(const uint8_t *words, uint64_t len, uint32_t spanish) {
    @autoreleasepool { g_say = strays_list(words, len); g_spanish = spanish != 0; }
}
static NSString *say(NSUInteger i) { return i < g_say.count ? g_say[i] : @""; }

// One glyph, and not the box for a missing one: a newer emoji would show as that, or as its pieces.
static BOOL can_draw(NSString *face) {
    static NSDictionary *look;
    if (!look) look = @{NSFontAttributeName: [NSFont fontWithName:@"AppleColorEmoji" size:22] ?: [NSFont systemFontOfSize:22]};
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)[[NSAttributedString alloc] initWithString:face attributes:look]);
    BOOL ok = CTLineGetGlyphCount(line) == 1;
    if (ok) {
        CTRunRef run = CFArrayGetValueAtIndex(CTLineGetGlyphRuns(line), 0);
        CGGlyph g = 0;
        CTRunGetGlyphs(run, CFRangeMake(0, 1), &g);
        NSString *font = CFBridgingRelease(CTFontCopyPostScriptName(CFDictionaryGetValue(CTRunGetAttributes(run), kCTFontAttributeName)));
        ok = g != 0 && [font hasPrefix:@"AppleColorEmoji"];
    }
    CFRelease(line);
    return ok;
}

// Numbers in STRAYS_EMOJI of those that can be drawn.
static NSArray<NSNumber *> *all_emoji(void) {
    static NSArray *all;
    if (all) return all;
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:COUNT];
    for (int i = 0; i < COUNT; i++) if (can_draw(@(STRAYS_EMOJI[i].face))) [out addObject:@(i)];
    return all = out;
}

static NSString *plain(NSString *s) {
    return [s stringByFoldingWithOptions:NSDiacriticInsensitiveSearch | NSCaseInsensitiveSearch locale:nil];
}

// How well an emoji answers a search: 0 = its name, 1 = a whole word, 2 = the start of one, -1 = not at all. Each word typed must be found.
static int answers(int i, NSArray<NSString *> *typed, NSString *whole) {
    if ([plain(@(STRAYS_EMOJI[i].en)) isEqualToString:whole] || [plain(@(STRAYS_EMOJI[i].es)) isEqualToString:whole]) return 0;
    NSString *words = [NSString stringWithFormat:@" %s ", STRAYS_EMOJI[i].words];
    int worst = 1;
    for (NSString *w in typed) {
        if ([words containsString:[NSString stringWithFormat:@" %@ ", w]]) continue;
        if (![words containsString:[@" " stringByAppendingString:w]]) return -1;
        worst = 2;
    }
    return worst;
}

@interface StraysEmojiCell : NSCollectionViewItem
@end
@implementation StraysEmojiCell
- (void)loadView {
    NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, CELL, CELL)];
    v.wantsLayer = YES;
    v.layer.cornerRadius = 8;
    NSTextField *face = [NSTextField labelWithString:@""];
    face.font = [NSFont systemFontOfSize:22];
    face.alignment = NSTextAlignmentCenter;
    face.frame = NSMakeRect(0, (CELL - 28) / 2, CELL, 28);
    [v addSubview:face];
    self.textField = face;
    self.view = v;
}
- (void)tone { self.view.layer.backgroundColor = self.selected ? [NSColor.controlAccentColor colorWithAlphaComponent:0.55].CGColor : NSColor.clearColor.CGColor; }
- (void)setSelected:(BOOL)on { [super setSelected:on]; [self tone]; }
@end

@interface StraysEmojiHead : NSView <NSCollectionViewElement>
@property NSTextField *name;
@end
@implementation StraysEmojiHead
- (instancetype)initWithFrame:(NSRect)r {
    if (!(self = [super initWithFrame:r])) return nil;
    self.name = [NSTextField labelWithString:@""];
    self.name.font = [NSFont systemFontOfSize:11 weight:NSFontWeightSemibold];
    self.name.textColor = NSColor.secondaryLabelColor;
    self.name.frame = NSMakeRect(SIDE + 6, 4, r.size.width - 2 * SIDE, 16);
    self.name.autoresizingMask = NSViewWidthSizable;
    [self addSubview:self.name];
    return self;
}
@end

// The search keeps the keyboard; the arrows it does not need move over the emoji.
@interface StraysEmojiGrid : NSCollectionView
@end
@implementation StraysEmojiGrid {
    NSIndexPath *_down;
}
- (BOOL)acceptsFirstResponder { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (NSIndexPath *)under:(NSEvent *)e { return [self indexPathForItemAtPoint:[self convertPoint:e.locationInWindow fromView:nil]]; }
// macOS only tells of a press on one that was not lit yet, and the best answer of a search always is.
- (void)mouseDown:(NSEvent *)e {
    _down = [self under:e];
    if (_down) self.selectionIndexPaths = [NSSet setWithObject:_down];
}
- (void)mouseDragged:(NSEvent *)e {}
- (void)mouseUp:(NSEvent *)e {
    NSIndexPath *p = _down;
    _down = nil;
    if (p && [p isEqual:[self under:e]]) [self.delegate collectionView:self didSelectItemsAtIndexPaths:[NSSet setWithObject:p]];
}
@end

@interface StraysEmoji : NSViewController <NSCollectionViewDataSource, NSCollectionViewDelegate, NSSearchFieldDelegate, NSPopoverDelegate>
@property NSPopover *pop;
@property NSSearchField *search;
@property StraysEmojiGrid *grid;
@property NSTextField *nothing;
@property BOOL can_clear;
@property (copy) void (^picked)(NSString *);
@property NSArray<NSArray<NSNumber *> *> *rows;  // one list for each heading
@property NSArray<NSString *> *heads;
@end
static StraysEmoji *g_emoji;  // the one that shows

@implementation StraysEmoji

- (void)loadView {
    NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, WIDE, HIGH)];
    double right = SIDE;
    if (self.can_clear) {
        NSButton *none = [NSButton buttonWithTitle:say(T_NONE) target:self action:@selector(clear:)];
        double w = ceil(none.fittingSize.width);
        none.frame = NSMakeRect(WIDE - SIDE - w, HIGH - SIDE - 26, w, 26);
        [v addSubview:none];
        right += w + 8;
    }
    self.search = [[NSSearchField alloc] initWithFrame:NSMakeRect(SIDE, HIGH - SIDE - 26, WIDE - SIDE - right, 26)];
    self.search.placeholderString = say(T_SEARCH);
    self.search.delegate = self;
    [v addSubview:self.search];

    NSCollectionViewFlowLayout *flow = [NSCollectionViewFlowLayout new];
    flow.itemSize = NSMakeSize(CELL, CELL);
    flow.minimumInteritemSpacing = 0;
    flow.minimumLineSpacing = 0;
    flow.sectionInset = NSEdgeInsetsMake(0, SIDE, 4, SIDE);
    flow.headerReferenceSize = NSMakeSize(WIDE, HEAD);
    self.grid = [[StraysEmojiGrid alloc] initWithFrame:NSMakeRect(0, 0, WIDE, HIGH - 46)];
    self.grid.collectionViewLayout = flow;
    self.grid.dataSource = self;
    self.grid.delegate = self;
    self.grid.selectable = YES;
    self.grid.backgroundColors = @[NSColor.clearColor];
    [self.grid registerClass:StraysEmojiCell.class forItemWithIdentifier:@"cell"];
    [self.grid registerClass:StraysEmojiHead.class forSupplementaryViewOfKind:NSCollectionElementKindSectionHeader withIdentifier:@"head"];
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, WIDE, HIGH - 46)];
    scroll.documentView = self.grid;
    scroll.hasVerticalScroller = YES;
    scroll.scrollerStyle = NSScrollerStyleOverlay;  // the other kind would take the last column
    scroll.drawsBackground = NO;
    [v addSubview:scroll];

    self.nothing = [NSTextField labelWithString:@"🤷"];
    self.nothing.font = [NSFont systemFontOfSize:34];
    self.nothing.alignment = NSTextAlignmentCenter;
    self.nothing.frame = NSMakeRect(0, (HIGH - 46) / 2 - 20, WIDE, 44);
    self.nothing.hidden = YES;
    [v addSubview:self.nothing];
    self.view = v;
    [self find];
}

// Fills the grid: everything by group, or what answers the search, the best first.
- (void)find {
    NSString *whole = [plain(self.search.stringValue) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    NSMutableArray *rows = [NSMutableArray array], *heads = [NSMutableArray array];
    if (whole.length) {
        NSArray *typed = [[whole componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceCharacterSet] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"length > 0"]];
        NSArray<NSMutableArray *> *by = @[[NSMutableArray array], [NSMutableArray array], [NSMutableArray array]];
        for (NSNumber *n in all_emoji()) { int a = answers(n.intValue, typed, whole); if (a >= 0) [by[(NSUInteger)a] addObject:n]; }
        NSArray *found = [[by[0] arrayByAddingObjectsFromArray:by[1]] arrayByAddingObjectsFromArray:by[2]];
        if (found.count) { [rows addObject:found]; [heads addObject:@""]; }
    } else {
        NSMutableArray *late = [NSMutableArray array];
        for (NSString *face in [NSUserDefaults.standardUserDefaults stringArrayForKey:RECENT])
            for (NSNumber *n in all_emoji()) if ([@(STRAYS_EMOJI[n.intValue].face) isEqualToString:face]) { [late addObject:n]; break; }
        if (late.count) { [rows addObject:late]; [heads addObject:say(T_RECENT)]; }
        for (NSUInteger g = 0; g < GROUPS; g++) {
            NSMutableArray *in = [NSMutableArray array];
            for (NSNumber *n in all_emoji()) if (STRAYS_EMOJI[n.intValue].group == g) [in addObject:n];
            if (in.count) { [rows addObject:in]; [heads addObject:say(T_GROUP + g)]; }
        }
    }
    self.rows = rows; self.heads = heads;
    ((NSCollectionViewFlowLayout *)self.grid.collectionViewLayout).headerReferenceSize = NSMakeSize(WIDE, whole.length ? 4 : HEAD);
    [self.grid reloadData];
    self.nothing.hidden = rows.count > 0;
    // Return takes the best answer. Without a search it would be a surprise.
    self.grid.selectionIndexPaths = whole.length && rows.count ? [NSSet setWithObject:[NSIndexPath indexPathForItem:0 inSection:0]] : [NSSet set];
    [self.grid scrollPoint:NSZeroPoint];
}

- (NSInteger)numberOfSectionsInCollectionView:(NSCollectionView *)v { return (NSInteger)self.rows.count; }
- (NSInteger)collectionView:(NSCollectionView *)v numberOfItemsInSection:(NSInteger)s { return (NSInteger)self.rows[(NSUInteger)s].count; }
- (int)at:(NSIndexPath *)p { return self.rows[(NSUInteger)p.section][(NSUInteger)p.item].intValue; }
- (NSCollectionViewItem *)collectionView:(NSCollectionView *)v itemForRepresentedObjectAtIndexPath:(NSIndexPath *)p {
    NSCollectionViewItem *cell = [v makeItemWithIdentifier:@"cell" forIndexPath:p];
    int i = [self at:p];
    NSString *name = @(g_spanish ? STRAYS_EMOJI[i].es : STRAYS_EMOJI[i].en);
    cell.textField.stringValue = @(STRAYS_EMOJI[i].face);
    cell.view.toolTip = name;
    cell.textField.accessibilityLabel = name;
    [(StraysEmojiCell *)cell tone];
    return cell;
}
- (NSView *)collectionView:(NSCollectionView *)v viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)p {
    StraysEmojiHead *head = [v makeSupplementaryViewOfKind:kind withIdentifier:@"head" forIndexPath:p];
    head.name.stringValue = self.heads[(NSUInteger)p.section];
    return head;
}
// Only a press comes here: the arrows set the selection themselves.
- (void)collectionView:(NSCollectionView *)v didSelectItemsAtIndexPaths:(NSSet<NSIndexPath *> *)on { if (on.count) [self take:on.anyObject]; }

- (void)take:(NSIndexPath *)p {
    NSString *face = @(STRAYS_EMOJI[[self at:p]].face);
    NSMutableArray *late = [([NSUserDefaults.standardUserDefaults stringArrayForKey:RECENT] ?: @[]) mutableCopy];
    [late removeObject:face];
    [late insertObject:face atIndex:0];
    if (late.count > RECENT_MOST) [late removeObjectsInRange:NSMakeRange(RECENT_MOST, late.count - RECENT_MOST)];
    [NSUserDefaults.standardUserDefaults setObject:late forKey:RECENT];
    [self give:face];
}
- (void)clear:(id)sender { [self give:@""]; }
- (void)give:(NSString *)face {
    void (^picked)(NSString *) = self.picked;
    self.picked = nil;
    [self.pop close];
    if (picked) picked(face);
}

- (void)controlTextDidChange:(NSNotification *)n { [self find]; }
- (BOOL)control:(NSControl *)c textView:(NSTextView *)t doCommandBySelector:(SEL)sel {
    if (sel == @selector(cancelOperation:)) { [self.pop close]; return YES; }
    NSIndexPath *on = self.grid.selectionIndexPaths.anyObject;
    if (sel == @selector(insertNewline:)) { if (on) [self take:on]; return YES; }
    if (sel == @selector(moveDown:)) { [self go:on ? 0 : 1 down:1]; return YES; }
    if (sel == @selector(moveUp:)) { [self go:0 down:-1]; return YES; }
    // Sideways they walk only once an emoji is lit; before that they belong to the text.
    if (on && sel == @selector(moveRight:)) { [self go:1 down:0]; return YES; }
    if (on && sel == @selector(moveLeft:)) { [self go:-1 down:0]; return YES; }
    return NO;
}

- (void)go:(int)by down:(int)down {
    NSMutableArray<NSIndexPath *> *all = [NSMutableArray array];
    for (NSUInteger s = 0; s < self.rows.count; s++) for (NSUInteger i = 0; i < self.rows[s].count; i++) [all addObject:[NSIndexPath indexPathForItem:(NSInteger)i inSection:(NSInteger)s]];
    if (!all.count) return;
    NSIndexPath *on = self.grid.selectionIndexPaths.anyObject;
    NSInteger at = on ? (NSInteger)[all indexOfObject:on] : -1, to = at + by, n = (NSInteger)all.count;
    if (down && on) {
        // The nearest one in the next row, which may lie under another heading.
        NSRect from = [self.grid layoutAttributesForItemAtIndexPath:on].frame;
        double row = NAN, best = INFINITY;
        to = at;
        for (NSInteger i = at + down; i >= 0 && i < n; i += down) {
            NSRect r = [self.grid layoutAttributesForItemAtIndexPath:all[(NSUInteger)i]].frame;
            if (r.origin.y == from.origin.y) continue;
            if (isnan(row)) row = r.origin.y; else if (r.origin.y != row) break;
            if (fabs(r.origin.x - from.origin.x) < best) { best = fabs(r.origin.x - from.origin.x); to = i; }
        }
    }
    if (to < 0 || to >= n) return;
    self.grid.selectionIndexPaths = [NSSet setWithObject:all[(NSUInteger)to]];
    [self.grid scrollRectToVisible:NSInsetRect([self.grid layoutAttributesForItemAtIndexPath:all[(NSUInteger)to]].frame, 0, -HEAD)];
}

- (void)popoverDidClose:(NSNotification *)n { if (g_emoji == self) g_emoji = nil; }
@end

NSWindow *strays_emoji_window(void) { return g_emoji.viewIfLoaded.window; }

void strays_emoji_show(NSView *by, NSRect at, NSRectEdge edge, BOOL can_clear, void (^picked)(NSString *)) {
    [g_emoji.pop close];
    StraysEmoji *e = g_emoji = [StraysEmoji new];
    e.can_clear = can_clear;
    e.picked = picked;
    e.pop = [NSPopover new];
    e.pop.behavior = NSPopoverBehaviorTransient;
    e.pop.animates = !strays_less_motion();
    e.pop.contentViewController = e;
    e.pop.contentSize = NSMakeSize(WIDE, HIGH);
    e.pop.delegate = e;
    [e.pop showRelativeToRect:at ofView:by preferredEdge:edge];
    [e.view.window makeKeyWindow];
    [e.view.window makeFirstResponder:e.search];
    strays_popover_keys(e.pop);
}

// Beside a rectangle of the window, in points from its top left. What is chosen comes as STRAYS_EV_EMOJI.
void strays_emoji_pick(uint64_t host, float x, float y, float w, float h, uint32_t can_clear) {
    @autoreleasepool {
        NSView *root = strays_window(host).contentView;
        if (!root) return;
        NSRect at = NSMakeRect(x, root.flipped ? y : root.bounds.size.height - y - h, w, h);
        strays_emoji_show(root, at, NSRectEdgeMaxX, can_clear != 0, ^(NSString *face) {
            strays_post(STRAYS_EV_EMOJI, 0, 0, [face dataUsingEncoding:NSUTF8StringEncoding]);
        });
    }
}

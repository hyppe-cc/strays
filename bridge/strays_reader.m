// What the reader shows as native views over the canvas: text and Markdown, to scroll and select.
// The PDF view is shared with the preview window and lives in strays_native.m. Colours come from Blood, see `Tone.code`.
#if !__has_feature(objc_arc)
#error "strays_reader.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <ImageIO/ImageIO.h>
#include <math.h>
#include "strays_bridge.h"
#include "strays_inside.h"

enum { INK, DIM, CARD, LINK, RIM, INKS };
static NSColor *g_ink[INKS];

static NSColor *color_of(uint32_t c) {
    return [NSColor colorWithSRGBRed:(c >> 16 & 255) / 255.0 green:(c >> 8 & 255) / 255.0 blue:(c & 255) / 255.0 alpha:1];
}

// ---- Fonts --------------------------------------------------------------------------------

// 13 medium is the text of the app and 12 medium its code. Only headings go beyond, see docs/DESIGN.md.
static NSFont *plain_font(double size, BOOL bold, BOOL slanted) {
    NSFont *f = [NSFont systemFontOfSize:size weight:bold ? NSFontWeightBold : NSFontWeightMedium];
    return slanted ? [NSFontManager.sharedFontManager convertFont:f toHaveTrait:NSItalicFontMask] : f;
}
static NSFont *code_font(double size) { return [NSFont monospacedSystemFontOfSize:size weight:NSFontWeightMedium]; }
static NSFont *heading_font(NSInteger level) {
    return [NSFont systemFontOfSize:level == 1 ? 20 : level == 2 ? 17 : level == 3 ? 15 : 13 weight:NSFontWeightSemibold];
}

// ---- Markdown -----------------------------------------------------------------------------

// Only these leave the app, and only by a click. A note from anywhere must not start whatever it likes.
static BOOL may_open(NSURL *u) { return [@[@"http", @"https", @"mailto"] containsObject:u.scheme.lowercaseString ?: @""]; }

// A picture beside the file. One from the network is never asked for: that would tell its server who reads.
static NSAttributedString *picture(NSURL *u, double room) {
    if (!u.isFileURL) return nil;
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)u, NULL);
    if (!src) return nil;
    CGImageRef img = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)@{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceCreateThumbnailWithTransform: @YES, (id)kCGImageSourceThumbnailMaxPixelSize: @900});
    CFRelease(src);
    if (!img) return nil;
    double w = CGImageGetWidth(img) / 2.0, h = CGImageGetHeight(img) / 2.0, k = MIN(1, room / MAX(w, 1));
    NSTextAttachment *a = [NSTextAttachment new];
    a.image = [[NSImage alloc] initWithCGImage:img size:NSMakeSize(w, h)];
    a.bounds = NSMakeRect(0, 0, round(w * k), round(h * k));
    CGImageRelease(img);
    return [NSAttributedString attributedStringWithAttachment:a];
}

static NSString *without_tags(NSString *s) {
    static NSRegularExpression *tag;
    if (!tag) tag = [NSRegularExpression regularExpressionWithPattern:@"<!--.*?-->|</?[A-Za-z][^>]*>" options:NSRegularExpressionDotMatchesLineSeparators error:nil];
    return [tag stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@""];
}

static NSTextBlock *box(NSColor *fill, double pad) {
    NSTextBlock *b = [NSTextBlock new];
    b.backgroundColor = fill;
    [b setContentWidth:100 type:NSTextBlockPercentageValueType];
    [b setWidth:pad type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockPadding];
    return b;
}

// The settings some tools keep between two lines of dashes at the top. For Markdown they would be a heading.
static NSString *take_front(NSString **text) {
    if (![*text hasPrefix:@"---\n"]) return nil;
    NSRange end = [*text rangeOfString:@"\n---\n" options:0 range:NSMakeRange(3, (*text).length - 3)];
    if (end.location == NSNotFound) return nil;
    NSString *front = end.location > 4 ? [*text substringWithRange:NSMakeRange(4, end.location - 4)] : @"";
    *text = [*text substringFromIndex:NSMaxRange(end)];
    return front;
}

static void add_front(NSMutableAttributedString *out, NSString *front) {
    if (!front.length) return;
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
    p.textBlocks = @[box(g_ink[CARD], 8)];
    [out appendAttributedString:[[NSAttributedString alloc] initWithString:[front stringByAppendingString:@"\n"]
        attributes:@{NSFontAttributeName: code_font(11), NSForegroundColorAttributeName: g_ink[DIM], NSParagraphStyleAttributeName: p}]];
}

// The parser of macOS says what each part is, block inside block, and leaves how it looks to us.
static NSAttributedString *marked(NSString *text, NSURL *base, double room) {
    NSMutableAttributedString *out = [NSMutableAttributedString new];
    add_front(out, take_front(&text));
    NSAttributedStringMarkdownParsingOptions *how = [NSAttributedStringMarkdownParsingOptions new];
    how.interpretedSyntax = NSAttributedStringMarkdownInterpretedSyntaxFull;
    how.failurePolicy = NSAttributedStringMarkdownParsingFailureReturnPartiallyParsedIfPossible;
    NSAttributedString *in = [[NSAttributedString alloc] initWithMarkdownString:text options:how baseURL:base error:nil];
    if (!in) return nil;

    NSMutableSet<NSNumber *> *begun = [NSMutableSet set];  // items of lists that have their mark already
    NSMutableDictionary<NSNumber *, NSTextTable *> *tables = [NSMutableDictionary dictionary];
    __block int pictures = 0;
    [in enumerateAttribute:NSPresentationIntentAttributeName inRange:NSMakeRange(0, in.length) options:0 usingBlock:^(NSPresentationIntent *intent, NSRange range, BOOL *stop) {
        NSInteger heading = 0, depth = 0, quotes = 0;
        BOOL code = NO, rule = NO, ordered = NO, head = NO;
        NSPresentationIntent *item = nil, *cell = nil, *row = nil, *table = nil;
        for (NSPresentationIntent *i = intent; i; i = i.parentIntent) {
            switch (i.intentKind) {
                case NSPresentationIntentKindHeader: heading = i.headerLevel; break;
                case NSPresentationIntentKindCodeBlock: code = YES; break;
                case NSPresentationIntentKindThematicBreak: rule = YES; break;
                case NSPresentationIntentKindBlockQuote: quotes++; break;
                case NSPresentationIntentKindListItem: if (!item) item = i; break;
                case NSPresentationIntentKindOrderedList: if (!depth++) ordered = YES; break;
                case NSPresentationIntentKindUnorderedList: depth++; break;
                case NSPresentationIntentKindTableCell: cell = i; break;
                case NSPresentationIntentKindTableHeaderRow: head = YES; row = i; break;
                case NSPresentationIntentKindTableRow: row = i; break;
                case NSPresentationIntentKindTable: table = i; break;
                default: break;
            }
        }
        NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
        p.lineSpacing = code ? 1 : 3;
        p.paragraphSpacing = cell || code ? 0 : depth ? 4 : 9;
        if (heading) { p.paragraphSpacingBefore = out.length ? 10 : 0; p.paragraphSpacing = 6; }
        double in_by = depth * 20.0;
        p.headIndent = p.firstLineHeadIndent = in_by;
        NSMutableArray *blocks = [NSMutableArray array];
        if (quotes) {
            NSTextBlock *q = [NSTextBlock new];
            [q setContentWidth:100 type:NSTextBlockPercentageValueType];
            [q setWidth:3 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockBorder edge:NSRectEdgeMinX];
            [q setWidth:10 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockPadding edge:NSRectEdgeMinX];
            [q setBorderColor:g_ink[RIM]];
            [blocks addObject:q];
        }
        if (code) {
            NSTextBlock *b = box(g_ink[CARD], 9);
            [b setWidth:in_by type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockMargin edge:NSRectEdgeMinX];
            p.headIndent = p.firstLineHeadIndent = 0;
            [blocks addObject:b];
        }
        if (cell && table) {
            NSTextTable *t = tables[@(table.identity)];
            if (!t) {
                t = tables[@(table.identity)] = [NSTextTable new];
                t.numberOfColumns = (NSUInteger)MAX(1, table.columnCount);
                t.collapsesBorders = YES;
                [t setContentWidth:100 type:NSTextBlockPercentageValueType];
            }
            NSTextTableBlock *b = [[NSTextTableBlock alloc] initWithTable:t startingRow:head ? 0 : row.row rowSpan:1 startingColumn:cell.column columnSpan:1];
            [b setWidth:1 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockBorder];
            [b setWidth:6 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockPadding];
            [b setBorderColor:g_ink[RIM]];
            if (head) b.backgroundColor = g_ink[CARD];
            if ((NSUInteger)cell.column < table.columnAlignments.count) {
                NSInteger a = table.columnAlignments[(NSUInteger)cell.column].integerValue;
                p.alignment = a == NSPresentationIntentTableColumnAlignmentCenter ? NSTextAlignmentCenter : a == NSPresentationIntentTableColumnAlignmentRight ? NSTextAlignmentRight : NSTextAlignmentNatural;
            }
            [blocks addObject:b];
        }
        if (rule) {
            NSTextBlock *b = [NSTextBlock new];
            [b setContentWidth:100 type:NSTextBlockPercentageValueType];
            [b setWidth:1 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockBorder edge:NSRectEdgeMinY];
            [b setWidth:8 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockMargin edge:NSRectEdgeMinY];
            [b setBorderColor:g_ink[RIM]];
            [blocks addObject:b];
        }
        p.textBlocks = blocks;

        NSMutableAttributedString *line = [NSMutableAttributedString new];
        [in enumerateAttributesInRange:range options:0 usingBlock:^(NSDictionary<NSAttributedStringKey, id> *now, NSRange r, BOOL *s2) {
            NSInlinePresentationIntent kind = [now[NSInlinePresentationIntentAttributeName] unsignedIntegerValue];
            NSString *words = [in.string substringWithRange:r];
            NSURL *image = now[NSImageURLAttributeName], *link = now[NSLinkAttributeName];
            if (image && pictures < 20) {
                NSAttributedString *pic = picture(image, room - in_by);
                if (pic) { pictures++; [line appendAttributedString:pic]; return; }
            }
            if (rule) words = @" ";
            else if (kind & NSInlinePresentationIntentLineBreak) words = @"\u2028";
            else if (kind & NSInlinePresentationIntentSoftBreak) words = @" ";
            else if (kind & (NSInlinePresentationIntentInlineHTML | NSInlinePresentationIntentBlockHTML)) words = without_tags(words);
            BOOL mono = code || (kind & NSInlinePresentationIntentCode);
            BOOL bold = head || (kind & NSInlinePresentationIntentStronglyEmphasized), slanted = image || (kind & NSInlinePresentationIntentEmphasized);
            NSMutableDictionary *say = [@{
                NSFontAttributeName: heading && !mono ? heading_font(heading) : mono ? code_font(heading ? heading_font(heading).pointSize - 1 : 12) : plain_font(13, bold, slanted),
                NSForegroundColorAttributeName: image || quotes || rule ? g_ink[DIM] : g_ink[INK]} mutableCopy];
            if (mono && !code) say[NSBackgroundColorAttributeName] = g_ink[CARD];
            if (kind & NSInlinePresentationIntentStrikethrough) say[NSStrikethroughStyleAttributeName] = @(NSUnderlineStyleSingle);
            if (link && may_open(link.absoluteURL)) { say[NSLinkAttributeName] = link.absoluteURL; say[NSForegroundColorAttributeName] = g_ink[LINK]; }
            [line appendAttributedString:[[NSAttributedString alloc] initWithString:words attributes:say]];
        }];
        // The end of a block of code is not a line of it.
        while (code && [line.string hasSuffix:@"\n"]) [line deleteCharactersInRange:NSMakeRange(line.length - 1, 1)];
        // What was only tags leaves nothing behind.
        if (!cell && ![line.string stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length && !rule) return;

        if (item && !code && ![begun containsObject:@(item.identity)]) {
            [begun addObject:@(item.identity)];
            NSString *mark = ordered ? [NSString stringWithFormat:@"%ld.", (long)item.ordinal] : @"•";
            for (NSString *task in @[@"[ ] ", @"[x] ", @"[X] "]) {
                if (![line.string hasPrefix:task]) continue;
                mark = [task isEqualToString:@"[ ] "] ? @"☐" : @"☑";
                [line deleteCharactersInRange:NSMakeRange(0, 4)];
                break;
            }
            [line insertAttributedString:[[NSAttributedString alloc] initWithString:[mark stringByAppendingString:@"\t"]
                attributes:@{NSFontAttributeName: plain_font(13, NO, NO), NSForegroundColorAttributeName: g_ink[DIM]}] atIndex:0];
            p.firstLineHeadIndent = in_by - 18;
            p.tabStops = @[[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:in_by options:@{}]];
        }
        // Of its own, or the ground of code at the end would go on to the edge.
        [line appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSFontAttributeName: code ? code_font(12) : plain_font(13, NO, NO)}]];
        [line addAttribute:NSParagraphStyleAttributeName value:p range:NSMakeRange(0, line.length)];
        [out appendAttributedString:line];
        if (!code) return;
        // Room under it. A margin of the box would have its colour.
        NSMutableParagraphStyle *gap = [NSMutableParagraphStyle new];
        gap.minimumLineHeight = gap.maximumLineHeight = 9;
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSParagraphStyleAttributeName: gap, NSFontAttributeName: plain_font(13, NO, NO)}]];
    }];
    return out;
}

NSAttributedString *strays_marked(NSString *text, NSString *path, const uint32_t *inks, double room) {
    for (int i = 0; i < INKS; i++) g_ink[i] = color_of(inks[i]);
    return marked(text, [NSURL fileURLWithPath:path.stringByDeletingLastPathComponent isDirectory:YES], room);
}
void strays_open_link(id link) {
    NSURL *u = [link isKindOfClass:NSURL.class] ? link : nil;
    if (u && may_open(u)) [NSWorkspace.sharedWorkspace openURL:u];
}

// ---- The views ----------------------------------------------------------------------------

@interface StraysText : NSTextView <NSTextViewDelegate>
@end
@implementation StraysText
// As the files beside it, which take the click that brings the window to the front.
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)textView:(NSTextView *)v clickedOnLink:(id)link atIndex:(NSUInteger)i {
    strays_open_link(link);
    return YES;
}
@end

// Thin scrollers over the text whatever the mouse is, as the files have. macOS sets them again when that changes.
@interface StraysScroll : NSScrollView
@end
@implementation StraysScroll
- (NSView *)hitTest:(NSPoint)p { return strays_covered(self, p) ? nil : [super hitTest:p]; }
- (void)setScrollerStyle:(NSScrollerStyle)style { [super setScrollerStyle:NSScrollerStyleOverlay]; }
@end

static NSScrollView *g_scroll;
static StraysText *g_text;

// Keys the text keeps once people clicked in it: moving around, and copying what they selected. The rest are the app's.
static BOOL text_wants(NSEvent *e) {
    if (e.modifierFlags & NSEventModifierFlagCommand) return [e.charactersIgnoringModifiers isEqualToString:@"c"] && g_text.selectedRange.length;
    return strays_moves_page(e);
}

static void make_text(void) {
    if (g_text) return;
    g_scroll = [[StraysScroll alloc] initWithFrame:NSMakeRect(0, 0, 300, 300)];
    g_scroll.wantsLayer = YES;
    g_scroll.hidden = YES;
    g_scroll.drawsBackground = NO;
    // It ends at the round corners of its panel.
    g_scroll.layer.cornerRadius = SHELL_ROUND;
    g_scroll.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    g_scroll.layer.masksToBounds = YES;
    g_scroll.hasVerticalScroller = g_scroll.hasHorizontalScroller = YES;
    g_scroll.autohidesScrollers = YES;
    g_scroll.scrollerStyle = NSScrollerStyleOverlay;
    // The older layout knows tables and boxes.
    NSTextStorage *store = [NSTextStorage new];
    NSLayoutManager *layout = [NSLayoutManager new];
    layout.allowsNonContiguousLayout = YES;
    [store addLayoutManager:layout];
    NSTextContainer *room = [[NSTextContainer alloc] initWithSize:NSMakeSize(300, CGFLOAT_MAX)];
    [layout addTextContainer:room];
    static NSTextStorage *kept;  // nobody else holds it
    kept = store;
    g_text = [[StraysText alloc] initWithFrame:g_scroll.bounds textContainer:room];
    g_text.delegate = g_text;
    g_text.editable = NO;
    g_text.selectable = YES;
    g_text.drawsBackground = NO;
    g_text.textContainerInset = NSMakeSize(9, 14);
    g_text.verticallyResizable = YES;
    g_text.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    // A colour of ours for links, and no line under them.
    g_text.linkTextAttributes = @{NSCursorAttributeName: NSCursor.pointingHandCursor};
    g_scroll.documentView = g_text;
    strays_share_keys(g_scroll, ^BOOL(NSEvent *e) { return text_wants(e); }, ^{ [g_text.window makeFirstResponder:g_text]; });
}

static void to_line(double y) {
    // What is above has to be laid out first, or it moves when it is.
    [g_text.layoutManager ensureLayoutForBoundingRect:NSMakeRect(0, 0, g_text.bounds.size.width, y + g_scroll.contentSize.height) inTextContainer:g_text.textContainer];
    [g_text sizeToFit];
    NSClipView *clip = g_scroll.contentView;
    [clip scrollToPoint:[clip constrainBoundsRect:(NSRect){{0, y}, clip.bounds.size}].origin];
    [g_scroll reflectScrolledClipView:clip];
}

void strays_reader_text(const uint8_t *path, uint64_t path_len, const uint8_t *text, uint64_t len, const uint32_t *runs, uint64_t n, const uint32_t *inks, uint64_t ink_count,
                        const uint8_t *note, uint64_t note_len, uint32_t look, uint32_t keep) {
    @autoreleasepool {
        if (ink_count < INKS) return;
        make_text();
        for (int i = 0; i < INKS; i++) g_ink[i] = color_of(inks[i]);
        BOOL formatted = look & 1, wraps = look & 2;
        double was = keep ? g_scroll.contentView.bounds.origin.y : 0;
        // Before the text goes in, or it would be laid out twice.
        g_text.horizontallyResizable = !wraps;
        g_text.autoresizingMask = wraps ? NSViewWidthSizable : NSViewNotSizable;
        g_text.textContainer.widthTracksTextView = wraps;
        g_text.minSize = NSMakeSize(0, 0);
        if (wraps) [g_text setFrameSize:NSMakeSize(g_scroll.contentSize.width, g_text.frame.size.height)];
        else g_text.textContainer.size = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);

        NSAttributedString *say = nil;
        if (formatted) {
            say = strays_marked(strays_text(text, len), strays_text(path, path_len), inks, MAX(80, g_scroll.contentSize.width - 30));
        }
        if (!say) {
            NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
            p.lineSpacing = 2;
            p.defaultTabInterval = 28;
            p.tabStops = @[];
            NSDictionary *plain = @{NSFontAttributeName: code_font(12), NSForegroundColorAttributeName: g_ink[INK], NSParagraphStyleAttributeName: p};
            NSString *all = strays_text(text, len);
            NSMutableAttributedString *code = [[NSMutableAttributedString alloc] initWithString:all attributes:plain];
            // The runs count bytes, and the text of macOS counts in pairs of them.
            uint64_t at = 0;
            NSUInteger from = 0;
            for (uint64_t i = 0; i + 1 < n; i += 2) {
                uint64_t end = MIN(len, at + runs[i]);
                NSUInteger units = 0;
                for (uint64_t b = at; b < end; b++) if ((text[b] & 0xC0) != 0x80) units += text[b] >= 0xF0 ? 2 : 1;
                if (from + units > code.length) break;
                NSColor *c = color_of(runs[i + 1]);
                if (units && ![c isEqual:g_ink[INK]]) [code addAttribute:NSForegroundColorAttributeName value:c range:NSMakeRange(from, units)];
                at = end;
                from += units;
            }
            say = code;
        }
        if (note_len) {
            NSMutableAttributedString *more = [say mutableCopy];
            [more appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n\n" stringByAppendingString:strays_text(note, note_len)]
                attributes:@{NSFontAttributeName: plain_font(12, NO, NO), NSForegroundColorAttributeName: g_ink[DIM]}]];
            say = more;
        }
        [g_text.textStorage setAttributedString:say];
        [g_text setSelectedRange:NSMakeRange(0, 0)];
        to_line(was);
    }
}

void strays_reader_place(uint64_t host, float x, float y, float w, float h) {
    @autoreleasepool {
        NSView *root = strays_window(host).contentView;
        if (!root) return;
        make_text();
        BOOL top = g_scroll.contentView.bounds.origin.y < 1;
        g_scroll.frame = NSMakeRect(x, root.bounds.size.height - y - h, w, h);
        strays_reader_cover();
        if (g_scroll.superview != root) { [root addSubview:g_scroll]; strays_drop_front(); }
        // Lines wrap again when the width changes, and the text keeps its place by moving. At the top it has to stay there.
        if (top) to_line(0);
        strays_fade(g_scroll, YES);
    }
}

void strays_reader_cover(void) { strays_cover_view(g_scroll); }

void strays_reader_hide(uint32_t softly) {
    if (!g_scroll || g_scroll.hidden) return;
    strays_let_keys_go(g_scroll);
    if (softly) strays_leave(g_scroll, 0); else g_scroll.hidden = YES;
}

// For test runs: how much text there is, and how far it was scrolled.
uint64_t strays_reader_state(float *scroll) {
    *scroll = g_scroll ? (float)g_scroll.contentView.bounds.origin.y : 0;
    return g_scroll && !g_scroll.hidden ? g_text.textStorage.length : 0;
}

void strays_pages_dim(uint32_t on) {
    g_scroll.alphaValue = on ? 0.35 : 1;
    strays_pdf_dim(on);
    strays_code_dim(on);
}

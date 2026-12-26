// The folders above the files: a dark back with a tab, papers in it, and a front the words lie on.
// Three pictures of one size, so the canvas can lift the papers between the other two.
#if !__has_feature(objc_arc)
#error "strays_folder.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#include "strays_bridge.h"
#include "strays_inside.h"

// In the order of `FoldHue` in `ui/style.blood`: any folder, one of code, one of pictures and sound, one of documents.
// The back from its top down, the front from its top down, and the light along the edges of the front.
static const struct { uint32_t back[2], front[2], edge; } HUES[] = {
    {{0x2f6fae, 0x1d3a8a}, {0x8dcbf7, 0x74b7ec}, 0xc4e7ff},
    {{0x6a4fc4, 0x34208a}, {0xb7a5fb, 0x9c86f2}, 0xe0d7ff},
    {{0xc2486f, 0x7d1f4f}, {0xfba9b8, 0xf28aa2}, 0xffd9df},
    {{0xb8792b, 0x7c4312}, {0xfad08a, 0xf0b660}, 0xffecc6},
};
static const double SIDE = 3, LOW = 8, ROUND = 17, FRONT = 0.71;

static NSColor *tone(uint32_t c, double a) { return [NSColor colorWithSRGBRed:(c >> 16 & 255) / 255.0 green:(c >> 8 & 255) / 255.0 blue:(c & 255) / 255.0 alpha:a]; }

static NSBezierPath *back_path(double w, double h) {
    // A little shorter than the front, or its corners would show under those.
    double l = SIDE, r = w - SIDE, b = LOW + 3, t = h - 2, step = 19, tab = l + (r - l) * 0.28;
    NSBezierPath *p = [NSBezierPath bezierPath];
    [p moveToPoint:NSMakePoint(l, b + ROUND)];
    [p lineToPoint:NSMakePoint(l, t - ROUND)];
    [p curveToPoint:NSMakePoint(l + ROUND, t) controlPoint1:NSMakePoint(l, t - ROUND * 0.4) controlPoint2:NSMakePoint(l + ROUND * 0.4, t)];
    [p lineToPoint:NSMakePoint(tab, t)];
    // The slope from the tab down to the rest.
    [p curveToPoint:NSMakePoint(tab + 44, t - step) controlPoint1:NSMakePoint(tab + 20, t) controlPoint2:NSMakePoint(tab + 22, t - step)];
    [p lineToPoint:NSMakePoint(r - ROUND, t - step)];
    [p curveToPoint:NSMakePoint(r, t - step - ROUND) controlPoint1:NSMakePoint(r - ROUND * 0.4, t - step) controlPoint2:NSMakePoint(r, t - step - ROUND * 0.4)];
    [p lineToPoint:NSMakePoint(r, b + ROUND)];
    [p curveToPoint:NSMakePoint(r - ROUND, b) controlPoint1:NSMakePoint(r, b + ROUND * 0.4) controlPoint2:NSMakePoint(r - ROUND * 0.4, b)];
    [p lineToPoint:NSMakePoint(l + ROUND, b)];
    [p curveToPoint:NSMakePoint(l, b + ROUND) controlPoint1:NSMakePoint(l + ROUND * 0.4, b) controlPoint2:NSMakePoint(l, b + ROUND * 0.4)];
    [p closePath];
    return p;
}
static NSRect front_rect(double w, double h) { return NSMakeRect(SIDE, LOW, w - 2 * SIDE, (h - 2 - LOW) * FRONT); }

static void shade(double blur, double dy, NSColor *c) {
    NSShadow *s = [NSShadow new];
    s.shadowBlurRadius = blur; s.shadowOffset = NSMakeSize(0, dy); s.shadowColor = c;
    [s set];
}
// A soft light just inside the edge, as on something moulded.
static void glow_in(NSBezierPath *p, NSColor *c, double blur, double dy) {
    [NSGraphicsContext saveGraphicsState];
    [p addClip];
    shade(blur, dy, c);
    NSBezierPath *ring = [NSBezierPath bezierPathWithRect:NSInsetRect(p.bounds, -40, -40)];
    [ring appendBezierPath:p];
    ring.windingRule = NSEvenOddWindingRule;
    [NSColor.blackColor setFill];
    [ring fill];
    [NSGraphicsContext restoreGraphicsState];
}

// What says code: small squares that thicken and thin out like clouds, as old screens made shades out of one colour,
// and "Dev" on the tab. They keep away from the word, and only show above the front.
static void draw_code(double w, double h, uint32_t hue) {
    // The order in which the squares of each block of 8 by 8 light up as it gets brighter.
    static const uint8_t ORDER[8][8] = {
        {0, 32, 8, 40, 2, 34, 10, 42}, {48, 16, 56, 24, 50, 18, 58, 26}, {12, 44, 4, 36, 14, 46, 6, 38}, {60, 28, 52, 20, 62, 30, 54, 22},
        {3, 35, 11, 43, 1, 33, 9, 41}, {51, 19, 59, 27, 49, 17, 57, 25}, {15, 47, 7, 39, 13, 45, 5, 37}, {63, 31, 55, 23, 61, 29, 53, 21}};
    const double cell = 2, low = h * 0.55;
    [NSGraphicsContext saveGraphicsState];
    [back_path(w, h) addClip];
    [tone(HUES[hue].front[0], 0.5) setFill];
    for (int row = 0; h - row * cell > low; row++) for (int col = 0; col * cell < w; col++) {
        double x = col * cell / w, y = row * cell / h;
        double cloud = 0.5 + 0.26 * sin(x * 13 + y * 9 + 1.7 * sin(y * 17 + x * 4)) + 0.2 * sin(x * 27 - y * 21 + 0.6);
        double far = fmin(1, fmax(0, (x - 0.2) / 0.3));
        if (cloud * far * 0.86 > (ORDER[row % 8][col % 8] + 0.5) / 64) NSRectFillUsingOperation(NSMakeRect(col * cell, h - (row + 1) * cell, cell, cell), NSCompositingOperationSourceOver);
    }
    [NSGraphicsContext restoreGraphicsState];
    NSAttributedString *say = [[NSAttributedString alloc] initWithString:@"Dev" attributes:@{
        NSFontAttributeName: [NSFont monospacedSystemFontOfSize:14 weight:NSFontWeightBold], NSForegroundColorAttributeName: tone(HUES[hue].edge, 1)}];
    [say drawAtPoint:NSMakePoint(SIDE + 16, h - 2 - 13 - say.size.height / 2 - 1)];
}

static void draw_back(double w, double h, uint32_t hue) {
    NSBezierPath *p = back_path(w, h);
    [NSGraphicsContext saveGraphicsState];
    shade(6, -2, [NSColor colorWithWhite:0 alpha:0.35]);
    [tone(HUES[hue].back[1], 1) setFill];
    [p fill];
    [NSGraphicsContext restoreGraphicsState];
    [[[NSGradient alloc] initWithColorsAndLocations:tone(HUES[hue].back[0], 1), 0.0, tone(HUES[hue].back[1], 1), 0.36, nil] drawInBezierPath:p angle:-90];
    if (hue == 1) draw_code(w, h, hue);
    glow_in(p, tone(HUES[hue].front[1], 0.75), 7, 0);
}

static void draw_papers(double w, double h) {
    double top = front_rect(w, h).size.height + LOW, wide = (w - 2 * SIDE) * 0.345, tall = 90;
    // The outer ones first, turned away from the middle. This is how far up they come; they lie a little lower.
    static const struct { double x, y, turn; } AT[3] = {{-0.318, 17, 9}, {0.318, 17, -9}, {0, 27, 0}};
    for (int i = 0; i < 3; i++) {
        [NSGraphicsContext saveGraphicsState];
        NSAffineTransform *t = [NSAffineTransform transform];
        [t translateXBy:w / 2 + AT[i].x * w yBy:top + AT[i].y];
        [t rotateByDegrees:AT[i].turn];
        [t concat];
        NSRect r = NSMakeRect(-wide / 2, -tall, wide, tall);
        NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:5 yRadius:5];
        [NSGraphicsContext saveGraphicsState];
        shade(5, -1, [NSColor colorWithWhite:0 alpha:0.35]);
        [NSColor.whiteColor setFill];
        [p fill];
        [NSGraphicsContext restoreGraphicsState];
        [[[NSGradient alloc] initWithStartingColor:tone(0xffffff, 1) endingColor:tone(0xc9d6e6, 1)] drawInBezierPath:p angle:-90];
        // A title and a few lines.
        [tone(0x5b6b85, 0.55) setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(-wide / 2 + 8, -9, wide * 0.36, 3) xRadius:1.5 yRadius:1.5] fill];
        [tone(0x5b6b85, 0.25) setFill];
        for (int k = 0; k < 3; k++) [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(-wide / 2 + 8, -16 - 6 * k, wide - 16, 2) xRadius:1 yRadius:1] fill];
        [NSGraphicsContext restoreGraphicsState];
    }
}

static void draw_front(double w, double h, uint32_t hue) {
    NSRect r = front_rect(w, h);
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:ROUND yRadius:ROUND];
    [NSGraphicsContext saveGraphicsState];
    shade(6, 0, [NSColor colorWithWhite:0 alpha:0.36]);
    [tone(HUES[hue].front[1], 1) setFill];
    [p fill];
    [NSGraphicsContext restoreGraphicsState];
    [[[NSGradient alloc] initWithStartingColor:tone(HUES[hue].front[0], 1) endingColor:tone(HUES[hue].front[1], 1)] drawInBezierPath:p angle:-90];
    // The fold along the bottom.
    [NSGraphicsContext saveGraphicsState];
    [p addClip];
    [tone(HUES[hue].back[0], 0.16) setFill];
    NSRectFillUsingOperation(NSMakeRect(r.origin.x, LOW, r.size.width, 13), NSCompositingOperationSourceOver);
    [tone(HUES[hue].edge, 0.55) setFill];
    NSRectFillUsingOperation(NSMakeRect(r.origin.x, LOW + 13, r.size.width, 1), NSCompositingOperationSourceOver);
    [NSGraphicsContext restoreGraphicsState];
    glow_in(p, tone(HUES[hue].edge, 0.9), 9, 0);
    glow_in(p, tone(HUES[hue].back[0], 0.5), 5, 3);
}

void strays_folder(uint8_t *out, uint64_t len, uint32_t w, uint32_t h, uint32_t part, uint32_t hue) {
    if (hue >= sizeof HUES / sizeof *HUES) return;
    strays_paint(out, len, w, h, ^(double w, double h) {
        if (part == 0) draw_back(w, h, hue); else if (part == 1) draw_papers(w, h); else draw_front(w, h, hue);
    });
}

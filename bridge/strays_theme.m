// The colours of a space: what paints them on the translucent shell, and the editor for them.
// A theme goes in and out as text, see `theme_text` in ui/theme.blood: "look strength noise RRGGBB…".
#if !__has_feature(objc_arc)
#error "strays_theme.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include "strays_bridge.h"
#include "strays_inside.h"

enum { MOST = 3 };
// The corners of a window of macOS 26 and later.
static const CGFloat WINDOW_ROUND = 16;

static NSColor *color_of(uint32_t c) { return [NSColor colorWithSRGBRed:(c >> 16 & 255) / 255.0 green:(c >> 8 & 255) / 255.0 blue:(c & 255) / 255.0 alpha:1]; }

// Grain: dots of black and white, each more or less clear. It is the same every time.
static NSImage *grain(void) {
    static NSImage *image;
    if (image) return image;
    enum { N = 256 };
    NSBitmapImageRep *r = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:N pixelsHigh:N bitsPerSample:8 samplesPerPixel:4
        hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:N * 4 bitsPerPixel:32];
    uint32_t seed = 0x9e3779b9;
    for (int i = 0; i < N * N; i++) {
        seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5;
        uint8_t *p = r.bitmapData + i * 4, a = (uint8_t)(seed >> 8 & 255);
        p[0] = p[1] = p[2] = seed & 1 ? a : 0;  // premultiplied
        p[3] = a;
    }
    r.size = NSMakeSize(N / 2, N / 2);
    image = [[NSImage alloc] initWithSize:r.size];
    [image addRepresentation:r];
    return image;
}

// ---- The shell ----------------------------------------------------------------------------

// Between the material of the window and the canvas. It takes no clicks.
@interface StraysTint : NSView
@property CAGradientLayer *wash;
@property CALayer *grain;
@property CAShapeLayer *depth;
@property CAGradientLayer *light;
@property double last;
@end
@implementation StraysTint
- (NSView *)hitTest:(NSPoint)p { return nil; }
- (instancetype)initWithFrame:(NSRect)r {
    if (!(self = [super initWithFrame:r])) return nil;
    self.wantsLayer = YES;
    self.wash = [CAGradientLayer layer];
    // Mostly from top to bottom, for the sidebar shows most of it.
    self.wash.startPoint = CGPointMake(0, 1);
    self.wash.endPoint = CGPointMake(0.25, 0);
    self.wash.opacity = 0;
    self.grain = [CALayer layer];
    self.grain.backgroundColor = [NSColor colorWithPatternImage:grain()].CGColor;
    self.grain.opacity = 0;
    [self.layer addSublayer:self.wash];
    [self.layer addSublayer:self.grain];
    // Along the edge of the window: a little shade that falls inwards, and light on the line itself, most of it above.
    self.depth = [CAShapeLayer layer];
    self.depth.fillRule = kCAFillRuleEvenOdd;
    self.depth.shadowOffset = CGSizeZero;
    self.depth.shadowRadius = 2.5;
    self.depth.shadowColor = NSColor.blackColor.CGColor;
    self.light = [CAGradientLayer layer];
    self.light.startPoint = CGPointMake(0, 1);
    self.light.endPoint = CGPointMake(0, 0);
    CALayer *line = [CALayer layer];
    line.cornerRadius = WINDOW_ROUND;
    line.cornerCurve = kCACornerCurveContinuous;
    line.borderWidth = 1;
    self.light.mask = line;
    self.layer.masksToBounds = YES;
    [self.layer addSublayer:self.depth];
    [self.layer addSublayer:self.light];
    [self lit:NO];
    return self;
}
- (void)layout {
    [super layout];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.wash.frame = self.grain.frame = self.depth.frame = self.light.frame = self.light.mask.frame = self.bounds;
    // Over a whole screen it has no edge.
    BOOL edge = !(self.window.styleMask & NSWindowStyleMaskFullScreen);
    self.depth.hidden = self.light.hidden = !edge;
    CGRect b = self.bounds;
    if (edge && b.size.width > 2 * WINDOW_ROUND && b.size.height > 2 * WINDOW_ROUND) {
        CGMutablePathRef p = CGPathCreateMutable();
        CGPathAddRect(p, NULL, CGRectInset(b, -20, -20));
        CGPathAddRoundedRect(p, NULL, b, WINDOW_ROUND, WINDOW_ROUND);
        self.depth.path = p;
        CGPathRelease(p);
    }
    [CATransaction commit];
}
- (void)lit:(BOOL)pale {
    self.depth.shadowOpacity = pale ? 0.05 : 0.12;
    self.light.colors = @[(id)[NSColor colorWithWhite:1 alpha:pale ? 0.40 : 0.14].CGColor, (id)[NSColor colorWithWhite:1 alpha:pale ? 0.12 : 0.04].CGColor];
    self.light.locations = @[@0, @0.35];
}
@end

void strays_focus_canvas(uint64_t host) {
    @autoreleasepool {
        NSWindow *win = strays_window(host);
        [win makeFirstResponder:strays_canvas_of(win)];
    }
}

static NSColor *g_tone;
NSColor *strays_shell_color(void) { return g_tone; }
static BOOL g_light;
BOOL strays_shell_light(void) { return g_light; }

void strays_window_tone(uint64_t host, uint32_t light) {
    @autoreleasepool { strays_window(host).appearance = [NSAppearance appearanceNamed:light ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua]; }
}

void strays_shell(uint64_t host, const uint32_t *colors, uint64_t n, float strength, float noise, uint32_t light) {
    @autoreleasepool {
        static StraysTint *tint;
        NSView *root = strays_window(host).contentView, *canvas = strays_canvas_of(strays_window(host));
        NSVisualEffectView *material = nil;
        for (NSView *v in root.subviews) if (!material && [v isKindOfClass:NSVisualEffectView.class]) material = (NSVisualEffectView *)v;
        if (canvas.superview != root) return;
        if (!tint) {
            tint = [[StraysTint alloc] initWithFrame:root.bounds];
            tint.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        }
        if (tint.superview != root) { tint.frame = root.bounds; [root addSubview:tint positioned:NSWindowBelow relativeTo:canvas]; }
        // The bar and the popovers go by the window.
        g_light = light != 0;
        strays_window(host).appearance = [NSAppearance appearanceNamed:light ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua];
        strays_pdf_tone();
        strays_bar_tone();
        material.appearance = [NSAppearance appearanceNamed:light ? NSAppearanceNameVibrantLight : NSAppearanceNameVibrantDark];

        // From one space to another it fades. While the editor drags, it follows at once.
        double now = CACurrentMediaTime();
        BOOL soft = now - tint.last > 0.25 && !strays_theme_window() && !strays_less_motion();
        tint.last = now;
        [CATransaction begin];
        if (soft) [CATransaction setAnimationDuration:0.25]; else [CATransaction setDisableActions:YES];
        if (n) {
            // Always as many stops, or the change could not be animated.
            NSMutableArray *stops = [NSMutableArray array];
            for (int i = 0; i < MOST; i++) [stops addObject:(id)color_of(colors[n == 1 ? 0 : n == 2 ? (i + 1) / 2 : i]).CGColor];
            tint.wash.colors = stops;
            tint.wash.locations = n == 2 ? @[@0, @0.9, @1] : @[@0, @0.5, @1];
        }
        tint.wash.opacity = n ? strength : 0;
        [tint lit:light != 0];
        g_tone = n && strength > 0.05f ? color_of(colors[0]) : nil;
        tint.grain.opacity = n ? noise * 0.3f : 0;
        [CATransaction commit];
    }
}

// A picture for the canvas, which cannot tilt what it draws. `draw` works in points, from the lower left.
void strays_paint(uint8_t *out, uint64_t len, uint32_t w, uint32_t h, void (^draw)(double w, double h)) {
    @autoreleasepool {
        if (len < (uint64_t)w * h * 4) return;
        CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CGContextRef ctx = CGBitmapContextCreate(out, w, h, 8, w * 4, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(space);
        if (!ctx) return;
        [NSGraphicsContext saveGraphicsState];
        NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:ctx flipped:NO];
        CGContextScaleCTM(ctx, 2, 2);
        draw(w / 2.0, h / 2.0);
        [NSGraphicsContext restoreGraphicsState];
        CGContextRelease(ctx);
        // The toolkit takes colours that are not multiplied by their alpha.
        for (uint8_t *p = out; p < out + (uint64_t)w * h * 4; p += 4) if (p[3] && p[3] < 255) for (int k = 0; k < 3; k++) p[k] = (uint8_t)MIN(255, p[k] * 255 / p[3]);
    }
}

void strays_cards(uint8_t *out, uint64_t len, uint32_t w, uint32_t h) {
    strays_paint(out, len, w, h, ^(double w, double h) {
        static const struct { const char *face; double x, y, turn; } CARDS[3] = {{"🌴", -23, -2, 14}, {"📚", 23, -2, -14}, {"💻", 0, 2, 0}};
        for (int i = 0; i < 3; i++) {
            [NSGraphicsContext saveGraphicsState];
            NSAffineTransform *t = [NSAffineTransform transform];
            [t translateXBy:w / 2 + CARDS[i].x yBy:h / 2 + CARDS[i].y];
            [t rotateByDegrees:CARDS[i].turn];
            [t concat];
            [NSGraphicsContext saveGraphicsState];
            NSShadow *s = [NSShadow new];
            s.shadowBlurRadius = 8; s.shadowOffset = NSMakeSize(0, -2); s.shadowColor = [NSColor colorWithWhite:0 alpha:0.3];
            [s set];
            [NSColor.whiteColor setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(-15, -19, 30, 38) xRadius:5 yRadius:5] fill];
            [NSGraphicsContext restoreGraphicsState];
            NSAttributedString *face = [[NSAttributedString alloc] initWithString:@(CARDS[i].face) attributes:@{NSFontAttributeName: [NSFont systemFontOfSize:17]}];
            NSSize z = face.size;
            [face drawAtPoint:NSMakePoint(-z.width / 2, -z.height / 2)];
            [NSGraphicsContext restoreGraphicsState];
        }
    });
}

// An emoji for the canvas to lay on the shell. The canvas keeps colours by their light, and macOS lays what is half clear by
// their numbers, so its edges came out far too white. Here each colour is the one that ends up right.
void strays_emoji_face(const uint8_t *face, uint64_t face_len, uint8_t *out, uint64_t len, uint32_t w, float size) {
    if (len < (uint64_t)w * w * 4) return;
    strays_paint(out, len, w, w, ^(double w, double h) {
        NSAttributedString *say = [[NSAttributedString alloc] initWithString:strays_text(face, face_len) attributes:@{NSFontAttributeName: [NSFont systemFontOfSize:size]}];
        NSSize z = say.size;
        [say drawAtPoint:NSMakePoint((w - z.width) / 2, (h - z.height) / 2)];
    });
    for (uint8_t *p = out; p < out + (uint64_t)w * w * 4; p += 4) {
        double a = p[3] / 255.0;
        if (!p[3] || p[3] == 255) continue;
        for (int k = 0; k < 3; k++) {
            double c = p[k] / 255.0 * a;  // what macOS should find
            double light = (c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)) / a;
            p[k] = (uint8_t)lround(255 * MIN(1, light <= 0.0031308 ? light * 12.92 : 1.055 * pow(light, 1 / 2.4) - 0.055));
        }
    }
}

// ---- The editor ---------------------------------------------------------------------------

typedef struct { double hue, sat, val; } Hue;

static Hue hue_of(uint32_t c) {
    CGFloat h, s, v;
    [color_of(c) getHue:&h saturation:&s brightness:&v alpha:NULL];
    return (Hue){h, s, v};
}
static uint32_t rgb_of(Hue k) {
    double h = k.hue * 6, c = k.val * k.sat, x = c * (1 - fabs(fmod(h, 2) - 1)), m = k.val - c, r = 0, g = 0, b = 0;
    switch ((int)h % 6) {
        case 0: r = c; g = x; break;
        case 1: r = x; g = c; break;
        case 2: g = c; b = x; break;
        case 3: g = x; b = c; break;
        case 4: r = x; b = c; break;
        default: r = c; b = x;
    }
    return (uint32_t)lround((r + m) * 255) << 16 | (uint32_t)lround((g + m) * 255) << 8 | (uint32_t)lround((b + m) * 255);
}

// Every hue around it and the pale ones in the middle, with a dot for each colour.
@interface StraysWheel : NSControl {
@public
    Hue spots[MOST];
    int count, on;
}
@end
@implementation StraysWheel
- (BOOL)isFlipped { return NO; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (NSFocusRingType)focusRingType { return NSFocusRingTypeNone; }
- (double)reach { return self.bounds.size.width / 2 - 8; }  // the dots stay whole at the rim
- (NSPoint)place:(int)i {
    double a = spots[i].hue * 2 * M_PI, r = spots[i].sat * self.reach, mid = self.bounds.size.width / 2;
    return NSMakePoint(mid + cos(a) * r, mid + sin(a) * r);
}
static CGImageRef wheel_image(void) {
    static CGImageRef image;
    if (image) return image;
    enum { N = 480 };
    uint8_t *px = calloc(N * N, 4);
    for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
        double dx = x + 0.5 - N / 2.0, dy = N / 2.0 - y - 0.5, r = hypot(dx, dy) / (N / 2.0);
        double a = MIN(1, MAX(0, (1 - r) * N / 2));
        if (a <= 0) continue;
        double hue = atan2(dy, dx) / (2 * M_PI);
        uint32_t c = rgb_of((Hue){hue < 0 ? hue + 1 : hue, MIN(1, r), 0.94});
        uint8_t *p = px + (y * N + x) * 4;
        p[0] = (uint8_t)((c >> 16 & 255) * a); p[1] = (uint8_t)((c >> 8 & 255) * a); p[2] = (uint8_t)((c & 255) * a); p[3] = (uint8_t)(255 * a);
    }
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(px, N, N, 8, N * 4, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    image = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx); CGColorSpaceRelease(space); free(px);
    return image;
}
- (void)drawRect:(NSRect)dirty {
    double w = self.bounds.size.width, mid = w / 2;
    CGContextDrawImage(NSGraphicsContext.currentContext.CGContext, self.bounds, wheel_image());
    [[NSColor colorWithWhite:0 alpha:0.16] setFill];
    for (double y = 6; y < w; y += 8) for (double x = 6; x < w; x += 8)
        if (hypot(x - mid, y - mid) < mid - 4) [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x - 0.6, y - 0.6, 1.2, 1.2)] fill];
    // The one that moves is drawn last, over the others.
    for (int k = 0; k <= count; k++) {
        int i = k == count ? on : k;
        if (k < count && i == on) continue;
        NSPoint p = [self place:i];
        double r = i == on ? 16 : 11;
        [NSGraphicsContext saveGraphicsState];
        NSShadow *s = [NSShadow new];
        s.shadowBlurRadius = 5; s.shadowOffset = NSMakeSize(0, -1); s.shadowColor = [NSColor colorWithWhite:0 alpha:0.45];
        [s set];
        [NSColor.whiteColor setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(p.x - r, p.y - r, 2 * r, 2 * r)] fill];
        [NSGraphicsContext restoreGraphicsState];
        [color_of(rgb_of(spots[i])) setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(NSMakeRect(p.x - r, p.y - r, 2 * r, 2 * r), 3, 3)] fill];
    }
}
- (void)move:(NSPoint)p {
    double mid = self.bounds.size.width / 2, a = atan2(p.y - mid, p.x - mid) / (2 * M_PI);
    spots[on].hue = a < 0 ? a + 1 : a;
    spots[on].sat = MIN(1, hypot(p.x - mid, p.y - mid) / self.reach);
    self.needsDisplay = YES;
    [self sendAction:self.action to:self.target];
}
- (void)mouseDown:(NSEvent *)e {
    [self.window makeFirstResponder:self];
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    int near = -1;
    double best = 18;
    for (int i = 0; i < count; i++) {
        NSPoint q = [self place:i];
        double d = hypot(p.x - q.x, p.y - q.y) - (i == on ? 4 : 0);
        if (d < best) { best = d; near = i; }
    }
    if (near >= 0) { on = near; self.needsDisplay = YES; [self sendAction:self.action to:self.target]; } else [self move:p];
}
- (void)mouseDragged:(NSEvent *)e { [self move:[self convertPoint:e.locationInWindow fromView:nil]]; }
- (void)mouseUp:(NSEvent *)e {}
- (void)keyDown:(NSEvent *)e {
    NSPoint p = [self place:on];
    double by = e.modifierFlags & NSEventModifierFlagShift ? 10 : 2;
    switch (e.keyCode) {
        case 123: p.x -= by; break;
        case 124: p.x += by; break;
        case 125: p.y -= by; break;
        case 126: p.y += by; break;
        default: [super keyDown:e]; return;
    }
    [self move:p];
}
@end

// From 0 to 1, as a wave that grows, or as a dial around a patch of grain.
@interface StraysKnob : NSControl
@property (nonatomic) double level;
@property BOOL dial;
@end
@implementation StraysKnob
- (BOOL)isFlipped { return NO; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)setLevel:(double)v { _level = MIN(1, MAX(0, v)); self.needsDisplay = YES; }
- (void)drawRect:(NSRect)dirty {
    NSSize z = self.bounds.size;
    if (self.dial) {
        double mid = z.width / 2, r = mid - 4;
        NSRect disc = NSInsetRect(self.bounds, 13, 13);
        [[NSColor colorWithWhite:1 alpha:0.08] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:disc] fill];
        [NSGraphicsContext saveGraphicsState];
        [[NSBezierPath bezierPathWithOvalInRect:disc] addClip];
        [grain() drawInRect:NSMakeRect(disc.origin.x, disc.origin.y, 128, 128) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:self.level];
        [NSGraphicsContext restoreGraphicsState];
        for (int i = 0; i < 20; i++) {
            double a = M_PI / 2 - i / 20.0 * 2 * M_PI;
            [[NSColor colorWithWhite:1 alpha:i / 20.0 <= self.level ? 0.85 : 0.3] setFill];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(mid + cos(a) * r - 1.75, mid + sin(a) * r - 1.75, 3.5, 3.5)] fill];
        }
        // It never comes round to where it starts, so full and none do not look the same.
        NSAffineTransform *t = [NSAffineTransform transform];
        [t translateXBy:mid yBy:mid];
        [t rotateByRadians:-self.level * 0.95 * 2 * M_PI];
        [t concat];
        [NSColor.whiteColor setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(-3, r - 6, 6, 12) xRadius:3 yRadius:3] fill];
        return;
    }
    double mid = z.height / 2, left = 6, wide = z.width - 24, knob = left + self.level * (wide - 6);
    [[NSColor colorWithWhite:1 alpha:0.10] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(0, mid - 5, z.width, 10) xRadius:5 yRadius:5] fill];
    NSBezierPath *wave = [NSBezierPath bezierPath];
    for (double x = left; x <= knob + 6; x += 1) {
        // Flat where nothing covers the desktop, high where all does.
        double y = mid + sin((x - left) / 26 * 2 * M_PI) * 13 * self.level;
        if (x == left) [wave moveToPoint:NSMakePoint(x, y)]; else [wave lineToPoint:NSMakePoint(x, y)];
    }
    wave.lineWidth = 4;
    wave.lineCapStyle = NSLineCapStyleRound;
    wave.lineJoinStyle = NSLineJoinStyleRound;
    [[NSColor colorWithWhite:1 alpha:0.85] setStroke];
    if (!wave.empty) [wave stroke];
    [NSColor.whiteColor setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(knob, mid - 20, 18, 40) xRadius:9 yRadius:9] fill];
}
- (void)follow:(NSEvent *)e start:(BOOL)start {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    if (self.dial) {
        double mid = self.bounds.size.width / 2, a = 0.25 - atan2(p.y - mid, p.x - mid) / (2 * M_PI);
        a = (a - floor(a)) / 0.95;
        // Past either end it stays there, instead of jumping to the other.
        if (!start && fabs(a - self.level) > 0.5) a = self.level > 0.5 ? 1 : 0;
        self.level = a;
    } else {
        self.level = (p.x - 15) / (self.bounds.size.width - 30);
    }
    [self sendAction:self.action to:self.target];
}
- (void)mouseDown:(NSEvent *)e { [self follow:e start:YES]; }
- (void)mouseDragged:(NSEvent *)e { [self follow:e start:NO]; }
- (void)mouseUp:(NSEvent *)e {}
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilitySliderRole; }
- (id)accessibilityValue { return [NSString stringWithFormat:@"%.0f %%", self.level * 100]; }
- (BOOL)step:(double)by { self.level += by; return [self sendAction:self.action to:self.target]; }
- (BOOL)accessibilityPerformIncrement { return [self step:0.05]; }
- (BOOL)accessibilityPerformDecrement { return [self step:-0.05]; }
@end

// Three pages of nine: soft, full and deep.
static const uint32_t SWATCHES[3][9] = {
    {0xEFEBE4, 0xE5A3C0, 0xA178A3, 0xDE6C6E, 0xEC9060, 0xF0D865, 0x82E79C, 0x86B8DC, 0x6A6C93},
    {0xFF4F79, 0xFF6B35, 0xFFB703, 0x8AC926, 0x06D6A0, 0x22B8F0, 0x3A6BFF, 0x8B5CF6, 0xE056FD},
    {0x5B2333, 0x6E3B1F, 0x6B5B1E, 0x2F5233, 0x1F5C57, 0x1E4D6B, 0x2B3A67, 0x44336B, 0x3A3A40},
};
@interface StraysSwatches : NSControl
@property (nonatomic) int page;
@property uint32_t picked;
@end
@implementation StraysSwatches
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)setPage:(int)p { _page = p; self.needsDisplay = YES; }
- (NSRect)spot:(int)i { double step = self.bounds.size.width / 9; return NSMakeRect(step * i + (step - 22) / 2, (self.bounds.size.height - 22) / 2, 22, 22); }
- (void)drawRect:(NSRect)dirty {
    for (int i = 0; i < 9; i++) {
        NSBezierPath *o = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect([self spot:i], 0.75, 0.75)];
        [color_of(SWATCHES[self.page][i]) setFill];
        [o fill];
        [[NSColor colorWithWhite:1 alpha:0.25] setStroke];
        o.lineWidth = 1.5;
        [o stroke];
    }
}
- (void)mouseDown:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    int i = (int)(p.x / (self.bounds.size.width / 9));
    if (i < 0 || i > 8) return;
    self.picked = SWATCHES[self.page][i];
    [self sendAction:self.action to:self.target];
}
@end

// The code of the colour. The click that brings it the keyboard selects all of it, so a pasted one takes its place.
@interface StraysCode : NSTextField
@end
@implementation StraysCode
- (BOOL)becomeFirstResponder {
    [self later];
    return [super becomeFirstResponder];
}
// The cursor is put in its place when the button goes up, after the field already has the keyboard.
- (void)later {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [self performSelector:@selector(settle) withObject:nil afterDelay:0.15];
}
- (void)settle {
    if (NSEvent.pressedMouseButtons) { [self later]; return; }
    NSText *t = self.currentEditor;
    if (!t.selectedRange.length) [t selectAll:nil];
}
- (void)textDidChange:(NSNotification *)n {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [super textDidChange:n];
}
@end

// In the order they come from `theme_words`.
enum { W_AUTO, W_LIGHT, W_DARK, W_OPACITY, W_NOISE, W_ADD, W_DROP, W_CODE, W_CLEAR };

@interface StraysThemeEditor : NSViewController <NSPopoverDelegate, NSTextFieldDelegate>
@property NSPopover *pop;
@property NSArray<NSString *> *say;
@property NSString *now, *base;  // what shows, and what shows when the space has no theme of its own
@property BOOL own;
@property NSSegmentedControl *look;
@property StraysWheel *wheel;
@property NSTextField *code;
@property NSButton *more, *less, *before, *after, *clear;
@property StraysSwatches *swatches;
@property StraysKnob *wave, *dial;
@end
static StraysThemeEditor *g_theme;  // the one that shows

@implementation StraysThemeEditor

- (NSString *)word:(NSUInteger)i { return i < self.say.count ? self.say[i] : @""; }

- (NSButton *)button:(NSString *)symbol say:(NSString *)name at:(NSRect)r action:(SEL)sel {
    NSButton *b = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:name] target:self action:sel];
    b.bordered = NO;
    b.toolTip = name;
    b.contentTintColor = NSColor.secondaryLabelColor;
    b.frame = r;
    [self.view addSubview:b];
    return b;
}

- (void)loadView {
    const double W = 320, H = 486, D = 232;
    NSView *v = self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, W, H)];
    self.look = [NSSegmentedControl segmentedControlWithImages:@[
        [NSImage imageWithSystemSymbolName:@"sparkles" accessibilityDescription:[self word:W_AUTO]],
        [NSImage imageWithSystemSymbolName:@"sun.max.fill" accessibilityDescription:[self word:W_LIGHT]],
        [NSImage imageWithSystemSymbolName:@"moon.stars.fill" accessibilityDescription:[self word:W_DARK]]]
        trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(changed:)];
    self.look.controlSize = NSControlSizeLarge;
    for (int i = 0; i < 3; i++) { [self.look setToolTip:[self word:(NSUInteger)i] forSegment:i]; [self.look setWidth:44 forSegment:i]; }
    NSSize z = self.look.fittingSize;
    self.look.frame = NSMakeRect(round((W - z.width) / 2), H - 14 - z.height, z.width, z.height);
    [v addSubview:self.look];

    self.wheel = [[StraysWheel alloc] initWithFrame:NSMakeRect((W - D) / 2, H - 54 - D, D, D)];
    self.wheel.target = self;
    self.wheel.action = @selector(changed:);
    self.wheel.accessibilityLabel = [self word:W_CODE];
    [v addSubview:self.wheel];

    double y = H - 54 - D - 38;
    self.code = [[StraysCode alloc] initWithFrame:NSMakeRect(20, y, 84, 24)];
    self.code.font = [NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightMedium];
    self.code.alignment = NSTextAlignmentCenter;
    self.code.bezelStyle = NSTextFieldRoundedBezel;
    self.code.accessibilityLabel = [self word:W_CODE];
    self.code.delegate = self;
    [v addSubview:self.code];
    self.less = [self button:@"minus" say:[self word:W_DROP] at:NSMakeRect(W - 20 - 64, y - 2, 28, 28) action:@selector(drop:)];
    self.more = [self button:@"plus" say:[self word:W_ADD] at:NSMakeRect(W - 20 - 28, y - 2, 28, 28) action:@selector(add:)];

    y -= 40;
    self.before = [self button:@"chevron.left" say:@"" at:NSMakeRect(12, y, 20, 28) action:@selector(turn:)];
    self.after = [self button:@"chevron.right" say:@"" at:NSMakeRect(W - 32, y, 20, 28) action:@selector(turn:)];
    self.swatches = [[StraysSwatches alloc] initWithFrame:NSMakeRect(36, y, W - 72, 28)];
    self.swatches.target = self;
    self.swatches.action = @selector(swatch:);
    [v addSubview:self.swatches];

    y -= 72;
    self.wave = [[StraysKnob alloc] initWithFrame:NSMakeRect(20, y + 9, 200, 44)];
    self.dial = [[StraysKnob alloc] initWithFrame:NSMakeRect(W - 20 - 62, y, 62, 62)];
    self.dial.dial = YES;
    int k = W_OPACITY;
    for (StraysKnob *b in @[self.wave, self.dial]) {
        b.target = self;
        b.action = @selector(changed:);
        b.toolTip = b.accessibilityLabel = [self word:(NSUInteger)k++];
        [v addSubview:b];
    }

    self.clear = [NSButton buttonWithTitle:[self word:W_CLEAR] target:self action:@selector(clearIt:)];
    self.clear.frame = NSMakeRect(20, 14, W - 40, 26);
    self.clear.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [v addSubview:self.clear];
    [self show:self.now];
}

// Puts a theme on the controls. Nothing, or a text that is not one, gives them a place to start from.
- (void)show:(NSString *)text {
    NSArray<NSString *> *w = [text componentsSeparatedByString:@" "];
    if (w.count < 4) w = @[@"0", @"600", @"150", @"e5a3c0"];
    self.look.selectedSegment = MIN(2, MAX(0, w[0].integerValue));
    self.wave.level = w[1].doubleValue / 1000;
    self.dial.level = w[2].doubleValue / 1000;
    self.wheel->count = (int)MIN((NSUInteger)MOST, w.count - 3);
    self.wheel->on = 0;
    for (int i = 0; i < self.wheel->count; i++) self.wheel->spots[i] = hue_of((uint32_t)strtoul(w[(NSUInteger)i + 3].UTF8String, NULL, 16));
    [self tidy];
}

- (void)tidy {
    self.code.stringValue = [NSString stringWithFormat:@"#%06X", rgb_of(self.wheel->spots[self.wheel->on])];
    self.more.enabled = self.wheel->count < MOST;
    self.less.enabled = self.wheel->count > 1;
    self.before.enabled = self.swatches.page > 0;
    self.after.enabled = self.swatches.page < 2;
    self.clear.enabled = self.own;
    self.wheel.needsDisplay = YES;
}

- (void)changed:(id)sender {
    self.own = YES;
    [self tidy];
    NSMutableString *out = [NSMutableString stringWithFormat:@"%ld %ld %ld", (long)self.look.selectedSegment, lround(self.wave.level * 1000), lround(self.dial.level * 1000)];
    for (int i = 0; i < self.wheel->count; i++) [out appendFormat:@" %06x", rgb_of(self.wheel->spots[i])];
    if ([out isEqualToString:self.now]) return;
    self.now = out;
    strays_post(STRAYS_EV_THEME, 0, 0, [out dataUsingEncoding:NSUTF8StringEncoding]);
}
- (void)clearIt:(id)sender {
    self.own = NO;
    self.now = self.base;
    [self show:self.base];
    strays_post(STRAYS_EV_THEME, 0, 0, NSData.data);
}

- (void)add:(id)sender {
    StraysWheel *w = self.wheel;
    if (w->count >= MOST) return;
    Hue k = w->spots[w->on];
    k.hue = fmod(k.hue + 0.14, 1);
    k.sat = MAX(k.sat, 0.25);  // in the middle they would all lie on one another
    w->on = w->count++;
    w->spots[w->on] = k;
    [self changed:sender];
}
- (void)drop:(id)sender {
    StraysWheel *w = self.wheel;
    if (w->count < 2) return;
    for (int i = w->on; i + 1 < w->count; i++) w->spots[i] = w->spots[i + 1];
    w->count--;
    w->on = MIN(w->on, w->count - 1);
    [self changed:sender];
}
- (void)turn:(id)sender { self.swatches.page = MIN(2, MAX(0, self.swatches.page + (sender == self.after ? 1 : -1))); [self tidy]; }
- (void)swatch:(id)sender { [self put:self.swatches.picked]; }
- (void)put:(uint32_t)c { self.wheel->spots[self.wheel->on] = hue_of(c); [self changed:nil]; }

- (void)readCode {
    NSString *s = [self.code.stringValue stringByReplacingOccurrencesOfString:@"#" withString:@""];
    s = [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (s.length == 3) s = [NSString stringWithFormat:@"%1$C%1$C%2$C%2$C%3$C%3$C", [s characterAtIndex:0], [s characterAtIndex:1], [s characterAtIndex:2]];
    NSCharacterSet *other = [NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"].invertedSet;
    uint32_t c = (uint32_t)strtoul(s.UTF8String, NULL, 16);
    // What is not a colour goes back to the one there is, and leaving the field as it was changes nothing.
    if (s.length != 6 || [s rangeOfCharacterFromSet:other].location != NSNotFound || c == rgb_of(self.wheel->spots[self.wheel->on])) [self tidy]; else [self put:c];
}
- (void)controlTextDidEndEditing:(NSNotification *)n { [self readCode]; }
- (BOOL)control:(NSControl *)c textView:(NSTextView *)t doCommandBySelector:(SEL)sel {
    if (sel != @selector(insertNewline:)) return NO;
    [self.view.window makeFirstResponder:self.wheel];  // which reads it
    return YES;
}
- (void)cancelOperation:(id)sender { [self.pop close]; }

- (void)popoverDidClose:(NSNotification *)n { if (g_theme == self) g_theme = nil; }
@end

NSWindow *strays_theme_window(void) { return g_theme.viewIfLoaded.window; }

void strays_theme_edit(uint64_t host, float x, float y, float w, float h, const uint8_t *words, uint64_t words_len,
                       const uint8_t *now, uint64_t now_len, const uint8_t *base, uint64_t base_len, uint32_t own) {
    @autoreleasepool {
        NSView *root = strays_window(host).contentView;
        if (!root) return;
        [g_theme.pop close];
        StraysThemeEditor *e = g_theme = [StraysThemeEditor new];
        e.say = strays_list(words, words_len);
        e.now = strays_text(now, now_len);
        e.base = strays_text(base, base_len);
        e.own = own != 0;
        e.pop = [NSPopover new];
        e.pop.behavior = NSPopoverBehaviorTransient;
        e.pop.animates = !strays_less_motion();
        e.pop.contentViewController = e;
        e.pop.contentSize = e.view.frame.size;
        e.pop.delegate = e;
        // Beside the form, and above the row of spaces, where there is no room for it at the side.
        double tall = root.bounds.size.height;
        NSRectEdge edge = tall - y > 120 ? NSRectEdgeMaxX : root.flipped ? NSRectEdgeMinY : NSRectEdgeMaxY;
        [e.pop showRelativeToRect:NSMakeRect(x, root.flipped ? y : tall - y - h, w, h) ofView:root preferredEdge:edge];
        [e.view.window makeKeyWindow];
        [e.view.window makeFirstResponder:e.wheel];
        strays_popover_keys(e.pop);
    }
}

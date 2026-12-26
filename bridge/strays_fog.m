// The fog behind the welcome. It comes out of the distance towards the person, thick far away and thin in front, as on a road
// in the morning. It has next to no colour: that of the desktop comes through it, softened, so it looks like weather over there.
// At the end it clears from the middle, where the app is. Fog is soft, so it is drawn small and stretched.
#if !__has_feature(objc_arc)
#error "strays_fog.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include "strays_inside.h"

static NSString *const kShader = @""
"#include <metal_stdlib>\n"
"using namespace metal;\n"
// `grow` 0 = no fog, 1 = everywhere; `lift` 1 = it is gone again.
"struct Look { float2 size; float time; float grow; float lift; float pad; };\n"
"struct Spot { float4 at [[position]]; float2 uv; };\n"
"vertex Spot cover(uint i [[vertex_id]]) { float2 p = float2((i << 1) & 2, i & 2); Spot s; s.at = float4(p * 2 - 1, 0, 1); s.uv = p; return s; }\n"
"float dice(float2 p) { float3 q = fract(float3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }\n"
"float haze(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6 - 15) + 10);\n"
"  return mix(mix(dice(i), dice(i + float2(1, 0)), f.x), mix(dice(i + float2(0, 1)), dice(i + 1), f.x), f.y); }\n"
"float cloud(float2 p) { float v = 0, a = 0.5; float2x2 turn = float2x2(0.8, 0.6, -0.6, 0.8);\n"
"  for (int i = 0; i < 5; i++) { v += a * haze(p); p = turn * p * 2.03 + 17.1; a *= 0.5; } return v / 0.97; }\n"
"fragment float4 fog(Spot s [[stage_in]], constant Look &u [[buffer(0)]]) {\n"
"  float t = u.time;\n"
"  float2 p = (s.uv - 0.5) * float2(u.size.x / u.size.y, 1), d = p - float2(0, 0.06);\n"
// How far away the desktop seems to be there: the farthest a little over the middle, the nearest in the lower corners.
"  float r = length(d * float2(0.62, 1));\n"
"  float deep = exp(-r * r * 2.6) + 0.22 * smoothstep(-0.1, 0.5, p.y);\n"
// Banks at three distances. The near ones are larger, lower and faster. All come closer while the fog does.
"  float2 q = d * mix(1.7, 1.0, u.grow);\n"
"  float thick = 0, all = 0;\n"
"  for (int i = 0; i < 3; i++) {\n"
"    float near = i / 2.0;\n"
"    float2 at = float2(q.x * 0.6, q.y * 1.3) * mix(3.4, 1.5, near) + float2(t * mix(0.012, 0.045, near) * (i == 1 ? -1 : 1), i * 7.3 - t * 0.008);\n"
"    float push = cloud(at * 1.2 + 4.0 * i + t * 0.015) - 0.5, n = cloud(at + float2(push * 1.5, push * 0.7));\n"
"    float low = mix(1.0, smoothstep(0.35, -0.45, p.y), near * 0.8);\n"
"    thick += smoothstep(0.26, 0.78, n) * low * mix(0.75, 0.55, near);\n"
"    all += n / 3;\n"
"  }\n"
// It gets there bank by bank, from far to near.
"  float here = smoothstep(0.0, 1.0, (u.grow * 1.75 - r * 1.0 - (all - 0.5) * 0.9) / 0.65);\n"
"  float gone = smoothstep(0.0, 1.0, (u.lift * 2.0 - r * 0.9 - all * 0.5) / 0.6);\n"
"  float solid = 1 - exp(-(deep * 1.55 + thick * (0.35 + 0.75 * deep)) * here * mix(0.55, 1.0, u.grow));\n"
"  solid *= 1 - gone;\n"
// Light comes from behind it, and it is greyer towards the person.
"  float glow = exp(-dot(d - float2(0, 0.14), d - float2(0, 0.14)) * 2.6);\n"
"  float3 air = mix(float3(0.60, 0.655, 0.63), float3(0.815, 0.845, 0.825), saturate(0.25 + 0.9 * glow)) + (all - 0.5) * 0.16;\n"
"  return float4(saturate(air) * solid, solid);\n"
"}\n"
// Such wide soft greys show steps on a screen of 8 bits, so each pixel is off by less than one of them.
"fragment float4 lay(Spot s [[stage_in]], constant Look &u [[buffer(0)]], texture2d<float> soft [[texture(0)]]) {\n"
"  constexpr sampler smooth(filter::linear, address::clamp_to_edge);\n"
"  float4 c = soft.sample(smooth, float2(s.uv.x, 1 - s.uv.y));\n"
"  float off = (dice(s.at.xy + fract(u.time) * 61.0) - 0.5) / 255 * 1.6 * c.a;\n"
"  return saturate(float4(c.rgb + off, c.a));\n"
"}\n";

typedef struct { float size[2], time, grow, lift, pad; } Look;

@implementation StraysFog {
    id<MTLDevice> _gpu;
    id<MTLCommandQueue> _queue;
    id<MTLRenderPipelineState> _fog, _lay;
    id<MTLTexture> _soft;
    CADisplayLink *_link;
    // How much fog there is, on a spring, so it can change its mind on the way.
    double _start, _last, _grow, _speed, _target, _time;
    double _lift_from, _lift_time;  // when it began to clear, or 0
    BOOL _still;
}

- (instancetype)initWithFrame:(NSRect)f {
    self = [super initWithFrame:f];
    self.wantsLayer = YES;
    self.layerContentsRedrawPolicy = NSViewLayerContentsRedrawNever;
    _still = strays_less_motion();
    _gpu = ((CAMetalLayer *)self.layer).device;
    _queue = [_gpu newCommandQueue];
    id<MTLLibrary> lib = [_gpu newLibraryWithSource:kShader options:nil error:NULL];
    _fog = [self paint:@"fog" from:lib as:MTLPixelFormatRGBA16Float];
    _lay = [self paint:@"lay" from:lib as:MTLPixelFormatBGRA8Unorm];
    return self;
}

- (CALayer *)makeBackingLayer {
    CAMetalLayer *l = [CAMetalLayer layer];
    l.device = MTLCreateSystemDefaultDevice();
    l.pixelFormat = MTLPixelFormatBGRA8Unorm;
    l.colorspace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    l.opaque = NO;
    return l;
}
- (NSView *)hitTest:(NSPoint)p { return nil; }
- (BOOL)isAccessibilityElement { return NO; }

- (id<MTLRenderPipelineState>)paint:(NSString *)name from:(id<MTLLibrary>)lib as:(MTLPixelFormat)format {
    if (!lib) return nil;
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [lib newFunctionWithName:@"cover"];
    d.fragmentFunction = [lib newFunctionWithName:name];
    d.colorAttachments[0].pixelFormat = format;
    return [_gpu newRenderPipelineStateWithDescriptor:d error:NULL];
}

- (void)begin {
    // In front the desktop stays sharp. Farther away it is lost in the fog.
    CAGradientLayer *near = [CAGradientLayer layer];
    near.frame = self.bounds;
    near.startPoint = CGPointMake(0.5, 0); near.endPoint = CGPointMake(0.5, 1);
    near.colors = @[(id)[NSColor colorWithWhite:0 alpha:0.10].CGColor, (id)[NSColor colorWithWhite:0 alpha:0.35].CGColor, (id)NSColor.blackColor.CGColor];
    near.locations = @[@0, @0.16, @0.42];
    self.frost.wantsLayer = YES;
    self.frost.layer.mask = near;
    // It cannot be drawn: a pale sheet from the start, and everything on it still works.
    if (!_fog || !_lay) { self.frost.alphaValue = 1; self.layer.backgroundColor = [NSColor colorWithSRGBRed:0.80 green:0.83 blue:0.81 alpha:0.86].CGColor; return; }
    CAMetalLayer *l = (CAMetalLayer *)self.layer;
    double sharp = self.window.backingScaleFactor ?: 2, w = self.bounds.size.width, h = self.bounds.size.height;
    l.contentsScale = sharp;
    l.drawableSize = CGSizeMake(w * sharp, h * sharp);
    double small = MIN(0.5, sqrt(400000 / (w * h)));
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float width:(NSUInteger)(w * small) height:(NSUInteger)(h * small) mipmapped:NO];
    d.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
    d.storageMode = MTLStorageModePrivate;
    _soft = [_gpu newTextureWithDescriptor:d];
    _start = _last = CACurrentMediaTime();
    _grow = _still ? 1 : 0;
    _target = 0.42;
    _time = 3.0;
    [self soften];
    if (_still) { [self draw]; return; }
    _link = [self displayLinkWithTarget:self selector:@selector(tick:)];
    // It is slow, and nobody sees more than that in it.
    _link.preferredFrameRateRange = CAFrameRateRangeMake(30, 60, 60);
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)open:(double)seconds { if (!_still) { _target = 1; _time = seconds; } }
- (void)clear:(double)seconds { if (_link && !_lift_from) { _lift_from = CACurrentMediaTime(); _lift_time = seconds; } }
- (void)end { [_link invalidate]; _link = nil; }

- (double)lift {
    if (!_lift_from) return 0;
    double x = fmin(1, (CACurrentMediaTime() - _lift_from) / _lift_time);
    return x * (2 - x);
}

- (void)tick:(CADisplayLink *)link {
    double now = CACurrentMediaTime(), left = MIN(now - _last, 0.1);
    _last = now;
    // Short steps, so a late frame changes nothing about where it goes.
    double pull = 2 * M_PI / _time;
    while (left > 0) {
        double dt = MIN(left, 1 / 240.0);
        _speed += (pull * pull * (_target - _grow) - 2 * pull * _speed) * dt;
        _grow += _speed * dt;
        left -= dt;
    }
    [self soften];
    [self draw];
}

// What is behind goes out of focus as the fog comes, and is sharp again before it is gone.
- (void)soften {
    double x = fmin(1, fmax(0, (_grow - 0.05) / 0.75)), y = 1 - fmin(1, self.lift * 1.3);
    self.frost.alphaValue = 0.92 * x * x * (3 - 2 * x) * y;
}

- (void)draw {
    @autoreleasepool {
        id<CAMetalDrawable> out = [(CAMetalLayer *)self.layer nextDrawable];
        if (!out || !_soft) return;
        Look u = {{(float)out.texture.width, (float)out.texture.height}, (float)(_still ? 12 : CACurrentMediaTime() - _start + 12), (float)_grow, (float)self.lift, 0};
        id<MTLCommandBuffer> work = [_queue commandBuffer];
        for (int i = 0; i < 2; i++) {
            MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
            pass.colorAttachments[0].texture = i ? out.texture : _soft;
            pass.colorAttachments[0].loadAction = MTLLoadActionDontCare;
            pass.colorAttachments[0].storeAction = MTLStoreActionStore;
            id<MTLRenderCommandEncoder> e = [work renderCommandEncoderWithDescriptor:pass];
            [e setRenderPipelineState:i ? _lay : _fog];
            [e setFragmentBytes:&u length:sizeof u atIndex:0];
            if (i) [e setFragmentTexture:_soft atIndex:0];
            [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            [e endEncoding];
        }
        [work presentDrawable:out];
        [work commit];
    }
}
@end

// The grounds that lie on the shell: the panels, the viewer and the sidebar that floats, each with its shadow, its rim, and a
// light along its upper edge. The canvas could draw them itself, but it keeps colours by their light and macOS lays what is
// half clear over the shell by their numbers: the edge of anything pale came out white, as a sliver around each corner.
// Here an edge is mixed the way macOS will. The corners are those of a Mac window, see `ROUND` in ui/style.blood.
#if !__has_feature(objc_arc)
#error "strays_plate.m needs -fobjc-arc"
#endif
#import <Cocoa/Cocoa.h>
#include "strays_bridge.h"

extern uint32_t blood_mac_register_material(uint64_t host, uint32_t slot, const char *msl, uint64_t msl_len, const char *name, uint64_t name_len);

// It goes after the shaders of the toolkit and uses their shapes. `PLATE_ROOM` in ui/plate.blood is the ROOM here, and what
// a plate is comes in as the width of its border: 1 = only its shadow, 2 = a panel, 3 = a card with two colours,
// 4 = the shadow of one that floats,
// 5 = only the shade along the inside, for over what lies on a panel, 6 = a pale label.
static const char kPlate[] =
"constant float ROOM = 40;\n"
"static float3 as_seen(float3 c) { return select(1.055 * pow(max(c, 1e-6), 1 / 2.4) - 0.055, c * 12.92, c <= 0.0031308); }\n"
"static float3 as_light(float3 c) { return select(pow((c + 0.055) / 1.055, 2.4), c / 12.92, c <= 0.04045); }\n"
"static float3 whole(half4 c) { return float3(c.rgb) / max(float(c.a), 1e-4); }\n"
// The curve of macOS bends in sooner than an arc: this is it, to a quarter of a point.
"static float mac_edge(float2 p, float2 half_size, float r) {\n"
"  float R = min(r * 1.28, min(half_size.x, half_size.y));\n"
"  float2 q = abs(p) - (half_size - R), u = max(q, 0) / max(R, 1e-3);\n"
"  float out = (u.x > 0 && u.y > 0) ? pow(pow(u.x, 2.667) + pow(u.y, 2.667), 1 / 2.667) * R : max(u.x, u.y) * R;\n"
"  return out + min(max(q.x, q.y), 0.0) - R;\n"
"}\n"
"fragment QuadFOut strays_plate(QuadVOut in [[stage_in]], device const QuadInst *quads [[buffer(0)]], constant FrameUniforms &u [[buffer(1)]],\n"
"                               device const ClipRect *clips [[buffer(2)]], constant float2 &target_px [[buffer(4)]]) {\n"
"  device const QuadInst &q = quads[in.iid];\n"
"  float2 pt = frag_pt(in.pos, u.viewport_pt, target_px, u.scale);\n"
"  float aa = 0.5 / max(u.scale, 1.0), clip = 1;\n"
"  if ((q.flags & 32u) != 0u) { uint at = q.flags >> 16u; if (at >= 16384u) discard_fragment(); clip = clip_coverage(clips[at], pt, aa); }\n"
"  else if (clip_reject(q.clip, pt)) discard_fragment();\n"
"  float2 half_size = q.rect.zw * 0.5 - ROOM, p = pt - (q.rect.xy + q.rect.zw * 0.5);\n"
"  if (min(half_size.x, half_size.y) <= 0) discard_fragment();\n"
"  float r = float(q.radii.x), kind = float(q.border.x), shows = float(q.fill.a) * clip;\n"
"  float3 top = as_seen(whole(q.fill)), low = as_seen(whole(q.second_ink));\n"
"  bool pale = dot(top, float3(0.3, 0.59, 0.11)) > 0.5;\n"
"  bool lifted = kind > 3.5 && kind < 4.5;\n"
"  if (kind < 1.5 || lifted) {\n"
// No more than an accent: the panels lie on the shell, they do not hover. Only what floats over them has a second one, wider.
"    float near = shadow_rounded_box(p - float2(0, 0.5), half_size, r, 3, false) * (pale ? 0.07 : 0.18);\n"
"    float far = lifted ? shadow_rounded_box(p - float2(0, 1), half_size, r, 12, false) * (pale ? 0.09 : 0.24) : 0;\n"
// None of it under the plate, which would be grey while it fades.
"    float a = (1 - (1 - near) * (1 - far)) * (1 - clamp(0.5 - (mac_edge(p, half_size, r) + 1) / (2 * aa), 0.0, 1.0)) * shows;\n"
"    if (a <= 0.0005) discard_fragment();\n"
"    return quad_over(float4(0, 0, 0, max(a + ign_dither(in.pos.xy), 0.0)));\n"
"  }\n"
"  float d = mac_edge(p, half_size, r), in_it = clamp(0.5 - d / (2 * aa), 0.0, 1.0);\n"
// A grey rim looks like dirt on a coloured shell. This one is see-through and takes the colour of what is under it.
"  if (kind > 5.5) {\n"
"    float line = clamp(0.5 - (d - 0.5) / (2 * aa), 0.0, 1.0) * 0.10, near = shadow_rounded_box(p - float2(0, 1), half_size, r, 3, false) * 0.16;\n"
"    float a = in_it + (1 - in_it) * (1 - (1 - line) * (1 - near));\n"
"    if (a * shows <= 0.0005) discard_fragment();\n"
"    return quad_over(float4(as_light(top * in_it) * shows, a * shows));\n"
"  }\n"
"  if (in_it * shows <= 0.0005) discard_fragment();\n"
"  float down = clamp((p.y + half_size.y) / max(2 * half_size.y, 1.0), 0.0, 1.0), up = clamp(1 - (p.y + half_size.y) / 28, 0.0, 1.0);\n"
"  float inside = max(-d - 1, 0.0), shade = exp(-inside * inside / 3) * (pale ? 0.018 : 0.08) * mix(0.35, 1.0, down);\n"
// What it lies on is solid, and there the canvas mixes by light.
"  if (kind > 4.5) {\n"
"    float a = (1 - pow(1 - shade, 2.2)) * clamp(0.5 - (d + 1) / (2 * aa), 0.0, 1.0) * shows;\n"
"    if (a <= 0.0005) discard_fragment();\n"
"    return quad_over(float4(0, 0, 0, a));\n"
"  }\n"
"  if (kind < 2.5) shade = 0;\n"
"  float3 ground = kind > 2.5 ? mix(top, low, down) : top;\n"
"  float3 rim = kind > 2.5 ? mix(ground, float3(pale ? 0 : 1), pale ? 0.13 : 0.15) : low;\n"
// Inside the rim: light along the top, and a little shade that rises from the bottom and the sides.
"  float3 c = ground * (1 - shade);\n"
"  float line = clamp(0.5 - (d + 1) / (2 * aa), 0.0, 1.0) - clamp(0.5 - (d + 2) / (2 * aa), 0.0, 1.0);\n"
"  c = mix(c, float3(1), line * up * (pale ? (kind > 2.5 ? 0.35 : 0.9) : 0.04));\n"
"  rim = mix(rim, float3(pale ? 0 : 1), pale ? 0.03 * down : 0.05 * up);\n"
"  c = mix(rim, c, clamp(0.5 - (d + 1) / (2 * aa), 0.0, 1.0));\n"
"  return quad_over(float4(as_light(c * in_it) * shows, in_it * shows));\n"
"}\n";

uint32_t strays_plates(uint64_t host) {
    static const char name[] = "strays_plate";
    return blood_mac_register_material(host, 1, kPlate, sizeof(kPlate) - 1, name, sizeof(name) - 1);
}

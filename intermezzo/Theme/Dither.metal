//
//  Dither.metal
//  intermezzo
//
//  Ordered (Bayer 8×8) dithering used as the app's texture language.
//  Applied from SwiftUI via `.colorEffect(ShaderLibrary.<name>(...))`.
//  `position` arrives in points, so `pixelSize` is the dot size in points.
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

constant float bayer8[64] = {
     0, 32,  8, 40,  2, 34, 10, 42,
    48, 16, 56, 24, 50, 18, 58, 26,
    12, 44,  4, 36, 14, 46,  6, 38,
    60, 28, 52, 20, 62, 30, 54, 22,
     3, 35, 11, 43,  1, 33,  9, 41,
    51, 19, 59, 27, 49, 17, 57, 25,
    15, 47,  7, 39, 13, 45,  5, 37,
    63, 31, 55, 23, 61, 29, 53, 21
};

/// Threshold in [0, 1) for the dot that contains `p`.
static float bayerThreshold(float2 p, float pixelSize) {
    uint2 cell = uint2(floor(p / max(pixelSize, 0.5))) % 8;
    return (bayer8[cell.y * 8 + cell.x] + 0.5) / 64.0;
}

/// Posterizes each channel to `levels` steps, using the Bayer threshold to
/// distribute the error. Turns smooth gradients into a fine dot texture.
[[ stitchable ]] half4 ditherQuantize(float2 position, half4 color, float levels, float pixelSize) {
    if (color.a <= 0.0h) { return color; }
    float steps = max(levels - 1.0, 1.0);
    float t = bayerThreshold(position, pixelSize);
    float3 rgb = float3(color.rgb) / float(color.a); // un-premultiply
    float3 q = floor(rgb * steps + t) / steps;
    return half4(half3(clamp(q, 0.0, 1.0)) * color.a, color.a);
}

/// 1-bit alpha: each dot is either fully on (in the source color) or off.
/// A transparent-going gradient becomes a dissolving dot field.
[[ stitchable ]] half4 ditherAlpha(float2 position, half4 color, float pixelSize) {
    if (color.a <= 0.0h) { return half4(0.0h); }
    float t = bayerThreshold(position, pixelSize);
    float3 rgb = float3(color.rgb) / float(color.a);
    return float(color.a) > t ? half4(half3(rgb), 1.0h) : half4(0.0h);
}

/// Duotone 1-bit: luminance above the threshold → `light`, else → `dark`.
/// Used on photography so a single placeholder image takes each category's color.
[[ stitchable ]] half4 ditherDuotone(float2 position, half4 color, half4 dark, half4 light, float pixelSize) {
    if (color.a <= 0.0h) { return color; }
    float3 rgb = float3(color.rgb) / float(color.a);
    float lum = dot(rgb, float3(0.299, 0.587, 0.114));
    float t = bayerThreshold(position, pixelSize);
    half4 out = lum > t ? light : dark;
    return half4(out.rgb * color.a, color.a);
}

/// Static film grain: per-pixel hash noise. Each pixel is lightened or darkened
/// (premultiplied white/black) by up to `intensity * 0.35` alpha, so the mean
/// brightness of whatever is underneath doesn't shift — works on light and dark.
/// `position` is fractional per device pixel, so the grain is pixel-fine.
[[ stitchable ]] half4 grain(float2 position, half4 color, float intensity) {
    float n = fract(sin(dot(position, float2(12.9898, 78.233))) * 43758.5453);
    float a = abs(n - 0.5) * 2.0 * intensity * 0.35;
    half3 tone = n > 0.5 ? half3(1.0h) : half3(0.0h);
    return half4(tone * half(a), half(a));
}

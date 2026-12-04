//
//  Grain.metal
//  intermezzo
//
//  Film grain for the app background (DSBackground).
//  Applied from SwiftUI via `.colorEffect(ShaderLibrary.grain(...))`.
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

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

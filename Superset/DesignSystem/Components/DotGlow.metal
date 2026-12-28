//
//  DotGlow.metal
//  Superset
//
//  Runs on the graphics chip, once for every pixel of every frame. See DotGlow.swift.
//

#include <metal_stdlib>
using namespace metal;

/// Always the same random number from 0 to 1 for the same square.
static float random(float2 cell) {
    float3 p = fract(float3(cell.xyx) * 0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

[[stitchable]] half4 dotGlow(
    float2 position, half4 color, float2 origin, float reach, float time, float pulses, float scale, half4 glow, half4 crest
) {
    const float pitch = 8, period = 6, speed = 90, thickness = 24;

    float2 cell = floor(position / pitch);
    float2 center = (cell + 0.5) * pitch;
    float seed = random(cell);

    // How far this square is from the source: 0 is right there, 1 is where the glow ends.
    float away = distance(center, origin);
    float fade = away / reach;

    if (fade >= 1) { return half4(0); }
    // The further out, the more squares are missing.
    float presence = smoothstep(0.0, 0.12, 1 - pow(fade, 1.3) - seed);

    float ring = (away - fmod(time, period) * speed) / thickness;
    float pulse = pulses * exp(-ring * ring);
    float breath = 1 + 0.15 * sin(time * 1.2 + seed * 40);
    float resting = 0.15 * breath;
    float light = presence * (1 - fade) * (resting + 0.4 * pulse);

    // A square, slightly larger when it's bright. Its edge is one pixel soft.
    float halfSide = mix(1.0, 1.35, saturate(light * 5));
    float2 edge = saturate((halfSide - abs(position - center)) * scale + 0.5);
    half alpha = half(light * edge.x * edge.y);
    return half4(mix(glow.rgb, crest.rgb, half(pulse)) * alpha, alpha);
}

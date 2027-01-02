#version 440
// The boot screen of Mosaic, p 0…1: the wallpaper through frosted glass; at the end (0.80–1) the
// picture turns out to be tiles, which shrink away in a wave from the middle onto the desktop.
// Output premultiplied.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float p;
    vec2 resolution;
    vec4 accent;
    vec4 base;
    float wallOn;
};
layout(binding = 1) uniform sampler2D wall;

float box(vec2 q, vec2 h, float r) {
    vec2 d = abs(q) - h + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}
void main() {
    vec2 at = qt_TexCoord0 * resolution;
    vec3 col = base.rgb;
    if (wallOn > 0.5)
        col = mix(base.rgb, textureLod(wall, qt_TexCoord0, 5.0).rgb, 0.45);
    vec2 m = (qt_TexCoord0 - vec2(0.5, 0.42)) * vec2(resolution.x / resolution.y, 1.0);
    col += accent.rgb * 0.10 * exp(-dot(m, m) * 7.0);
    col *= smoothstep(0.0, 0.14, p);

    float a = 1.0;
    float o = clamp((p - 0.80) / 0.20, 0.0, 1.0);
    if (o > 0.0) {
        float rows = 6.0;
        float side = resolution.y / rows;
        float cols = ceil(resolution.x / side);
        vec2 tile = vec2(resolution.x / cols, side);
        vec2 id = floor(at / tile);
        vec2 mid = (id + 0.5) * tile;
        float far = length(mid - resolution * vec2(0.5, 0.42)) / length(resolution * 0.5);
        float t = clamp((o - far * 0.5) / 0.5, 0.0, 1.0);
        t = t * t * (3.0 - 2.0 * t);
        float gap = smoothstep(0.0, 0.12, o) * side * 0.02;
        float d = box(at - mid, tile * 0.5 * (1.0 - t) - gap, side * 0.06 * (1.0 - t));
        a = (1.0 - smoothstep(-0.7, 0.7, d)) * (1.0 - smoothstep(0.75, 1.0, t));
        col += accent.rgb * 0.35 * t * (1.0 - t) * 2.0;
    }
    fragColor = vec4(min(col, vec3(1.0)) * a, a) * qt_Opacity;
}

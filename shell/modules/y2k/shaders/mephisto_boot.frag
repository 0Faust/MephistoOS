#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float p;
    float px;           // one art pixel, in screen pixels
    vec2 resolution;
    vec4 accent;
    vec4 accent2;
    vec4 base;
};
// The boot screen of Mephisto, p 0…1, on the art-pixel grid: obsidian, lava runs out from the
// middle through its cracks (0.05–0.68), the stone trembles with light (0.72–0.84), breaks and
// its pieces drop away from the middle onto the desktop (0.84–1). Output premultiplied.
vec2 hash2(vec2 v) { return fract(sin(vec2(dot(v, vec2(127.1, 311.7)), dot(v, vec2(269.5, 183.3)))) * 43758.5453); }
float hash(vec2 v) { return hash2(v).x; }

// the nearest stone: its id, how far its edge is
vec3 stone(vec2 x) {
    vec2 n = floor(x), f = fract(x), mg = vec2(0.0), mr = vec2(0.0);
    float md = 8.0;
    for (int j = -1; j <= 1; j++)
        for (int i = -1; i <= 1; i++) {
            vec2 g = vec2(i, j);
            vec2 r = g + hash2(n + g) * 0.9 - f;
            float d = dot(r, r);
            if (d < md) { md = d; mr = r; mg = g; }
        }
    float e = 8.0;
    for (int j = -2; j <= 2; j++)
        for (int i = -2; i <= 2; i++) {
            vec2 g = mg + vec2(i, j);
            vec2 r = g + hash2(n + g) * 0.9 - f;
            if (dot(mr - r, mr - r) > 1e-5)
                e = min(e, dot(0.5 * (mr + r), normalize(r - mr)));
        }
    return vec3(n + mg, e);
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * resolution / px);
    vec2 size = floor(resolution / px);
    vec2 c = vec2(size.x * 0.5, size.y * 0.42);
    float unit = size.y / 6.0;
    vec3 hot = vec3(1.0, 0.86, 0.45), lava = accent.rgb, deep = accent.rgb * vec3(0.45, 0.18, 0.12);

    vec2 at = cell + 0.5;
    float o = clamp((p - 0.84) / 0.16, 0.0, 1.0);
    vec3 s = stone(at / unit);
    float far = length((s.xy + 0.5) * unit - c) / length(size * 0.5);
    float gone = clamp((o - far * 0.55) / 0.45, 0.0, 1.0);          // this piece's own fall

    float dist = length(at - c) / length(size * 0.5);
    float run = smoothstep(0.0, 0.05, (p - 0.05) / 0.63 * 1.25 - dist - 0.06 * hash(s.xy));
    float beat = smoothstep(0.72, 0.84, p);
    // the words' place stays cold and dark, or they drown in the lava
    vec2 words = (qt_TexCoord0 - vec2(0.5, 0.735)) / vec2(0.27, 0.115);
    float calm = smoothstep(0.24, 0.40, p) * (1.0 - smoothstep(1.0, 1.35, pow(pow(abs(words.x), 4.0) + pow(abs(words.y), 4.0), 0.25)));
    run *= 1.0 - calm;
    beat *= 1.0 - calm;

    // ---- the stone: facets, a bevel lit from above ----
    float facet = 0.55 + 0.6 * hash(s.xy + 7.0);
    float grain = 0.88 + 0.24 * hash(cell);
    vec3 col = base.rgb * facet * grain;
    float rim = smoothstep(0.16, 0.05, s.z);
    col += lava * 0.28 * rim * run + lava * 0.10 * run * exp(-dist * 3.0);
    col += lava * 0.25 * beat * rim;
    // ---- the cracks ----
    float w = mix(0.018, 0.034 + 0.05 * beat, run);
    if (s.z < w) {
        float core = step(s.z, w * 0.5);
        float wave = 0.5 + 0.5 * sin((at.x + at.y) * 0.35 - p * 40.0);
        vec3 melt = mix(mix(lava, deep, wave * 0.5), hot, core * (0.45 + 0.4 * beat));
        col = mix(base.rgb * 0.25, melt, run);
    }
    col *= smoothstep(0.0, 0.08, p) * (1.0 - 0.28 * calm);

    // ---- pieces shrink out of the picture, their edges white-hot ----
    float a = 1.0;
    if (o > 0.0) {
        float left = gone * 0.55;
        a = step(left, s.z);
        col = mix(col, hot, step(s.z, left + 0.05) * step(0.001, gone));
    }
    fragColor = vec4(clamp(col, 0.0, 1.0) * a, a) * qt_Opacity;
}

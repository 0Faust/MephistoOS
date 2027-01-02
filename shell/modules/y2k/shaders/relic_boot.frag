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
// The boot screen of Relic, p 0…1, on the art-pixel grid: a dark nave, the rose window lights up
// petal by petal round from the top (0.06–0.60), a golden halo flares round it (0.58–0.72), then
// light opens from the window onto the desktop (0.84–1). Output premultiplied.
const float PI = 3.14159265;
float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }

void main() {
    vec2 cell = floor(qt_TexCoord0 * resolution / px);
    vec2 size = floor(resolution / px);
    vec2 c = vec2(size.x * 0.5, size.y * 0.40);
    vec2 q = cell + 0.5 - c;
    float R = size.y * 0.27;
    float r = length(q) / R;
    float turn = fract(atan(q.x, -q.y) / (2.0 * PI) + 1.0);
    vec3 gold = accent2.rgb, ruby = accent.rgb;

    // ---- the nave: stone courses, darker to the edges, warmed as the glass lights ----
    float done = clamp((p - 0.06) / 0.54, 0.0, 1.0);
    vec2 b = vec2(cell.x + mod(floor(cell.y / 9.0), 2.0) * 11.0, cell.y);
    float seam = (mod(b.y, 9.0) < 1.0 || mod(b.x, 22.0) < 1.0) ? 0.55 : 1.0;
    float stone = 0.8 + 0.3 * hash(floor(vec2(b.x / 22.0, b.y / 9.0)));
    float lamp = exp(-max(r - 1.0, 0.0) * 1.5);
    vec3 col = base.rgb * 0.55 * stone * seam * (0.5 + 1.6 * lamp * done) + ruby * 0.16 * lamp * done * seam;
    // the window's light lying in a shaft under it
    float shaft = step(0.0, q.y) * smoothstep(0.62, 0.0, abs(q.x) / (R + q.y * 0.35)) * exp(-q.y / (size.y * 0.5));
    col += mix(ruby, gold, 0.35) * 0.22 * shaft * done * seam;

    // ---- the rose: a heart, twelve petals, a ring of twenty-four rounds ----
    if (r < 1.06) {
        vec3 lead = base.rgb * 0.35;
        vec3 glass = lead;
        float id = -1.0;
        float shade = 0.0;
        if (r < 0.20) {
            if (r < 0.175) { id = 0.0; shade = 0.0; }
        } else if (r < 0.70) {
            float n = turn * 12.0;
            float k = floor(n + 0.5);
            float a = abs(n - k);                                      // 0 on the petal's axis
            float t = (r - 0.20) / 0.50;
            float wide = 0.44 * sqrt(clamp(t * 1.5, 0.0, 1.0)) * sqrt(clamp((1.0 - t) * 3.2, 0.0, 1.0));
            if (a < wide && t > 0.05) { id = mod(k, 12.0) / 12.0; shade = 1.0 + mod(k, 2.0) + step(0.55, t) * 2.0; }
            if (abs(t - 0.55) < 0.03) id = -1.0;
        } else if (r < 0.97) {
            float n = turn * 24.0;
            float k = floor(n + 0.5);
            float a = (turn - k / 24.0) * 2.0 * PI * 0.835;
            if (length(vec2(a, r - 0.835)) < 0.088) { id = mod(k, 24.0) / 24.0; shade = 5.0 + mod(k, 3.0); }
        }
        if (id >= 0.0) {
            vec3 tone = shade < 0.5 ? gold : shade < 1.5 ? ruby : shade < 2.5 ? mix(ruby, vec3(0.25, 0.05, 0.45), 0.65)
                : shade < 3.5 ? mix(ruby, gold, 0.55) : shade < 4.5 ? gold
                : shade < 5.5 ? vec3(0.16, 0.30, 0.68) : shade < 6.5 ? ruby : gold;
            float at = shade < 0.5 ? 1.0 : id;                         // the heart last
            float lit = smoothstep(at * 0.92, at * 0.92 + 0.08, done);
            float grain = 0.82 + 0.3 * hash(floor((cell - c) / 3.0));
            float flick = lit * (1.0 - lit) * 4.0;
            glass = mix(tone * 0.10, tone * 1.15 * grain, lit) + vec3(1.0, 0.85, 0.5) * flick * 0.5;
        } else if (r > 0.97) {
            glass = mix(base.rgb, gold, 0.45) * (0.5 + 0.5 * done);    // the stone rim
        }
        col = glass;
    }

    // ---- the halo round it ----
    float flare = smoothstep(0.58, 0.72, p);
    if (flare > 0.0) {
        float d = abs(r - 1.16);
        float ray = step(0.5, fract(turn * 24.0 + 0.25)) * step(1.22, r) * step(r, 1.22 + 0.13 * flare);
        float ring = step(d, 0.022);
        float glow = floor(exp(-d * 9.0) * 6.0) / 6.0;
        col = mix(col, mix(gold, vec3(1.0, 0.95, 0.75), 0.35), max(ring, ray * 0.9) * flare);
        col += gold * glow * 0.30 * flare;
    }
    col *= smoothstep(0.0, 0.10, p);

    // ---- the opening ----
    float o = smoothstep(0.84, 1.0, p);
    float far = length(max(c, size - c)) / R + 0.3;
    float edge = pow(o, 1.5) * far;
    float a = 1.0;
    if (o > 0.0) {
        a = step(edge, r);
        col += mix(gold, vec3(1.0), 0.4) * exp(-max(r - edge, 0.0) * 9.0) * (1.0 - o) * 1.2;
    }
    fragColor = vec4(clamp(col, 0.0, 1.0) * a, a) * qt_Opacity;
}

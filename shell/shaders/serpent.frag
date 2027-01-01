#version 440
// A serpent seen from above (widgets/Serpent): a scaled body with a tapering tail, a head with two
// eyes and a forked tongue. It lies along a wave (ring = 0) or round a circle (ring = 1), from
// `tail` to `head` px along its path; the path itself stands still, so a moving head slithers.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float girth;        // half the body's width, px
    float ring;
    float turn;         // the circle's radius, px
    float amp;          // the wave: its height and length, px
    float wave;
    float tail;
    float head;
    float dir;          // 1: looks along the path, -1: back
    float tongue;       // 0..1
    float glow;         // 0..1
    float light;        // 1: the light mode
    vec2 itemSize;
    vec4 toneA;         // the tail's colour
    vec4 toneB;         // the head's
    vec4 toneC;         // what the scales shimmer with
};
const float TAU = 6.2831853;

float seg(vec2 p, vec2 a, vec2 b) {
    vec2 k = b - a, q = p - a;
    return length(q - k * clamp(dot(q, k) / dot(k, k), 0.0, 1.0));
}

void main() {
    vec2 px = qt_TexCoord0 * itemSize, c = itemSize * 0.5;
    float a, v;                     // along the path and across it
    if (ring > 0.5) {
        vec2 p = px - c;
        float t = atan(p.x, -p.y);
        if (t < 0.0) t += TAU;
        a = t * turn;
        // just before the start is also just past the end
        if (a > max(head, 0.0) + (TAU * turn - max(head, 0.0)) * 0.6) a -= TAU * turn;
        v = length(p) - turn;
    } else {
        float k = TAU / max(wave, 1.0);
        float slope = amp * k * cos(px.x * k);
        a = px.x;
        v = (px.y - c.y - amp * sin(px.x * k)) / sqrt(1.0 + slope * slope);
    }
    if (dir < 0.0) { a = tail + head - a; v = -v; }
    float len = max(head - tail, 0.001);
    float s = clamp((a - tail) / len, 0.0, 1.0);

    // the body: a thin tail, full by the middle, a neck before the head
    float grow = min(len * 0.55, girth * 14.0);
    float w = girth * (0.16 + 0.84 * pow(clamp((a - tail) / grow, 0.0, 1.0), 0.75));
    float hl = girth * 1.75, hc = head - hl;
    w *= 1.0 - 0.2 * smoothstep(hc - hl * 2.2, hc - hl * 0.8, a);
    float body = abs(v) - w;
    body = max(body, tail - a);
    body = max(body, a - hc);
    // the head: an egg, wide at the jaws
    vec2 h = vec2(a - hc, v);
    float jaw = girth * (1.42 - 0.32 * clamp(h.x / hl, -1.0, 1.0));
    float skull = (length(vec2(h.x / hl, h.y / jaw)) - 1.0) * min(hl, jaw);
    float d = min(body, skull);
    float cover = clamp(0.5 - d, 0.0, 1.0);

    vec3 col = mix(toneA.rgb, toneB.rgb, s);
    float across = clamp(v / max(w, 0.5), -1.0, 1.0);
    // scales: a diamond lattice, each shimmering towards the third tone
    float cell = max(girth * 0.95, 2.2);
    vec2 g = vec2(a / cell * 0.62, v / cell);
    vec2 q = vec2(g.x + g.y, g.x - g.y), f = abs(fract(q) - 0.5);
    float seam = smoothstep(0.34, 0.5, max(f.x, f.y)) * smoothstep(2.4, 4.5, girth) * step(0.0, hc - a);
    vec2 id = floor(q);
    float shimmer = 0.5 + 0.5 * sin(id.x * 1.7 + id.y * 2.3);
    col = mix(col, toneC.rgb, shimmer * 0.34 * smoothstep(2.4, 4.5, girth) * step(0.0, hc - a));
    col *= 1.0 - seam * 0.42;
    // round: the light comes from above
    float upward = ring > 0.5 ? dot(normalize(px - c + 0.0001), vec2(-0.35, -0.94)) * across : -across * dir;
    col *= 0.86 + 0.24 * upward - 0.16 * across * across;
    col += pow(max(0.0, 1.0 - abs(upward - 0.5) * 2.4), 2.0) * 0.20 * (1.0 - light * 0.4);

    // the eyes
    float er = max(girth * 0.34, 0.62);
    vec2 eye = vec2(h.x - hl * 0.16, abs(h.y) - jaw * 0.54);
    float ed = length(eye) - er;
    col = mix(col, vec3(0.03, 0.05, 0.06), clamp(0.5 - ed, 0.0, 1.0) * step(1.6, girth));
    float glint = length(eye - vec2(er * 0.25, -er * 0.3)) - er * 0.34;
    col = mix(col, vec3(1.0), clamp(0.5 - glint, 0.0, 1.0) * step(3.6, girth));

    vec4 o = vec4(clamp(col, 0.0, 1.0) * cover, cover);
    // the tongue
    if (tongue > 0.01) {
        float tl = girth * 2.1 * tongue, x0 = head - girth * 0.2;
        float td = min(seg(vec2(a, v), vec2(x0, 0.0), vec2(x0 + tl * 0.55, 0.0)),
                       seg(vec2(a, abs(v)), vec2(x0 + tl * 0.55, 0.0), vec2(x0 + tl, girth * 0.55)));
        float tc = clamp(max(0.5, girth * 0.17) + 0.5 - td, 0.0, 1.0);
        vec4 red = vec4(vec3(1.0, 0.36, 0.46) * tc, tc);
        o += red * (1.0 - o.a);
    }
    // its light on what lies under it
    float aura = glow * 0.5 * exp(-max(d, 0.0) / (girth * 1.5)) * smoothstep(0.0, girth * 2.0, min(min(px.x, itemSize.x - px.x), min(px.y, itemSize.y - px.y)));
    o += vec4(mix(toneA.rgb, toneB.rgb, s) * aura, aura * 0.6) * (1.0 - o.a);
    fragColor = o * qt_Opacity;
}

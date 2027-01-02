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
    float dir;          // 1: looks along the path, -1: back; between: turning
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

// how calm the wave is at x: a serpent holds its head level, the body winds behind it
float calm(float x) {
    float reach = girth * 5.5, neck = girth * 1.8;
    float r = smoothstep(neck, neck + reach, head - x), l = smoothstep(neck, neck + reach, x - tail);
    return mix(l, r, dir * 0.5 + 0.5);
}
vec2 path(float x) {
    return vec2(x, itemSize.y * 0.5 + amp * calm(x) * sin(x * TAU / max(wave, 1.0)));
}
// the length of the wave up to x (the scales keep their size on the slopes)
float arc(float x) {
    float k = TAU / max(wave, 1.0), m = amp * k;
    return x * (1.0 + m * m * 0.25) + m * m / (8.0 * k) * sin(2.0 * k * x);
}
// half the body's width, `a` from the tail's tip
float bulk(float a, float len) {
    float grow = min(len * 0.55, girth * 14.0);
    return girth * (0.16 + 0.84 * pow(clamp(a / grow, 0.0, 1.0), 0.75));
}

void main() {
    vec2 px = qt_TexCoord0 * itemSize, c = itemSize * 0.5;
    float len = max(head - tail, 0.001);
    // `dir` may pass through 0 as the serpent turns: the head draws in at one end, grows at the other
    float side = dir < 0.0 ? -1.0 : 1.0, there = ring > 0.5 ? 1.0 : clamp(abs(dir), 0.0, 1.0);
    float hl = girth * 2.0 * max(there, 0.001), hc = head - hl;
    float a, v, body, w, s, run;     // along the body, across it
    vec2 h;                              // in the head's own straight frame
    if (ring > 0.5) {
        vec2 p = px - c;
        float t = atan(p.x, -p.y);
        if (t < 0.0) t += TAU;
        a = t * turn;
        // just before the start is also just past the end
        if (a > max(head, 0.0) + (TAU * turn - max(head, 0.0)) * 0.6) a -= TAU * turn;
        v = length(p) - turn;
        w = bulk(a - tail, len) * (1.0 - 0.2 * smoothstep(hc - hl * 2.0, hc - hl * 0.7, a));
        body = max(max(abs(v) - w, tail - a), a - hc);
        float ht = hc / turn;
        vec2 n = vec2(sin(ht), -cos(ht));
        vec2 q = p - n * turn;
        h = vec2(dot(q, vec2(-n.y, n.x)), dot(q, n));
        s = clamp((a - tail) / len, 0.0, 1.0);
        run = a;
    } else {
        // the nearest point of the wave, between the two ends
        float m = dir * 0.5 + 0.5, tip = girth * 0.16;
        float endR = head - mix(tip, girth * 2.0, max(dir, 0.0)), endL = tail + mix(tip, girth * 2.0, max(-dir, 0.0));
        float lo = min(endL, endR), hi = max(endL, endR);
        float span = amp + girth * 1.6, x = clamp(px.x, lo, hi), best = 1e9, at = x;
        for (int i = -6; i <= 6; i++) {
            float t = clamp(px.x + span * float(i) / 6.0, lo, hi);
            float e = distance(px, path(t));
            if (e < best) { best = e; at = t; }
        }
        float st = span / 12.0;
        for (int i = 0; i < 5; i++) {
            float l = clamp(at - st, lo, hi), r = clamp(at + st, lo, hi);
            float el = distance(px, path(l)), er = distance(px, path(r));
            if (el < best) { best = el; at = l; }
            if (er < best) { best = er; at = r; }
            st *= 0.5;
        }
        vec2 along = normalize(path(at + 0.25) - path(at - 0.25));
        v = dot(px - path(at), vec2(-along.y, along.x));
        a = side > 0.0 ? at : tail + head - at;
        w = mix(bulk(head - at, len), bulk(at - tail, len), m);
        w *= 1.0 - 0.2 * there * smoothstep(hc - hl * 2.0, hc - hl * 0.7, a);
        body = best - w;
        h = vec2(side > 0.0 ? px.x - hc : tail + head - px.x - hc, px.y - c.y);
        s = clamp(mix(head - at, at - tail, m) / len, 0.0, 1.0);
        run = side * (arc(at) - arc(side > 0.0 ? head : tail));
    }
    // the head: an egg, wide at the jaws, a blunt snout
    float jaw = girth * there * (1.4 - 0.34 * clamp(h.x / hl, -1.0, 1.0));
    float skull = (length(vec2(h.x / hl, h.y / max(jaw, 0.001))) - 1.0) * min(hl, jaw);
    if (there < 0.05) skull = 1e3;
    float d = min(body, skull);
    bool face = skull < 0.5;          // the head lies over the neck
    if (face) { v = h.y; w = jaw; }
    float cover = clamp(0.5 - d, 0.0, 1.0);

    vec3 col = mix(toneA.rgb, toneB.rgb, s);
    float across = clamp(v / max(w, 0.5), -1.0, 1.0);
    // scales: a diamond lattice, each shimmering towards the third tone
    float cell = max(girth * 0.95, 2.2);
    vec2 g = vec2(run / cell * 0.62, v / cell);
    vec2 q = vec2(g.x + g.y, g.x - g.y), f = abs(fract(q) - 0.5);
    float seam = smoothstep(0.34, 0.5, max(f.x, f.y)) * smoothstep(2.4, 4.5, girth) * (face ? 0.0 : 1.0);
    vec2 id = floor(q);
    float shimmer = 0.5 + 0.5 * sin(id.x * 1.7 + id.y * 2.3);
    col = mix(col, toneC.rgb, shimmer * 0.34 * smoothstep(2.4, 4.5, girth) * (face ? 0.0 : 1.0));
    col *= 1.0 - seam * 0.42;
    // round: the light comes from above
    float upward = ring > 0.5 ? dot(normalize(px - c + 0.0001), vec2(-0.35, -0.94)) * across : -across;
    col *= 0.86 + 0.24 * upward - 0.16 * across * across;
    col += pow(max(0.0, 1.0 - abs(upward - 0.5) * 2.4), 2.0) * 0.20 * (1.0 - light * 0.4);

    // the eyes
    float er = max(girth * 0.32, 0.62) * there;
    vec2 eye = vec2(h.x - hl * 0.14, abs(h.y) - jaw * 0.56);
    float ed = length(eye) - er;
    col = mix(col, vec3(0.03, 0.05, 0.06), clamp(0.5 - ed, 0.0, 1.0) * step(1.6, girth) * step(0.3, there));
    float glint = length(eye - vec2(er * 0.25, -er * 0.3)) - er * 0.34;
    col = mix(col, vec3(1.0), clamp(0.5 - glint, 0.0, 1.0) * step(3.6, girth));

    vec4 o = vec4(clamp(col, 0.0, 1.0) * cover, cover);
    // the tongue
    if (tongue > 0.01 && there > 0.5) {
        float tl = girth * 2.1 * tongue * there, x0 = hl - girth * 0.2;
        float td = min(seg(h, vec2(x0, 0.0), vec2(x0 + tl * 0.55, 0.0)),
                       seg(vec2(h.x, abs(h.y)), vec2(x0 + tl * 0.55, 0.0), vec2(x0 + tl, girth * 0.55)));
        float tc = clamp(max(0.5, girth * 0.17) + 0.5 - td, 0.0, 1.0);
        vec4 red = vec4(vec3(1.0, 0.36, 0.46) * tc, tc);
        o += red * (1.0 - o.a);
    }
    // its light on what lies under it
    float aura = glow * 0.5 * exp(-max(d, 0.0) / (girth * 1.5)) * smoothstep(0.0, girth * 2.0, min(min(px.x, itemSize.x - px.x), min(px.y, itemSize.y - px.y)));
    o += vec4(mix(toneA.rgb, toneB.rgb, s) * aura, aura * 0.6) * (1.0 - o.a);
    fragColor = o * qt_Opacity;
}

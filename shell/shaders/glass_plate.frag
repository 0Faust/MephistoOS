#version 440
// A plate of coloured glass (widgets/GlassPlate): one rounded shape with a tint that drifts from
// the accent to the second accent, a sheen on its upper half and a rim lit from the top left.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float fillAlpha;
    float rimAlpha;
    float aurora;       // the two soft lights inside, 0..1
    float lit;          // 1: the fill itself runs from the accent to the second accent
    float sunken;       // 1: a well, darker at the top, its lower lip catches the light
    float light;        // 1: the light mode
    vec2 itemSize;
    vec4 fill;
    vec4 rim;
    vec4 toneA;
    vec4 toneB;
    vec4 toneC;         // what the scales shimmer with
    float scales;       // the serpent's scales in the glass, 0..1
    float scaleSize;    // one scale, px
};

float box(vec2 p, vec2 half_, float r) {
    vec2 q = abs(p) - half_ + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
// scales laid like tiles, each row over the one below: how far from its own middle (0..1), its id
vec3 tiles(vec2 g) {
    float row = ceil((g.y - 0.5) * 2.0);
    for (int i = 0; i < 3; i++) {
        float y = row + float(i), shift = mod(y, 2.0) * 0.5;
        vec2 c = vec2(floor(g.x - shift) + 0.5 + shift, y * 0.5);
        float d = length(g - c) * 2.0;
        if (d <= 1.0)
            return vec3(d, c);
    }
    return vec3(1.0, g);
}
float noise(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
    vec2 px = qt_TexCoord0 * itemSize;
    vec2 mid = itemSize * 0.5;
    vec2 p = px - mid;
    float r = min(radius, min(mid.x, mid.y));
    float d = box(p, mid, r);
    float cover = clamp(0.5 - d, 0.0, 1.0);
    if (cover <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    float down = qt_TexCoord0.y;

    // the glass itself
    vec3 col = mix(fill.rgb, mix(toneA.rgb, toneB.rgb, smoothstep(0.0, 1.0, qt_TexCoord0.x * 0.8 + down * 0.2)), lit);
    float a = fillAlpha;

    // two lights inside it: the accent from the top left, the second from the bottom right
    float reach = clamp(max(itemSize.x, itemSize.y) * 0.62, 60.0, 620.0);
    float la = exp(-pow(length((px - vec2(itemSize.x * 0.10, -reach * 0.15)) / reach), 2.0) * 2.6);
    float lb = exp(-pow(length((px - vec2(itemSize.x * 0.96, itemSize.y + reach * 0.20)) / reach), 2.0) * 2.6);
    col = mix(col, toneA.rgb, la * aurora * mix(0.20, 0.16, light));
    col = mix(col, toneB.rgb, lb * aurora * mix(0.17, 0.14, light));

    // the scales: they show where the two lights fall, and turn from tone to tone across the plate
    if (scales > 0.0) {
        vec3 t = tiles(px / scaleSize);
        float line = smoothstep(1.0 - 2.6 / scaleSize, 1.0, t.x);
        float flick = 0.5 + 0.5 * sin(t.y * 1.9 + t.z * 2.7);
        float where = mix(clamp(la * 0.75 + lb * 1.15, 0.0, 1.0), 1.0, lit);
        vec3 shine = mix(mix(toneA.rgb, toneB.rgb, 0.5 + 0.5 * sin(t.y * 0.55 - t.z * 0.8)), toneC.rgb, flick * 0.7);
        if (lit > 0.5) {
            col = mix(col, shine, 0.22 * scales);
            col *= 1.0 - line * 0.20 * scales;
            col += (1.0 - t.x) * 0.06 * scales;
        } else {
            col = mix(col, shine, where * scales * (line * mix(0.26, 0.30, light) + (1.0 - t.x) * flick * 0.10));
        }
    }

    // the sheen: light gathers in the upper part, a well is the other way round
    float gather = mix(1.0 - smoothstep(0.0, 0.75, down), smoothstep(0.35, 1.0, down), sunken);
    col += gather * mix(0.030, 0.045, lit) * (1.0 - light * 0.6);
    col *= 1.0 - sunken * (1.0 - smoothstep(0.0, 0.5, down)) * 0.10;

    // the rim: a hair inside the edge, bright where it faces the light
    vec2 e = vec2(1.0, 0.0);
    vec2 n = vec2(box(p + e.xy, mid, r) - box(p - e.xy, mid, r), box(p + e.yx, mid, r) - box(p - e.yx, mid, r));
    n = length(n) > 0.0001 ? normalize(n) : vec2(0.0, -1.0);
    float facing = dot(n, normalize(vec2(-0.45, -1.0))) * mix(1.0, -1.0, sunken);
    float hair = smoothstep(-1.6, -0.6, d);
    vec3 rimCol = mix(rim.rgb, vec3(1.0), max(facing, 0.0) * 0.75);
    rimCol = mix(rimCol, toneB.rgb, max(-facing, 0.0) * 0.45 * (1.0 - sunken));
    float rimA = rimAlpha * (1.0 + max(facing, 0.0) * mix(1.9, 3.5, light) + max(-facing, 0.0) * 0.35);
    rimA = clamp(rimA, 0.0, 1.0) * hair;
    // and the light that spills from it into the glass
    col += exp(d / 7.0) * max(facing, 0.0) * 0.05 * step(0.001, rimAlpha) * (1.0 - light);

    col += (noise(gl_FragCoord.xy) - 0.5) / 190.0;      // no bands in the dark gradients
    col = clamp(col, 0.0, 1.0);
    vec4 o = vec4(col * a, a);
    o = vec4(rimCol * rimA, rimA) + o * (1.0 - rimA);
    fragColor = o * cover * qt_Opacity;
}

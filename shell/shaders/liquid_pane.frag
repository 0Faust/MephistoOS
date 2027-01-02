#version 440
// Mosaic's liquid glass on the desk (modules/desktop/mosaic/MosaicPlate): a thick pane over the
// wallpaper. Flat in the middle it only softens what is behind it; towards the edge it curves and
// bends the picture inwards, a little more the blue than the red. Words stand on it, so what comes
// through is held below a fixed brightness (above one on the light glass), whatever the wallpaper.
// Static: no time in it, drawn again only when the widget or the wallpaper changes.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;       // the corner, px
    float bevel;        // how far in the curve reaches, px
    float bend;         // how far it moves the picture at the very edge, px
    float dark;         // 1: dark glass, 0: light
    vec2 itemSize;
    vec2 origin;        // the pane's corner on the desk, px
    vec2 deskSize;
    vec4 tint;          // rgb, and how much of it
};
layout(binding = 1) uniform sampler2D wall;      // the softened wallpaper, the whole desk

float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
vec3 behind(vec2 px) {
    return texture(wall, clamp((origin + px) / deskSize, 0.0, 1.0)).rgb;
}

void main() {
    vec2 px = qt_TexCoord0 * itemSize;
    vec2 mid = itemSize * 0.5, p = px - mid;
    float r = min(radius, min(mid.x, mid.y));
    float d = box(p, mid, r);
    float cover = clamp(0.5 - d, 0.0, 1.0);
    if (cover <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    vec2 e = vec2(0.5, 0.0);
    // a wider corner for the normal: the bend turns softly instead of along a diagonal seam
    float rn = min(max(r, bevel), min(mid.x, mid.y));
    vec2 n = normalize(vec2(box(p + e.xy, mid, rn) - box(p - e.xy, mid, rn),
                            box(p + e.yx, mid, rn) - box(p - e.yx, mid, rn)) + 1e-5);
    float t = clamp(-d / bevel, 0.0, 1.0);
    // the section of a round edge: steep at the rim, flat where the pane begins
    float slope = 1.0 - sqrt(1.0 - (1.0 - t) * (1.0 - t));
    vec2 shift = -n * slope * bend;
    vec3 col = vec3(behind(px + shift * 0.92).r, behind(px + shift).g, behind(px + shift * 1.08).b);

    float l = dot(col, vec3(0.299, 0.587, 0.114));
    if (dark > 0.5) {
        col *= min(1.0, 0.5 / max(l, 0.5));
    } else {
        col = 1.0 - (1.0 - col) * min(1.0, 0.45 / max(1.0 - l, 0.45));
    }
    col = mix(col, tint.rgb, tint.a * (1.0 - 0.35 * slope));
    float a = cover * qt_Opacity;
    fragColor = vec4(col * a, a);
}

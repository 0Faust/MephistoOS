#version 440
// The light under the pointer (widgets/EdgeLight): the hairline of a rounded plate glows where the
// pointer is near, and its face takes a breath of the same light.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float reach;        // px: how far the light goes
    float line;         // px: the hairline's width
    float face;         // the light on the plate itself, 0..1
    vec2 itemSize;
    vec2 spot;          // the pointer, in the plate's pixels
    vec4 tone;
};

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec2 h = itemSize * 0.5;
    float r = min(radius, min(h.x, h.y));
    vec2 q = abs(p - h) - h + r;
    float d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    float near = clamp(1.0 - distance(p, spot) / reach, 0.0, 1.0);
    near *= near;
    float inside = clamp(0.5 - d, 0.0, 1.0);
    float edge = inside * clamp(d + line + 0.5, 0.0, 1.0);
    float a = clamp(edge * near * 1.15 + inside * near * face, 0.0, 1.0);
    fragColor = vec4(tone.rgb, 1.0) * a * qt_Opacity;
}

// MephistoOS UmbrielFX border shader: calm rhythmic theme-accent pulse on the focused window.
vec4 border(vec2 uv) {
  float d = max(umbriel_border_distance(uv), 0.0);
  vec4 native = umbriel_sample(uv);
  float breath = 0.5 + 0.5 * sin(umbriel_time * 1.6);
  vec4 primary = umbriel_palette_count > 0 ? umbriel_palette_at(0.0) : vec4(0.86, 0.55, 0.51, 1.0);
  vec4 secondary = umbriel_palette_count > 1 ? umbriel_palette_at(1.0) : vec4(0.34, 0.75, 0.69, 1.0);
  vec4 tint = mix(primary, secondary, 0.28 * breath);
  float glow = exp(-d / 8.0) * (0.25 + 0.40 * breath);
  return native * (1.0 - glow) + tint * glow * max(native.a, 0.45 * exp(-d / 8.0));
}

// MephistoOS UmbrielFX border shader: theme-reactive traveling glow around the focused window.
vec4 border(vec2 uv) {
  float d = max(umbriel_border_distance(uv), 0.0);
  vec4 native = umbriel_sample(uv);
  float ring = native.a;
  float angle = atan(uv.y - 0.5, uv.x - 0.5);
  float wave = 0.5 + 0.5 * sin(angle * 2.0 - umbriel_time * 1.8);
  vec4 primary = umbriel_palette_count > 0 ? umbriel_palette_at(0.0) : vec4(0.83, 0.36, 0.16, 1.0);
  vec4 secondary = umbriel_palette_count > 1 ? umbriel_palette_at(1.0) : mix(primary, vec4(1.0, 0.85, 0.55, 1.0), 0.45);
  vec4 tint = mix(primary, secondary, wave);
  float aura = exp(-d / 10.0) * (0.30 + 0.55 * wave);
  return native * (1.0 - aura) + tint * aura * max(ring, 0.55 * exp(-d / 10.0));
}

// MephistoOS UmbrielFX border shader: calm rhythmic breathing halo around the focused window.
vec4 border(vec2 uv) {
  float d = max(umbriel_border_distance(uv), 0.0);
  vec4 native = umbriel_sample(uv);
  float breath = 0.5 + 0.5 * sin(umbriel_time * 1.8);
  vec4 primary = umbriel_palette_count > 0 ? umbriel_palette_at(0.0) : vec4(0.86, 0.55, 0.51, 1.0);
  vec4 secondary = umbriel_palette_count > 1 ? umbriel_palette_at(1.0) : vec4(0.34, 0.75, 0.69, 1.0);
  vec3 tint = mix(primary.rgb, secondary.rgb, 0.35 * breath);
  float halo = exp(-d / 5.5) * (0.28 + 0.48 * breath);
  float a = clamp(max(native.a, halo), 0.0, 1.0);
  vec3 col = mix(tint, mix(tint, vec3(1.0), 0.22 * breath), native.a);
  return vec4(col * a, a);
}

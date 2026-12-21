// MephistoOS UmbrielFX border shader: vivid theme-reactive traveling glow around the focused window.
vec4 border(vec2 uv) {
  float d = max(umbriel_border_distance(uv), 0.0);
  vec4 native = umbriel_sample(uv);
  float angle = atan(uv.y - 0.5, uv.x - 0.5);
  float wave = 0.5 + 0.5 * sin(angle * 2.0 - umbriel_time * 2.2);
  vec4 primary = umbriel_palette_count > 0 ? umbriel_palette_at(0.0) : vec4(0.86, 0.55, 0.51, 1.0);
  vec4 secondary = umbriel_palette_count > 1 ? umbriel_palette_at(1.0) : vec4(0.34, 0.75, 0.69, 1.0);
  vec3 tint = mix(primary.rgb, secondary.rgb, wave);
  // Crisp bright core on the border + smooth outer glow halo
  float halo = exp(-d / 6.5) * (0.38 + 0.52 * wave);
  float a = clamp(max(native.a, halo), 0.0, 1.0);
  vec3 col = mix(tint, mix(tint, vec3(1.0), 0.35 * wave), native.a);
  return vec4(col * a, a);
}

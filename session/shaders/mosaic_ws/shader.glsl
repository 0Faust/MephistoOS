// Mosaic, the next desk comes over the last like a sheet of glass: the one below moves off
// slower and darkens, the sheet's edge carries a thin light.
uniform vec2 umbriel_workspace_axis;

vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  float e = 1.0 - pow(1.0 - t, 4.0);
  if (t >= 0.998) return umbriel_sample_incoming(uv);
  vec2 axis = umbriel_workspace_axis;
  vec2 size = max(umbriel_size, vec2(1.0));
  float along = dot(uv, abs(axis));
  if (axis.x + axis.y > 0.0) along = 1.0 - along;
  float left = 1.0 - e;
  float d = (e - along) * dot(size, abs(axis));    // > 0: under the sheet
  if (d >= 0.0) {
    vec4 fresh = umbriel_sample_incoming(uv - axis * left);
    vec3 accent = umbriel_palette_count > 0 ? umbriel_palette_at(0.0).rgb : vec3(0.7);
    float lit = (0.9 * exp(-d / 1.5) + 0.16 * exp(-d / 40.0)) * smoothstep(0.0, 0.25, left);
    return vec4(mix(fresh.rgb, accent, lit), 1.0);
  }
  vec4 old = umbriel_sample(clamp(uv + axis * e * 0.22, 0.0, 1.0));
  float shadow = 0.45 * exp(d / 60.0);
  return vec4(old.rgb * (1.0 - 0.45 * e) * (1.0 - shadow), 1.0);
}

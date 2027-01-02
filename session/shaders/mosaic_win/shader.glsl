// Mosaic, a window floats up into place and sinks away: calm, with a light of the wallpaper's
// colour along its edge that goes out.
vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  bool opening = umbriel_direction > 0.0;
  float v = opening ? 1.0 - pow(1.0 - t, 4.0) : 1.0 - t * t * (3.0 - 2.0 * t);
  if (v >= 0.9995) return umbriel_sample(uv);
  vec2 size = max(umbriel_size, vec2(1.0));
  float grow = mix(opening ? 0.92 : 0.95, 1.0, v);
  vec2 at = (uv - vec2(0.5, 0.5 + 12.0 / size.y * (1.0 - v))) / grow + 0.5;
  vec2 rim = min(at, 1.0 - at) * size;
  float d = min(rim.x, rim.y);
  if (d < 0.0) return vec4(0.0);
  vec4 win = umbriel_sample(at);
  float shown = opening ? smoothstep(0.0, 0.34, t) : 1.0 - smoothstep(0.15, 0.95, t);
  if (opening) {
    vec3 accent = umbriel_palette_count > 0 ? umbriel_palette_at(0.0).rgb : vec3(0.7);
    float lit = (1.0 - smoothstep(0.35, 1.0, t)) * (0.85 * exp(-d / 1.6) + 0.22 * exp(-d / 26.0));
    win.rgb = mix(win.rgb, accent * win.a, lit);
  }
  return win * shown;
}

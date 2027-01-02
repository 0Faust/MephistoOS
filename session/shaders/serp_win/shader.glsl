// Serpantinum, a window grows out of a capsule like its islands do: wide first, then tall; it
// closes back into one.
vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  float v = umbriel_direction > 0.0 ? t : 1.0 - t;
  if (v >= 0.995) return umbriel_sample(uv);
  vec2 size = max(umbriel_size, vec2(1.0));
  float a = clamp(v / 0.62, 0.0, 1.0), b = clamp((v - 0.2) / 0.8, 0.0, 1.0);
  a = 1.0 - pow(1.0 - a, 4.0);
  b = 1.0 - pow(1.0 - b, 3.0);
  vec2 h = size * 0.5;
  vec2 box = vec2(mix(min(34.0, h.x), h.x, a), mix(min(17.0, h.y), h.y, b));
  float r = min(min(box.x, box.y), mix(30.0, 16.0, b));
  vec2 q = abs((uv - 0.5) * size) - box + r;
  float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
  if (d > 1.0) return vec4(0.0);

  // the picture settles in from a touch closer
  vec2 at = (uv - 0.5) * mix(0.94, 1.0, b) + 0.5;
  vec4 win = umbriel_sample(at);
  vec3 accent = umbriel_palette_count > 0 ? umbriel_palette_at(0.0).rgb : vec3(0.55, 0.78, 0.66);
  vec3 island = accent * 0.16;
  float there = smoothstep(0.12, 0.62, v);
  vec3 col = mix(island, win.rgb, there);
  float alpha = mix(0.96, win.a, there);
  float rim = exp(-abs(d + 1.5) / 1.3) * (1.0 - b * b);
  col = mix(col, accent, rim * 0.9);
  return vec4(col, alpha) * (1.0 - smoothstep(-0.5, 1.0, d)) * smoothstep(0.0, 0.1, v);
}

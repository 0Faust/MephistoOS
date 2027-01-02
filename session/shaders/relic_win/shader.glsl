// Relic, a window opens and closes like a winged altar: a golden seam, two crimson leaves part
// from it, the window stands between them. Closing, they meet again and the seam goes out.
vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  float v = umbriel_direction > 0.0 ? t : 1.0 - t;
  if (v >= 0.995) return umbriel_sample(uv);
  vec2 size = max(umbriel_size, vec2(1.0));
  float x = abs(uv.x - 0.5) * size.x, y = abs(uv.y - 0.5) * size.y;
  float tall = clamp(v / 0.24, 0.0, 1.0);
  tall = 1.0 - (1.0 - tall) * (1.0 - tall);
  float part = clamp((v - 0.16) / 0.84, 0.0, 1.0);
  part = part * part * (3.0 - 2.0 * part);
  if (y > tall * size.y * 0.5) return vec4(0.0);

  vec3 gold = vec3(0.90, 0.70, 0.30), pale = vec3(1.0, 0.92, 0.70);
  vec4 win = umbriel_sample(uv);
  float gap = part * size.x * 0.5;
  float d = x - gap;                            // > 0: outside the opening
  // the leaf seen from its edge: widest half way
  float leaf = min(54.0, size.x * 0.08) * sin(3.14159 * part) + 2.0;
  float shown = smoothstep(0.0, 0.06, v);
  if (d > leaf) return vec4(0.0);
  if (d > 0.0) {
    float k = d / leaf;
    vec3 wood = mix(vec3(0.44, 0.11, 0.15), vec3(0.17, 0.04, 0.07), k);
    float line = 1.0 - smoothstep(0.0, 1.4, min(min(d, leaf - d), abs(d - leaf * 0.5) + 1.0));
    float panel = step(0.5, fract((uv.y - 0.5) * size.y / 120.0 + 0.5)) * 0.06;
    vec3 col = mix(wood + panel, mix(gold, pale, 1.0 - k), line);
    float a = win.a * shown;
    return vec4(col * a, a);
  }
  // candle light from the seam, gone as the leaves are open
  float warm = exp(d / 110.0) * (1.0 - part) * 0.55;
  vec3 col = mix(win.rgb * mix(0.55, 1.0, part), gold * win.a, warm);
  float edge = 1.0 - smoothstep(0.5, 2.5, -d);
  col = mix(col, pale * win.a, edge * (1.0 - part * part));
  return vec4(col, win.a) * shown;
}

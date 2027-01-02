// Mephisto, a window closes: it burns like a sheet of paper, from its edges to the middle.
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  if (t >= 0.995) return vec4(0.0);
  vec2 size = max(umbriel_size, vec2(1.0));
  vec2 p = uv * size + umbriel_random_seed.xy * 700.0;
  float grain = noise(p / 120.0) * 0.55 + noise(p / 42.0) * 0.3 + noise(p / 15.0) * 0.15;
  vec2 rim = min(uv, 1.0 - uv) * 2.0;
  float paper = min(rim.x, rim.y) * 0.62 + grain * 0.5;    // what burns first is the least
  float fire = mix(-0.02, 1.02, t * (0.55 + 0.45 * t));
  float d = paper - fire;
  if (d < -0.012) return vec4(0.0);
  vec4 win = umbriel_sample(uv);
  float char_ = 1.0 - smoothstep(0.03, 0.13, d);
  float ember = 1.0 - smoothstep(0.008, 0.045, d);
  float hot = 1.0 - smoothstep(0.0, 0.016, d);
  vec3 col = mix(win.rgb, win.rgb * vec3(0.16, 0.09, 0.08), char_);
  col = mix(col, vec3(0.80, 0.25, 0.07) * win.a, ember * (0.65 + 0.35 * noise(p / 9.0)));
  col = mix(col, vec3(1.0, 0.82, 0.48) * win.a, hot);
  float a = smoothstep(-0.012, 0.0, d);
  return vec4(col, win.a) * a;
}

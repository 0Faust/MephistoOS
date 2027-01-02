// Mephisto, a window opens: a crack of lava runs across, then parts, the window lies behind it.
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 lava(float heat) {   // 0 dark ember .. 1 white-hot
  return heat < 0.5 ? mix(vec3(0.34, 0.05, 0.02), vec3(0.92, 0.32, 0.08), heat * 2.0) : mix(vec3(0.92, 0.32, 0.08), vec3(1.0, 0.88, 0.56), heat * 2.0 - 1.0);
}

vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  if (t >= 0.995) return umbriel_sample(uv);
  vec2 size = max(umbriel_size, vec2(1.0));
  vec2 q = (uv - 0.5) * size;
  vec2 dir = normalize(vec2(size.x, -size.y * 0.55));
  float along = dot(q, dir);
  float seed = umbriel_random_seed.x * 91.0;
  float jag = (noise(vec2(along / 46.0 + seed, 1.0)) - 0.5) * 62.0 + (noise(vec2(along / 13.0 + seed, 7.0)) - 0.5) * 18.0;
  float off = abs(dot(q, vec2(-dir.y, dir.x)) + jag);
  float reach = dot(size * 0.5, abs(dir)) + 2.0;
  float span = dot(size * 0.5, abs(dir.yx)) + 46.0;

  float run = clamp(t / 0.3, 0.0, 1.0);
  run = 1.0 - (1.0 - run) * (1.0 - run);
  float open = clamp((t - 0.2) / 0.72, 0.0, 1.0);
  open = open * open * (3.0 - 2.0 * open);
  float half_width = open * span;
  // the crack is thinner towards its ends
  float tip = clamp((run * reach - abs(along)) / 90.0, 0.0, 1.0);
  float gap = half_width + 2.5 * tip * (1.0 - open);

  vec4 win = umbriel_sample(uv);
  float d = off - gap;                         // < 0 inside the crack
  if (tip <= 0.0 && open <= 0.0) return vec4(0.0);
  float glow = (1.0 - open * open) * tip;
  if (d > 0.0) {
    float a = exp(-d / 7.0) * glow * win.a;
    return vec4(lava(0.25 + 0.6 * exp(-d / 3.0)) * a, a);
  }
  float rim = exp(d / 9.0) * (1.0 - open);     // the hot edge
  float cool = exp(d / 60.0) * (1.0 - open) * 0.5;
  vec3 col = mix(win.rgb, lava(0.3) * win.a, cool);
  col = mix(col, lava(clamp(0.45 + 0.6 * exp(d / 4.0), 0.0, 1.0)) * win.a, clamp(rim * 1.3, 0.0, 1.0));
  return vec4(col, win.a);
}

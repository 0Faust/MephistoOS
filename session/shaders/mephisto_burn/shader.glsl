// Mephisto, the desks change: the old one is a sheet the fire eats through along the switch,
// with a charred edge and sparks over what it leaves behind.
uniform vec2 umbriel_workspace_axis;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  float e = t * t * (3.0 - 2.0 * t);
  float along = dot(uv, abs(umbriel_workspace_axis));
  if (umbriel_workspace_axis.x + umbriel_workspace_axis.y > 0.0) along = 1.0 - along;
  float front = mix(-0.34, 1.2, e);
  if (along > front + 0.34) return umbriel_sample(uv);
  if (along < front - 0.34) return umbriel_sample_incoming(uv);

  vec2 size = max(umbriel_size, vec2(1.0));
  vec2 p = uv * size + umbriel_random_seed.xy * 900.0;
  float grain = noise(p / 210.0) * 0.6 + noise(p / 70.0) * 0.27 + noise(p / 20.0) * 0.13;
  float d = along - front + (grain - 0.5) * 0.36;
  if (d <= 0.0) {
    vec4 fresh = umbriel_sample_incoming(uv);
    vec3 col = fresh.rgb + vec3(0.85, 0.30, 0.08) * exp(d / 0.022) * 0.55;    // the fire's light
    vec2 cell = floor((p - umbriel_workspace_axis * t * 260.0) / 3.0);
    float spark = step(0.9965, hash(cell)) * smoothstep(-0.2, -0.01, d);
    return vec4(mix(col, vec3(1.0, 0.70, 0.32), spark), 1.0);
  }
  vec4 old = umbriel_sample(uv);
  float burnt = 1.0 - smoothstep(0.02, 0.09, d);
  float ember = 1.0 - smoothstep(0.004, 0.024, d);
  float hot = 1.0 - smoothstep(0.0, 0.008, d);
  vec3 col = mix(old.rgb, old.rgb * vec3(0.13, 0.07, 0.06), burnt);
  col = mix(col, vec3(0.84, 0.27, 0.07), ember * (0.6 + 0.4 * noise(p / 11.0)));
  col = mix(col, vec3(1.0, 0.85, 0.52), hot);
  return vec4(col, 1.0);
}

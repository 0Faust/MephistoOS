// Serpantinum, a serpent crosses the screen along the switch: ahead of it the old desk, behind
// it the new one.
uniform vec2 umbriel_workspace_axis;

vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  float e = t < 0.5 ? 2.0 * t * t : 1.0 - 2.0 * (1.0 - t) * (1.0 - t);
  vec2 size = max(umbriel_size, vec2(1.0));
  vec2 axis = abs(umbriel_workspace_axis);
  float span = dot(size, axis);
  float s = dot(uv * size, axis);
  if (umbriel_workspace_axis.x + umbriel_workspace_axis.y > 0.0) s = span - s;
  float r = dot(uv * size, axis.yx);

  const float BODY = 54.0;
  const float WAVE = 62.0;
  const float SHADE = 46.0;
  float mid = mix(-BODY - WAVE - SHADE, span + BODY + WAVE + SHADE, e);
  float far_ = s - mid;
  if (far_ > BODY + WAVE + SHADE) return umbriel_sample(uv);
  if (far_ < -BODY - WAVE - SHADE) return umbriel_sample_incoming(uv);

  float bend = r / 150.0 + t * 5.0;
  float slope = WAVE / 150.0 * cos(bend);
  float d = (far_ - WAVE * sin(bend)) / sqrt(1.0 + slope * slope);
  if (abs(d) > BODY) {
    vec4 desk = d > 0.0 ? umbriel_sample(uv) : umbriel_sample_incoming(uv);
    float fall = (abs(d) - BODY) / SHADE;
    return vec4(desk.rgb * (1.0 - 0.5 * (1.0 - clamp(fall, 0.0, 1.0)) * (1.0 - clamp(fall, 0.0, 1.0))), 1.0);
  }
  vec3 accent = umbriel_palette_count > 0 ? umbriel_palette_at(0.0).rgb : vec3(0.55, 0.78, 0.66);
  // scales wrapped round the body, staggered by half
  float across = asin(clamp(d / BODY, -1.0, 1.0)) / 1.5708;
  vec2 g = vec2(r / 30.0 + t * 3.0, across * 3.5);
  vec2 c1 = fract(g) - 0.5, c2 = fract(g + 0.5) - 0.5;
  float one = abs(c1.x) + abs(c1.y), two = abs(c2.x) + abs(c2.y);
  float scale = min(one, two);                  // 0 the middle of a scale .. 0.5 its seam
  vec2 in_scale = one < two ? c1 : c2;
  float round_ = sqrt(max(0.0, 1.0 - across * across));
  float seam = smoothstep(0.38, 0.48, scale);
  vec3 col = accent * mix(0.34, 0.62, round_) * (1.0 + 0.35 * in_scale.y + 0.2 * in_scale.x);
  float stripe = smoothstep(0.30, 0.16, abs(across)) * step(scale, 0.34);
  col = mix(col, accent, stripe * 0.55);
  col = mix(col, accent * 0.13, seam * 0.85);
  col *= mix(0.35, 1.0, round_);
  col += vec3(0.16) * pow(max(0.0, 1.0 - abs(across - 0.42) * 2.6), 3.0) * (1.0 - seam);
  float edge = 1.0 - smoothstep(0.0, 1.5, BODY - abs(d));
  return vec4(mix(col, accent * 0.08, edge), 1.0);
}

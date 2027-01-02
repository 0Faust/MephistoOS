// Relic, the desks change like an altar's pictures: forward, the old one parts in two leaves and
// swings open; back, the leaves with the other one close over it.
uniform vec2 umbriel_workspace_axis;
vec4 leafs(vec2 uv, bool incoming) { return incoming ? umbriel_sample_incoming(uv) : umbriel_sample(uv); }

vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  if (t >= 0.998) return umbriel_sample_incoming(uv);
  bool closing = umbriel_workspace_axis.x + umbriel_workspace_axis.y < 0.0;
  float e = t < 0.5 ? 4.0 * t * t * t : 1.0 - pow(2.0 - 2.0 * t, 3.0) / 2.0;
  float turn = (closing ? 1.0 - e : e) * 1.5708;
  float wide = cos(turn), deep = sin(turn);
  vec2 size = max(umbriel_size, vec2(1.0));

  float side = uv.x < 0.5 ? uv.x : 1.0 - uv.x;     // from the hinge
  float reach = 0.5 * wide;
  float k = side / max(reach, 0.0001);              // 0 hinge .. 1 free edge
  float near = 1.0 + 0.16 * deep * k;               // the free edge comes nearer
  float y = (uv.y - 0.5) / near + 0.5;
  vec3 gold = vec3(0.90, 0.70, 0.30), pale = vec3(1.0, 0.93, 0.72);
  if (k <= 1.0) {
    float x = k * 0.5;
    vec4 col = leafs(vec2(uv.x < 0.5 ? x : 1.0 - x, y), closing);
    float shade = mix(1.0, 0.34, deep) + 0.12 * deep * k;
    vec3 c = col.rgb * shade;
    float edge = (reach - side) * size.x;
    float frame = 1.0 - smoothstep(4.0, 5.5, edge);
    c = mix(c, mix(gold * 0.75, pale, 1.0 - smoothstep(0.0, 2.5, abs(edge - 2.5))), frame * smoothstep(0.0, 0.06, deep));
    return vec4(c, 1.0);
  }
  // behind the leaves: in their shadow, the candles light it as they open
  vec4 under = leafs(uv, !closing);
  float gone = (side - reach) * size.x;
  float shadow = exp(-gone / 70.0) * 0.55 * wide;
  vec3 c = under.rgb * mix(0.42, 1.0, deep) * (1.0 - shadow);
  return vec4(c + gold * 0.16 * sin(turn * 2.0) * exp(-gone / 260.0), 1.0);
}

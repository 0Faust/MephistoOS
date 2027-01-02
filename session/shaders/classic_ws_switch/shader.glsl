// Classic, the desks change through an ordered dither, as screens did in the 16-bit games: a
// wide field of cells runs along the switch, the new desk thickens behind it.
uniform vec2 umbriel_workspace_axis;

float bayer2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }

vec4 animation(vec2 uv) {
  float t = umbriel_clamped_progress;
  float e = t < 0.5 ? 2.0 * t * t : 1.0 - 2.0 * (1.0 - t) * (1.0 - t);
  vec2 size = max(umbriel_size, vec2(1.0));
  vec2 grid = floor(uv * size / 24.0);
  float along = dot(clamp((grid + 0.5) * 24.0 / size, 0.0, 1.0), abs(umbriel_workspace_axis));
  if (umbriel_workspace_axis.x + umbriel_workspace_axis.y > 0.0) along = 1.0 - along;

  const float FIELD = 0.55;
  float born = (e * (1.0 + FIELD + 0.1) - along) / FIELD - bayer4(grid);
  if (born <= 0.0) return umbriel_sample(uv);
  vec4 fresh = umbriel_sample_incoming(uv);
  if (born >= 0.16) return fresh;
  // a cell turns over: lavender, with a light corner
  vec2 in_cell = fract(uv * size / 24.0);
  vec3 lilac = mix(vec3(0.60, 0.44, 0.66), vec3(0.95, 0.86, 0.80), step(in_cell.x, 0.09) + step(in_cell.y, 0.09) * step(0.09, in_cell.x));
  return vec4(mix(lilac, fresh.rgb, born / 0.16), 1.0);
}

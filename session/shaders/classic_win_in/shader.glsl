// Classic, a window opens or closes: it comes out of coarse pixels (32, 16, 8, 4) into the sharp
// picture and goes back into them, its cells switched on and off by an ordered dither.
float bayer2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }

vec4 animation(vec2 uv) {
  bool opening = umbriel_direction > 0.0;
  float t = umbriel_clamped_progress;
  float v = opening ? t : 1.0 - t;            // how much of a window there is
  if (v >= 0.995) return umbriel_sample(uv);
  if (v <= 0.005) return vec4(0.0);

  float grow = mix(0.9, 1.0, 1.0 - pow(1.0 - v, 3.0));
  vec2 at = (uv - 0.5) / grow + 0.5;
  if (at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) return vec4(0.0);

  vec2 size = max(umbriel_size, vec2(1.0));
  float cell = v < 0.28 ? 32.0 : v < 0.48 ? 16.0 : v < 0.66 ? 8.0 : v < 0.82 ? 4.0 : 1.0;
  vec2 mid = cell > 1.0 ? min((floor(at * size / cell) + 0.5) * cell / size, vec2(0.999)) : at;
  vec4 col = umbriel_sample(mid);

  // the cells come from the middle outwards, each at its own turn of the dither
  vec2 grid = floor(at * size / 16.0);
  vec2 away = ((grid + 0.5) * 16.0 / size - 0.5) * 2.0;
  float turn = bayer4(grid) * 0.3 + min(length(away) / 1.414, 1.0) * 0.28;
  float born = v - turn;
  if (born < 0.0) return vec4(0.0);
  // a fresh cell is lavender for a moment
  float fresh = 1.0 - clamp(born / 0.12, 0.0, 1.0);
  col.rgb = mix(col.rgb, vec3(0.79, 0.62, 0.80) * col.a, 0.55 * fresh);
  return col;
}

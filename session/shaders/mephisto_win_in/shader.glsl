// MephistoOS window open animation: forged from fire (expanding jagged pixel ember rim).
float m_hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec4 animation(vec2 uv) {
  float p = umbriel_clamped_progress;
  // Subtle crisp scale-in (0.94 -> 1.0)
  float sc = mix(0.94, 1.0, p);
  vec2 suv = (uv - 0.5) / sc + 0.5;
  if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
    return vec4(0.0);
  }

  vec2 sz = max(umbriel_size, vec2(1.0));
  float px = 4.0;
  vec2 cell = floor(suv * sz / px);
  vec2 puv = (cell * px + 0.5 * px) / sz;

  // Radial box-distance from center (0 at center, 1 at edges)
  vec2 d2 = abs(puv - 0.5) * 2.0;
  float r = max(d2.x, d2.y);

  float seed = umbriel_random_seed.x * 13.7 + umbriel_random_seed.y * 7.3;
  float ang = atan(puv.y - 0.5, puv.x - 0.5);
  float jag = 0.045 * sin(ang * 7.0 + seed + p * 4.0)
            + 0.025 * cos(ang * 15.0 - seed * 1.4 - p * 6.0);

  // Expanding reveal front from 0.0 -> 1.15
  float front = mix(-0.05, 1.15, p) + jag;
  float dist = r - front; // < 0: revealed window, >= 0: not yet forged

  vec3 baseFlame = vec3(0.83, 0.36, 0.16);
  if (umbriel_palette_count > 0) {
    vec3 pal = umbriel_palette_at(0.0).rgb;
    float mx = max(pal.r, max(pal.g, pal.b));
    float mn = min(pal.r, min(pal.g, pal.b));
    if ((mx - mn) > 0.10) {
      baseFlame = mix(pal, baseFlame, 0.20);
    }
  }
  vec3 darkEmber = baseFlame * 0.42;
  vec3 hiFlame = clamp(mix(baseFlame, vec3(1.0, 0.88, 0.58), 0.50), 0.0, 1.0);

  if (dist > 0.05) {
    return vec4(0.0);
  }

  vec4 winCol = umbriel_sample(suv);
  if (winCol.a < 0.01) {
    return vec4(0.0);
  }

  // Thin crisp glowing forging rim right along the expanding edge
  float spark = m_hash(cell + floor(p * 20.0));
  if (dist > 0.0) {
    float a = winCol.a * (1.0 - dist / 0.05);
    vec3 fc = (dist < 0.022 && spark > 0.65) ? hiFlame : baseFlame;
    return vec4(fc * a, a);
  }
  if (dist > -0.022) {
    float t = 1.0 - (-dist / 0.022);
    vec3 rim = mix(winCol.rgb, darkEmber, 0.55 * t);
    return vec4(rim, winCol.a);
  }

  return winCol;
}

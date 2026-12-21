// MephistoOS window open animation: silky 144Hz fire-forged reveal with early-out fast path.
vec4 animation(vec2 uv) {
  float p = umbriel_clamped_progress;
  // Gentle crisp scale-in (0.95 -> 1.0)
  float sc = mix(0.95, 1.0, p);
  vec2 suv = (uv - 0.5) / sc + 0.5;
  if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
    return vec4(0.0);
  }

  // Continuous sub-pixel radial box-distance (0 at center, 1 at edges)
  vec2 d2 = abs(suv - 0.5) * 2.0;
  float r = max(d2.x, d2.y);
  float sweep = mix(-0.04, 1.14, p);

  // Fast-path early-out: skip trig & palette outside the active forging rim
  if (r > sweep + 0.12) {
    return vec4(0.0);
  }
  if (r < sweep - 0.10) {
    return umbriel_sample(suv);
  }

  vec4 winCol = umbriel_sample(suv);
  if (winCol.a < 0.01) {
    return vec4(0.0);
  }

  float seed = umbriel_random_seed.x * 13.7 + umbriel_random_seed.y * 7.3;
  float ang = atan(suv.y - 0.5, suv.x - 0.5);
  float jag = 0.036 * sin(ang * 7.0 + seed + p * 3.6)
            + 0.018 * cos(ang * 15.0 - seed * 1.4 - p * 5.2);
  float dist = r - (sweep + jag);

  if (dist > 0.055) {
    return vec4(0.0);
  }
  if (dist < -0.035) {
    return winCol;
  }

  // Theme-adapted forging ember palette
  vec3 baseFlame = vec3(0.83, 0.36, 0.16);
  if (umbriel_palette_count > 0) {
    vec3 pal = umbriel_palette_at(0.0).rgb;
    float mx = max(pal.r, max(pal.g, pal.b));
    float mn = min(pal.r, min(pal.g, pal.b));
    if ((mx - mn) > 0.10) {
      baseFlame = mix(pal, baseFlame, 0.22);
    }
  }
  vec3 darkEmber = baseFlame * 0.44;
  vec3 hiFlame = clamp(mix(baseFlame, vec3(1.0, 0.88, 0.58), 0.55), 0.0, 1.0);
  float flicker = 0.5 + 0.5 * sin(ang * 19.0 + p * 20.0 + seed);

  if (dist > 0.0) {
    float a = winCol.a * (1.0 - smoothstep(0.0, 0.052, dist));
    float hot = 1.0 - smoothstep(0.0, 0.024, dist);
    vec3 fc = mix(baseFlame, hiFlame, hot * (0.55 + 0.45 * flicker));
    return vec4(fc * a, a);
  }

  float innerRim = 1.0 - smoothstep(0.0, 0.032, -dist);
  vec3 rim = mix(winCol.rgb, mix(darkEmber, baseFlame, 0.4 * flicker), 0.52 * innerRim);
  return vec4(rim, winCol.a);
}

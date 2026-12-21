// MephistoOS window close animation: butter-smooth 144Hz scale-down & soft upward ember dissolve.
vec4 animation(vec2 uv) {
  float p = umbriel_clamped_progress;

  // Gentle symmetric scale-down (1.0 -> 0.96, matching mephisto_win_in)
  float sc = mix(1.0, 0.96, p);
  vec2 suv = (uv - 0.5) / sc + 0.5;
  if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
    return vec4(0.0);
  }

  float sweep = mix(1.06, -0.08, p);

  // Fast-path early-out: skip trig & palette outside active dissolve band
  if (suv.y > sweep + 0.14) {
    return vec4(0.0);
  }
  if (suv.y < sweep - 0.11) {
    float tailFade = 1.0 - smoothstep(0.78, 1.0, p);
    vec4 intact = umbriel_sample(suv);
    return vec4(intact.rgb * tailFade, intact.a * tailFade);
  }

  vec4 winCol = umbriel_sample(suv);
  if (winCol.a < 0.01) {
    return vec4(0.0);
  }

  float seed = umbriel_random_seed.x * 19.1 + umbriel_random_seed.y * 11.3;
  // Smooth continuous wave in normalized UV space (zero pixel-snapping or hash flicker)
  float jag = 0.026 * sin(suv.x * 10.0 + seed + p * 3.0)
            + 0.014 * cos(suv.x * 23.0 - seed * 1.6 - p * 4.5);

  float dist = (sweep + jag) - suv.y; // > 0: intact above, <= 0: dissolving below
  float tailFade = 1.0 - smoothstep(0.78, 1.0, p);

  if (dist > 0.05) {
    return vec4(winCol.rgb * tailFade, winCol.a * tailFade);
  }

  vec3 baseFlame = vec3(0.83, 0.36, 0.16);
  if (umbriel_palette_count > 0) {
    vec3 pal = umbriel_palette_at(0.0).rgb;
    float mx = max(pal.r, max(pal.g, pal.b));
    float mn = min(pal.r, min(pal.g, pal.b));
    if ((mx - mn) > 0.10) {
      baseFlame = mix(pal, baseFlame, 0.22);
    }
  }
  vec3 charCol = vec3(0.04, 0.03, 0.035);
  vec3 darkEmber = baseFlame * 0.42;
  vec3 hiFlame = clamp(mix(baseFlame, vec3(1.0, 0.88, 0.58), 0.55), 0.0, 1.0);
  float shimmer = 0.5 + 0.5 * sin(suv.x * 32.0 + p * 14.0 + seed);

  if (dist <= 0.0) {
    // Soft continuous glowing ember tail fading smoothly into transparency
    float trail = -dist;
    float glow = (1.0 - smoothstep(0.0, 0.065, trail)) * winCol.a * tailFade;
    vec3 fc = mix(baseFlame, hiFlame, (1.0 - smoothstep(0.0, 0.025, trail)) * (0.5 + 0.5 * shimmer));
    return vec4(fc * glow, glow);
  }

  float charMask = 1.0 - smoothstep(0.022, 0.046, dist);
  float emberMask = 1.0 - smoothstep(0.012, 0.028, dist);
  float flameMask = 1.0 - smoothstep(0.0, 0.015, dist);

  vec3 col = mix(winCol.rgb, charCol * winCol.a, 0.72 * charMask);
  col = mix(col, darkEmber * winCol.a, emberMask);
  col = mix(col, mix(baseFlame, hiFlame, 0.45 + 0.40 * shimmer) * winCol.a, flameMask);
  return vec4(col * tailFade, winCol.a * tailFade);
}

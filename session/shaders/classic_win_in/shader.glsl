// MephistoOS Classic Hi-Bit window open: 144Hz 10px pixel-mosaic assembly with warm brass/accent glint.
float c_hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec4 animation(vec2 uv) {
  float p = umbriel_clamped_progress;

  // Subtle crisp scale-in (0.96 -> 1.0)
  float sc = mix(0.96, 1.0, p);
  vec2 suv = (uv - 0.5) / sc + 0.5;
  if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
    return vec4(0.0);
  }

  // Fast-path once fully assembled
  if (p > 0.985) {
    return umbriel_sample(suv);
  }

  vec2 sz = max(umbriel_size, vec2(1.0));
  float tilePx = 10.0;
  vec2 tileIdx = floor(suv * sz / tilePx);
  vec2 tileCenterUv = clamp((tileIdx + 0.5) * tilePx / sz, vec2(0.001), vec2(0.999));

  // Center-outward radial wave + organic per-tile jitter
  float seed = floor(umbriel_random_seed.x * 97.0) + floor(umbriel_random_seed.y * 53.0) * 0.13;
  float rad = length((tileCenterUv - 0.5) * 1.414);
  float rnd = c_hash(tileIdx + seed);
  float threshold = clamp(rad * 0.42 + rnd * 0.36, 0.0, 0.76);

  // Per-tile local reveal progress (0 -> 1 over 0.24 window)
  float tileP = clamp((p - threshold) / 0.24, 0.0, 1.0);
  if (tileP <= 0.001) {
    return vec4(0.0);
  }
  if (tileP >= 0.999) {
    return umbriel_sample(suv);
  }

  vec4 winCol = umbriel_sample(suv);
  if (winCol.a < 0.01) {
    return vec4(0.0);
  }

  // Blend from blocky mosaic tile sample into sharp pixel content
  vec4 blockCol = umbriel_sample(tileCenterUv);
  vec3 baseRgb = mix(blockCol.rgb, winCol.rgb, smoothstep(0.25, 0.95, tileP));

  // Warm antique-brass / wallpaper-adaptive accent glint as each tile snaps in
  vec3 brass = vec3(0.94, 0.77, 0.38);
  vec3 ivory = vec3(1.0, 0.95, 0.82);
  vec3 accent = brass;
  if (umbriel_palette_count > 0) {
    vec3 pal = umbriel_palette_at(0.0).rgb;
    float mx = max(pal.r, max(pal.g, pal.b));
    float mn = min(pal.r, min(pal.g, pal.b));
    if ((mx - mn) > 0.08) {
      accent = mix(pal, brass, 0.40);
    }
  }

  // Subtle 1px inner pixel highlight on forming tiles
  vec2 localPx = mod(suv * sz, tilePx);
  float isRim = step(localPx.x, 1.2) + step(localPx.y, 1.2);
  float rim = clamp(isRim, 0.0, 1.0);

  float pop = smoothstep(0.0, 0.45, tileP);
  float flash = sin(tileP * 3.14159) * 0.42;
  vec3 col = mix(baseRgb, mix(accent, ivory, 0.35 + 0.45 * rim) * winCol.a, flash);

  float a = winCol.a * pop;
  return vec4(col * pop, a);
}

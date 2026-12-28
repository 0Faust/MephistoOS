// MephistoOS Classic Hi-Bit window close: 144Hz 10px pixel-mosaic dissolve with warm brass/amethyst glint.
float c_hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec4 animation(vec2 uv) {
  float p = umbriel_clamped_progress;

  // Subtle symmetric scale-down (1.0 -> 0.96)
  float sc = mix(1.0, 0.96, p);
  vec2 suv = (uv - 0.5) / sc + 0.5;
  if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
    return vec4(0.0);
  }

  vec2 sz = max(umbriel_size, vec2(1.0));
  float tilePx = 10.0;
  vec2 tileIdx = floor(suv * sz / tilePx);
  vec2 tileCenterUv = clamp((tileIdx + 0.5) * tilePx / sz, vec2(0.001), vec2(0.999));

  // Outer-inward radial wave + organic per-tile jitter
  float seed = floor(umbriel_random_seed.x * 89.0) + floor(umbriel_random_seed.y * 61.0) * 0.17;
  float rad = 1.0 - clamp(length((tileCenterUv - 0.5) * 1.414), 0.0, 1.0);
  float rnd = c_hash(tileIdx + seed);
  float threshold = clamp(rad * 0.40 + rnd * 0.36, 0.0, 0.76);

  // Per-tile dissolve progress (0 = intact, 1 = gone)
  float tileD = clamp((p - threshold) / 0.24, 0.0, 1.0);
  if (tileD >= 0.999) {
    return vec4(0.0);
  }
  if (tileD <= 0.001) {
    return umbriel_sample(suv);
  }

  vec4 winCol = umbriel_sample(suv);
  if (winCol.a < 0.01) {
    return vec4(0.0);
  }

  // Transition cleanly from sharp pixels into warm mosaic block before fading out
  vec4 blockCol = umbriel_sample(tileCenterUv);
  vec3 baseRgb = mix(winCol.rgb, blockCol.rgb, smoothstep(0.05, 0.75, tileD));

  vec3 brass = vec3(0.94, 0.77, 0.38);
  vec3 amethyst = vec3(0.72, 0.62, 0.84);
  vec3 accent = brass;
  if (umbriel_palette_count > 0) {
    vec3 pal = umbriel_palette_at(0.0).rgb;
    float mx = max(pal.r, max(pal.g, pal.b));
    float mn = min(pal.r, min(pal.g, pal.b));
    if ((mx - mn) > 0.08) {
      accent = mix(pal, brass, 0.36);
    }
  }

  float keep = 1.0 - smoothstep(0.35, 1.0, tileD);
  float flash = sin(tileD * 3.14159) * 0.48;
  vec3 glintCol = mix(accent, amethyst, 0.35 * rnd);
  vec3 col = mix(baseRgb, glintCol * winCol.a, flash);

  float a = winCol.a * keep;
  return vec4(col * keep, a);
}

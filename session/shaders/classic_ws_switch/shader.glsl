// MephistoOS Classic Hi-Bit workspace switch: 144Hz directional 16px pixel-mosaic tile wave
// with warm antique-brass / amethyst glint & twinkling stardust (matches Pixel Mosaic window animations).
uniform vec2 umbriel_workspace_axis;

float c_hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec4 animation(vec2 uv) {
  float p = umbriel_clamped_progress;

  // Directional travel axis from Umbriel
  vec2 dir = umbriel_workspace_axis;
  if (abs(dir.x) + abs(dir.y) < 0.001) {
    dir = vec2(1.0, 0.0);
  }
  vec2 axis = abs(dir);
  vec2 perp = vec2(axis.y, axis.x);
  float signDir = (dir.x + dir.y >= 0.0) ? 1.0 : -1.0;

  float coord = dot(uv, axis);
  if (signDir < 0.0) {
    coord = 1.0 - coord;
  }

  float sweep = mix(-0.14, 1.18, p);

  // Fast-path early-out: ~78% of pixels skip tile math for locked 144Hz
  if (coord < sweep - 0.22) {
    return umbriel_sample_incoming(uv);
  }
  if (coord > sweep + 0.14) {
    return umbriel_sample(uv);
  }

  vec2 sz = max(umbriel_size, vec2(1.0));
  float tilePx = 16.0;
  vec2 tileIdx = floor(uv * sz / tilePx);
  vec2 tileCenterUv = clamp((tileIdx + 0.5) * tilePx / sz, vec2(0.001), vec2(0.999));

  // Per-tile directional position + subtle diagonal slant & organic pixel jitter
  float tileCoord = dot(tileCenterUv, axis);
  if (signDir < 0.0) {
    tileCoord = 1.0 - tileCoord;
  }
  float slant = (dot(tileCenterUv, perp) - 0.5) * 0.08;
  float seed = floor(umbriel_random_seed.x * 73.0) + floor(umbriel_random_seed.y * 41.0) * 0.19;
  float rnd = c_hash(tileIdx + seed);

  // Local tile flip progress: 0.0 = old desk, 0.5 = warm mosaic flip midpoint, 1.0 = new desk
  float tilePos = tileCoord + slant + (rnd - 0.5) * 0.10;
  float tileP = clamp((sweep - tilePos) / 0.16, 0.0, 1.0);

  if (tileP <= 0.001) {
    return umbriel_sample(uv);
  }
  if (tileP >= 0.999) {
    return umbriel_sample_incoming(uv);
  }

  // Theme-adapted antique-brass + dusty-amethyst + wallpaper accent palette
  vec3 brass = vec3(0.94, 0.77, 0.38);
  vec3 ivory = vec3(1.0, 0.96, 0.85);
  vec3 amethyst = vec3(0.72, 0.62, 0.84);
  vec3 accent = brass;
  if (umbriel_palette_count > 0) {
    vec3 pal = umbriel_palette_at(0.0).rgb;
    float mx = max(pal.r, max(pal.g, pal.b));
    float mn = min(pal.r, min(pal.g, pal.b));
    if ((mx - mn) > 0.08) {
      accent = mix(pal, brass, 0.42);
    }
  }

  // Crisp 1px top-left inner highlight on flipping pixel tiles
  vec2 localPx = mod(uv * sz, tilePx);
  float rim = clamp(step(localPx.x, 1.2) + step(localPx.y, 1.2), 0.0, 1.0);
  float flash = sin(tileP * 3.14159265);

  if (tileP < 0.5) {
    // Outgoing tile pixelizes softly and catches a warm brass/amethyst sheen before flipping
    float tOut = tileP * 2.0; // 0 -> 1
    vec4 sharpOld = umbriel_sample(uv);
    vec4 blockOld = umbriel_sample(tileCenterUv);
    vec3 baseRgb = mix(sharpOld.rgb, blockOld.rgb, smoothstep(0.15, 0.95, tOut));
    vec3 glint = mix(accent, amethyst, 0.35 * rnd);
    vec3 col = mix(baseRgb, mix(glint, ivory, 0.35 * rim), flash * 0.42);
    return vec4(col, sharpOld.a);
  }

  // Incoming tile snaps from warm mosaic block into razor-sharp pixels
  float tIn = (tileP - 0.5) * 2.0; // 0 -> 1
  vec4 sharpNew = umbriel_sample_incoming(uv);
  vec4 blockNew = umbriel_sample_incoming(tileCenterUv);
  vec3 baseRgb = mix(blockNew.rgb, sharpNew.rgb, smoothstep(0.05, 0.85, tIn));
  vec3 glint = mix(accent, ivory, 0.30 + 0.45 * rim);
  vec3 col = mix(baseRgb, glint, flash * 0.38);
  return vec4(col, sharpNew.a);
}

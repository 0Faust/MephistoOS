// MephistoOS UmbrielFX workspace transition: silky 144Hz burning contract with early-out fast path.
uniform vec2 umbriel_workspace_axis;

float m_hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec4 animation(vec2 uv) {
  vec2 axis = abs(umbriel_workspace_axis);
  if (axis.x + axis.y < 0.001) {
    axis = vec2(1.0, 0.0);
  }
  vec2 perp = vec2(axis.y, axis.x);

  // Continuous sub-pixel coordinate for butter-smooth 144Hz sweep (zero 4px stair-stepping)
  float coord = dot(uv, axis);
  if (umbriel_workspace_axis.x + umbriel_workspace_axis.y < 0.0) {
    coord = 1.0 - coord;
  }

  float p = umbriel_clamped_progress;
  float sweep = -0.07 + p * 1.14;

  // Fast-path early-out: ~80% of screen pixels skip all trig, hash, and palette ALU
  if (coord < sweep - 0.17) {
    return umbriel_sample_incoming(uv);
  }
  if (coord > sweep + 0.095) {
    return umbriel_sample(uv);
  }

  vec2 sz = max(umbriel_size, vec2(1.0));
  float along = dot(uv * sz, perp) * 0.25;
  float seed = umbriel_random_seed.x * 17.3 + umbriel_random_seed.y * 9.1;

  // Smooth multi-frequency organic burning edge
  float jag = (
    0.026 * sin(along * 0.11 + seed + p * 2.8) +
    0.014 * cos(along * 0.27 - seed * 1.7 - p * 4.2) +
    0.007 * sin(along * 0.59 + seed * 0.5 + p * 5.6)
  );
  float dist = coord - (sweep + jag);

  // Theme-adapted ember palette (evaluated only inside the active fire band)
  vec3 baseFlame = vec3(0.86, 0.36, 0.15);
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
  vec3 midFlame = clamp(baseFlame * 1.08, 0.0, 1.0);
  vec3 hiFlame = clamp(mix(baseFlame, vec3(1.0, 0.88, 0.58), 0.55), 0.0, 1.0);
  vec3 tipFlame = clamp(mix(baseFlame, vec3(1.0, 0.96, 0.84), 0.80), 0.0, 1.0);
  vec3 ashCol = vec3(0.22, 0.19, 0.19);

  if (dist < 0.0) {
    vec4 newCol = umbriel_sample_incoming(uv);
    float trail = -dist;
    // Soft warm glow bleeding slightly onto the newly revealed workspace
    float afterglow = exp(-trail * 72.0) * 0.45;
    vec3 col = mix(newCol.rgb, midFlame, afterglow);

    // Smoothly drifting 2px embers & ash behind the fire front (no choppy floor(p*18) snapping)
    if (trail > 0.004 && trail < 0.12) {
      vec2 driftUv = uv * sz - umbriel_workspace_axis * (p * 42.0);
      vec2 pcell = floor(driftUv * 0.5);
      float rnd = m_hash(pcell + floor(seed * 10.0));
      float fade = 1.0 - smoothstep(0.015, 0.12, trail);
      if (rnd > 0.993) {
        col = mix(col, hiFlame, 0.92 * fade);
      } else if (rnd > 0.987) {
        col = mix(col, midFlame, 0.80 * fade);
      } else if (rnd > 0.979) {
        col = mix(col, ashCol, 0.60 * fade);
      }
    }
    return vec4(col, newCol.a);
  }

  vec4 oldCol = umbriel_sample(uv);
  if (dist > 0.045) {
    return oldCol;
  }

  // Smoothly blended char -> dark ember -> mid flame -> hot tip (zero harsh stair-step flicker)
  float charMask = 1.0 - smoothstep(0.022, 0.042, dist);
  float emberMask = 1.0 - smoothstep(0.014, 0.028, dist);
  float flameMask = 1.0 - smoothstep(0.006, 0.017, dist);
  float coreMask = 1.0 - smoothstep(0.0, 0.008, dist);

  float flicker = 0.5 + 0.5 * sin(along * 1.4 + p * 22.0 + seed);
  vec3 col = mix(oldCol.rgb, charCol, 0.78 * charMask);
  col = mix(col, darkEmber, emberMask);
  col = mix(col, mix(midFlame, hiFlame, 0.45 + 0.35 * flicker), flameMask);
  col = mix(col, tipFlame, coreMask * (0.65 + 0.35 * flicker));

  return vec4(col, oldCol.a);
}

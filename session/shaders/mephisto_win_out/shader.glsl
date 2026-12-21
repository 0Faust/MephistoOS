// MephistoOS window close animation: silky 144Hz upward burn into embers & ash with early-out.
float m_hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec4 animation(vec2 uv) {
  float p = umbriel_clamped_progress;
  float sweep = mix(1.07, -0.09, p);

  // Fast-path early-out: skip texture/trig/hash outside active burn & ember trail
  if (uv.y > sweep + 0.24) {
    return vec4(0.0);
  }
  if (uv.y < sweep - 0.12) {
    return umbriel_sample(uv);
  }

  vec2 sz = max(umbriel_size, vec2(1.0));
  float along = uv.x * sz.x * 0.25;
  float seed = umbriel_random_seed.x * 19.1 + umbriel_random_seed.y * 11.3;
  float jag = 0.034 * sin(along * 0.13 + seed + p * 3.2)
            + 0.018 * cos(along * 0.31 - seed * 1.6 - p * 4.8)
            + 0.008 * sin(along * 0.67 + p * 6.4);

  float dist = (sweep + jag) - uv.y; // > 0: intact above front, <= 0: burned below front

  vec4 winCol = umbriel_sample(uv);
  if (winCol.a < 0.01) {
    return vec4(0.0);
  }
  if (dist > 0.05) {
    return winCol;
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
  vec3 ashCol = vec3(0.22, 0.19, 0.19);

  if (dist <= 0.0) {
    float trail = -dist;
    if (trail > 0.006 && trail < 0.18) {
      // Smoothly drifting upward 2px embers & ash (no choppy floor(p*22) snapping)
      vec2 driftUv = uv * sz + vec2(0.0, p * 46.0);
      vec2 pcell = floor(driftUv * 0.5);
      float rnd = m_hash(pcell + floor(seed * 10.0));
      float fade = (1.0 - smoothstep(0.015, 0.18, trail)) * winCol.a;
      if (rnd > 0.991) {
        return vec4(hiFlame * fade, fade);
      }
      if (rnd > 0.984) {
        return vec4(baseFlame * fade, fade);
      }
      if (rnd > 0.975) {
        float a = 0.65 * fade;
        return vec4(ashCol * a, a);
      }
    }
    return vec4(0.0);
  }

  // Smooth char -> dark ember -> bright flame rim
  float charMask = 1.0 - smoothstep(0.024, 0.048, dist);
  float emberMask = 1.0 - smoothstep(0.014, 0.030, dist);
  float flameMask = 1.0 - smoothstep(0.0, 0.016, dist);
  float flicker = 0.5 + 0.5 * sin(along * 1.3 + p * 22.0 + seed);

  vec3 col = mix(winCol.rgb, charCol * winCol.a, 0.76 * charMask);
  col = mix(col, darkEmber * winCol.a, emberMask);
  col = mix(col, mix(baseFlame, hiFlame, 0.45 + 0.45 * flicker) * winCol.a, flameMask);
  return vec4(col, winCol.a);
}

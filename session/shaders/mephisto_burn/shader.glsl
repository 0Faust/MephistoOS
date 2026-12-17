uniform vec2 umbriel_workspace_axis;

float m_hash(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec4 animation(vec2 uv) {
  // Snap coordinates to crisp 4px pixel-art grid so the burning edge, embers & ash stay sharp
  vec2 sz = max(umbriel_size, vec2(1.0));
  float px = 4.0;
  vec2 cell = floor(uv * sz / px);
  vec2 puv = (cell * px + 0.5 * px) / sz;

  vec2 axis = abs(umbriel_workspace_axis);
  if (axis.x + axis.y < 0.001) {
    axis = vec2(1.0, 0.0);
  }
  vec2 perp = vec2(axis.y, axis.x);

  float coord = dot(puv, axis);
  if (umbriel_workspace_axis.x + umbriel_workspace_axis.y < 0.0) {
    coord = 1.0 - coord;
  }
  float along = dot(cell, perp);

  // Subtle multi-frequency jagged front (burning contract edge)
  float p = umbriel_clamped_progress;
  float seed = umbriel_random_seed.x * 17.3 + umbriel_random_seed.y * 9.1;
  float jag = (
    0.032 * sin(along * 0.11 + seed + p * 3.0) +
    0.018 * cos(along * 0.29 - seed * 1.7 - p * 5.0) +
    0.010 * sin(along * 0.67 + seed * 0.5 + p * 7.0)
  );

  // Sweep front cleanly from -0.08 to 1.08 so start & end frames are spotless
  float front = -0.08 + p * 1.16 + jag;
  float dist = coord - front; // < 0: revealed incoming desk, >= 0: burning outgoing desk

  // Flame color adapted to wallpaper palette (fallback to noble warm ember on grey/unset palette)
  vec3 baseFlame = vec3(0.86, 0.36, 0.15);
  if (umbriel_palette_count > 0) {
    vec3 pal = umbriel_palette_at(0.0).rgb;
    float mx = max(pal.r, max(pal.g, pal.b));
    float mn = min(pal.r, min(pal.g, pal.b));
    if ((mx - mn) > 0.10) {
      baseFlame = mix(pal, baseFlame, 0.18);
    }
  }
  vec3 charCol = vec3(0.05, 0.035, 0.04);
  vec3 darkEmber = baseFlame * 0.38;
  vec3 midFlame = clamp(baseFlame * 1.05, 0.0, 1.0);
  vec3 hiFlame = clamp(mix(baseFlame, vec3(1.0, 0.88, 0.58), 0.52), 0.0, 1.0);
  vec3 tipFlame = clamp(mix(baseFlame, vec3(1.0, 0.96, 0.82), 0.78), 0.0, 1.0);
  vec3 ashCol = vec3(0.24, 0.20, 0.20);

  if (dist < 0.0) {
    vec4 newCol = umbriel_sample_incoming(uv);
    // Behind the fire front: revealed incoming desk + sparse drifting pixel embers & ash
    float trail = -dist;
    if (trail > 0.006 && trail < 0.14) {
      // Shift particle grid slowly backward behind the front
      vec2 pcell = floor(cell - umbriel_workspace_axis * floor(p * 18.0));
      float rnd = m_hash(pcell + floor(seed * 10.0));
      float fade = 1.0 - smoothstep(0.02, 0.14, trail);
      if (rnd > 0.992 && fade > 0.2) {
        return vec4(hiFlame, 1.0);
      } else if (rnd > 0.986 && fade > 0.25) {
        return vec4(midFlame, 1.0);
      } else if (rnd > 0.978 && fade > 0.3) {
        return vec4(mix(newCol.rgb, ashCol, 0.75 * fade), 1.0);
      }
    }
    return newCol;
  }

  vec4 oldCol = umbriel_sample(uv);

  // Crisp narrow burning rim (no blinding flashes: bright tips only on sparse pixels)
  float spark = m_hash(cell + floor(p * 24.0));
  if (dist < 0.008) {
    vec3 fc = spark > 0.78 ? tipFlame : hiFlame;
    return vec4(fc, 1.0);
  }
  if (dist < 0.017) {
    vec3 fc = spark > 0.72 ? hiFlame : midFlame;
    return vec4(fc, 1.0);
  }
  if (dist < 0.026) {
    return vec4(darkEmber, 1.0);
  }
  if (dist < 0.036) {
    return vec4(mix(oldCol.rgb, charCol, 0.72), oldCol.a);
  }

  return oldCol;
}

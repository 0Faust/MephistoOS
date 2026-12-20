// MephistoOS UmbrielFX screen shader: subtle retro CRT scanlines + warm edge vignette (100% GPU).
vec4 screen(vec2 uv) {
  vec4 c = umbriel_sample(uv);
  vec2 sz = max(umbriel_size, vec2(1.0));
  float scan = 0.96 + 0.04 * sin(uv.y * sz.y * 3.14159265);
  vec2 p = uv - 0.5;
  float vig = 1.0 - 0.24 * smoothstep(0.38, 0.88, length(p) * 1.15);
  return vec4(c.rgb * scan * vig, c.a);
}

// MephistoOS UmbrielFX screen shader: subtle cinema contrast & warm vignette (0% CPU).
vec4 screen(vec2 uv) {
  vec4 c = umbriel_sample(uv);
  vec3 graded = clamp((c.rgb - 0.5) * 1.07 + 0.5, 0.0, 1.0);
  graded *= vec3(1.01, 0.995, 0.975);
  vec2 p = uv - 0.5;
  float vig = 1.0 - 0.22 * smoothstep(0.42, 0.92, length(p) * 1.15);
  return vec4(graded * vig, c.a);
}

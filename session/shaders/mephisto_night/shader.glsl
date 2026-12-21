// MephistoOS UmbrielFX screen shader: hardware GPU Night Light (~3600K warm amber, 0% CPU).
vec4 screen(vec2 uv) {
  vec4 c = umbriel_sample(uv);
  vec3 warm = c.rgb * vec3(1.0, 0.87, 0.72);
  return vec4(clamp(warm, 0.0, 1.0), c.a);
}

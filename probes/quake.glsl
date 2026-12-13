vec4 screen(vec2 uv) {
    float tick = floor(umbriel_time * 24.0);
    vec2 pixels = vec2(mod(tick, 2.0) * 10.0 - 5.0, mod(tick, 3.0) * 4.0 - 4.0);
    return umbriel_sample(clamp(uv + pixels / umbriel_size, 0.0, 1.0));
}

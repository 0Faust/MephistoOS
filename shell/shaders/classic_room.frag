#version 440
// MephistoOS Classic — Adaptive 4-State Dual-Monitor Pixel Room Shader (0% CPU)
// Four pixel-aligned 1344x756 Hi-Bit artist-drawn states:
//   baseTex   = sunset / twilight room
//   dayTex    = bright natural daytime room (brass lamp 100% OFF)
//   nightTex  = deep midnight room (Hi-Bit moon, stars, crisp city windows & neon)
//   closedTex = real hand-drawn closed plum curtains + sleeping purple cat + warm lamp ON
// Mask RGB (opaque): R = sky, G = outside window glass (strict pixel-traced curtain contour), B = curtain wipe zone

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;           // seconds (paused when fullscreen / Motion.still)
    float dayW;           // 0..1 weight of daytime texture (lamp OFF)
    float nightW;         // 0..1 weight of deep midnight texture
    float starAmt;        // 0..1 subtle night sky star twinkle
    float wRain;          // 0..1 atmospheric rain intensity
    float wSnow;          // 0..1 atmospheric snow intensity
    float wCloud;         // 0..1 overcast cloud shadows
    float wFog;           // 0..1 animated drifting mist bands
    float flash;          // 0..1 thunderstorm lightning flash (sky + room spill!)
    float curtains;       // 0..1 smooth closing of real hand-drawn curtains + sleeping cat
    float lampOn;         // 0..1 desk lamp intensity (1 = bright, 0.45 = dim, 0 = off)
    float calm;           // 1 = reduced animation (Motion.calm)
    vec2 coverScale;      // aspect-ratio PreserveAspectCrop scale
    vec2 coverOffset;     // aspect-ratio PreserveAspectCrop offset
};

layout(binding = 1) uniform sampler2D baseTex;
layout(binding = 2) uniform sampler2D maskTex;
layout(binding = 3) uniform sampler2D dayTex;
layout(binding = 4) uniform sampler2D nightTex;
layout(binding = 5) uniform sampler2D closedTex;
layout(binding = 6) uniform sampler2D snowTex;
layout(binding = 7) uniform sampler2D rainTex;
layout(binding = 8) uniform sampler2D fogTex;
layout(binding = 9) uniform sampler2D cloudyTex;

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float lum(vec3 c) {
    return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 desaturate(vec3 c, float amount) {
    return mix(c, vec3(lum(c)), clamp(amount, 0.0, 1.0));
}

// Smooth 1D value noise for drifting mist & cloud shadow waves
float vnoise(float x) {
    float i = floor(x);
    float f = fract(x);
    float u = f * f * (3.0 - 2.0 * f);
    return mix(hash12(vec2(i, 3.1)), hash12(vec2(i + 1.0, 3.1)), u);
}

void main() {
    vec2 uv = qt_TexCoord0 * coverScale + coverOffset;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        fragColor = vec4(0.06, 0.05, 0.09, 1.0) * qt_Opacity;
        return;
    }

    vec3 sunsetC = texture(baseTex, uv).rgb;
    vec3 dayC    = texture(dayTex, uv).rgb;
    vec3 nightC  = texture(nightTex, uv).rgb;
    vec3 closedC = texture(closedTex, uv).rgb;
    vec3 snowC   = texture(snowTex, uv).rgb;
    vec3 rainC   = texture(rainTex, uv).rgb;
    vec3 fogC    = texture(fogTex, uv).rgb;
    vec3 cloudyC = texture(cloudyTex, uv).rgb;
    vec3 m       = texture(maskTex, uv).rgb;

    float mSky = m.r;
    float mOut = m.g;
    float mCurtZone = m.b;
    float mInt = 1.0 - mOut;

    vec2 gridRes = vec2(448.0, 252.0);
    vec2 px = floor(uv * gridRes);
    float tAnim = calm > 0.5 ? time * 0.25 : time;

    // --- 1. SEAMLESS ARTIST-DRAWN TIME-OF-DAY BLEND ---
    float sunsetW = max(0.0, 1.0 - dayW - nightW);
    vec3 room = sunsetC * sunsetW + dayC * dayW + nightC * nightW;

    // Subtle atmospheric interior cooling during heavy rain/snow/overcast (makes room feel connected to outside!)
    float badWx = clamp(max(max(wRain, wSnow), wCloud * 0.6), 0.0, 1.0);
    if (badWx > 0.01 && mInt > 0.1) {
        vec3 coolTone = mix(vec3(0.92, 0.94, 1.04), vec3(0.86, 0.90, 0.98), dayW);
        room = mix(room, room * coolTone, badWx * 0.35 * (1.0 - curtains * 0.75) * mInt);
    }

    // --- 2. INTEGRATED ATMOSPHERIC WEATHER OUTSIDE THE GLASS (mOut) ---
    if (mOut > 0.1) {
        vec3 ext = room;
        float winY = clamp((uv.y - 0.11) / 0.54, 0.0, 1.0); // 0 top sky .. 1 lower buildings

        // Artist-drawn Snowy rooftops & frosted glass corners adapted to Day / Sunset / Night!
        if (wSnow > 0.01) {
            // Night uses pure artist-drawn snowC; Day & Sunset composite the exact snow/frost delta onto day/sunset!
            vec3 snowDelta = max(vec3(0.0), snowC - nightC);
            float snowMask = clamp(lum(snowDelta) * 2.6, 0.0, 1.0);
            vec3 daySnowCol = mix(ext, mix(vec3(0.92, 0.95, 1.0), vec3(0.98, 0.90, 0.92), sunsetW), 0.85);
            vec3 adaptedSnow = mix(mix(ext, daySnowCol, snowMask), snowC, nightW);
            ext = mix(ext, adaptedSnow, clamp(wSnow * 1.15, 0.0, 1.0));
        }

        // Artist-drawn Rainy wet rooftops, glass trickles & moody clouds adapted to Day / Sunset / Night!
        if (wRain > 0.01) {
            vec3 rainDelta = max(vec3(0.0), rainC - nightC);
            float trickleMask = clamp(lum(rainDelta) * 2.2, 0.0, 1.0);
            vec3 coolDay = desaturate(ext, 0.35) * mix(vec3(0.76, 0.80, 0.88), vec3(0.82, 0.85, 0.92), dayW);
            vec3 adaptedRain = mix(mix(coolDay, coolDay + vec3(0.22, 0.25, 0.30), trickleMask * 0.85), rainC, nightW);
            ext = mix(ext, adaptedRain, clamp(wRain * 1.05, 0.0, 1.0));
        }

        // a) Artist-drawn Overcast Cloudy sky & diffused city adapted to Day / Sunset / Night!
        if (wCloud > 0.01 && wRain < 0.01 && wSnow < 0.01 && wFog < 0.01) {
            float drift = vnoise(px.x * 0.025 + tAnim * 0.14) * 0.6 + vnoise(px.x * 0.06 - tAnim * 0.09) * 0.4;
            vec3 cloudySunset = cloudyC * vec3(0.86, 0.70, 0.78);
            vec3 cloudyNight  = mix(nightC, cloudyC * vec3(0.24, 0.27, 0.40), 0.25 + 0.70 * mSky);
            vec3 adaptedCloudy = cloudyC * dayW + cloudySunset * sunsetW + cloudyNight * nightW;
            adaptedCloudy *= (0.94 + 0.08 * drift);
            ext = mix(ext, adaptedCloudy, clamp(wCloud * 1.4, 0.0, 1.0));
        }

        // b) Artist-drawn Atmospheric Foggy city adapted to Day / Sunset / Night + subtle living drift!
        if (wFog > 0.01 && wRain < 0.01) {
            float drift = sin(px.x * 0.032 + tAnim * 0.45) * 0.5 + 0.5;
            vec3 fogSunset = fogC * vec3(0.94, 0.78, 0.80);
            // At night, dim the milky fog into cool silver-indigo mist while letting bright city lights peek through!
            vec3 fogNight  = mix(fogC * vec3(0.28, 0.31, 0.44), nightC, 0.32 * (1.0 - mSky));
            vec3 adaptedFog = fogC * dayW + fogSunset * sunsetW + fogNight * nightW;
            adaptedFog *= (0.96 + 0.06 * drift);
            ext = mix(ext, adaptedFog, clamp(wFog * 1.15, 0.0, 1.0));
        }

        // c) Delicate twinkling on night sky
        float clearNight = starAmt * (1.0 - wCloud * 0.65);
        if (clearNight > 0.01 && mSky > 0.5) {
            float skyY = clamp((uv.y - 0.11) / 0.45, 0.0, 1.0);
            float sSeed = hash12(px);
            if (sSeed > 0.9965 && skyY < 0.68) {
                float phase = hash12(px + 19.7) * 6.2831;
                float tw = calm > 0.5 ? 0.55 : (0.30 + 0.70 * pow(0.5 + 0.5 * sin(time * (1.1 + hash12(px + 7.1) * 1.8) + phase), 2.0));
                vec3 starHue = sSeed > 0.9985 ? vec3(1.0, 0.94, 0.78) : vec3(0.84, 0.88, 1.0);
                ext += starHue * tw * clearNight * (1.0 - skyY * 0.60) * 0.62;
            }
        }

        // d) Cinematic 3-layer parallax rain + wet city atmosphere + window glass water beads!
        if (wRain > 0.01) {
            // Wet cool depth haze over city & sky
            vec3 wetTint = mix(vec3(0.14, 0.17, 0.27), vec3(0.56, 0.62, 0.72), dayW);
            ext = mix(ext, wetTint, wRain * 0.22 * smoothstep(0.1, 0.9, winY));

            // 3 depth layers: far mist drops (0), mid rain (1), close rain catching warm city/room light (2)
            for (int layer = 0; layer < 3; layer++) {
                float speed = layer == 0 ? 28.0 : (layer == 1 ? 46.0 : 68.0);
                float len   = layer == 0 ? 4.0  : (layer == 1 ? 6.0  : 9.0);
                float dens  = layer == 0 ? (0.968 - 0.022 * wRain)
                            : layer == 1 ? (0.972 - 0.024 * wRain)
                            :              (0.980 - 0.020 * wRain);
                float slant = layer == 0 ? 0.16 : 0.24;
                vec2 rp = px;
                rp.x += floor(rp.y * slant);
                float colId = floor(rp.x * (layer == 2 ? 0.5 : 0.34));
                float row = floor(rp.y - tAnim * speed + hash12(vec2(colId, float(layer) * 19.3)) * 220.0);
                float streak = floor(row / len);
                float h = hash12(vec2(colId, streak + float(layer) * 73.0));
                if (h > dens) {
                    float localY = fract(row / len);
                    float tail = smoothstep(0.0, 0.85, localY);
                    vec3 baseRain = mix(vec3(0.58, 0.66, 0.84), vec3(0.88, 0.92, 0.98), dayW);
                    vec3 litRain = mix(baseRain, ext * 1.45 + vec3(0.16, 0.14, 0.12), 0.40);
                    float alpha = (layer == 0 ? 0.24 : (layer == 1 ? 0.40 : 0.58)) * tail * wRain;
                    ext = mix(ext, litRain, alpha);
                }
            }

            // Tiny pixel water beads clinging & slowly trickling down the window glass
            vec2 glassCell = floor(vec2(px.x, px.y - floor(tAnim * 1.4)) / vec2(9.0, 14.0));
            float gh = hash12(glassCell + 91.7);
            if (gh > (0.96 - 0.04 * wRain)) {
                vec2 inG = mod(vec2(px.x, px.y - floor(tAnim * 1.4)), vec2(9.0, 14.0));
                if (inG.x >= 4.0 && inG.x < 5.0 && inG.y >= 6.0 && inG.y < 8.0) {
                    // Subtle refractive specular bead (brightens underlying scene slightly)
                    ext = mix(ext, ext * 1.35 + vec3(0.14, 0.16, 0.22), 0.55 * wRain);
                }
            }
        }

        // e) Silky-smooth 3-layer drifting pixel snow (fine 672x378 grid for fluid glide without choppy 3px jumps)
        if (wSnow > 0.01) {
            vec3 winterAir = mix(vec3(0.16, 0.20, 0.32), vec3(0.78, 0.84, 0.94), dayW);
            ext = mix(ext, winterAir, wSnow * 0.14 * smoothstep(0.15, 0.9, winY));

            vec2 snowRes = vec2(672.0, 378.0);
            vec2 spx = uv * snowRes;
            float gust = sin(tAnim * 0.35) * 4.5;
            for (int layer = 0; layer < 3; layer++) {
                float speed  = layer == 0 ? 7.0  : (layer == 1 ? 13.0 : 20.0);
                float cellSz = layer == 0 ? 8.0  : (layer == 1 ? 10.0 : 14.0);
                float sway   = sin(tAnim * (0.45 + float(layer) * 0.22) + spx.y * 0.025 + float(layer) * 2.1) * (2.6 + float(layer) * 1.4) + gust * (0.35 + float(layer) * 0.25);
                vec2 p = vec2(spx.x + sway, spx.y - tAnim * speed);
                vec2 cell = floor(p / cellSz);
                float h = hash12(cell + float(layer) * 41.3);
                float thresh = layer == 2 ? (0.980 - 0.020 * wSnow) : (0.964 - 0.026 * wSnow);
                if (h > thresh) {
                    // Randomize flake position inside cell so flakes never form a rigid grid
                    vec2 jitter = vec2(hash12(cell + 11.7), hash12(cell + 29.3)) * (cellSz - 3.0);
                    vec2 inC = mod(p, cellSz) - jitter;
                    float fSz = layer == 2 ? 2.5 : (layer == 1 ? 2.0 : 1.5);
                    if (inC.x >= 0.0 && inC.x < fSz && inC.y >= 0.0 && inC.y < fSz) {
                        vec3 flakeCol = mix(vec3(0.84, 0.89, 0.98), vec3(0.98, 0.99, 1.0), dayW);
                        flakeCol = mix(flakeCol, ext * 1.15 + vec3(0.24, 0.22, 0.26), 0.20);
                        float alpha = (layer == 0 ? 0.42 : (layer == 1 ? 0.66 : 0.86)) * wSnow;
                        ext = mix(ext, flakeCol, alpha);
                    }
                }
            }
        }

        // f) Vivid thunderstorm lightning: jagged pixel bolt in the sky + dramatic cloud illumination!
        if (wRain > 0.92) {
            // Brooding storm sky darken so Storm feels immediately heavier than regular Rain
            ext *= mix(vec3(0.82, 0.84, 0.92), vec3(0.76, 0.80, 0.88), dayW);
        }
        if (flash > 0.005) {
            float skyGlow = 0.32 + 0.68 * mSky;
            ext += vec3(0.78, 0.86, 1.0) * flash * skyGlow * 1.15;
            // Jagged pixel-art lightning bolt descending through the upper sky during peak flash
            if (flash > 0.25 && mSky > 0.4) {
                float boltSeed = floor(time * 0.4);
                float boltX = 165.0 + hash12(vec2(boltSeed, 9.3)) * 165.0;
                float jag = floor(sin(px.y * 0.28 + boltSeed * 3.7) * 5.0 + sin(px.y * 0.71) * 2.5);
                float distBolt = abs(px.x - (boltX + jag));
                if (distBolt < 1.5) {
                    ext = mix(ext, vec3(0.96, 0.98, 1.0), clamp(flash * 1.3, 0.0, 1.0));
                } else if (distBolt < 4.5) {
                    ext += vec3(0.55, 0.70, 1.0) * flash * (1.0 - distBolt / 4.5) * 0.75;
                }
            }
        }

        room = mix(room, ext, mOut);
    }

    // Lightning light spill into the room interior (windowsill, cat, desk edges!) — makes storms feel 100% real!
    if (flash > 0.005 && mInt > 0.1) {
        float spill = clamp(1.0 - length((uv - vec2(0.55, 0.58)) * vec2(1.1, 1.8)), 0.0, 1.0);
        room += vec3(0.52, 0.64, 0.94) * flash * spill * spill * 0.44 * (1.0 - curtains * 0.85) * mInt;
    }

    // --- 3. SMOOTH PHYSICAL CURTAIN SLIDE (LEFT + RIGHT DRAPES MEETING AT CENTER SEAM) ---
    vec3 finalCol = room;
    if (curtains > 0.002) {
        float leftEdge  = mix(0.285, 0.582, curtains);
        float rightEdge = mix(0.865, 0.580, curtains);
        float leftMask  = smoothstep(leftEdge + 0.008, leftEdge - 0.004, uv.x);
        float rightMask = smoothstep(rightEdge - 0.008, rightEdge + 0.004, uv.x);
        float slideMask = clamp(max(leftMask, rightMask) * mCurtZone, 0.0, 1.0);
        // Subtle fabric shadow cast just ahead of the moving curtain edge onto the window/mullions
        float edgeDist = min(abs(uv.x - leftEdge), abs(uv.x - rightEdge));
        float leadShadow = smoothstep(0.022, 0.0, edgeDist) * mCurtZone * (1.0 - slideMask) * sin(curtains * 3.14159);
        vec3 shadedRoom = room * (1.0 - leadShadow * 0.32);
        // Smooth ambient room lighting shift (desk/walls warming up as curtains close)
        float moodFade = smoothstep(0.08, 0.96, curtains) * (1.0 - mCurtZone);
        finalCol = mix(shadedRoom, closedC, clamp(max(slideMask, moodFade), 0.0, 1.0));
    }

    // --- 4. NATURAL INTEGRATED DESK LAMP DIMMING (NO OVERLAY SHAPES, PIXEL-NATIVE) ---
    float lampDim = clamp(1.0 - lampOn, 0.0, 1.0);
    if (lampDim > 0.005 && mInt > 0.1) {
        // Radial warm light pool centered under the emerald banker's shade (0.22, 0.63)
        vec2 dLamp = (uv - vec2(0.22, 0.63)) * vec2(1.0, 1.15);
        float pool = exp(-dot(dLamp, dLamp) * 7.5);
        // Bright bulb glow directly under the shade (warm yellow-white pixels only!)
        float warmth = clamp((finalCol.r - finalCol.b) * 1.4, 0.0, 1.0);
        float bulbCore = exp(-dot((uv - vec2(0.225, 0.625)) * vec2(2.6, 5.2), (uv - vec2(0.225, 0.625)) * vec2(2.6, 5.2)));
        float brightWarm = smoothstep(0.55, 0.92, lum(finalCol)) * warmth * bulbCore;
        // Cool down & dim the warm lamp spill naturally across desk, notebook, curtain & wall
        vec3 offTone = desaturate(finalCol, 0.28 * lampDim * pool) * mix(vec3(1.0), vec3(0.58, 0.64, 0.78), lampDim * (0.18 + 0.52 * pool));
        // Dim the lit bulb pixels under the shade smoothly without any hard border
        offTone *= (1.0 - brightWarm * 0.58 * lampDim);
        finalCol = mix(finalCol, offTone, mInt);
    }

    fragColor = vec4(clamp(finalCol, 0.0, 1.0), 1.0) * qt_Opacity;
}

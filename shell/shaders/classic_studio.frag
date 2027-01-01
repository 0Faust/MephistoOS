#version 440
// The Classic live scene (widgets/ClassicStudio): a room drawn at 640x360, lit here.
// The textures hold what each light alone does to the room (art/classic-studio), so a lamp switched
// off, a curtain drawn or a storm outside changes everything it would change in a real one.
//   roomTex   4x3 tiles of 640x360: sky sun set fill / lamp crt pvm neon / air fairy map —
//             (map: R the thing * 12, G outline + lit edge, B 100 = a screen's glass, 200 = outside,
//             + 25 = it stands before the curtains)
//   curtTex   14 frames down (0 tied back, 2 let go … 13 drawn), 6 lights across: sky sun set fill lamp rest,
//             each the left panel and the right one (mirrored), every row of them pulled out to 228 columns;
//             the last two columns say how wide that row really is
//   tieTex    the tie-backs: 12 frames down (round the cloth … on the hook), the same lights across
//   catTex    9 frames down (asleep 4, drowsy, awake 4), the 10 lights across
//   cityTex   far, mid, near across; their colours above, their lights below
//             (R: when it comes on, G: its colour, B: what it does)
//   skyTex    clouds: small far ones, heaps, a grey day's deck (R the tone, G when it comes, A its shape)
//   scrTex    what the screens show (widgets/ClassicStudioScreens)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec3 lSky; vec3 lSun; vec3 lSet; vec3 lFill; vec3 lLamp; vec3 lCrt; vec3 lPvm; vec3 lNeon; vec3 lAir; vec3 lFairy;
    vec3 skyTop; vec3 skyMid; vec3 skyLow; vec3 cityAmb; vec3 cityDir;
    float stars; float windowsOn; float moon; float sunUp;
    float rain; float snow; float fog; float cloud; float flash; float bolt;
    float curtPos; float curtSway; float curtSoft; float curtShut; float tieFrame; float catFrame; float love;
    float hover; float steam; float notes; float calm;
    float curtRow; float curtRows;      // which of the curtains' frames curtTex holds: all, or the one at rest
};
layout(binding = 1) uniform sampler2D roomTex;
layout(binding = 2) uniform sampler2D curtTex;
layout(binding = 3) uniform sampler2D catTex;
layout(binding = 4) uniform sampler2D cityTex;
layout(binding = 5) uniform sampler2D scrTex;
layout(binding = 6) uniform sampler2D skyTex;
layout(binding = 7) uniform sampler2D tieTex;

const vec2 R = vec2(640.0, 360.0);
float h12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}
vec3 dec(vec3 e) { vec3 q = e * e; return q / (1.004 - q); }
vec3 tile(vec2 px, float i) { return texture(roomTex, (px + 0.5 + vec2(mod(i, 4.0), floor(i / 4.0)) * R) / (R * vec2(4.0, 3.0))).rgb; }
vec3 hue(vec3 x, float most) { float l = max(x.r, max(x.g, x.b)); return x * (l > most ? (most + 0.06 * min(l - most, 3.0)) / l : 1.0); }
vec3 map(vec2 px) { return tile(clamp(px, vec2(0.0), R - 1.0), 10.0); }
float thing(vec3 m) { return floor(m.r * 255.0 / 12.0 + 0.5); }
vec3 kindLight(float g) {
    g *= 255.0;
    return g < 40.0 ? vec3(1.0, 0.55, 0.17) : g < 80.0 ? vec3(0.42, 0.66, 1.0) : g < 120.0 ? vec3(1.0, 0.16, 0.42) : g < 160.0 ? vec3(0.2, 0.85, 0.66) : g < 200.0 ? vec3(1.0, 0.07, 0.05) : vec3(1.0, 0.86, 0.7);
}
// a sign's letters in the tiny picture: nearest
vec4 cityA(vec2 p, float l) { return texture(cityTex, (vec2(p.x + l * 400.0, p.y) + 0.5) / vec2(1200.0, 400.0)); }
vec4 cityL(vec2 p, float l) { return texture(cityTex, (vec2(p.x + l * 400.0, p.y + 200.0) + 0.5) / vec2(1200.0, 400.0)); }

vec4 cloudAt(vec2 p, float strip) { return p.y < 0.0 || p.y > 127.0 ? (strip > 1.5 ? vec4(0.5) : vec4(0.0)) : texture(skyTex, (vec2(mod(p.x, 512.0), p.y + strip * 128.0) + 0.5) / vec2(512.0, 384.0)); }

vec3 cityLayer(vec3 under, vec2 p, float l, float haze, vec3 air, out float hit) {
    hit = 0.0;
    if (p.x < 0.0 || p.x > 399.0 || p.y < 0.0 || p.y > 199.0) return under;
    vec4 a = cityA(p, l);
    if (a.a < 0.5) return under;
    hit = 1.0;
    vec3 alb = a.rgb * a.rgb;
    // wet walls are darker, snow lies on every ledge
    alb *= 1.0 - 0.3 * rain;
    if (snow > 0.05) {
        float above = p.y < 1.0 ? 0.0 : cityA(p - vec2(0, 1), l).a, above2 = p.y < 2.0 ? 0.0 : cityA(p - vec2(0, 2), l).a;
        if (above < 0.5 || (above2 < 0.5 && h12(p * 1.7) < 0.7 * snow)) alb = vec3(0.82, 0.87, 0.95);
        else if (l > 1.5 && dot(a.rgb, vec3(0.34)) > 0.66 && h12(floor(p / vec2(2, 1))) < 0.75 * snow) alb = vec3(0.7, 0.75, 0.84);
    }
    vec3 c = alb * (cityAmb + cityDir * 1.0 + vec3(0.6, 0.72, 1.0) * flash * 1.3);
    vec4 li = cityL(p, l);
    float on = li.r * 255.0;
    if (on > 0.5 && on < windowsOn) {
        float act = li.b * 255.0, k = 1.0;
        if (act > 240.0) k = calm > 0.5 ? 1.0 : step(0.5, fract(time * 0.45 + p.x * 0.013));                  // a beacon
        else if (act > 190.0) {                                                                                  // the big screen
            vec2 q = floor((p - vec2(251.0, 127.0)) / 2.0); float t = floor(time * 1.5);
            k = 0.35 + 0.75 * step(0.45, vn(q * 0.45 + vec2(t * 0.37, -t * 0.21)));
        } else if (act > 99.0) k = calm < 0.5 && h12(vec2(floor(time * 9.0), act)) > 0.97 ? 0.25 : 1.0;          // neon letters
        else if (act > 50.0) k = calm < 0.5 ? 0.55 + 0.4 * h12(vec2(floor(time * 5.0), on)) : 0.8;                // a television
        else if (act > 5.0) k = step(0.25, h12(vec2(floor(time / 40.0), on + p.x * 0.01)));                       // someone comes and goes
        float glow = clamp((windowsOn - on) / 12.0, 0.0, 1.0) * k;
        c = mix(c, kindLight(li.g) * (l < 0.5 ? 0.34 : l < 1.5 ? 0.62 : 0.95) * (act > 50.0 && act < 70.0 ? vec3(0.5, 0.8, 1.3) : vec3(1.0)), glow * (act > 190.0 && act < 240.0 ? k : 1.0));
    }
    return mix(c, air, haze);
}

vec3 outside(vec2 px) {
    vec2 w = px - vec2(156.0, 23.0);                       // inside the window's opening
    float y = clamp(w.y / 130.0, 0.0, 1.0), t = calm > 0.5 ? time * 0.3 : time;
    float band = y + (h12(px) - 0.5) * 0.02;
    vec3 sky = mix(mix(skyTop, skyMid, smoothstep(0.0, 0.55, band)), skyLow, smoothstep(0.45, 1.0, band));
    vec3 low = mix(skyMid, skyLow, 0.55);
    // stars, a moon with a dark side, a plane
    if (stars > 0.01) {
        float s = h12(px + 3.0);
        if (s > 0.9945 && y < 0.8) sky += vec3(0.75, 0.8, 1.0) * stars * (1.0 - y) * (s > 0.998 ? 0.9 : 0.35) * (calm > 0.5 ? 0.8 : 0.55 + 0.45 * sin(t * (0.8 + 2.0 * h12(px)) + s * 900.0));
        vec2 m = px - vec2(425.0, 54.0); float r = length(m);
        sky += vec3(0.12, 0.13, 0.22) * moon * exp(-r * r / 420.0);
        if (r < 10.5) { float lit = step(9.2, length(m - vec2(-5.0, -3.0))); sky = mix(sky, mix(skyTop * 1.6 + 0.006, vec3(0.95, 0.9, 0.72) * (1.0 - 0.28 * step(0.62, vn(m * 0.5 + 7.0))), lit), moon); }
        float ap = mod(t * 7.0, 900.0) - 60.0; vec2 pl = floor(vec2(160.0 + ap, 48.0 - ap * 0.03)); vec2 dp = px - pl;
        if (dp.y == 0.0 && (dp.x == 0.0 || dp.x == -4.0)) sky += (dp.x == 0.0 ? vec3(1.0, 0.1, 0.1) : vec3(0.9)) * step(0.6, fract(t * 0.9 + dp.x * 0.1)) * stars;
    }
    // the sun's disc when it is low
    if (sunUp > 0.01) { vec2 m = px - vec2(338.0, 118.0 - 10.0 * sunUp); float r = length(m); sky += vec3(1.0, 0.45, 0.16) * sunUp * (0.55 * exp(-r * r / 1700.0)); if (r < 9.5) sky = mix(sky, vec3(1.9, 1.25, 0.6), sunUp); }
    // clouds: drawn ones (art/classic-studio/sky.py) drift by, lit by the hour; a grey day has a whole deck
    vec3 shadeC = mix(skyMid, skyLow, 0.35) * 0.2 + cityAmb * 0.55, litC = cityAmb * 1.25 + cityDir * 1.9 + skyLow * 0.15;
    if (cloud > 0.6) {
        vec4 c = cloudAt(vec2(w.x + floor(t * 1.1), w.y), 2.0);
        vec3 g = mix(skyTop, skyLow, 0.15 + 0.7 * y);
        // flatter towards the skyline, darker overhead before a storm, and gone in a fog
        float k = 0.26 * (1.0 - 0.55 * y) * (1.0 - fog);
        sky = mix(sky, g * (1.0 + (c.r - 0.55) * k * 2.0) * (1.0 - 0.16 * rain * (1.0 - y)), 0.97);
        sky += vec3(0.5, 0.6, 0.9) * flash * (0.15 + 0.5 * c.r);
    } else {
        for (int i = 0; i < 2; i++) {
            float f = float(i);
            vec4 c = cloudAt(vec2(w.x + floor(t * (0.5 + 0.9 * f)) + 90.0 * f, w.y + 26.0 - 18.0 * f), f);
            // a clear sky keeps the first few, a cloudy one has them all
            if (c.a > 0.5 && c.g < 0.1 + cloud * 2.0) sky = mix(sky, mix(shadeC, litC, c.r), f < 0.5 ? 0.72 : 0.96);
        }
    }
    // birds by day
    if (stars < 0.01 && rain + snow < 0.01) {
        for (int i = 0; i < 4; i++) {
            float f = float(i); vec2 b = floor(vec2(mod(t * 11.0 + f * 9.0, 1500.0) + 120.0, 70.0 + mod(f * 5.0, 11.0) + 3.0 * sin(t * 0.6 + f))); vec2 d = px - b;
            float flap = step(0.5, fract(t * 2.2 + f * 0.31));
            if ((d.y == 0.0 && d.x == 0.0) || (abs(d.x) == 1.0 && d.y == (flap > 0.5 ? -1.0 : 0.0))) sky = vec3(0.02, 0.02, 0.05);
        }
    }
    sky += vec3(0.4, 0.5, 0.85) * flash * 0.55;
    if (bolt > 0.01) {
        float sd = floor(bolt * 997.0), x = 200.0 + 230.0 * h12(vec2(sd, 3.0));
        for (int i = 0; i < 5; i++) { float s = pow(2.0, float(i)); x += (vn(vec2(px.y / (26.0 / s), sd + float(i) * 7.0)) - 0.5) * 30.0 / s; }
        float d = abs(px.x - floor(x));
        if (px.y < 135.0) sky += d < 0.6 ? vec3(2.2) * flash : d < 2.6 ? vec3(0.45, 0.55, 1.0) * flash : vec3(0.0);
    }
    vec2 o = w + vec2(33.0, 14.0);
    float hz = fog * 0.3 + rain * 0.12 + snow * 0.12, hit;
    vec3 air = mix(low, vec3(dot(low, vec3(0.34))) * 1.05, 0.5 * max(fog, rain));
    sky = cityLayer(sky, o, 0.0, clamp(0.5 + hz * 1.1, 0.0, 0.97), air, hit);
    sky = cityLayer(sky, o, 1.0, clamp(0.2 + hz * 1.15, 0.0, 0.92), air, hit);
    // a fog thickens towards the street, in slow wide drifts
    float drift = 0.5 + 0.5 * sin(px.x * 0.013 + t * 0.05 + 1.3 * sin(px.x * 0.006 - t * 0.03));
    if (fog > 0.01) sky = mix(sky, air * 1.04, fog * (0.1 + 0.34 * smoothstep(0.3, 1.0, y)) * (0.75 + 0.25 * drift));
    sky = cityLayer(sky, o, 2.0, clamp(hz * 0.7, 0.0, 0.7), air, hit);
    if (fog > 0.01) sky = mix(sky, air, fog * 0.26 * smoothstep(0.5, 1.05, y + 0.12 * (drift - 0.5)));
    // rain: three depths of streaks; snow: three depths of flakes
    if (rain > 0.01) {
        for (int i = 0; i < 3; i++) {
            float f = float(i), len = 5.0 + 4.0 * f, sp = 110.0 + 70.0 * f;
            float cx = px.x + floor(px.y * (0.14 + 0.04 * f)), col = h12(vec2(cx, f * 17.0 + 2.0));
            float yy = px.y - floor(t * sp) + col * 400.0; float cell = floor(yy / (34.0 - 5.0 * f)); float in_ = mod(yy, 34.0 - 5.0 * f);
            if (h12(vec2(cx, cell + f * 31.0)) < 0.17 * rain && in_ < len) sky = mix(sky, sky * 1.3 + (cityAmb * 0.35 + 0.02), 0.28 + 0.16 * f);
        }
        // drops that run down the glass
        vec2 g = vec2(floor(px.x / 9.0), 0.0); float seed = h12(g + 40.0), run = fract(t * (0.03 + 0.07 * seed) + seed * 7.0);
        float dx = px.x - g.x * 9.0 - floor(2.0 + 4.0 * seed + 1.4 * sin(px.y * 0.16 + seed * 20.0)), dy = px.y - floor(18.0 + run * 185.0);
        if (seed < 0.75 * rain && dx == 0.0 && dy <= 0.0 && dy > -26.0) sky = mix(sky, sky * 1.25 + cityAmb * 0.16 + 0.01, dy > -3.0 ? 0.95 : 0.35 * (1.0 + dy / 26.0));
        float bead = h12(floor(px / 2.0) + floor(t * 0.12 + h12(floor(px / 2.0)) * 5.0) * 13.0);
        if (bead > 1.0 - 0.018 * rain && mod(px.x, 2.0) < 1.0) sky = sky * 1.3 + cityAmb * 0.2 + 0.012;
    }
    if (snow > 0.01) {
        for (int i = 0; i < 3; i++) {
            float f = float(i), c = 13.0 + 4.0 * f;
            vec2 p = vec2(px.x + floor(7.0 * sin(t * (0.3 + 0.1 * f) + f * 2.0) + t * 3.0), px.y - floor(t * (11.0 + 9.0 * f)));
            vec2 ce = floor(p / c); vec2 q = p - ce * c - floor(vec2(h12(ce + f * 7.0), h12(ce + 19.0 + f)) * (c - 3.0));
            float s = i == 2 ? 2.0 : 1.0;
            if (h12(ce + 51.0 * (f + 1.0)) < 0.72 * snow && q.x >= 0.0 && q.x < s && q.y >= 0.0 && q.y < s) sky = mix(sky, cityAmb * 1.9 + cityDir * 0.6 + 0.09, 0.55 + 0.22 * f);
        }
        // frost creeps in from the panes' corners
        vec2 e = min(abs(px - vec2(156.0, 23.0)), abs(px - vec2(484.0, 186.0))); float fr = exp(-min(e.x * 0.8 + e.y * 0.35, e.y * 0.8 + e.x * 0.25) / 7.0);
        if (fr * snow > 0.25 + 0.55 * h12(px)) sky = mix(sky, cityAmb * 0.9 + 0.05, 0.55);
    }
    return sky;
}

vec3 tone(vec3 x) {
    x = max(x, 0.0) * 1.5;
    float l = max(x.r, max(x.g, x.b)) + 1e-5, t = l * (1.0 + l / 9.0) / (1.0 + l), k = clamp((l - 1.2) / 6.0, 0.0, 0.75);
    vec3 y = x / l * t;
    return pow(clamp(mix(y, vec3(t), k), 0.0, 1.0), vec3(1.0 / 2.2));
}
float bayer(vec2 p) { // 4x4
    vec2 a = mod(p, 2.0), b = mod(floor(p / 2.0), 2.0);
    float x = a.x + a.y * 2.0 - 4.0 * a.x * a.y + a.y, y = b.x + b.y * 2.0 - 4.0 * b.x * b.y + b.y;
    return (x * 4.0 + y + 0.5) / 16.0 - 0.5;
}
// the curtains. A row's width is mixed between two frames (and its hem lags behind, curtSway), its cloth
// is blended between them fold on fold: nothing in it moves by steps. At rest all is taken as it was drawn
#define CT vec2(2738.0, 208.0 * curtRows)
float wideAt(float y, float side, float f) { return texture(curtTex, (vec2(2736.0 + side, y + (f - curtRow) * 208.0) + 0.5) / CT).r * 255.0; }
// x: across the cloth, 0 … 228 from its outer edge; y: the row; z: which panel; w: how much of this pixel it covers
vec4 clothAt(vec2 px) {
    float y = px.y - 4.0, side = px.x < 320.0 ? 0.0 : 1.0;
    if (y < 0.0 || y > 207.0 || px.x < 97.0 || px.x > 542.0) return vec4(0.0);
    float at = side < 0.5 ? px.x - 97.0 : 542.0 - px.x, f = floor(curtPos), k = curtPos - f;
    float w = wideAt(y, side, f);
    if (k > 0.0) w = mix(w, wideAt(y, side, f + 1.0), k);
    float v = clamp((px.y - 11.0) / 186.0, 0.0, 1.0);
    w = clamp(w + curtSway * v * sqrt(v), 8.0, 223.0);
    return vec4((at + 0.5) / w * 228.0, y, side, clamp(w - at, 0.0, 1.0));
}
vec4 clothOne(vec3 c, float i, float f) {
    vec2 o = vec2((i * 2.0 + c.z) * 228.0, c.y + (f - curtRow) * 208.0);
    if (curtSoft <= 0.0) return texture(curtTex, (vec2(min(floor(c.x), 227.0), 0.0) + o + 0.5) / CT);
    float x = clamp(c.x - 0.5, 0.0, 227.0), a = floor(x), k = x - a;
    k = mix(step(0.5, k), k, curtSoft);
    return mix(texture(curtTex, (vec2(a, 0.0) + o + 0.5) / CT), texture(curtTex, (vec2(min(a + 1.0, 227.0), 0.0) + o + 0.5) / CT), k);
}
vec4 cloth(vec3 c, float i) {
    float f = floor(curtPos), k = curtPos - f;
    vec4 a = clothOne(c, i, f);
    return k > 0.0 ? mix(a, clothOne(c, i, f + 1.0), k) : a;
}
vec3 litBy(float i, vec3 fl) { return i < 0.5 ? lSky + fl * 2.0 : i < 1.5 ? lSun : i < 2.5 ? lSet : i < 3.5 ? lFill : i < 4.5 ? lLamp : lNeon * 0.6 + lFairy * 0.4; }
vec4 tieAt(vec2 px, float i) {
    float side = px.x < 320.0 ? 0.0 : 1.0; vec2 p = px - vec2(side < 0.5 ? 86.0 : 508.0, 112.0);
    if (p.x < 0.0 || p.y < 0.0 || p.x > 45.0 || p.y > 51.0) return vec4(0.0);
    return texture(tieTex, (p + vec2((i * 2.0 + side) * 46.0, tieFrame * 52.0) + 0.5) / vec2(552.0, 624.0));
}
bool curtainAt(vec2 px) { vec4 c = clothAt(px); return (c.w > 0.5 && cloth(c.xyz, 0.0).a > 0.5) || tieAt(px, 0.0).a > 0.5; }
vec4 kitty(vec2 p, float i) { return texture(catTex, (vec2(p.x + i * 110.0, p.y + catFrame * 88.0) + 0.5) / vec2(1100.0, 792.0)); }
bool inBox(vec2 p, vec2 s) { return p.x >= 0.0 && p.y >= 0.0 && p.x < s.x && p.y < s.y; }
vec3 scr(vec2 p) { return texture(scrTex, (p + 0.5) / vec2(192.0, 104.0)).rgb; }

void main() {
    vec2 px = floor(qt_TexCoord0 * R);
    vec3 m = map(px);
    float id = thing(m), mat_ = floor(m.b * 2.55 + 0.2), in_ = 1.0 - 0.94 * curtShut;
    bool front = fract(m.b * 2.55 + 0.05) > 0.15;
    vec3 x, keep = vec3(-1.0);
    vec3 fl = vec3(0.55, 0.65, 1.0) * flash;
    vec3 sky_ = (lSky + fl * 1.6) * in_, sun_ = lSun * in_, set_ = lSet * in_;
    if (mat_ > 1.5) x = outside(px);
    else {
        x = dec(tile(px, 0.0)) * sky_ + dec(tile(px, 1.0)) * sun_ + dec(tile(px, 2.0)) * set_ + dec(tile(px, 3.0)) * lFill
          + dec(tile(px, 5.0)) * lCrt + dec(tile(px, 6.0)) * lPvm + dec(tile(px, 8.0)) * lAir;
        // the lamp's own inside doesn't burn out
        x += hue(dec(tile(px, 4.0)) * lLamp, 1.5);
        // the tubes and the bulbs themselves keep their colour: on film they would burn to white
        x += hue(dec(tile(px, 7.0)) * lNeon, 1.15) + hue(dec(tile(px, 9.0)) * lFairy, 1.5);
        float g = m.g * 255.0;
        x *= g > 201.0 ? 1.28 * (g - 55.0) / 200.0 : g / 200.0;
        if (mat_ > 0.5) {
            // the screens: what they show, its scanlines, a round corner and a glint of the room
            vec2 o = id == 2.0 ? vec2(361, 182) : id == 3.0 ? vec2(514, 213) : id == 4.0 ? vec2(262, 277) : id == 11.0 ? vec2(529, 183) : px.y < 156.0 ? vec2(3, 146) : vec2(28, 161);
            vec2 s = id == 2.0 ? vec2(106, 80) : id == 3.0 ? vec2(76, 57) : id == 4.0 ? vec2(54, 17) : id == 11.0 ? vec2(51, 16) : px.y < 156.0 ? vec2(49, 7) : vec2(25, 14);
            vec2 at = id == 2.0 ? vec2(0, 0) : id == 3.0 ? vec2(108, 0) : id == 4.0 ? vec2(108, 58) : id == 11.0 ? vec2(108, 77) : px.y < 156.0 ? vec2(0, 82) : vec2(52, 82);
            vec2 q = px - o;
            vec3 c = scr(at + q);
            if (id == 2.0 || id == 3.0) {
                vec2 e = min(q, s - 1.0 - q); float cut = e.x + e.y;
                c *= mod(px.y, 2.0) < 1.0 ? 1.0 : 0.86;
                c *= 0.72 + 0.28 * smoothstep(0.0, 9.0, min(e.x, e.y));
                if (cut < 4.0) c = vec3(0.045, 0.04, 0.06);
                float gl = (q.x + q.y * 1.6) / s.x; // the window in the glass
                if (gl > 0.16 && gl < 0.3 && q.y < s.y * 0.42) c += 0.035 + 0.05 * clamp(lSky, 0.0, 1.0) * in_;
            }
            keep = c + pow(clamp(x, 0.0, 1.0), vec3(0.45)) * (id == 11.0 ? 0.15 : 0.1);
        }
        // motes in the sunbeam
        float mote = max(sun_.r, set_.r);
        if (mote > 0.3 && px.y > 190.0 && px.y < 330.0 && calm < 0.5) {
            vec2 c = floor(vec2(px.x + time * 1.3, px.y + time * 2.1) / 23.0), q = vec2(px.x + floor(time * 1.3), px.y + floor(time * 2.1)) - c * 23.0;
            float s = h12(c + 5.0), beam = px.x * 0.55 - (px.y - 190.0) * 0.35;
            if (s > 0.72 && floor(q.x) == floor(s * 20.0) && floor(q.y) == floor(h12(c) * 22.0) && beam > 90.0 && beam < 190.0) x += vec3(0.35, 0.28, 0.18) * min(1.0, mote);
        }
    }
    // the curtains: from inside they are lit by the same room; what comes through the cloth is the window's
    if (!front) {
        vec4 cu = clothAt(px);
        if (cu.w > 0.0) {
            vec4 c0 = cloth(cu.xyz, 0.0); float cov = cu.w * c0.a;
            if (curtSoft <= 0.0) cov = step(0.5, cov);
            if (cov > 0.0) {
                vec3 s = vec3(0.0);
                // (half-seen pixels of the blend are dark by their missing part: back to the cloth's own)
                for (int i = 0; i < 6; i++) { float f = float(i); s += dec(min((i == 0 ? c0.rgb : cloth(cu.xyz, f).rgb) / max(c0.a, 0.05), 0.995)) * litBy(f, fl); }
                x = mix(x, s, cov);
                if (cov > 0.5) { keep = vec3(-1.0); id = 14.0; }
            }
        }
        vec4 tb = tieAt(px, 0.0);
        if (tb.a > 0.5) {
            keep = vec3(-1.0); id = 14.0; x = vec3(0.0);
            for (int i = 0; i < 6; i++) { float f = float(i); x += dec(tieAt(px, f).rgb) * litBy(f, fl); }
        }
    }
    // the cat
    vec2 ca = px - vec2(224.0, 120.0);
    bool cat = false;
    if (inBox(ca, vec2(110.0, 88.0))) {
        vec4 c0 = kitty(ca, 0.0);
        if (c0.a > 0.5) {
            keep = vec3(-1.0); id = 15.0; cat = true;
            x = dec(c0.rgb) * sky_ + dec(kitty(ca, 1.0).rgb) * sun_ + dec(kitty(ca, 2.0).rgb) * set_ + dec(kitty(ca, 3.0).rgb) * lFill + dec(kitty(ca, 4.0).rgb) * lLamp
              + dec(kitty(ca, 5.0).rgb) * lCrt + dec(kitty(ca, 6.0).rgb) * lPvm + dec(kitty(ca, 7.0).rgb) * lNeon + dec(kitty(ca, 9.0).rgb) * lFairy;
        }
    }
    // steam over the mug: two curling threads
    if (steam > 0.01 && px.y < 284.0 && px.y > 244.0 && abs(px.x - 216.0) < 14.0) {
        float up = (284.0 - px.y) / 40.0, t = time * 1.4;
        for (int i = 0; i < 2; i++) {
            float f = float(i), cx = 213.0 + f * 6.0 + sin(up * 5.5 - t + f * 2.4) * (1.0 + 4.0 * up);
            float wd = 1.1 + 1.6 * up, a = (1.0 - up) * smoothstep(0.0, 0.12, up) * steam * (0.55 + 0.45 * sin(up * 9.0 - t * 1.7 + f * 3.0));
            if (abs(px.x - cx) < wd && a > 0.28 + 0.5 * (bayer(px) + 0.5)) x = x * 0.9 + 0.055 * (lSky + lLamp * 1.3 + lFill + 0.25);
        }
    }
    vec3 c = tone(x);
    if (keep.r >= 0.0) c = clamp(keep, 0.0, 1.0);
    // notes fly off the radio while it plays
    if (notes > 0.01) {
        for (int i = 0; i < 3; i++) {
            float f = float(i), a = fract(time * 0.22 + f / 3.0); vec2 d = px - floor(vec2(46.0 + f * 9.0 + 5.0 * sin(a * 7.0 + f), 136.0 - a * 34.0));
            bool head = d.x >= -2.0 && d.x <= 0.0 && d.y >= 0.0 && d.y <= 1.0, stem = d.x == 0.0 && d.y <= 0.0 && d.y >= -5.0, flag = d.y >= -5.0 && d.y <= -4.0 && d.x > 0.0 && d.x < 3.0 && d.x - d.y < 7.0;
            if ((head || stem || flag) && a < 0.86) c = mix(vec3(1.0, 0.72, 0.82), vec3(0.72, 0.84, 1.0), mod(f, 2.0)) * (1.0 - 0.35 * a);
        }
    }
    // a heart over the cat that was stroked
    if (love > 0.001 && love < 0.999) {
        vec2 d = px - floor(vec2(290.0 + 2.5 * sin(love * 9.0), 146.0 - love * 24.0)); float w = max(0.0, d.y - 2.0);
        bool on = d.y == 0.0 ? (d.x == 1.0 || d.x == 2.0 || d.x == 4.0 || d.x == 5.0) : d.y > 0.0 && d.y < 6.0 && d.x >= w && d.x <= 6.0 - w;
        if (on && (love < 0.75 || bayer(px) + 0.5 > (love - 0.75) * 4.0)) c = d.x == 1.0 && d.y == 1.0 ? vec3(1.0, 0.85, 0.9) : vec3(0.96, 0.33, 0.47);
    }
    // the thing under the pointer: a light edge around it
    if (hover > 0.5) {
        bool in2 = id == hover, near_ = false;
        vec2 dd[4]; dd[0] = vec2(1, 0); dd[1] = vec2(-1, 0); dd[2] = vec2(0, 1); dd[3] = vec2(0, -1);
        for (int i = 0; i < 4; i++) {
            vec2 p = px + dd[i]; vec3 mp = map(p); float o = thing(mp); vec2 k = p - vec2(224.0, 120.0);
            if (fract(mp.b * 2.55 + 0.05) < 0.15 && curtainAt(p)) o = 14.0;
            if (inBox(k, vec2(110.0, 88.0)) && kitty(k, 0.0).a > 0.5) o = 15.0;
            if (o == hover) near_ = true;
        }
        // (the curtains only get lighter: an edge around them would cut the whole window out)
        if (!in2 && near_ && hover != 14.0) c = vec3(1.0, 0.91, 0.72);
        else if (in2 && keep.r < 0.0) c = min(c * 1.1 + 0.025, 1.0);
    }
    fragColor = vec4(c, 1.0) * qt_Opacity;
}

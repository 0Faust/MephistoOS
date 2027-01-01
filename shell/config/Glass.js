.pragma library
.import "Mosaic.js" as Tone

// Serpantinum's colours: deep glass of the wallpaper's hue and two lights in it, the accent and a
// neighbour further round the wheel. Every text and accent is moved until it reads (4.6:1).

// `own`: {ground, second, third} hues and {tint} (by day {day}) when they aren't taken from the accent
function palette(accent, night, own) {
    const [h, rawS, rawL] = Tone._hsl(/^#[0-9a-f]{6}$/i.test(accent) ? accent : "#a78bfa");
    const s = rawL < 0.06 || rawL > 0.96 ? 0 : rawS;
    const grey = s < 0.08;
    const tint = own ? (night ? own.tint : own.day || 0.46) : grey ? 0.06 : night ? 0.34 : 0.46;
    const vivid = grey ? 0.10 : Math.max(0.62, Math.min(0.92, s + 0.12));
    // the ground leans to the night sky: a third of the way from the accent's hue to violet
    const lean = h + (((262 - h + 540) % 360) - 180) * 0.36;
    const ground = own ? own.ground : grey ? 262 : (lean + 360) % 360;
    const at = (l, k) => Tone._hex(ground, tint * (k || 1), l);
    // towards violet and blue from the cold side, towards rose from the warm one: never into mud
    const second = own ? own.second : (h + (h >= 150 && h < 300 ? 52 : h >= 300 || h < 20 ? 318 : h < 75 ? 325 : 60)) % 360;
    const third = own ? own.third : (h + 320) % 360;
    const p = night ? {
        desk: at(0.065), face: at(0.115), faceAlt: at(0.175, 0.9), sunken: at(0.075),
        hi: at(0.32), lo: at(0.05), edge: at(0.27, 0.8), shadow: "#000000",
        title1: at(0.16), title2: at(0.14), danger: "#ff7d8e", ok: "#7fe0a8"
    } : {
        desk: at(0.90), face: at(0.968), faceAlt: at(0.925), sunken: at(0.945),
        hi: "#ffffff", lo: at(0.84), edge: at(0.80, 0.8), shadow: at(0.22),
        title1: at(0.93), title2: at(0.93), danger: "#b3213c", ok: "#14703f"
    };
    const far = night ? 1 : 0;
    const grounds = [p.face, p.faceAlt];
    const tone = (hue, sat, l) => Tone._reading(hue, sat, l, far, grounds);
    p.text = Tone._hex(ground, tint * 0.8, night ? 0.955 : 0.13);
    p.titleText = p.text;
    p.textDim = Tone._reading(ground, tint * 0.55, night ? 0.72 : 0.38, far, grounds.concat(p.sunken));
    const deep = own && own.deep || 0;      // the wallpaper's colours: nearer to how they are in it
    p.accent = tone(h, vivid, night ? Math.max(0.68, Math.min(0.76, rawL)) - deep : Math.max(0.34, Math.min(0.46, rawL)));
    p.accent2 = tone(second, vivid * 0.95, night ? 0.74 - deep : 0.44);
    p.accent3 = tone(third, vivid * 0.9, night ? 0.74 - deep : 0.40);
    p.accent4 = tone((h + 180) % 360, vivid * 0.7, night ? 0.74 : 0.38);
    const ink = Tone._hex(h, tint, 0.08);
    const worst = c => Math.min(Tone.contrast(c, p.accent), Tone.contrast(c, p.accent2));
    p.selectText = worst(ink) >= worst("#ffffff") ? ink : "#ffffff";
    const a = (hue, sat) => Tone._reading(hue, sat, night ? 0.70 : 0.38, far, [p.face]);
    p.ansi = [night ? at(0.22) : p.text, a(352, 0.85), a(146, 0.5), a(42, 0.8), a(216, 0.8), a(286, 0.6), a(188, 0.6), night ? at(0.86) : at(0.45),
        p.textDim, a(356, 0.95), a(146, 0.65), a(42, 0.95), a(216, 0.95), a(286, 0.75), a(188, 0.75), p.text];
    return p;
}

// the wallpaper's own four (scripts/wallpaper-color.py, wall_tones: ground, then three bright
// ones, as "#rrggbb,…"); null when that isn't one
function wall(tones, night) {
    const list = String(tones || "").split(",");
    if (list.length !== 4 || !list.every(c => /^#[0-9a-f]{6}$/i.test(c)))
        return null;
    const [ground, first, second, third] = list.map(c => Tone._hsl(c));
    return palette(list[1], night, {
        ground: ground[0], second: second[0], third: third[0], deep: 0.09,
        tint: Math.max(0.05, Math.min(0.46, ground[1] * 1.15)), day: Math.max(0.05, Math.min(0.5, ground[1] * 1.3))
    });
}

// Serpantinum's own colours, whatever the wallpaper: an emerald serpent, sea blue along its back,
// violet where its scales turn, on the dark of a pine wood
function serpent(night) {
    return palette("#3de8a0", night, {ground: 172, second: 196, third: 268, tint: 0.42});
}

// a preset of the skin (modules/serp/data/palettes.json) as the shell's colours
function preset(p) {
    const own = palette(p.mauve, true);
    return Object.assign(own, {
        desk: p.crust, face: p.base, faceAlt: p.surface0, sunken: p.mantle, hi: p.surface2, lo: p.crust, edge: p.surface2,
        title1: p.surface0, title2: p.surface0, text: p.text, titleText: p.text, textDim: p.subtext0,
        accent: p.mauve, accent2: p.blue, accent3: p.peach, danger: p.red, ok: p.green,
        selectText: Tone.contrast(p.crust, p.mauve) >= Tone.contrast("#ffffff", p.mauve) ? p.crust : "#ffffff"
    });
}

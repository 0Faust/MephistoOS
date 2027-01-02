.pragma library
// Mosaic's widgets are stained glass: the colours of the panes out of the wallpaper's three
// (scripts/wallpaper-color.py --panes) and how a disk is cut into panes. Pure: tests/test_panes.py.

function rgb(hex) {
    return [1, 3, 5].map(i => parseInt(hex.substr(i, 2), 16) / 255);
}
function hex(c) {
    return "#" + c.map(v => ("0" + Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)).slice(-2)).join("");
}
function over(top, alpha, under) {
    return top.map((v, i) => v * alpha + under[i] * (1 - alpha));
}
function lum(c) {
    const f = c.map(v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4));
    return 0.2126 * f[0] + 0.7152 * f[1] + 0.0722 * f[2];
}
function contrast(a, b) {
    const x = lum(a), y = lum(b);
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
}
function hsl(c) {
    const M = Math.max(...c), m = Math.min(...c), d = M - m, l = (M + m) / 2;
    const h = !d ? 0 : M === c[0] ? ((c[1] - c[2]) / d + 6) % 6 : M === c[1] ? (c[2] - c[0]) / d + 2 : (c[0] - c[1]) / d + 4;
    return [h * 60, d ? d / (1 - Math.abs(2 * l - 1)) : 0, l];
}
function fromHsl(h, s, l) {
    const f = n => {
        const k = (n + h / 30 + 120) % 12;
        return l - s * Math.min(l, 1 - l) * Math.max(-1, Math.min(k - 3, 9 - k, 1));
    };
    return [f(0), f(8), f(4)];
}

const WHITE = [1, 1, 1], BLACK = [0, 0, 0], INK = [0.05, 0.07, 0.08];
const DIM = 0.84;       // the dim text: so much of the ink over the pane
const ENOUGH = 4.55;

// can both inks be read on every one of these grounds?
function reads(ink, dim, grounds) {
    return grounds.every(g => contrast(ink, g) >= ENOUGH && contrast(dim, g) >= ENOUGH);
}
function pane(c, end, alpha, ink, dim) {
    return {"top": hex(c), "end": hex(end), "alpha": alpha, "ink": hex(ink), "dim": hex(dim)};
}
// a full pane: its two colours (a light corner, a deeper one), its ink
function full(h, s, dark) {
    const top = l => fromHsl(h, s, l + 0.05), end = l => fromHsl((h + 8) % 360, s, l - 0.09);
    // the dim ink out of the middle of the two
    const dim = (ink, l) => over(ink, DIM, fromHsl(h, s, l - 0.02));
    let l = 0.5;
    while (l > 0.12 && !reads(WHITE, dim(WHITE, l), [top(l), end(l)]))
        l -= 0.01;
    // an orange, a yellow or a green would have to go mud-dark for white words: it stays bright, its words dark
    if (l < 0.34) {
        let b = 0.5;
        while (b < 0.85 && !reads(INK, dim(INK, b), [top(b), end(b)]))
            b += 0.01;
        return pane(top(b), end(b), 1, INK, dim(INK, b));
    }
    return pane(top(l), end(l), 1, WHITE, dim(WHITE, l));
}
// a clear pane: the wallpaper shows through as much as the words allow, whatever is behind
function clear(h, s, l, dark, solid) {
    const ink = dark ? [0.96, 0.96, 0.975] : [0.07, 0.1, 0.14];
    // a colour too bright for the words even when nothing shows through goes deeper (by day: paler)
    for (; l > 0 && l < 1; l += dark ? -0.01 : 0.01) {
        const c = fromHsl(h, s, l), dim = over(ink, DIM, c);
        if (!reads(ink, dim, [c]))
            continue;
        let a = solid ? 1 : 0.6;
        while (a < 1 && !reads(ink, dim, [over(c, a, WHITE), over(c, a, BLACK)]))
            a += 0.02;
        return pane(c, c, Math.min(1, a), ink, dim);
    }
    return pane(dark ? BLACK : WHITE, dark ? BLACK : WHITE, 1, ink, ink);
}
// tones: three "#rrggbb" of the wallpaper; calm: no full panes; solid: nothing shows through
function colours(tones, dark, calm, solid) {
    const t = [0, 1, 2].map(i => hsl(rgb(/^#[0-9a-f]{6}$/i.test((tones || [])[i] || "") ? tones[i] : ["#4a7bb0", "#68717c", "#4a9bb0"][i])));
    const out = {};
    ["a", "b", "c"].forEach((n, i) => {
        const h = t[i][0], s = t[i][1];
        out["t" + n] = clear(h, s * 0.75, dark ? 0.19 : 0.85, dark, solid);
        out[n] = calm ? clear(h, s * 0.85, dark ? 0.25 : 0.78, dark, solid) : full(h, s, dark);
        // the colour itself on clear glass: thin bars, ticks, the surface of a level
        out["mark" + n] = hex(fromHsl(h, s, dark ? 0.62 : 0.42));
    });
    out.glass = clear(t[0][0], Math.min(0.2, t[0][1]), dark ? 0.09 : 0.97, dark, solid);
    // what a level fills its pane with (memory, a download): under the clear pane's own words
    let l = dark ? 0.32 : 0.72;
    const fill = () => fromHsl(t[0][0], t[0][1] * 0.9, l);
    while (l > 0 && l < 1 && !reads(rgb(out.ta.ink), rgb(out.ta.dim), [fill()]))
        l += dark ? -0.01 : 0.01;
    out.level = hex(fill());
    out.seam = dark ? "#1affffff" : "#80ffffff";
    return out;
}

// ---- a disk as panes: the area of each is its share ----
// kinds: [{id, size}], free, total (bytes) → [{id, size, x, y, w, h}] in parts of the widget. What is
// free stands on the right, the used part is cut largest first; crumbs and all nobody counted are "rest".
function disk(kinds, free, total) {
    if (!(total > 0))
        return [];
    free = Math.max(0, Math.min(total, free));
    const used = total - free, min = total * 0.02;
    const named = (kinds || []).filter(k => k && k.size >= min && k.id !== "rest").sort((a, b) => b.size - a.size).slice(0, 4);
    const sum = named.reduce((a, k) => a + k.size, 0);
    // counted more than the disk says is used (a folder just deleted): in proportion
    const fit = sum > used ? used / sum : 1;
    const list = named.map(k => ({"id": k.id, "size": k.size * fit}));
    const rest = used - sum * fit;
    if (rest >= min)
        list.push({"id": "rest", "size": rest});
    list.sort((a, b) => b.size - a.size);
    const out = [];
    const shown = list.reduce((a, k) => a + k.size, 0);
    // a sliver can't be read or seen: each side keeps some room
    const part = !shown ? 0 : free < min ? 1 : Math.max(0.16, Math.min(0.84, used / total));
    cut(list, 0, 0, part, 1, out);
    if (part < 1)
        out.push({"id": "free", "size": free, "x": part, "y": 0, "w": 1 - part, "h": 1});
    return out;
}
// the first takes its share along the longer side (the widget is about twice as wide as high); words
// lie, so a pane is rather wide than high
function cut(list, x, y, w, h, out) {
    if (!list.length)
        return;
    const sum = list.reduce((a, k) => a + k.size, 0), one = list[0], share = list.length === 1 ? 1 : one.size / sum;
    const across = w * 2 >= h * 3;
    out.push({"id": one.id, "size": one.size, "x": x, "y": y, "w": across ? w * share : w, "h": across ? h : h * share});
    if (across)
        cut(list.slice(1), x + w * share, y, w * (1 - share), h, out);
    else
        cut(list.slice(1), x, y + h * share, w, h * (1 - share), out);
}

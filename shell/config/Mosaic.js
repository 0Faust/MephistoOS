.pragma library

// The Mosaic theme's colours: flat surfaces with a breath of the wallpaper's hue, the accent
// moved along its lightness until it reads. Pure: tests/test_mosaic.py runs it in node.

function _rgb(c) {
    return [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16) / 255);
}
function _hsl(c) {
    const [r, g, b] = _rgb(c);
    const hi = Math.max(r, g, b), lo = Math.min(r, g, b), d = hi - lo, l = (hi + lo) / 2;
    if (!d)
        return [0, 0, l];
    const h = hi === r ? ((g - b) / d + 6) % 6 : hi === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return [h * 60, d / (1 - Math.abs(2 * l - 1)), l];
}
function _hex(h, s, l) {
    const a = s * Math.min(l, 1 - l);
    const f = n => {
        const k = (n + h / 30) % 12;
        return ("0" + Math.round((l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1))) * 255).toString(16)).slice(-2);
    };
    return "#" + f(0) + f(8) + f(4);
}
function _lum(c) {
    const v = _rgb(c).map(x => x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4));
    return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2];
}
function contrast(a, b) {
    const x = _lum(a), y = _lum(b);
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
}
// the colour h, s at the lightness nearest to l (going towards `to`) that reads on every ground
function _reading(h, s, l, to, grounds) {
    const step = to > l ? 0.01 : -0.01;
    let c = _hex(h, s, l);
    while (grounds.some(g => contrast(c, g) < 4.6) && l > 0.01 && l < 0.99) {
        l += step;
        c = _hex(h, s, l);
    }
    return c;
}

// a colour with its own alpha, as Qt writes it
function _clear(c, a) {
    return "#" + ("0" + Math.round(a * 255).toString(16)).slice(-2) + c.slice(1);
}
function _over(top, ground) {
    const a = parseInt(top.slice(1, 3), 16) / 255, t = _rgb("#" + top.slice(3)), g = _rgb(ground);
    return "#" + t.map((v, i) => ("0" + Math.round((v * a + g[i] * (1 - a)) * 255).toString(16)).slice(-2)).join("");
}

// glass: the panels let the blurred wallpaper through; words read on a white and on a black one.
// "liquid": clearer and, at night, deeper: a dark glass can let more through before words drown
function palette(accent, night, glass) {
    const [h, rawS, rawL] = _hsl(/^#[0-9a-f]{6}$/i.test(accent) ? accent : "#3daee9");
    // near black or white the saturation is an accident of rounding: those are greys
    const s = rawL < 0.06 || rawL > 0.96 ? 0 : rawS;
    const grey = s < 0.08;
    const tint = grey ? 0 : night ? 0.16 : 0.34;      // of the surfaces
    const vivid = grey ? 0 : Math.max(0.45, Math.min(night ? 0.78 : 0.82, s));
    const at = l => _hex(h, tint, l);
    const p = night ? {
        desk: at(0.075), face: at(0.115), faceAlt: at(0.165), sunken: at(0.085),
        hi: at(0.26), lo: at(0.06), edge: at(0.23), shadow: "#000000",
        title1: at(0.15), title2: at(0.15), soft: _hex(h, vivid * 0.55, 0.22),
        danger: "#ff8a80", ok: "#81c995", accent3: "#fdd663"
    } : {
        desk: at(0.90), face: at(0.985), faceAlt: at(0.945), sunken: at(0.925),
        hi: "#ffffff", lo: at(0.86), edge: at(0.85), shadow: at(0.2),
        title1: at(0.945), title2: at(0.945), soft: _hex(h, vivid * 0.8, 0.87),
        danger: "#b3261e", ok: "#146c2e", accent3: "#7a5900"
    };
    const far = night ? 1 : 0;
    const grounds = [p.face, p.faceAlt];
    // what stands over the blur: a panel, a card on it, a picked card
    const liquid = glass === "liquid";
    p.panel = liquid ? _clear(night ? at(0.055) : at(0.99), night ? 0.66 : 0.72) : _clear(p.face, glass ? night ? 0.74 : 0.84 : 1);
    p.card = liquid ? night ? _clear(at(0.7), 0.1) : _clear("#ffffff", 0.42) : glass ? night ? _clear(at(0.5), 0.2) : _clear("#ffffff", 0.5) : _clear(p.faceAlt, 1);
    p.softCard = glass ? night ? _clear(_hex(h, vivid * 0.7, 0.38), liquid ? 0.26 : 0.3) : _clear(_hex(h, vivid * 0.8, 0.8), 0.6) : _clear(p.soft, 1);
    if (glass)
        for (const wall of ["#ffffff", "#000000"]) {
            const panel = _over(p.panel, wall);
            grounds.push(panel, _over(p.card, panel), _over(p.softCard, panel));
        }
    p.text = _hex(h, tint * 0.5, night ? 0.95 : 0.12);
    p.titleText = p.text;
    p.textDim = _reading(h, tint * 0.6, night ? 0.72 : 0.38, far, grounds.concat(p.sunken));
    grounds.length = 2;     // the accent is a fill more than an ink
    p.accent = _reading(h, vivid, night ? Math.max(0.66, Math.min(0.76, rawL)) : Math.max(0.3, Math.min(0.44, rawL)), far, grounds);
    p.accent2 = _reading((h + 40) % 360, vivid * 0.8, night ? 0.72 : 0.4, far, grounds);
    p.accent4 = _reading((h + 320) % 360, vivid * 0.7, night ? 0.72 : 0.4, far, grounds);
    const dark = _hex(h, tint, 0.09);
    p.selectText = contrast(dark, p.accent) >= contrast("#ffffff", p.accent) ? dark : "#ffffff";
    const a = (hue, sat) => _reading(hue, sat, night ? 0.68 : 0.38, far, [p.face]);
    p.ansi = [night ? at(0.2) : p.text, a(4, 0.75), a(140, 0.45), a(44, 0.75), a(214, 0.75), a(290, 0.5), a(186, 0.55), night ? at(0.86) : at(0.45),
        p.textDim, a(8, 0.9), a(140, 0.6), a(44, 0.9), a(214, 0.9), a(290, 0.65), a(186, 0.7), p.text];
    return p;
}

// Start's tiles: each [w, h] in cells at the first place it fits, row by row, so small ones fill
// the holes the big ones leave. → {at: [[x, y], …], rows}
function pack(sizes, cols) {
    const taken = {};
    let rows = 0;
    const at = sizes.map(([w0, h]) => {
        const w = Math.min(w0, cols);
        for (let y = 0; ; y++)
            for (let x = 0; x + w <= cols; x++) {
                let free = true;
                for (let i = 0; free && i < w * h; i++)
                    free = !taken[(x + i % w) + ":" + (y + Math.floor(i / w))];
                if (!free)
                    continue;
                for (let i = 0; i < w * h; i++)
                    taken[(x + i % w) + ":" + (y + Math.floor(i / w))] = true;
                rows = Math.max(rows, y + h);
                return [x, y];
            }
    });
    return { at: at, rows: rows };
}

// ---- Start's groups: [{name, ids}] as saved. «~now» and «~apps» are the two it starts with; a
// tile that is away (no music, an app taken off) keeps its place for when it is back ----

// every tile of `ids` in exactly one group: the new live ones («~…») join the first, apps the last
function grouped(saved, ids) {
    const seen = new Set();
    let out = (Array.isArray(saved) ? saved : []).filter(g => g && Array.isArray(g.ids)).map(g => ({
                name: String(g.name || ""),
                ids: g.ids.filter(id => !seen.has(id) && seen.add(id))
            })).filter(g => g.ids.length);
    if (!out.length)
        out = [{ name: "~now", ids: [] }, { name: "~apps", ids: [] }];
    for (const id of ids)
        if (!seen.has(id)) {
            seen.add(id);
            const live = id[0] === "~";
            (out.find(g => g.name === (live ? "~now" : "~apps")) || out[live ? 0 : out.length - 1]).ids.push(id);
        }
    return out.filter(g => g.ids.length);
}
// what is seen of them now; `at`: the group's place among all
function present(groups, ids) {
    return groups.map((g, i) => ({ name: g.name, at: i, ids: g.ids.filter(id => ids.includes(id)) })).filter(g => g.ids.length);
}
// a tile into group `to` before the tile `before` ("": last); to < 0: into a new group at the end
function moved(groups, id, to, before, name) {
    const out = groups.map(g => ({ name: g.name, ids: g.ids.filter(x => x !== id) }));
    if (to < 0 || to >= out.length)
        out.push({ name: name || "", ids: [id] });
    else {
        const i = before ? out[to].ids.indexOf(before) : -1;
        out[to].ids.splice(i < 0 ? out[to].ids.length : i, 0, id);
    }
    return out.filter(g => g.ids.length);
}
// Ctrl+Shift+arrows: left and right past the next tile seen (and on into the next group), up and
// down into the group above or below, down from the last one into a new group
function stepped(groups, ids, id, way, name) {
    const seen = present(groups, ids), g = seen.findIndex(x => x.ids.includes(id));
    if (g < 0)
        return groups;
    const own = seen[g], i = own.ids.indexOf(id), up = seen[g - 1], down = seen[g + 1];
    if (way === "left")
        return i > 0 ? moved(groups, id, own.at, own.ids[i - 1]) : up ? moved(groups, id, up.at, "") : groups;
    if (way === "right")
        return i < own.ids.length - 1 ? moved(groups, id, own.at, own.ids[i + 2] || "") : down ? moved(groups, id, down.at, down.ids[0]) : groups;
    if (way === "up")
        return up ? moved(groups, id, up.at, "") : groups;
    return down ? moved(groups, id, down.at, "") : own.ids.length > 1 ? moved(groups, id, -1, "", name) : groups;
}
// where all of it stands, px. span(id) → [w, h] in cells; o: {cols, cell, gap, head, space}
function laid(seen, span, o) {
    const at = {}, heads = [], step = o.cell + o.gap;
    let y = 0, n = 0;
    seen.forEach((g, k) => {
        const spans = g.ids.map(span), places = pack(spans, o.cols), top = y + o.head;
        g.ids.forEach((id, i) => {
            const w = Math.min(spans[i][0], o.cols), h = spans[i][1];
            at[id] = { x: places.at[i][0] * step, y: top + places.at[i][1] * step, w: w * step - o.gap, h: h * step - o.gap, n: n++, g: k };
        });
        const bottom = top + places.rows * step - o.gap + o.space;
        heads.push({ name: g.name, at: g.at, y: y, bottom: bottom });
        y = bottom;
    });
    return { heads: heads, at: at, end: y };
}

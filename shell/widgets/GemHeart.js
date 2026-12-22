// Classic battery hearts: 15x14 faceted 16-bit gem heart, drawn in Pixelorama
// (assets/classic/src/gem_heart_v2.pxo). The filled palette follows the wallpaper accent.
.pragma library

var rows = [
    "...####.####...",
    ".#WWpp#.#Wppl#.",
    "#pWppll#lpllrm#",
    "#pplllrrllrrmd#",
    "#lpllrrrlrrmmd#",
    ".#llrrrlmmmdd#.",
    ".#rrmrrmmmddD#.",
    "..#rrmrmmddD#..",
    "..#rmrmmddDD#..",
    "...#rmrmddD#...",
    "....#mmddD#....",
    ".....#mdD#.....",
    "......#d#......",
    ".......#......."
];

var emptyPalette = {
    "#": "#0e080d",
    "W": "#56464e",
    "p": "#483842",
    "l": "#3e2e38",
    "r": "#372832",
    "m": "#2f222b",
    "d": "#271c25",
    "D": "#1e151d"
};

function parse(hex) {
    const s = String(hex || "").replace("#", "");
    if (s.length === 3)
        return [parseInt(s[0] + s[0], 16), parseInt(s[1] + s[1], 16), parseInt(s[2] + s[2], 16)];
    if (s.length !== 6 || /[^0-9a-fA-F]/.test(s))
        return [0xd6, 0x48, 0x56];
    return [parseInt(s.slice(0, 2), 16), parseInt(s.slice(2, 4), 16), parseInt(s.slice(4, 6), 16)];
}

function mix(a, b, t) {
    const x = parse(a);
    const y = parse(b);
    const h = v => ("0" + Math.max(0, Math.min(255, Math.round(v))).toString(16)).slice(-2);
    return "#" + h(x[0] + (y[0] - x[0]) * t) + h(x[1] + (y[1] - x[1]) * t) + h(x[2] + (y[2] - x[2]) * t);
}

function fullPalette(base) {
    const c = mix(base, base, 0);
    return {
        "#": mix(c, "#07050a", 0.92),
        "W": mix(c, "#fffaf2", 0.86),
        "p": mix(c, "#fff4ec", 0.66),
        "l": mix(c, "#ffe4dc", 0.42),
        "r": mix(c, "#ffffff", 0.18),
        "m": c,
        "d": mix(c, "#160812", 0.42),
        "D": mix(c, "#160812", 0.66)
    };
}

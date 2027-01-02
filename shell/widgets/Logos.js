.pragma library

// MephistoOS logos (widgets/MephistoLogo.qml; Settings → Bar → Logo). ASCII bitmaps in the
// Icons.js alphabet ('#' ink, 'o' accent, 'x' accent2, 'y' gold, 'w' white, 'f' lavender,
// 'r' red) plus a few colours of their own that MephistoLogo passes as a palette.

// ---- emblems: 19 wide ----
const emblems = {
    // the horned Mephisto sigil: our own mark, no halo
    sigil: {
        rows: [
            "..#.............#..",
            "..##...........##..",
            "..###.........###..",
            "...##yyyyyyyyy##...",
            "....###########....",
            "...#ooooooooooo#...",
            "..#oo##ooooo##oo#..",
            "..#oo#r#ooo#r#oo#..",
            "..#oo##ooooo##oo#..",
            "...#ooooooooooo#...",
            "....##ooooo##......",
            "......#####........"
        ]
    },
    pill: {
        rows: [
            "....###########....",
            "...#wwooo#xxxxx#...",
            "..#wooooo#xxxxxx#..",
            "..#oooooo#xxxxxw#..",
            "..#oooooo#xxxxxx#..",
            "...#ooooo#xxxxx#...",
            "....###########...."
        ]
    },
    star: {
        rows: [
            "...x.....#.........",
            "..xwx...#w#........",
            "...x....#y#........",
            ".......#yyy#.......",
            ".....##yyyyy##.....",
            "....#yyyywyyyy#....",
            ".....##yyyyy##.....",
            ".......#yyy#.......",
            "........#y#.....x..",
            "........#y#....xwx.",
            ".........#.......x."
        ]
    },
    cd: {
        rows: [
            "......#######......",
            ".....#wwxxxoo#.....",
            "....#wxxyyyooo#....",
            "....#xxy###yoo#....",
            "....#xy##.##yo#....",
            "....#xxy###yox#....",
            "....#oxxyyyxxo#....",
            ".....#ooxxxxo#.....",
            "......#######......"
        ]
    },
    // a white kitty face: pink ears, a heart nose, blush ('p')
    kitty: {
        rows: [
            "..#.............#..",
            "..##...........##..",
            "..#o#.........#o#..",
            "..#oo#########oo#..",
            "..#wwwwwwwwwwwww#..",
            "..#www#wwwww#www#..",
            "..#wpwwwowowwwpw#..",
            "...#wwwwwowwwww#...",
            "....###########...."
        ]
    }
};

// emblem rows; the second argument is kept for older callers
function emblem(name) {
    return (emblems[name] || emblems.sigil).rows;
}
function emblemHasHalo() {
    return false;
}

// ---- pixel wordmarks (the classic wordmark is drawn by MephistoLogo in the title font) ----
// Made by scripts/wordmark-art.py from pixel fonts, on the 9 px title font's grid.
//   windose: white sticker letters, an ink outline, a coloured rim
//   chrome:  Y2K bands white → silver → grey horizon → pink ('s' 'g' 'p'), a sparkle
const wordmarks = {
    windose: {
        scale: 1,
        rows: [
            "xxxxxxxxxxx.............xxxxxx..xxxxxx.......xxxxxx.........xxxxxxxxxxxxxxxx.",
            "x####x####x.............x####x..x####x.......x####x........xx######x#######xx",
            "x#ww###ww#xxxxxxxxxxxxxxx#ww#xxxx#ww#xxxxxxxxx#ww#xxxxxxxxxx##oooo###wwwww##x",
            "x#www#www#################ww###################ww##########x#owoooo#ww###ww#x",
            "x#wwwwwww##wwwww##wwwwww##wwwwww##ww##wwwww##wwwwww##wwwww###oooooo#ww######x",
            "x#ww#w#ww#ww###ww#ww###ww#ww###ww#ww#ww########ww###ww###ww##########wwwww##x",
            "x#ww###ww#wwwwwww#ww#x#ww#ww#x#ww#ww##wwwww##x#ww#x#ww#x#ww##wwwwww######ww#x",
            "x#ww#x#ww#ww######ww###ww#ww#x#ww#ww######ww#x#ww###ww###ww##wwwwww#ww###ww#x",
            "x#ww#x#ww##wwwww##wwwwww##ww#x#ww#ww##wwwww##x##www##wwwww####wwww###wwwww##x",
            "x####x############ww#########x##############xxx############xx######x#######xx",
            "xxxxxxxxxxxxxxxxx#ww#xxxxxxxxxxxxxxxxxxxxxxxx.xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.",
            "................x####x.......................................................",
            "................xxxxxx......................................................."
        ]
    },
    chrome: {
        scale: 1,
        rows: [
            "...............................................................................",
            "####.####...............####....####.........####..........#######.#######..w..",
            "#ww###ww#...............#ww#....#ww#.........#ww#.........##wwwww###wwwww##wyw.",
            "#www#www#################ww###################ww###########ww###ww#ww###ww#.w..",
            "#sssssss##sssss##ssssss##ssssss##ss##sssss##ssssss##sssss##ss#.#ss#ss######....",
            "#gg#g#gg#gg###gg#gg###gg#gg###gg#gg#gg########gg###gg###gg#gg#.#gg##ggggg##....",
            "#ss###ss#sssssss#ss#.#ss#ss#.#ss#ss##sssss##.#ss#.#ss#.#ss#ss#.#ss######ss#....",
            "#pp#.#pp#pp######pp###pp#pp#.#pp#pp######pp#.#pp###pp###pp#pp###pp#pp###pp#....",
            "#pp#.#pp##ppppp##pppppp##pp#.#pp#pp##ppppp##.##ppp##ppppp###ppppp###ppppp##....",
            "####.############pp#########.##############...############.#######.#######.....",
            "................#pp#...........................................................",
            "................####..........................................................."
        ]
    }
};
function wordmark(name) {
    return wordmarks[name] ? wordmarks[name].rows : null;
}
function wordmarkScale(name) {
    return wordmarks[name] ? wordmarks[name].scale : 1;
}

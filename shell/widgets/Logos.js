.pragma library

// MephistoOS logos (widgets/AngelLogo.qml; Settings → Bar → Logo). ASCII bitmaps in the
// Icons.js alphabet ('#' ink, 'o' accent, 'x' accent2, 'y' gold, 'w' white, 'f' lavender,
// 'r' red) plus a few colours of their own that AngelLogo passes as a palette.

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

// ---- pixel wordmarks (the classic wordmark is drawn by AngelLogo in the title font) ----
// Made by scripts/wordmark-art.py from pixel fonts, on the 9 px title font's grid.
//   windose: white sticker letters, an ink outline, a coloured rim
//   chrome:  Y2K bands white → silver → grey horizon → pink ('s' 'g' 'p'), a sparkle
const wordmarks = {
    windose: {
        scale: 1,
        rows: [
            "................................................",
            "................................................",
            "............................xxxxxxxxxxxxxxxxxxx.",
            "............................x##########x######xx",
            ".xxxxxxxxxxxxxxxxxxxxxxxxxxxx#ww##oooo###wwww##x",
            "xx#############x##############ww#owoooo#ww##ww#x",
            "x##wwwww#wwwww###wwwww##wwww##ww#oooooo#ww#####x",
            "x#ww##ww#ww##ww#ww##ww#ww##ww#ww#########wwww##x",
            "x#ww##ww#ww##ww#ww##ww#wwwwww#ww#wwwwww#####ww#x",
            "x#ww##ww#ww##ww#ww##ww#ww#####ww#wwwwww#ww##ww#x",
            "x##wwwww#ww##ww##wwwww##wwwww#ww##wwww###wwww##x",
            "xx##################ww#################x######xx",
            ".xxxxxxxxxxxxxxx#wwwww#xxxxxxxxxxxxxxxxxxxxxxxx.",
            "...............x#######x........................",
            "...............xxxxxxxxx........................"
        ]
    },
    chrome: {
        scale: 1,
        rows: [
            "..................................................",
            "...............................................w..",
            "............................##########.######.wyw.",
            "............................#ww##wwww###wwww##.w..",
            ".#############.##############ww#ww##ww#ww##ww#....",
            "##wwwww#wwwww###wwwww##wwww##ww#ww##ww#ww#####....",
            "#ss##ss#ss##ss#ss##ss#ss##ss#ss#ss##ss##ssss##....",
            "#gg##gg#gg##gg#gg##gg#gggggg#gg#gg##gg#####gg#....",
            "#ss##ss#ss##ss#ss##ss#ss#####ss#ss##ss#ss##ss#....",
            "##ppppp#pp##pp##ppppp##ppppp#pp##pppp###pppp##....",
            ".##################pp#################.######.....",
            "...............#ppppp#............................",
            "...............#######............................"
        ]
    }
};
function wordmark(name) {
    return wordmarks[name] ? wordmarks[name].rows : null;
}
function wordmarkScale(name) {
    return wordmarks[name] ? wordmarks[name].scale : 1;
}

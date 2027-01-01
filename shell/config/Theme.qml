pragma Singleton

import QtQuick
import Quickshell
import qs.config
import "Mosaic.js" as MosaicColors
import "Glass.js" as GlassColors

// Pixel pink palette in the spirit of NEEDY GIRL OVERDOSE.
// Night = "overdose" (night stream). By day the wallpaper and the programs are light and the
// interface wears a day look (dayLooks): mostly not a white one.
Singleton {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property bool autoDark: {
        const h = clock.hours;
        const a = Config.appearance;
        return a.darkFrom > a.lightFrom ? (h >= a.darkFrom || h < a.lightFrom) : (h >= a.darkFrom && h < a.lightFrom);
    }
    // night: the mode itself (the wallpaper's night variant, the lock's sky, what the programs
    // are told). dark: the interface has light text on dark surfaces — at night, and by day
    // in a day look that is dark
    readonly property string appearanceMode: Config.appearance.mode
    readonly property bool night: appearanceMode === "dark" || (appearanceMode === "auto" && autoDark)
    readonly property bool dark: smooth ? night : (relic || mephisto) ? true : night || (!!dayLook && dayLook.dark === true)

    // ---- the day looks (Config.appearance.dayLook): the interface by day ----
    // Each is a whole palette, the scheme's own accent aside. "scheme" = the colour scheme's
    // light half on the zine's paper. `apps: "light"`: the programs get the scheme's light
    // palette (a dark interface over light programs, as Windows' custom mode); the others
    // dress the programs in their own colours. `alpha`: panels no more opaque than this.
    readonly property var dayLooks: ({
            dusk: {
                name: I18n.t("Сумерки", "Dusk"),
                dark: true,
                apps: "light",
                desk: "#343a4a",
                face: "#3d4457",
                faceAlt: "#485068",
                sunken: "#323848",
                text: "#eef1f8",
                textDim: "#b4bac8",
                hi: "#59627a",
                lo: "#2c3140",
                edge: "#1c202b",
                shadow: "#1c202b",
                accent: "#8fb4ff",
                accent2: "#c9b3ff",
                title1: "#4d5670",
                title2: "#4d5670"
            },
            sage: {
                name: I18n.t("Шалфей", "Sage"),
                dark: false,
                desk: "#aab7a0",
                face: "#c5cfbd",
                faceAlt: "#b7c3ae",
                sunken: "#d6ddd0",
                text: "#1c2a22",
                textDim: "#46544b",
                hi: "#d6ddd0",
                lo: "#96a68b",
                edge: "#1c2a22",
                shadow: "#1c2a22",
                accent: "#2f6b4f",
                accent2: "#6b4f1c",
                title1: "#96a68b",
                title2: "#96a68b"
            },
            lavender: {
                name: I18n.t("Лаванда", "Lavender"),
                dark: true,
                desk: "#4a4466",
                face: "#5b5478",
                faceAlt: "#676089",
                sunken: "#4b4563",
                text: "#f4efff",
                textDim: "#cbc4e0",
                hi: "#7a7399",
                lo: "#3f3a57",
                edge: "#231f33",
                shadow: "#231f33",
                accent: "#ffb3e0",
                accent2: "#b3e0ff",
                title1: "#6f6791",
                title2: "#6f6791"
            },
            olive: {
                name: I18n.t("Олива", "Olive"),
                dark: true,
                desk: "#4a5132",
                face: "#5d6540",
                faceAlt: "#69724a",
                sunken: "#4c5334",
                text: "#f3f5e0",
                textDim: "#ced3b4",
                hi: "#7c8558",
                lo: "#3e442a",
                edge: "#22260f",
                shadow: "#22260f",
                accent: "#e8d86a",
                accent2: "#f0b078",
                title1: "#737c50",
                title2: "#737c50"
            },
            amber: {
                name: I18n.t("Янтарь", "Amber"),
                dark: true,
                desk: "#120c04",
                face: "#1a1206",
                faceAlt: "#2a1c08",
                sunken: "#0a0702",
                text: "#ffb000",
                textDim: "#c08400",
                hi: "#3a2606",
                lo: "#0a0702",
                edge: "#7a5200",
                shadow: "#000000",
                accent: "#ffb000",
                accent2: "#ff7a00",
                title1: "#3a2606",
                title2: "#3a2606",
                danger: "#ff5a1f",
                ok: "#ffd866"
            },
            glass: {
                name: I18n.t("Дымчатое стекло", "Smoked glass"),
                dark: true,
                apps: "light",
                alpha: 0.62,
                shadowAlpha: 0.4,
                desk: "#12121a",
                face: "#12121a",
                faceAlt: "#262630",
                sunken: "#08080c",
                text: "#ffffff",
                textDim: "#c8c8d2",
                hi: "#3a3a46",
                lo: "#08080c",
                edge: "#000000",
                shadow: "#000000",
                accent: "#4287fa",
                accent2: "#8fb4ff",
                title1: "#1c1c26",
                title2: "#1c1c26"
            },
            scheme: {
                name: I18n.t("Бумага (по цветовой схеме)", "Paper (the colour scheme's)")
            }
        })
    readonly property string dayLookId: Config.appearance.dayLook in dayLooks ? Config.appearance.dayLook : "dusk"
    // the look on now: null at night, in Relic/Mephisto and for "scheme"
    readonly property var dayLook: night || relic || mephisto || dayLookId === "scheme" ? null : dayLooks[dayLookId]

    function generated(isDark) {
        // the accent "from the wallpaper" is heaven's only: hell wears hell's own, one for every
        // circle (a new picture in hell used to recolour everything, 2026-10-08). Not the
        // circle's: a new Theme.accent re-binds the whole shell, and following the circle made
        // the switch in the dark between circles freeze it for 170–440 ms (the circles' own
        // colours come through Theme.hell*)
        const seed = Qt.color(root.hell ? HellLook.fallback.palette.accent : Config.appearance.customAccent || "#b3262e");
        if (!isDark) {
            // the paper and the ink stay; the wallpaper gives a calm spot colour (a grey one stays grey)
            const sat = seed.hslSaturation < 0.1 ? seed.hslSaturation : Math.min(seed.hslSaturation, 0.55);
            const spot = hex(Qt.hsla(seed.hslHue, sat, 0.56, 1));
            return Object.assign({}, zinePaper, {
                accent: spot,
                accent2: hex(Qt.hsla(seed.hslHue, sat * 0.85, 0.42, 1)),
                title1: spot,
                title2: spot
            });
        }
        const floor = Qt.color(isDark ? "#12141a" : "#fffdf8");
        const ink = Qt.color(isDark ? "#fafafa" : "#202126");
        const faceCol = mix(floor, seed, 0.07);
        const faceAltCol = mix(floor, seed, 0.12);
        // WCAG 2.1 contrast guarantee: lift foreground toward ink until ratio >= minRatio
        const ensureContrast = (fg, bg, minRatio) => {
            let col = Qt.color(fg);
            const target = Qt.color(isDark ? "#ffffff" : "#000000");
            for (let i = 0; i < 14 && _mephistoContrast(col, bg) < minRatio; i++)
                col = mix(col, target, 0.14);
            return col;
        };
        const a = ensureContrast(isDark ? mix(seed, Qt.color("#ffffff"), 0.25) : mix(seed, Qt.color("#161820"), 0.32), faceCol, 4.5);
        const rawAccent2 = !root.hell && /^#[0-9a-f]{6}$/i.test(Config.appearance.customAccent2 || "")
            ? Qt.color(Config.appearance.customAccent2)
            : mix(a, ink, 0.35);
        const a2 = ensureContrast(rawAccent2, faceCol, 4.5);
        const textCol = ensureContrast(ink, faceCol, 7.0);
        const textDimCol = ensureContrast(mix(ink, faceAltCol, 0.34), faceCol, 4.5);
        return {
            desk: hex(mix(floor, seed, 0.06)),
            face: hex(faceCol),
            faceAlt: hex(faceAltCol),
            text: hex(textCol),
            textDim: hex(textDimCol),
            accent: hex(a),
            accent2: hex(a2),
            title1: hex(a),
            title2: hex(a)
        };
    }
    readonly property var flavors: ({
            wallpaper: {
                name: I18n.t("Из обоев", "From wallpaper"),
                dark: generated(true),
                light: generated(false)
            },
            gruvbox: {
                "name": "Gruvbox",
                "dark": {
                    "desk": "#282828",
                    "face": "#3c3836",
                    "faceAlt": "#504945",
                    "text": "#ebdbb2",
                    "textDim": "#a89984",
                    "accent": "#fabd2f",
                    "accent2": "#83a598",
                    "title1": "#fabd2f",
                    "title2": "#83a598"
                },
                "light": {
                    "desk": "#fbf1c7",
                    "face": "#f2e5bc",
                    "faceAlt": "#ebdbb2",
                    "text": "#3c3836",
                    "textDim": "#665c54",
                    "accent": "#9d0006",
                    "accent2": "#076678",
                    "title1": "#9d0006",
                    "title2": "#076678"
                }
            },
            rosepine: {
                "name": "Ros\u00e9 Pine",
                "dark": {
                    "desk": "#191724",
                    "face": "#1f1d2e",
                    "faceAlt": "#26233a",
                    "text": "#e0def4",
                    "textDim": "#908caa",
                    "accent": "#ebbcba",
                    "accent2": "#c4a7e7",
                    "title1": "#ebbcba",
                    "title2": "#c4a7e7"
                },
                "light": {
                    "desk": "#faf4ed",
                    "face": "#fffaf3",
                    "faceAlt": "#f2e9e1",
                    "text": "#575279",
                    "textDim": "#797593",
                    "accent": "#b4637a",
                    "accent2": "#286983",
                    "title1": "#b4637a",
                    "title2": "#286983"
                }
            },
            catppuccin: {
                "name": "Catppuccin",
                "dark": {
                    "desk": "#1e1e2e",
                    "face": "#313244",
                    "faceAlt": "#45475a",
                    "text": "#cdd6f4",
                    "textDim": "#a6adc8",
                    "accent": "#cba6f7",
                    "accent2": "#89b4fa",
                    "title1": "#cba6f7",
                    "title2": "#89b4fa"
                },
                "light": {
                    "desk": "#eff1f5",
                    "face": "#e6e9ef",
                    "faceAlt": "#ccd0da",
                    "text": "#4c4f69",
                    "textDim": "#6c6f85",
                    "accent": "#8839ef",
                    "accent2": "#1e66f5",
                    "title1": "#8839ef",
                    "title2": "#1e66f5"
                }
            },
            nord: {
                "name": "Nord",
                "dark": {
                    "desk": "#2e3440",
                    "face": "#3b4252",
                    "faceAlt": "#434c5e",
                    "text": "#eceff4",
                    "textDim": "#d8dee9",
                    "accent": "#88c0d0",
                    "accent2": "#b48ead",
                    "title1": "#88c0d0",
                    "title2": "#b48ead"
                },
                "light": {
                    "desk": "#eceff4",
                    "face": "#e5e9f0",
                    "faceAlt": "#d8dee9",
                    "text": "#2e3440",
                    "textDim": "#4c566a",
                    "accent": "#5e81ac",
                    "accent2": "#8f3f71",
                    "title1": "#5e81ac",
                    "title2": "#8f3f71"
                }
            },
            dracula: {
                "name": "Dracula",
                "dark": {
                    "desk": "#282a36",
                    "face": "#343746",
                    "faceAlt": "#44475a",
                    "text": "#f8f8f2",
                    "textDim": "#b8b8d2",
                    "accent": "#bd93f9",
                    "accent2": "#ff79c6",
                    "title1": "#bd93f9",
                    "title2": "#ff79c6"
                },
                "light": {
                    "desk": "#f8f8f2",
                    "face": "#efedf7",
                    "faceAlt": "#e4dff0",
                    "text": "#282a36",
                    "textDim": "#6272a4",
                    "accent": "#7045ad",
                    "accent2": "#a52d76",
                    "title1": "#7045ad",
                    "title2": "#a52d76"
                }
            },
            tokyonight: {
                "name": "Tokyo Night",
                "dark": {
                    "desk": "#1a1b26",
                    "face": "#24283b",
                    "faceAlt": "#414868",
                    "text": "#c0caf5",
                    "textDim": "#a9b1d6",
                    "accent": "#7aa2f7",
                    "accent2": "#bb9af7",
                    "title1": "#7aa2f7",
                    "title2": "#bb9af7"
                },
                "light": {
                    "desk": "#d5d6db",
                    "face": "#e1e2e7",
                    "faceAlt": "#c4c8da",
                    "text": "#343b58",
                    "textDim": "#565f89",
                    "accent": "#34548a",
                    "accent2": "#5a4a78",
                    "title1": "#34548a",
                    "title2": "#5a4a78"
                }
            },
            solarized: {
                "name": "Solarized",
                "dark": {
                    "desk": "#002b36",
                    "face": "#073642",
                    "faceAlt": "#164956",
                    "text": "#fdf6e3",
                    "textDim": "#93a1a1",
                    "accent": "#b58900",
                    "accent2": "#2aa198",
                    "title1": "#b58900",
                    "title2": "#2aa198"
                },
                "light": {
                    "desk": "#fdf6e3",
                    "face": "#eee8d5",
                    "faceAlt": "#e1dbc8",
                    "text": "#586e75",
                    "textDim": "#657b83",
                    "accent": "#9c7100",
                    "accent2": "#007e78",
                    "title1": "#9c7100",
                    "title2": "#007e78"
                }
            },
            everforest: {
                "name": "Everforest",
                "dark": {
                    "desk": "#2d353b",
                    "face": "#343f44",
                    "faceAlt": "#475258",
                    "text": "#d3c6aa",
                    "textDim": "#9da9a0",
                    "accent": "#a7c080",
                    "accent2": "#83c092",
                    "title1": "#a7c080",
                    "title2": "#83c092"
                },
                "light": {
                    "desk": "#fdf6e3",
                    "face": "#f3ead3",
                    "faceAlt": "#e5dfc5",
                    "text": "#5c6a72",
                    "textDim": "#708089",
                    "accent": "#557529",
                    "accent2": "#287b65",
                    "title1": "#557529",
                    "title2": "#287b65"
                }
            },
            bubblegum: {
                name: "Bubblegum",
                light: {
                    accent: "#c92a7a",
                    accent2: "#1a72a0",
                    title1: "#c92a7a",
                    title2: "#7d5cc4"
                },
                dark: {
                    accent: "#ff5cad",
                    accent2: "#4fe3ff",
                    title1: "#ff4fa3",
                    title2: "#7b4dff"
                }
            },
            overdose: {
                name: "Overdose",
                light: {
                    accent: "#fb407f",
                    accent2: "#7b4fc9",
                    title1: "#fb407f",
                    title2: "#fb407f"
                },
                dark: {
                    accent: "#ff2e7e",
                    accent2: "#b36bff",
                    title1: "#d4145a",
                    title2: "#5b1a8f"
                }
            },
            mephisto: {
                name: I18n.t("Мефисто", "Mephisto"),
                light: {
                    accent: "#8f1d26",
                    accent2: "#6b4a2a",
                    title1: "#8f1d26",
                    title2: "#6b4a2a"
                },
                dark: {
                    accent: "#b3262e",
                    accent2: "#d8b36a",
                    title1: "#b3262e",
                    title2: "#d8b36a"
                }
            }
        })

    // the light theme's paper (2026-10-12, "Зин"): kraft desk, cream paper, ink for the text, the
    // outline and the shadow. Boxes are flat (Theme.zine): no bevels, an outline and a solid shadow
    readonly property var zinePaper: ({
            desk: "#e6dabf",
            face: "#fbf5e6",
            faceAlt: "#efe5cc",
            sunken: "#fffdf6",
            text: "#17141f",
            textDim: "#5d5666"
        })
    readonly property var legacyBase: legacyFor(dark)
    function legacyFor(isDark) {
        return isDark ? ({
                desk: "#1a0f24",
                face: "#241432",
                faceAlt: "#2f1a42",
                sunken: "#150b1e",
                text: "#ffe1f1",
                textDim: "#a987b8",
                titleText: "#ffffff",
                hi: "#4a2c63",
                lo: "#0e0716",
                edge: "#07030b",
                accent3: "#ffe066",
                accent4: "#a57cff",
                danger: "#ff4f6d",
                ok: "#57e3a2",
                selectText: "#1a0d24",
                shadow: "#000000",
                ansi: ["#2a1838", "#ff4f6d", "#57e3a2", "#ffe066", "#7b8cff", "#ff5cad", "#4fe3ff", "#e8cfe0", "#6b4f7d", "#ff7a93", "#8af0c0", "#fff0a0", "#a3b0ff", "#ff9fd0", "#9ff0ff", "#ffffff"]
            }) : Object.assign({}, zinePaper, {
                titleText: "#ffffff",
                // lines drawn by hand (separators, grooves): the kraft's own shades
                hi: "#fffdf6",
                lo: "#cfc2a0",
                edge: "#17141f",
                accent3: "#976000",
                accent4: "#7d5cc4",
                danger: "#c8264b",
                ok: "#137a52",
                selectText: "#ffffff",
                shadow: "#17141f",
                // on a light background: every colour readable as text (white is a mid grey, as GitHub Light's)
                ansi: ["#17141f", "#c8264b", "#137a52", "#976000", "#3d4fc0", "#b0207a", "#0f6f8a", "#6e6080", "#8f7ca0", "#e0305a", "#1f9468", "#b07a00", "#5a6be0", "#d0308a", "#178aa8", "#8f7ca0"]
            });
    }
    // the chosen flavour's colours in either mode, whichever is on now (the wizard's previews)
    function paletteFor(isDark) {
        if (mephisto)
            return mephistoFor(isDark);
        if (relic)
            return relicFor(isDark);
        if (mosaic)
            return MosaicColors.palette(hex(Qt.color(schemeFlavor.accent)), isDark);
        if (serp)
            return glassWall(isDark);
        const look = isDark || dayLookId === "scheme" ? null : dayLooks[dayLookId];
        if (look)
            return Object.assign({}, legacyFor(look.dark), look);
        const f = (flavors[Config.appearance.flavor] || flavors.overdose)[isDark ? "dark" : "light"];
        return f.desk ? f : Object.assign({}, legacyFor(isDark), f);
    }
    readonly property var schemeFlavor: (flavors[Config.appearance.flavor] || flavors.overdose)[night ? "dark" : "light"]
    readonly property var flavor: dayLook || schemeFlavor

    // Relic / Sanctum: the active colour roles are isolated from the user's chosen flavour.
    // The demon's realm retains its own HellLook palette, rather than repainting story scenes.
    readonly property bool relic: Config.relicSkin && realm !== "hell"
    readonly property bool relicDark: relic
    readonly property color relicGold: "#e5b34b"
    readonly property color relicGoldBright: "#ffd67a"   // the picked thing among gold ones
    readonly property color relicCrimson: "#a61d2b"
    // the Relic's forged bronze between the gold and the iron: frames, rules, dividers
    readonly property color relicBronze: "#79502f"
    // Sanctum ink and recessed well tokens (dark-only gothic reliquary)
    readonly property color relicInk: "#faecc8"
    readonly property color relicInkDim: "#e5c9a8"
    readonly property color relicWell: "#1a0b0f"
    function relicFor(isDark) {
        return ({
            desk: "#12080b", face: "#221116", faceAlt: "#32171e", sunken: "#15090c",
            text: "#f4e6cf", textDim: "#b39788", titleText: "#f4e6cf",
            hi: "#4a222b", lo: "#090406", edge: "#090406", shadow: "#090406",
            accent: "#a61d2b", accent2: "#e5b34b", accent3: "#e5b34b", accent4: "#b39788",
            title1: "#32171e", title2: "#221116", danger: "#a61d2b", ok: "#e5b34b",
            selectText: "#fff8ef",
            ansi: ["#15090c", "#a61d2b", "#a5b28a", "#e5b34b", "#9a8eb9", "#bc879d", "#94afb1", "#f4e6cf", "#b39788", "#e25866", "#becda2", "#ecc46e", "#b3a3d0", "#df9bad", "#b4d5cf", "#fff8ef"]
        });
    }
    readonly property var relicPalette: relicFor(night)

    // Mephisto: 16-bit infernal chancery & tavern skin.
    // Adapts its 5-tone flame ramp perceptually from Config.appearance.customAccent (preserving
    // cold hues on blue/green wallpapers) and switches between black basalt (night) and
    // scorched ash stone (day). Every text surface is verified >= 4.61:1 WCAG 2.1.
    readonly property bool mephisto: Config.mephistoSkin && realm !== "hell"
    readonly property bool serp: Config.serpSkin && realm !== "hell"
    // Mosaic: Windows 10's taskbar and tiles, Plasma's frames, Material's colours from the
    // wallpaper (Mosaic.js). `smooth`: a look without pixel art, the shared windows drop theirs
    readonly property bool mosaic: Config.mosaicSkin && realm !== "hell"
    readonly property bool smooth: serp || mosaic
    readonly property var mosaicPalette: MosaicColors.palette(hex(Qt.color(schemeFlavor.accent)), night)
    // Serpantinum: coloured glass (Glass.js, widgets/GlassPlate)
    // the skin's own palette (services/Serp: the serpent's, or a preset's colours at night); null: the wallpaper's
    property var glassChoice: null
    // out of the wallpaper: its ground and three bright colours; another colour scheme, or an accent
    // picked by hand, gives only its accent
    function glassWall(isDark) {
        const own = Config.appearance.flavor === "wallpaper" ? GlassColors.wall(Config.appearance.wallTones, isDark) : null;
        return own || GlassColors.palette(hex(Qt.color(schemeFlavor.accent)), isDark);
    }
    // the colours are changing with the wallpaper: the glass flows into them (GlassPlate, Serpent)
    property bool glassFlows: false
    readonly property var glassPalette: glassChoice === "serpent" ? GlassColors.serpent(night) : glassChoice && night ? GlassColors.preset(glassChoice) : glassWall(night)
    readonly property color soft: mosaic ? mosaicPalette.soft : mix(face, accent, 0.25)   // a tonal fill: picked rows, tiles
    readonly property int radius: mosaic ? 8 : serp ? 14 : 0
    // the ground of a card or a list inside a panel: a dark well, in Mosaic a flat surface
    readonly property color well: mosaic ? faceAlt : serp ? Qt.alpha(sunken, 0.55) : mix(sunken, "#000000", 0.36)
    readonly property color mephistoParchment: "#b3835a"
    readonly property color mephistoParchmentHi: "#c4966c"
    readonly property color mephistoParchmentLo: "#875634"
    readonly property color mephistoParchmentEdge: "#3b1f11"
    readonly property color mephistoParchmentInk: "#180c07"
    readonly property color mephistoParchmentDim: "#4a2a18"

    function _mephistoShortestDelta(hDeg, targetDeg) {
        return ((targetDeg - hDeg + 540) % 360) - 180;
    }
    function _mephistoContrast(c1, c2) {
        const l1 = luminance(typeof c1 === "string" ? Qt.color(c1) : c1);
        const l2 = luminance(typeof c2 === "string" ? Qt.color(c2) : c2);
        return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
    }
    function _mephistoBestInk(bg) {
        const darkInk = "#0b0a0d";
        const lightInk = "#fff9f0";
        return _mephistoContrast(darkInk, bg) >= _mephistoContrast(lightInk, bg) ? darkInk : lightInk;
    }
    function mephistoFlameRamp(seedHex) {
        const seed = Qt.color(seedHex || "#f4742a");
        let hDeg = seed.hslHue >= 0 ? seed.hslHue * 360.0 : 22.0;
        let sat = seed.hslSaturation;
        if (sat < 0.08) {
            hDeg = 22.0;
            sat = 0.90;
        }
        let hiTarget = 54.0;
        let shTarget = 350.0;
        if (hDeg >= 160 && hDeg < 255) {
            hiTarget = 190.0;
            shTarget = 248.0;
        } else if (hDeg >= 255 && hDeg < 325) {
            hiTarget = 315.0;
            shTarget = 252.0;
        } else if (hDeg >= 75 && hDeg < 160) {
            hiTarget = 68.0;
            shTarget = 175.0;
        }
        const dhHi = Math.max(-36.0, Math.min(36.0, _mephistoShortestDelta(hDeg, hiTarget)));
        const dhSh = Math.max(-36.0, Math.min(36.0, _mephistoShortestDelta(hDeg, shTarget)));
        const s = Math.max(0.76, Math.min(0.95, sat));
        const normH = deg => (((deg % 360) + 360) % 360) / 360.0;
        let midL = 0.56;
        let mid = Qt.hsla(normH(hDeg), s, midL, 1);
        while (Math.max(_mephistoContrast("#0b0a0d", mid), _mephistoContrast("#fff9f0", mid)) < 4.60 && midL < 0.64) {
            midL += 0.02;
            mid = Qt.hsla(normH(hDeg), s, midL, 1);
        }
        return [
            hex(Qt.hsla(normH(hDeg + dhSh * 0.85), Math.max(0.65, s - 0.10), 0.22, 1)),
            hex(Qt.hsla(normH(hDeg + dhSh * 0.45), Math.max(0.72, s - 0.04), 0.36, 1)),
            hex(mid),
            hex(Qt.hsla(normH(hDeg + dhHi * 0.55), Math.min(0.98, s + 0.04), 0.70, 1)),
            hex(Qt.hsla(normH(hDeg + dhHi * 0.95), Math.min(1.00, s + 0.05), 0.85, 1))
        ];
    }
    // Unified Level A noble forged-obsidian & restrained copper-ember palette (zero eye-bleeding neon).
    readonly property var mephistoFlame: ["#5e1c16", "#9c341a", "#d45c2a", "#e09648", "#f0c472"]
    function mephistoFor(isNight) {
        const ramp = mephistoFlame;
        const selInk = "#0c0606";
        if (isNight) {
            return ({
                desk: "#110c0d", face: "#181113", faceAlt: "#261b1d", sunken: "#0b0708",
                text: "#f2e8de", textDim: "#baa89d", titleText: "#f2e8de",
                hi: "#5c403c", lo: "#090607", edge: "#070506", shadow: "#040304",
                accent: ramp[2], accent2: ramp[3], accent3: ramp[1], accent4: ramp[4],
                title1: "#261b1d", title2: "#181113", danger: "#e0382e", ok: "#a8b862",
                selectText: selInk,
                ansi: ["#0b0708", "#d93b2b", "#a8b862", "#f59e36", "#c46338", "#c94a38", "#d98245", "#f2e8de", "#8c776e", "#f05a3a", "#c6d47d", "#ffd978", "#e87e45", "#e86224", "#f5b868", "#fff6eb"]
            });
        }
        return ({
            desk: "#22191a", face: "#2c2022", faceAlt: "#3b2c2e", sunken: "#1a1314",
            text: "#f7eee5", textDim: "#d4c6bc", titleText: "#f7eee5",
            hi: "#6e4e49", lo: "#120c0d", edge: "#0d0809", shadow: "#080506",
            accent: ramp[2], accent2: ramp[3], accent3: ramp[1], accent4: ramp[4],
            title1: "#3b2c2e", title2: "#2c2022", danger: "#e0382e", ok: "#b2c26b",
            selectText: selInk,
            ansi: ["#1a1314", "#d93b2b", "#b2c26b", "#f59e36", "#c46338", "#c94a38", "#d98245", "#f7eee5", "#a89288", "#f05a3a", "#c6d47d", "#ffd978", "#e87e45", "#e86224", "#f5b868", "#fff6eb"]
        });
    }
    readonly property var mephistoPalette: mephistoFor(night)
    // a palette with its own paper (a named scheme, a day look) over the legacy roles: what it
    // doesn't say — the outline, the shadow, the 16 colours — comes from what it does
    function baseOf(fl, isDark, isNight) {
        const legacy = legacyFor(isDark);
        if (!fl.desk)
            return legacy;
        return Object.assign({}, legacy, {
            sunken: fl.desk,
            hi: isDark ? hex(mix(Qt.color(fl.faceAlt), Qt.color(fl.text), 0.16)) : fl.faceAlt,
            lo: fl.desk,
            edge: isNight ? hex(Qt.darker(Qt.color(fl.desk), 1.35)) : fl.text,
            shadow: isNight ? legacy.shadow : fl.text,
            selectText: isDark ? fl.desk : "#ffffff",
            accent3: fl.accent2,
            accent4: fl.accent2,
            ansi: [fl.desk, "#e36b78", "#8eaf73", "#d8b56b", fl.accent2, fl.accent, "#72b7b0", fl.text, fl.textDim, "#f58b98", "#aacf93", "#efd18b", fl.accent2, fl.accent, "#92d7d0", fl.text]
        }, fl);
    }
    readonly property var base: mosaic ? mosaicPalette : serp ? glassPalette : mephisto ? mephistoPalette : relic ? relicPalette : baseOf(flavor, dark, night)
    readonly property color menuSurface: (relic || mephisto || smooth) ? face : mix(face, accent, dark ? 0.08 : 0.04)
    readonly property color menuHeader: (relic || mephisto || smooth) ? faceAlt : mix(faceAlt, accent, dark ? 0.16 : 0.10)
    readonly property color classicTitle1: mix(menuHeader, accent, dark ? 0.16 : 0.10)
    readonly property color classicTitle2: menuHeader
    readonly property color menuBorder: smooth ? edge : mephisto ? accent : relic ? relicGold : mix(faceAlt, accent, 0.32)

    // ---- tokens ----
    readonly property color desk: base.desk
    readonly property color face: base.face
    readonly property color faceAlt: base.faceAlt
    readonly property color sunken: base.sunken
    // Accessibility → Contrast: text toward black or white, dim text nearly as strong, crisper edges
    readonly property bool highContrast: Config.ready && !!Config.appearance.highContrast
    readonly property color text: highContrast ? mix(base.text, dark ? "#ffffff" : "#000000", 0.6) : base.text
    readonly property color textDim: highContrast ? mix(base.textDim, text, 0.7) : base.textDim
    // on a window's title plate by day (PxWindow): the text colour if it reads there
    readonly property color titleText: (relic || mephisto || smooth) ? base.titleText : zine ? inkOn(title1) : base.text
    readonly property color hi: base.hi
    readonly property color lo: highContrast ? mix(base.lo, dark ? "#ffffff" : "#000000", 0.35) : base.lo
    readonly property color edge: highContrast ? mix(base.edge, dark ? "#ffffff" : "#000000", 0.35) : base.edge
    readonly property color accent: (relic || mephisto || smooth) ? base.accent : flavor.accent
    // a figure or a word that stands out: Relic's crimson is too dark to read small, its gold is not
    readonly property color mark: relic ? relicGold : accent
    readonly property color accent2: (relic || mephisto || smooth) ? base.accent2 : flavor.accent2
    readonly property color accent3: base.accent3
    readonly property color accent4: base.accent4
    readonly property color title1: (relic || mephisto || smooth) ? base.title1 : flavor.title1
    readonly property color title2: (relic || mephisto || smooth) ? base.title2 : flavor.title2
    readonly property color danger: base.danger
    readonly property color ok: base.ok
    readonly property color select: accent
    // the zine's spot colour may be a light one: ink on it then, white on a deep one
    readonly property color selectText: (relic || mephisto || smooth) ? base.selectText : zine ? (luminance(accent) > 0.3 ? "#17141f" : "#ffffff") : base.selectText
    readonly property color shadow: base.shadow
    // by day the interface is a zine: flat boxes (widgets/PxBox), an outline, a solid shadow
    // (a dark day look wears the night's painted chrome)
    readonly property bool zine: !dark && !relic && !mephisto && !smooth
    // the taskbar's icon keys sit flat inside the recessed studio tray bay in Classic dark
    // (Relic, Mephisto and the zine also draw flat keys)
    readonly property bool barKeyFrame: false
    readonly property real shadowAlpha: zine ? (dayLook && dayLook.shadowAlpha || 1) : dark ? 0.55 : 0.35
    // the system icon theme changed under a running shell (ThemeExport counts it): image://icon/
    // urls don't name the theme, so the image cache kept handing out the old icons until a
    // restart. A bumped count makes every url new; Quickshell's provider reads "?fallback=" only
    // when the icon itself is missing, so the name after it is a mere marker.
    property int iconRev: 0
    function iconPath(name, check) {
        const p = Quickshell.iconPath(name, check);
        return p && iconRev && !p.includes("?") ? p + "?fallback=angelos-rev-" + iconRev : p;
    }
    // Relic and Mephisto always use crisp pixel glyphs; other skins keep the user's choice.
    // the painted chrome (widgets/SkinPlate, art/chrome): a set of plates for each of the pixel
    // looks; "" = flat boxes (hell, the smooth looks, a light day look)
    readonly property string plates: smooth || realm === "hell" ? "" : mephisto ? "mephisto" : relic ? "relic" : dark ? "classic" : ""
    readonly property int plateScale: Math.max(1, Math.round(u / 2))
    // the painted icons (assets/icons, art/icons): a set for each of the pixel looks; "" = none
    readonly property string iconArt: smooth || realm === "hell" ? "" : mephisto ? "mephisto" : relic ? "relic" : iconStyle === "mephisto" ? "classic" : ""
    readonly property string iconStyle: (relic || mephisto || smooth) ? "mephisto" : (Config.appearance.iconStyle === "angelos" ? "mephisto" : Config.appearance.iconStyle || "mephisto")
    // the shell's own windows and menus (PxWindow, MenuLook)
    readonly property color popShadow: Qt.alpha(shadow, shadowAlpha)
    readonly property var ansi: base.ansi

    // translucent panel background (blur shows through; Mephisto is strictly opaque pixel art, zero blur)
    readonly property real panelAlpha: mosaic ? (Config.appearance.blur ? 0.94 : 1) : mephisto ? 1.0 : relic ? Math.max(0.96, Config.appearance.blur ? Config.appearance.opacity : 1) : Math.min(dayLook && dayLook.alpha || 1, Config.appearance.blur ? Config.appearance.opacity : 1)
    readonly property color panel: Qt.alpha(face, panelAlpha)
    readonly property color panelAlt: Qt.alpha(faceAlt, panelAlpha)
    readonly property color pixelHover: mix(face, text, highContrast ? 0.18 : 0.08)
    readonly property color pixelSelected: mix(face, accent, highContrast ? 0.33 : 0.20)
    readonly property color pixelDivider: mix(face, text, highContrast ? 0.55 : 0.23)

    // Settings skins take their colours from the active palette, including wallpaper colours.
    readonly property color ngoPink: accent
    readonly property color ngoLilac: accent2
    readonly property color ngoMint: mix(accent2, face, dark ? 0.38 : 0.2)
    readonly property color ngoInk: text
    readonly property color ngoPaper: face
    readonly property color ngoPaperText: text
    readonly property color ngoSticker: dark ? faceAlt : face

    // Only controls inside SettingsView inherit its skin.
    // under a frame scaled by a fraction (a zoomed desktop widget): native glyphs would be
    // resampled as a texture and smear, so PxText draws them with Qt instead (#83)
    function zoomedFor(item) {
        for (let p = item; p; p = p.parent)
            if (p.zoomedFrame !== undefined)
                return p.zoomedFrame === true;
        return false;
    }
    // ---- the P5 settings window (modules/settings/p5): black, paper and the accent ----
    // The window puts settingsSkin "p5" on what it shows; the pixel widgets inside take these
    // colours (and their own P5 shapes), and a catalog's own parts ask tone() for theirs.
    // The dark theme turns the card over: "black" is the ink, "paper" what it is written on, so
    // there the paper is near-black and the ink light (a white card glared at night — the owner).
    readonly property color p5Black: dark ? mix("#ffffff", accent, 0.08) : mix("#000000", accent, 0.07)
    // the papers are greys with a breath of the accent: the accent itself only on what is picked
    // («P5, quieter», decision №15, 25.10)
    function p5Grey(l) {
        return mix(mix("#000000", "#ffffff", l), accent, 0.05);
    }
    readonly property color p5Paper: dark ? p5Grey(0.1) : p5Grey(0.97)
    readonly property color p5White: dark ? p5Grey(0.15) : p5Grey(0.995)
    readonly property color p5Paper2: dark ? p5Grey(0.21) : p5Grey(0.88)
    readonly property color p5Paper3: dark ? p5Grey(0.3) : p5Grey(0.78)
    readonly property color p5Dim: mix(p5Black, dark ? "#000000" : "#ffffff", 0.38)
    // the accent as letters on the paper: darkened (lightened on the dark card) until it reads
    readonly property color p5AccentInk: dark ? mix(accent, "#ffffff", 0.2) : darkTo(accent, 0.18)
    // a colour darkened until its luminance is at most `l` (text on white)
    function darkTo(c, l) {
        let k = 0;
        let x = Qt.color(c);
        while (luminance(x) > l && k < 12) {
            x = mix(x, "#000000", 0.12);
            k++;
        }
        return x;
    }
    function p5For(item) {
        return settingsSkinFor(item) === "p5";
    }
    // a settings look's own colours by the theme's names (face, faceAlt, sunken, text, textDim, edge,
    // lo, hi, ok, danger, accent2…): a new look adds its entry here, and the catalog and the Px
    // widgets inside it take them through toneFor/toneOf; a name a look leaves out is the theme's own
    readonly property var skinTones: ({
            "p5": {
                "face": p5Paper2,
                "faceAlt": p5Paper3,
                "sunken": dark ? mix("#000000", accent, 0.06) : mix("#ffffff", accent, 0.08),
                "text": p5Black,
                "edge": p5Black,
                "lo": p5Black,
                "textDim": p5Dim,
                "hi": "#ffffff",
                "ok": dark ? ok : darkTo(ok, 0.2),
                "danger": dark ? danger : darkTo(danger, 0.2),
                "accent2": dark ? accent2 : darkTo(accent2, 0.2)
            }
        })
    function toneOf(skin, name) {
        const t = skinTones[skin];
        return t && t[name] !== undefined ? t[name] : root[name];
    }
    // the colour `name` in the settings look `item` sits in
    function toneFor(name, item) {
        return toneOf(settingsSkinFor(item), name);
    }
    // the older call: the theme's colour, or the P5 look's
    function tone(name, p5) {
        return p5 ? toneOf("p5", name) : root[name];
    }
    function settingsSkinFor(item) {
        for (let p = item; p; p = p.parent)
            if (p.settingsSkin !== undefined)
                return p.settingsSkin;
        return "classic";
    }
    // on the taskbar: its icons are the plain pixel ones, one colour and one weight in a row
    function onBar(item) {
        for (let p = item; p; p = p.parent)
            if (p.barGround !== undefined)
                return true;
        return false;
    }
    // inside the Settings window in its Windows 11 look (SettingsView.fluent): cards
    function fluentFor(item) {
        for (let p = item; p; p = p.parent)
            if (p.fluent !== undefined)
                return p.fluent === true;
        return false;
    }

    // ---- the two dimensions: heaven and hell ----
    // The desktop widgets live in one of them: heaven (the usual look) or hell while
    // the demon rules (Y2K → Angel or demon → Widgets in hell). DesktopWidgets sets
    // `realm` midway through the widgets' burn, so a widget can simply bind to it:
    //   color: Theme.hell ? Theme.hellEmber : Theme.accent
    // Plugins declare that they draw both in manifest.json: "realms": ["heaven", "hell"].
    property string realm: "heaven"
    readonly property bool hell: false
    // hell's palette: the circle's (config/HellLook.qml, story/circles.json), not the flavour's
    readonly property color hellBody: HellLook.palette.body
    readonly property color hellFace: HellLook.palette.face
    readonly property color hellFaceAlt: HellLook.palette.faceAlt
    readonly property color hellSunken: HellLook.palette.sunken
    readonly property color hellEdge: HellLook.palette.edge
    readonly property color hellHi: HellLook.palette.hi
    readonly property color hellLo: HellLook.palette.lo
    readonly property color hellBlood: HellLook.palette.blood
    readonly property color hellEmber: HellLook.palette.ember
    readonly property color hellFlame: HellLook.palette.flame
    readonly property color hellGold: HellLook.palette.gold
    readonly property color hellText: HellLook.palette.text
    readonly property color hellTextDim: HellLook.palette.textDim
    // calm ground under text and icons, the thin rim of hell's frames, the one accent
    readonly property color hellPlate: HellLook.palette.plate
    readonly property color hellRim: HellLook.palette.rim
    readonly property color hellAccent: HellLook.palette.accent
    readonly property color hellPanel: Qt.alpha(hellBody, Math.max(0.82, panelAlpha))
    // the hell bar's roles (HellLook.barRoles): icons, the hover and the active plate, a
    // sprite's body and its lighter parts — the accent only for a state
    readonly property color hellBarIcon: HellLook.barRole.barIcon
    readonly property color hellBarHover: HellLook.barRole.barHover
    readonly property color hellBarActive: HellLook.barRole.barActive
    readonly property color hellSprite: HellLook.barRole.sprite
    readonly property color hellSpriteHi: HellLook.barRole.spriteHi
    // Jacquard 12 Hell (OFL, data/fonts): Jacquard 12, a pixel blackletter, with the Cyrillic
    // drawn for MephistoOS on its own grid (sources and the build: data/fonts/src/jacquard12-hell).
    // Hell's headings, crisp at 21 px and its multiples (Theme.hellPx).
    readonly property string fontHell: hellFont.status === FontLoader.Ready ? hellFont.name : fontTitle
    function hellPx(n) {
        return 21 * Math.max(1, Math.round(n || 1));
    }
    // what the blackletter can write: Latin, Cyrillic and the usual punctuation (symbols
    // and emoji go in the hell text font). The old name stays for plugins: "latin" meant
    // "Jacquard can draw it" when it had no Cyrillic.
    function hellCovers(text) {
        return /^[\x20-\x7E\u00A0-\u00FF\u0401\u0410-\u044F\u0451\u2013\u2014\u2018\u2019\u201C\u201D\u2022\u2026\u2116]*$/.test(String(text));
    }
    function latin(text) {
        return hellCovers(text);
    }
    function roman(n) {
        n = Math.floor(n);
        if (n <= 0)
            return "N";                     // nulla, the medieval zero
        const r = [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]];
        let s = "";
        for (const [v, c] of r)
            while (n >= v) {
                s += c;
                n -= v;
            }
        return s;
    }
    FontLoader {
        id: hellFont
        source: Qt.resolvedUrl("../data/fonts/Jacquard12Hell-Regular.ttf")
    }
    // Departure Mono (OFL, data/fonts): hell's text — labels, values, her lines. 11 px grid.
    readonly property string fontHellText: hellTextFont.status === FontLoader.Ready ? hellTextFont.name : fontBody
    function hellTextPx(n) {
        return 11 * Math.max(1, Math.round(n || 1));
    }
    FontLoader {
        id: hellTextFont
        source: Qt.resolvedUrl("../data/fonts/DepartureMono-Regular.otf")
    }
    // ---- the P5 settings window's letters (OFL, data/fonts; Latin and Cyrillic) ----
    // its text: Handjet at its bold (a static cut, HandjetP5-Bold), narrow like P5's menus;
    // a size larger than the body's — a narrow face needs it (p5BodyPx)
    readonly property string fontP5Body: p5BodyFont.status === FontLoader.Ready ? p5BodyFont.name : fontBody
    function p5BodyPx(px) {
        return Math.round(px * 1.5);
    }
    // the P5 window's own words (a line's name, its value) a size more again (the owner, 23.10: «шрифт больше»)
    readonly property int p5LabelPx: Math.round(sizeTitle * 1.75)
    FontLoader {
        id: p5BodyFont
        source: Qt.resolvedUrl("../data/fonts/HandjetP5-Bold.ttf")
    }
    FontLoader {
        id: dotGothicFont
        source: Qt.resolvedUrl("../data/fonts/DotGothic16-Regular.ttf")
    }
    // the cut-out letters of its headings: a font per letter, each with Cyrillic (the last
    // four come with MephistoOS's fonts, ~/.local/share/fonts/mephistoos)
    readonly property var p5Ransom: [fontTitle, fontHell, fontP5Body, fontMono, dotGothicFont.status === FontLoader.Ready ? dotGothicFont.name : fontBody, fontHellText, "Press Start 2P", "Monocraft", "Tiny5", fontBody]
    // (hell's lyrics used to have a font of their own; now the headings' — kept for plugins)
    readonly property string fontLyricsHell: fontHell

    // ---- the grimoire's handwriting ----
    // Caveat (OFL, data/fonts; Latin and Cyrillic): while Settings are the demon's book
    // (SettingsView puts its window in scriptWindows), every PxText and field in that window
    // writes by hand, a size larger — a script's small letters need it to read. Elsewhere
    // nothing changes and nothing is looked up (PxText checks scriptWindows first).
    readonly property string fontScript: scriptFont.status === FontLoader.Ready ? scriptFont.name : fontBody
    // the open Settings windows (SettingsView: each adds itself, there can be several)
    property var settingsViews: []
    readonly property var scriptWindows: settingsViews.map(v => v.scriptHost).filter(w => !!w)
    // the windows whose content is re-inked on paper (the grimoire, a circle's dress): their
    // pictures come out as engravings the right way round (widgets/GrimoirePhoto)
    readonly property var inkWindows: settingsViews.map(v => v.inkHost).filter(w => !!w)
    function scriptPx(px) {
        return Math.round(px * 1.38);
    }
    FontLoader {
        id: scriptFont
        source: Qt.resolvedUrl("../data/fonts/Caveat-Variable.ttf")
    }

    // ---- metrics ----
    readonly property int u: Math.max(1, Config.appearance.px)   // one art pixel
    // Integer physical-pixel scaling helper for fractional display scales (125%, 150%):
    // guarantees every art pixel occupies an exact k×k block of physical screen pixels.
    function artScale(dpr) {
        const r = dpr && dpr > 0 ? dpr : 1;
        return Math.max(1, Math.round(u * r)) / r;
    }
    function artScaleV5(dpr) {
        const r = dpr && dpr > 0 ? dpr : 1;
        return Math.max(1, Math.round(r)) / r;
    }
    function snapPx(v, dpr) {
        const r = dpr && dpr > 0 ? dpr : 1;
        return Math.round(v * r) / r;
    }
    // the font scale: ×1, ×1.25 … ×2 (fontPx keeps every size on its font's pixel grid)
    readonly property real fs: Math.max(1, Math.min(3, Config.appearance.fontScale || 1))
    readonly property int gap: u * 4
    readonly property int pad: u * 5
    // How much the text has outgrown the art pixel. Rows, bars and title strips were drawn for
    // body text of 6.5 art pixels (13 px at px 2); bigger fonts (×2) or a smaller pixel (px 1)
    // overflow them. fit(n) = n art pixels, grown with the text when it is bigger than that:
    // the size for anything that holds a line of text. (px 4 with ×1 text: 1, nothing grows.)
    readonly property real textGrowth: Math.max(1, sizeBody / (u * 6.5))
    function fit(n) {
        return Math.round(u * n * textGrowth);
    }
    // the bars (taskbar, top bar, island…): a two-line clock and the Start wordmark fit
    readonly property int barHeight: fit(mosaic ? 22 : 20)

    // ---- fonts (sizes are native multiples so glyphs stay crisp) ----
    readonly property string defaultTitleFont: mosaic ? "Noto Sans" : serp ? "Adwaita Sans" : mephisto || relic ? fontHell : "Pixeloid Sans"
    readonly property string defaultBodyFont: mosaic ? "Noto Sans" : serp ? "Adwaita Sans" : mephisto ? "CozetteVectorBold" : "CozetteVector"
    readonly property string defaultMonoFont: mosaic ? "Noto Sans Mono" : serp ? "Adwaita Mono" : mephisto ? fontHellText : "Pixeloid Mono"
    // Relic's and Mephisto's headings are their blackletter whatever the words are set in
    readonly property string fontTitle: relic || mephisto ? fontHell : ownFont(Config.appearance.fontTitle) || defaultTitleFont
    // small captions: the words' font (a title font has no small size)
    readonly property string fontTiny: smooth || !(relic || mephisto) ? fontTitle : fontBody
    readonly property string fontBody: ownFont(Config.appearance.fontBody) || defaultBodyFont
    readonly property string fontMono: ownFont(Config.appearance.fontMono) || defaultMonoFont
    // the font picked in Settings; Mosaic and Serpantinum leave the pixel ones to the other themes
    function ownFont(f) {
        return smooth && fontNative[f] ? "" : f;
    }
    // glyph cell of known pixel fonts (scripts/fonts.py keeps the same numbers)
    readonly property var fontNative: ({
            "Pixeloid Sans": 9,
            "Pixeloid Mono": 9,
            "CozetteVector": 13,
            "CozetteVectorBold": 13,
            "Cozette": 13,
            "Pixelify Sans": 11,
            "Tiny5": 8,
            "Press Start 2P": 8,
            "Monocraft": 9,
            "Departure Mono": 11,
            "Silkscreen": 8,
            "Jacquard 12 Hell": 12,
            "DotGothic16": 16,
            "Handjet P5": 16
        })
    function crisp(base, family) {
        const n = fontNative[family] || 0;
        return n > 0 ? Math.max(n, Math.round(base / n) * n) : base;
    }
    // `base` at the font scale, on the font's pixel grid: a pixel font is only sharp at whole
    // multiples of its cell, so ×1.5 makes a 9 px cell font 27 px (×3 of the cell) where the
    // 13 px body font can only stay 13 or go 26 — each size moves at its own step, none blurs.
    // Fonts of no known grid (vector fonts) scale exactly.
    function fontPx(base, family) {
        const n = fontNative[family] || 0;
        if (n <= 0)
            return Math.max(1, Math.round(base * fs));
        return n * Math.max(1, Math.round(Math.max(1, Math.round(base / n)) * fs));
    }
    readonly property int sizeTiny: smooth ? fontPx(12, fontTitle) : fontPx(9, fontTiny)
    readonly property int sizeBody: fontPx(13, fontBody)
    readonly property int sizeTitle: smooth ? fontPx(16, fontTitle) : mephisto || relic ? fontPx(24, fontTitle) : fontPx(18, fontTitle)
    readonly property int sizeBig: smooth ? fontPx(24, fontTitle) : mephisto || relic ? fontPx(36, fontTitle) : fontPx(27, fontTitle)
    readonly property int sizeHuge: smooth ? fontPx(34, fontTitle) : mephisto || relic ? fontPx(48, fontTitle) : fontPx(36, fontTitle)
    readonly property int sizeMono: fontPx(smooth ? 14 : 18, fontMono)
    readonly property int sizeMonoSmall: fontPx(13, fontMono)

    // ---- motion: stepped easing feels "pixel" ----
    readonly property int fast: 140
    readonly property int normal: 220
    readonly property int slow: 380

    function mix(a, b, t) {
        // accepts colors or "#rrggbb" strings
        if (a === undefined || a === null || b === undefined || b === null)
            return Qt.rgba(0, 0, 0, 0);
        a = typeof a === "string" ? Qt.color(a) : a;
        b = typeof b === "string" ? Qt.color(b) : b;
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function luminance(c) {
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }

    function inkOn(bg) {
        const l = luminance(bg), t = luminance(base.text);
        if ((Math.max(l, t) + 0.05) / (Math.min(l, t) + 0.05) >= 4.5)
            return base.text;
        return l > 0.3 ? "#17141f" : "#ffffff";
    }

    function hex(c) {
        // (asked tens of thousands of times while a page is built: no closure, no strings in between)
        return "#" + (0x1000000 + Math.round(c.r * 255) * 0x10000 + Math.round(c.g * 255) * 0x100 + Math.round(c.b * 255)).toString(16).slice(1);
    }

    // flat palette for templates
    // What the programs get. By day in a look with `apps: "light"` it is the scheme's light
    // palette, not the interface's.
    function exportPalette() {
        const own = !!dayLook && dayLook.apps === "light";
        const src = own ? Object.assign({}, baseOf(schemeFlavor, false, false), {
            titleText: "#ffffff",
            accent: schemeFlavor.accent,
            accent2: schemeFlavor.accent2,
            title1: schemeFlavor.title1,
            title2: schemeFlavor.title2,
            select: schemeFlavor.accent,
            selectText: luminance(Qt.color(schemeFlavor.accent)) > 0.3 ? "#17141f" : "#ffffff"
        }) : root;
        const isDark = own ? false : dark;
        const p = {
            mode: isDark ? "dark" : "light",
            flavor: Config.appearance.flavor
        };
        const keys = ["desk", "face", "faceAlt", "sunken", "text", "textDim", "titleText", "hi", "lo", "edge", "accent", "accent2", "accent3", "accent4", "title1", "title2", "danger", "ok", "select", "selectText", "shadow"];
        for (const k of keys)
            p[k] = hex(Qt.color(src[k]));
        for (let i = 0; i < 16; i++)
            p["color" + i] = src.ansi[i];
        p.bg = isDark ? p.desk : p.face;
        p.fg = p.text;
        p.bgAlt = isDark ? p.face : p.faceAlt;
        return p;
    }
}

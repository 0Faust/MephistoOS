pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "../widgets/Logos.js" as Logos

// Pushes the current palette to other apps through templates (kitty, foot, gtk, niri…).
// The last state always wins: whatever the palette depends on re-renders when it changes,
// one render runs at a time, and a change during a render is rendered right after it.
Singleton {
    id: root

    readonly property string paletteFile: Config.cacheDir + "/palette.json"
    // the palette itself, as it would be written: everything it depends on is in it, so any
    // change re-renders — also the ones that come late
    readonly property string paletteText: JSON.stringify(Object.assign(Theme.exportPalette(), decorPalette(), terminalPalette(), appsPalette(), macPalette(), windowsPalette(), fontPalette(), folderPalette()), null, 2)
    readonly property string disabled: (Config.appearance.disabledTemplates || []).join(",")
    readonly property string signature: Config.appearance.themeApps + "|" + disabled + "|" + paletteText
    property string lastLog: ""
    property var entries: []
    // tests (test-ui) put a stand-in renderer here: the real one reloads kitty and gsettings
    readonly property string stub: Quickshell.env("MEPHISTO_TEST") === "1" ? (Quickshell.env("MEPHISTO_RENDER_STUB") || "") : ""
    readonly property bool live: !Shell.dev || stub !== ""
    property string rendered: ""                  // the signature the last finished render had
    property string _running: ""                  // the one of the render going on
    property bool _force: false                   // a render asked for by hand while one ran
    // nothing waiting, nothing running, the files are the current palette's (debug panel, checks);
    // before the settings are read there is no palette to compare with (`Config.appearance` is not
    // there yet: asking it left the binding undefined, "Unable to assign [undefined] to bool")
    readonly property bool settled: Config.ready && !render.running && !debounce.running && (rendered === signature || !Config.appearance.themeApps)

    onSignatureChanged: if (Config.ready)
        debounce.restart()
    Component.onCompleted: listEntries.running = true

    // first render once settings are loaded (fallback only if debounce did not already render)
    Timer {
        running: Config.ready
        interval: 1200
        onTriggered: root.sync(false)
    }

    // render now, even when nothing changed (Settings → Appearance → apply)
    function apply() {
        sync(true);
    }
    function sync(force) {
        if (!Config.appearance.themeApps || !live)
            return;
        if (render.running) {
            // next after it (onExited). Quickshell would restart a running process asked to run
            // too, but then palette.json would change under the hooks of the render going on
            _force = _force || !!force;
            return;
        }
        if (!force && signature === rendered)
            return;
        _force = false;
        _running = signature;
        // the renderer writes the palette file itself before anything reads it: the hooks of
        // a render see its palette, never the next one half-way
        render.command = ["python3", stub || Quickshell.shellDir + "/scripts/render-templates.py", paletteFile, disabled, "--palette", paletteText];
        render.running = true;
    }

    function macPalette() {
        return {
            "skin": ""
        };
    }

    // Settings → Windows → Floating windows: every new window floats (templates/niri.kdl);
    // not on angel-niri, where the switch is the stacking mode (WindowConfig)
    function windowsPalette() {
        return {
            "floatRules": Config.windows.floatAll && !Niri.nativeMinimize ? "// every window floats (Settings → Windows → Desktop)\nwindow-rule {\n    open-floating true\n}\n" : ""
        };
    }

    // window decorations (templates gtk3-decor/gtk4-decor, scripts/gtk-live.py, Helium):
    // title bars like MephistoOS's own windows
    // the browsers' bar when Settings → Windows picks no colour: a step brighter than the
    // title bars, so the open tab (the bar's colour) stands out from the dark ones
    readonly property color browserBarAuto: Theme.mix(Theme.faceAlt, Theme.accent, Theme.dark ? 0.30 : 0.16)
    function decorPalette() {
        const h = c => Theme.hex(c);
        // the browsers' bar (Settings → Windows → Title bars): a colour of its own, its
        // text light or dark by how bright it is
        const own = /^#[0-9a-f]{6}$/i.test(Config.decor.browserBar || "") ? Qt.color(Config.decor.browserBar) : null;
        const bar = own || (browserBarAuto);
        const barText = own ? (0.299 * own.r + 0.587 * own.g + 0.114 * own.b < 0.58 ? "#fafafa" : "#16181d") : h((Theme.dark ? Theme.text : Theme.edge));
        return {
            "browserBar": h(bar),
            "browserBarText": barText,
            "decorGtk": Config.decor.gtkButtons ? "1" : "",
            // Settings → Windows → «Window buttons»: keys instead of bare glyphs, as niri's
            "decorKeys": Config.windows.buttonLook === "keys" ? "1" : "",
            // Desktop: all three, as niri's lights and any usual desktop; the Strip: as set
            "decorButtons": WindowConfig.floatAll ? "minimize,maximize,close" : /^[a-z,]*$/.test(Config.decor.gtkLayout || "") ? Config.decor.gtkLayout : "maximize,close",
            "decorHeader": h(Theme.menuHeader),
            "decorFace": h(Theme.face),
            "decorFaceAlt": h(Theme.faceAlt),
            "decorHover": h(Theme.mix(Theme.face, Theme.accent, 0.25)),
            "decorHi": h(Theme.hi),
            "decorLo": h(Theme.lo),
            "decorEdge": h(Theme.edge),
            "decorText": h((Theme.dark ? Theme.text : Theme.edge)),
            "decorTextDim": h(Theme.textDim),
            "decorTitle": h(Theme.text),
            "decorDanger": h(Theme.danger)
        };
    }
    function h(c) {
        return Theme.hex(c);
    }
    function terminalPalette() {
        return {
            "kittyExtra": "# kitty's own defaults\ncursor_trail 0\ncursor_blink_interval -1\nbackground_image none\nbackground_tint 0.0"
        };
    }

    function appsPalette() {
        return {
            "qtStyle": Config.appearance.qtStyle ? "1" : ""
        };
    }

    // the fonts, for apps that take a stylesheet (scripts/discord-theme.py): the user's own
    // choice and the body size on its pixel grid (13 px at ×1)
    // Pixora's folders (scripts/folder-tint.py): their body and shade in the accent, in one of the fixed colours, or as Pixora draws them
    readonly property var folderColors: ({
            "pink": ["#ff9ec7", "#c2668f"],
            "lavender": ["#c9b0ff", "#8f74c9"],
            "mint": ["#9fe6c0", "#5fa883"],
            "sky": ["#9fd2ff", "#5e93c4"],
            "gold": ["#f2d27a", "#b8913f"]
        })
    function folderPalette() {
        const mode = Config.appearance.folders || "theme";
        if (mode === "pixora")
            return {
                "folderTint": "pixora"
            };
        const fixed = folderColors[mode];
        const accent = Theme.accent;
        return {
            "folderTint": mode,
            "folderFill": fixed ? fixed[0] : h(Theme.mix(accent, "#ffffff", 0.35)),
            "folderShade": fixed ? fixed[1] : h(Theme.mix(accent, "#000000", 0.25))
        };
    }

    function fontPalette() {
        return {
            "fontTitle": Theme.fontTitle,
            "fontBody": Theme.fontBody,
            "fontMono": Theme.fontMono,
            "sizeBody": Theme.sizeBody
        };
    }

    Timer {
        id: debounce
        interval: 500
        onTriggered: root.sync(false)
    }

    Process {
        id: render
        stdout: StdioCollector {
            onStreamFinished: root.lastLog = text
        }
        stderr: StdioCollector {
            onStreamFinished: if (text)
                console.warn("MephistoOS templates:", text)
        }
        // what changed while it ran goes next: the last state is the one on disk
        onExited: {
            root.rendered = root._running;
            if (root.live)
                iconLater.restart();
            if (root._force || root.signature !== root.rendered)
                Qt.callLater(() => root.sync(root._force));
        }
    }

    // a render may have switched the icon theme (Desktop 10 ⇄ the others, Golden Gate): once
    // GTK in this process has it too, the shell's icons go new (Theme.iconRev)
    property string _iconTheme: ""
    Timer {
        id: iconLater
        interval: 800
        onTriggered: iconCheck.running = true
    }
    Process {
        id: iconCheck
        command: ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                if (!t)
                    return;
                if (root._iconTheme && t !== root._iconTheme)
                    Theme.iconRev++;
                root._iconTheme = t;
            }
        }
    }

    // list of templates for the settings page
    Process {
        id: listEntries
        command: ["sh", "-c", 'cat "$1"; for f in "$2"/*.json; do [ -f "$f" ] && { printf "\\n"; cat "$f"; }; done', "sh", Quickshell.shellDir + "/templates/templates.json", Config.templatesDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                // naive split on top-level arrays/objects is enough for our own files
                for (const chunk of text.split(/\n(?=[\[{])/)) {
                    try {
                        const d = JSON.parse(chunk);
                        for (const e of (Array.isArray(d) ? d : [d]))
                            if (!out.find(o => o.id === e.id))
                                out.push(e);
                    } catch (e) {}
                }
                root.entries = out;
            }
        }
    }
}

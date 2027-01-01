pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Cursor theme: one theme everywhere (niri, GTK, Qt, X11/XWayland, Steam, Flatpak).
// scripts/cursors.py downloads/builds the themes and writes every config.
// Hell: while the demon rules the pointer is Config.cursor.hell — "circle" (the default): the
// circle's own (story/circles.json → cursor, angelOS-Circle-<Circle>), changing as she takes you
// from circle to circle, in the variation of the mood (`mood`: "" | "tip" | "alive" — how close
// the player is to this circle's demon, Story.demonStep: close is the accent tip, your own a
// rare animation); or one hell theme always. Built on first use, put on only
// when it changes (a new circle, a new mood step: cursors.py apply rewrites niri, GTK, X11…).
// The angel brings yours back. Your own pick stays in Config.cursor.theme the whole time. If
// you never picked one, the cursor that was there before (niri's) is kept in
// Config.cursor.beforeHell.
Singleton {
    id: root

    // the set drawn for the shell's theme (assets/cursors), changing with it: unless one was picked by hand
    readonly property string skin: Config.relicSkin ? "relic" : Config.mephistoSkin ? "mephisto" : Config.serpSkin ? "serp" : Config.mosaicSkin ? "mosaic" : "classic"
    readonly property bool darkTone: Config.cursor.tone === "dark" || (Config.cursor.tone !== "light" && Theme.dark)
    function ownSet(which) {
        return skinSets.find(e => e.skin === which) || null;
    }
    readonly property var skinEntry: ownSet(skin)
    // a set of ours picked for every theme: in today's tone too
    readonly property string pinned: (catalog.find(e => e.theme === Config.cursor.theme) || {}).skin || ""
    readonly property bool bySkin: Config.ready && Config.cursor.bySkin && Config.cursor.bySkinSettled && !!skinEntry
    readonly property string pick: ((bySkin ? skinEntry : pinned ? ownSet(pinned) : null) || Config.cursor).theme
    readonly property string theme: pick || Quickshell.env("XCURSOR_THEME") || ""
    readonly property int size: pick || hellOn ? Config.cursor.size : (parseInt(Quickshell.env("XCURSOR_SIZE")) || 24)
    // the theme on screen right now: the demon's while she rules
    readonly property bool hellOn: Config.ready && Angel.demon && !!Config.cursor.hell
    // the mood's variation of the circle's cursor: "" (as it is) | "tip" | "alive"
    readonly property int demonStep: Story.ready && Story.inHell ? Story.demonStep : 0
    readonly property string mood: demonStep >= 3 ? "alive" : demonStep >= 2 ? "tip" : ""
    readonly property bool byCircle: Config.cursor.hell === "circle"
    // the circle's own theme now (hell before any circle: MephistoOS Hell)
    readonly property string circleTheme: {
        const c = HellLook.circle;
        if (!c || c === "base" || !catalog.some(e => e.circle === c))
            return "angelOS-Hell";
        const base = "angelOS-Circle-" + c.charAt(0).toUpperCase() + c.slice(1);
        return base + (mood === "tip" ? "-Tip" : mood === "alive" ? "-Alive" : "");
    }
    readonly property string hellTheme: byCircle ? circleTheme : Config.cursor.hell
    // heaven's in the angel's mood (Story.angelStep): cooling, MephistoOS Glitter loses its
    // sparkle (MephistoOS Pixel); cold for good, MephistoOS's own arrow frosts over (MephistoOS Frost).
    // Someone else's theme stays as it is.
    readonly property int angelStep: Story.ready ? Story.angelStep : 0
    // MephistoOS Glitter is one of heaven's things (services/Heaven): until it is earned the
    // pick stays, MephistoOS Pixel is worn instead
    readonly property bool glitterOk: Heaven.has("cursor.glitter")
    function allowed(t) {
        return t === "angelOS-Glitter" && !glitterOk ? "angelOS-Pixel" : t;
    }
    readonly property string heavenTheme: {
        if (bySkin || pinned)
            return theme;
        if (theme === "angelOS-Glitter" && !glitterOk)
            return angelStep >= 3 ? "angelOS-Frost" : "angelOS-Pixel";
        const own = theme === "angelOS-Pixel" || theme === "angelOS-Glitter";
        if (angelStep >= 3 && own)
            return "angelOS-Frost";
        if (angelStep >= 1 && theme === "angelOS-Glitter")
            return "angelOS-Pixel";
        return theme;
    }
    readonly property string active: hellOn ? hellTheme : heavenTheme
    // her mood changed in heaven: the cursor follows, then — only when it does
    onHeavenThemeChanged: if (!hellOn && pick && _listed) {
        _attempt = "";
        Qt.callLater(sync);
    }
    property var catalog: []
    // the catalog speaks English (scripts/cursors.py); a custom set keeps its own words
    readonly property var aboutRu: ({
            "skin-classic": "слоновая кость и коричневый, латунь в кольце ожидания",
            "skin-relic": "золото, рубин в кольце ожидания",
            "skin-mephisto": "пепел и угли",
            "skin-serp": "мягкий, в цвет обоев",
            "skin-mosaic": "простой и плоский, в цвет обоев",
            "angelos": "пиксельные курсоры в цветах MephistoOS",
            "glitter": "MephistoOS Pixel с мерцающими блёстками",
            "mephisto": "кованое железо и угли, 8 бит",
            "pixel-amethyst": "сиреневый 8-битный набор",
            "pixel-golden": "тёплый ретро-набор",
            "pink-hearts": "розовые курсоры с сердечками",
            "modern-xp": "курсоры Windows XP, точь-в-точь, крупные размеры есть",
            "macos": "чёрная стрелка и руки, как в macOS, крупные размеры есть",
            "windows": "белая стрелка и руки, как в Windows, крупные размеры есть",
            "pixel-linux": "чёрно-белый пиксельный набор с черепом"
        })
    readonly property var heavenly: catalog.filter(c => c.realm !== "hell" && !c.hidden && !c.skin)
    readonly property var skinSets: catalog.filter(c => !!c.skin && c.tone === (darkTone ? "dark" : "light"))
    // the hell themes one can pick: the six and the circles' own (not their mood variations)
    readonly property var hellish: catalog.filter(c => c.realm === "hell" && !c.hidden)
    property var other: []              // cursor themes found on the system
    property var status: ({})           // where which theme is set
    property string log: ""
    property string working: ""         // id / theme being installed or applied
    readonly property bool busy: worker.running
    readonly property string script: Quickshell.shellDir + "/scripts/cursors.py"

    function refresh() {
        if (!lister.running)
            lister.running = true;
    }
    function colors() {
        return ["--accent", Theme.hex(Theme.accent), "--edge", Theme.hex(Theme.edge), "--light", "#fff4fb"];
    }
    function entryOf(themeName) {
        return catalog.find(c => c.theme === themeName) || null;
    }
    function install(id, thenApply) {
        if (worker.running)
            return;
        working = id;
        log = "";
        worker.after = thenApply ? id : "";
        worker.command = ["python3", script, "install", id].concat(colors());
        worker.running = true;
    }
    // your pick (Settings → Cursor). In hell it waits for the angel.
    function apply(themeName, sz) {
        if (worker.running)
            return;
        Config.cursor.bySkin = false;
        Config.cursor.bySkinSettled = true;
        Config.cursor.theme = themeName;
        Config.cursor.size = sz;
        if (Shell.dev) {
            log = I18n.t("В dev-режиме системные настройки курсора не меняются", "Dev mode does not change the system cursor");
            return;
        }
        if (hellOn) {
            _pending = true;
            Qt.callLater(sync);
            log = I18n.t("Запомнила. Пока правит демоница, курсор адский — твой вернётся вместе с ангелом.", "Saved. While the demon rules the cursor is hers — yours comes back with the angel.");
            return;
        }
        put(themeName, sz);
    }
    // Settings → Cursor → "its own for every theme"
    function setBySkin(on) {
        if (!on && !Config.cursor.theme)
            Config.cursor.theme = heavenTheme;
        Config.cursor.bySkinSettled = true;
        Config.cursor.bySkin = on;
        _attempt = "";
        Qt.callLater(sync);
    }
    // the same cursor, another size
    function resize(sz) {
        Config.cursor.size = sz;
        if (pick && !hellOn)
            put(heavenTheme, sz);
    }
    // a set of ours as it should be: built from today's pictures, in today's colour
    readonly property string accentHex: Theme.hex(Theme.accent).toLowerCase()
    function fresh(e) {
        return !e || !e.skin || (!!e.installed && !e.stale && (!e.tint || e.accent === accentHex));
    }
    // the wallpaper's colour settles first: it is on its way for a while
    onAccentHexChanged: if ((bySkin || pinned) && (entryOf(heavenTheme) || {}).tint)
        recolorSoon.restart()
    Timer {
        id: recolorSoon
        interval: 2500
        onTriggered: {
            root._attempt = "";
            root.sync();
        }
    }
    // the theme the demon puts on (Settings → Cursor → Hell): "circle" = the circle's own,
    // a theme = always that one, "" = she leaves the cursor alone
    function setHell(themeName) {
        Config.cursor.hell = themeName;
        if (themeName && themeName !== "circle")
            Config.cursor.hellPick = themeName;
        _attempt = "";
        const e = entryOf(themeName === "circle" ? circleTheme : themeName);
        // not built yet: now (on at once if she's here, otherwise ready for when she comes)
        if (e && !e.installed && !worker.running)
            install(e.id, hellOn);
        else
            Qt.callLater(sync);
    }
    // the theme on the system, without touching your pick
    function put(themeName, sz) {
        if (worker.running || Shell.dev || !themeName)
            return;
        themeName = allowed(themeName);
        working = themeName;
        worker.after = "";
        worker.command = ["python3", script, "apply", themeName, String(sz)].concat(Config.cursor.flatpak ? [] : ["--no-flatpak"]);
        worker.running = true;
    }
    // MephistoOS Pixel follows the accent: rebuild, then make niri reload the files
    function recolor() {
        install("angelos", true);
    }

    // ---- heaven ⇄ hell ----
    // What should be on the system now: the demon's theme while she rules; back
    // from hell yours, or what niri had before her if you never picked one. Runs
    // after every listing, so it only ever acts on fresh status.
    property bool _listed: false
    property bool _landed: false        // the settings file's own values are in (migrateSoon)
    property bool _pending: false       // picked in hell: put on when the angel is back
    property string _attempt: ""        // what sync last tried: never the same twice in a row
    onHellOnChanged: {
        _attempt = "";
        Qt.callLater(sync);
    }
    // a new circle, a new mood step: the circle's cursor changes — only then
    onHellThemeChanged: if (hellOn) {
        _attempt = "";
        Qt.callLater(sync);
    }
    // older settings: "angelOS-Hell" was the default before the circles had their own — it
    // becomes "circle" once (a later pick is the player's own and stays). A beat after Config
    // is ready: the file's values land just after `ready`
    Timer {
        id: migrateSoon
        interval: 400
        onTriggered: {
            if (!Config.ready)
                return;
            if (!Config.cursor.hellByCircle) {
                if (Config.cursor.hell === "angelOS-Hell")
                    Config.cursor.hell = "circle";
                Config.cursor.hellByCircle = true;
            }
            root._landed = true;
            Qt.callLater(root.sync);
        }
    }
    Component.onCompleted: if (Config.ready)
        migrateSoon.restart()
    Connections {
        target: Config
        function onReadyChanged() {
            Qt.callLater(root.sync);
            if (Config.ready)
                migrateSoon.restart();
        }
    }
    function isHell(themeName) {
        const e = entryOf(themeName);
        return !!e && e.realm === "hell";
    }
    function wanted() {
        const sz = Config.cursor.size || 24;
        if (hellOn)
            return {
                "theme": hellTheme,
                "size": sz
            };
        const now = status.niri ? status.niri[0] : "";
        if (bySkin || pinned)
            return {
                "theme": heavenTheme,
                "size": sz
            };
        if (Config.cursor.theme && now !== heavenTheme && (now === Config.cursor.theme || now === "angelOS-Frost" || now === "angelOS-Pixel" || now === "angelOS-Glitter"))
            return {
                "theme": heavenTheme,
                "size": sz
            };
        if (!_pending && !isHell(now))
            return null;
        if (Config.cursor.theme)
            return {
                "theme": heavenTheme,
                "size": sz
            };
        return Config.cursor.beforeHell ? {
            "theme": Config.cursor.beforeHell,
            "size": Config.cursor.beforeHellSize || sz
        } : null;
    }
    function sync() {
        if (!_listed || !_landed || !Config.ready || Shell.dev || worker.running)
            return;
        const now = status.niri || [];
        if (!Config.cursor.bySkinSettled)
            settle(now);
        const w = wanted();
        if (!w)
            return;
        const e = entryOf(w.theme), ready = fresh(e);
        if (ready && now[0] === w.theme && now[1] === w.size) {
            if (!hellOn) {
                _pending = false;
                Config.cursor.beforeHell = "";
            }
            return;
        }
        const key = w.theme + "@" + w.size + (e && e.tint ? accentHex : "");
        if (_attempt === key)
            return;
        _attempt = key;
        // never picked a cursor: remember the one she replaces
        if (hellOn && !Config.cursor.theme && !isHell(now[0])) {
            Config.cursor.beforeHell = now[0] || status.x11 || status.gsettings || Quickshell.env("XCURSOR_THEME") || "Adwaita";
            Config.cursor.beforeHellSize = now[1] || parseInt(Quickshell.env("XCURSOR_SIZE")) || 24;
        }
        if (e && (!e.installed || !ready))
            install(e.id, true);
        else
            put(w.theme, w.size);
    }
    // the first start with the themes' own sets: whoever had chosen some other cursor keeps it
    function settle(now) {
        const had = Config.cursor.theme || now[0] || "";
        const e = entryOf(had);
        if (had && had !== "Mephisto-Pixel" && !(e && e.skin))
            Config.cursor.bySkin = false;
        else if (!Config.cursor.theme && now[1])
            Config.cursor.size = now[1];
        Config.cursor.bySkinSettled = true;
    }

    Process {
        id: lister
        running: true
        command: ["python3", root.script, "list", "--accent", root.accentHex]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.error)
                        return;
                    root.catalog = r.catalog;
                    root.other = r.other;
                    root.status = r.status || {};
                    root._listed = true;
                    Qt.callLater(root.sync);
                } catch (e) {}
            }
        }
    }
    // X11's own default cursor (Steam's top strip, Wine) from the start: Xwayland begins with
    // none of the theme's (an apply sets it again on every switch; scripts/cursors.py x11_root)
    Process {
        running: !Shell.dev
        command: ["python3", root.script, "x11"]
    }
    Process {
        id: worker
        property string after: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {};
                try {
                    r = JSON.parse(text);
                } catch (e) {
                    root.log = text.trim().slice(-300);
                }
                if (r.error)
                    root.log = I18n.t("Ошибка: ", "Error: ") + r.error;
                else if (r.done)
                    root.log = I18n.t("Готово: ", "Applied: ") + r.done.join(", ") + I18n.t(". Steam и открытые X11-программы подхватят курсор после перезапуска.", ". Steam and running X11 apps pick it up after a restart.");
                else if (r.theme && worker.after) {
                    // freshly built: apply it (a size nudge makes niri reload the same theme name)
                    const t = r.theme, sz = Config.cursor.size || 24;
                    if ((root.bySkin || root.pinned) && (root.entryOf(t) || {}).skin && !root.hellOn) {
                        // the shell's theme may have changed while it was built; a name that is not
                        // on yet needs no nudge
                        if (t !== root.heavenTheme)
                            return;
                        if ((root.status.niri || [])[0] !== t) {
                            Qt.callLater(() => root.put(t, sz));
                            return;
                        }
                    }
                    // the demon's, or heaven's in the angel's mood (Frost): put on, never made the pick
                    const hell = (root.hellOn && t === root.hellTheme) || (!root.hellOn && t === root.heavenTheme && t !== Config.cursor.theme);
                    Qt.callLater(() => {
                        if (Shell.dev)
                            return;
                        if (!hell && root.allowed(t) !== t) {
                            Qt.callLater(root.sync);
                        } else if (hell || (Config.cursor.theme === t && !root.hellOn)) {
                            worker.command = ["python3", root.script, "apply", t, String(sz + 1)];
                            worker.after = "";
                            worker.nudgeBack = sz;
                            worker.nudgeTheme = t;
                            worker.running = true;
                        } else {
                            root.apply(t, sz);
                        }
                    });
                }
            }
        }
        property int nudgeBack: 0
        property string nudgeTheme: ""
        onExited: {
            if (nudgeBack > 0) {
                const sz = nudgeBack, t = nudgeTheme;
                nudgeBack = 0;
                Qt.callLater(() => root.put(t, sz));
                return;
            }
            root.working = "";
            root.refresh();
        }
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// System Modes (Mod+Ctrl+P, `mephisto modes`): 1-click environment profiles that
// switch power profile, DND, nightlight, eco mode, and optional wallpaper together.
Singleton {
    id: root

    property bool open: false
    property string activeId: "work"
    property var customModes: []
    readonly property string _statePath: Config.home + "/.local/state/mephistoos/modes.json"

    readonly property var builtins: [
        {
            "id": "work",
            "name": I18n.t("Работа", "Work"),
            "icon": "monitor",
            "desc": I18n.t("Баланс CPU, обычные уведомления, чистый экран", "Balanced CPU, normal notifications, clean screen"),
            "profile": "balanced",
            "dnd": false,
            "nightlight": false,
            "screenEffect": "",
            "dimUnfocused": 0.18,
            "hideCursor": false,
            "eco": "off",
            "wallpaper": "",
            "builtin": true
        },
        {
            "id": "code",
            "name": I18n.t("Код", "Code"),
            "icon": "terminal",
            "desc": I18n.t("Фокус: DND, мягкое затемнение, скрытие курсора при печати", "Focus: DND, soft dim, hide cursor while typing"),
            "profile": "balanced",
            "dnd": true,
            "nightlight": false,
            "screenEffect": "",
            "dimUnfocused": 0.18,
            "hideCursor": true,
            "eco": "off",
            "wallpaper": "",
            "builtin": true
        },
        {
            "id": "gaming",
            "name": I18n.t("Игры", "Gaming"),
            "icon": "gamepad",
            "desc": I18n.t("Макс CPU, без уведомлений и лишнего затемнения", "Max CPU, no notifications or extra dim"),
            "profile": "performance",
            "dnd": true,
            "nightlight": false,
            "screenEffect": "",
            "dimUnfocused": 0.0,
            "hideCursor": false,
            "eco": "off",
            "wallpaper": "",
            "builtin": true
        },
        {
            "id": "night",
            "name": I18n.t("Ночь", "Night"),
            "icon": "moon",
            "desc": I18n.t("Тихий CPU, GPU ночной свет, DND", "Quiet CPU, GPU Night Light, DND"),
            "profile": "power-saver",
            "dnd": true,
            "nightlight": true,
            "screenEffect": "mephisto_night",
            "dimUnfocused": 0.25,
            "hideCursor": false,
            "eco": "auto",
            "wallpaper": "",
            "builtin": true
        },
        {
            "id": "cinema",
            "name": I18n.t("Кино", "Cinema"),
            "icon": "music",
            "desc": I18n.t("GPU кино-фильтр, без уведомлений, сильный фокус", "GPU Cinema filter, DND, strong focus"),
            "profile": "balanced",
            "dnd": true,
            "nightlight": false,
            "screenEffect": "mephisto_cinema",
            "dimUnfocused": 0.35,
            "hideCursor": true,
            "eco": "off",
            "wallpaper": "",
            "builtin": true
        },
        {
            "id": "stream",
            "name": I18n.t("Стрим", "Stream"),
            "icon": "broadcast",
            "desc": I18n.t("DND, захват за активным окном, чистый экран для OBS", "DND, follow active window screencast, clean screen for OBS"),
            "profile": "balanced",
            "dnd": true,
            "nightlight": false,
            "screenEffect": "",
            "dimUnfocused": 0.0,
            "hideCursor": false,
            "followWindow": true,
            "eco": "off",
            "wallpaper": "",
            "builtin": true
        }
    ]

    readonly property var all: builtins.concat(customModes)
    readonly property var active: all.find(m => m.id === activeId) || builtins[0]

    FileView {
        id: stateFile
        path: root._statePath
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (typeof d.activeId === "string" && d.activeId)
                    root.activeId = d.activeId;
                if (Array.isArray(d.customModes))
                    root.customModes = d.customModes;
            } catch (e) {}
        }
    }

    function _save() {
        const payload = JSON.stringify({
            "activeId": activeId,
            "customModes": customModes
        }, null, 2);
        Quickshell.execDetached(["python3", "-c", "import os,sys; p=sys.argv[1]; os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w').write(sys.argv[2])", _statePath, payload]);
    }

    function toggle() {
        if (open)
            close();
        else
            show();
    }
    function show() {
        if (Shell.locked || Shell.setupLocked)
            return;
        open = true;
    }
    function close() {
        open = false;
    }

    function apply(id) {
        const m = all.find(x => x.id === id);
        if (!m)
            return;
        activeId = m.id;
        _save();
        if (m.eco !== undefined && m.eco !== "")
            Config.power.eco = m.eco;
        if (Power.profilesAvailable && m.profile)
            Power.setProfile(m.profile);
        if (m.dnd !== undefined)
            Config.notifications.dnd = !!m.dnd;
        if (m.nightlight !== undefined) {
            const nl = Object.assign({}, Plugins.settingsOf("nightlight"), {
                "on": !!m.nightlight
            });
            Plugins.saveSettings("nightlight", nl);
        }
        if (m.screenEffect !== undefined) {
            if (m.screenEffect)
                Niri.effectScreenSet(m.screenEffect);
            else
                Niri.effectScreenReset();
        }
        if (m.dimUnfocused !== undefined)
            Niri.setDimUnfocused(m.dimUnfocused);
        if (m.hideCursor !== undefined)
            Niri.setCursorHideWhenTyping(!!m.hideCursor);
        if (m.followWindow)
            Niri.screencastFollowWindow();
        if (m.wallpaper)
            Wallpapers.setEverywhere(m.wallpaper);
        Sounds.play("toggle");
        open = false;
    }

    function saveCurrent(name) {
        const clean = String(name || "").trim();
        if (!clean)
            return;
        const id = "custom-" + Date.now();
        const scr = Niri.focusedOutput || (Quickshell.screens.length ? Quickshell.screens[0].name : "");
        const ws = Niri.activeWorkspace(scr);
        const curWall = scr ? Wallpapers.raw(scr, ws ? ws.idx : 1) : "";
        const nlOn = !!(Plugins.settingsOf("nightlight") || {}).on;
        const entry = {
            "id": id,
            "name": clean,
            "icon": "star",
            "desc": I18n.t("Пользовательский режим", "Custom mode"),
            "profile": Power.profilesAvailable ? Power.profile : "balanced",
            "dnd": !!Config.notifications.dnd,
            "nightlight": nlOn,
            "eco": Config.power.eco || "off",
            "wallpaper": curWall,
            "builtin": false
        };
        customModes = customModes.concat([entry]);
        activeId = id;
        _save();
    }

    function removeCustom(id) {
        customModes = customModes.filter(m => m.id !== id);
        if (activeId === id)
            activeId = "work";
        _save();
    }
}

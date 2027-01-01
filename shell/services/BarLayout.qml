pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.config

// Which widget sits where on the bar. Edited in Settings → Панель.
Singleton {
    id: root

    readonly property var sections: ["left", "center", "right"]
    // the taskbar sits on any edge, like Windows 10 (Config.bar.edge); on the left or the right
    // it stands upright (BarContent.vertical) and its menus open sideways (`side`)
    readonly property var edges: ["bottom", "top", "left", "right"]
    readonly property string edge: {
        const selected = Config.bar.edge;
        return edges.includes(selected) ? selected : "bottom";
    }
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property string side: vertical ? edge : ""
    readonly property bool bottom: edge === "bottom"
    // while the demon rules the looks have hell versions of their own (Y2K → Bar in hell):
    // the content re-inked (shaders/hell_ink.frag), the frame each style's own — not the dock
    readonly property bool hell: Config.ready && Angel.demon && Config.y2k.hellBar
    readonly property var defaults: ({
            "left": ["start", "workspaces", "tasks"],
            "center": ["runner", "lyrics"],
            "right": ["aiGroup", "media", "tray", "layout", "wired", "wifi", "bluetooth", "battery", "peripherals", "eq", "winmode", "awake", "volume", "bell", "scratchpad", "quick", "clock", "showdesk"]
        })
    readonly property var meta: ({
            "start": {
                "label": I18n.t("Пуск", "Start"),
                "icon": "pill"
            },
            "workspaces": {
                "label": I18n.t("Воркспейсы", "Workspaces"),
                "icon": "heart"
            },
            "tasks": {
                "label": I18n.t("Окна", "Windows"),
                "icon": "window"
            },
            "lyrics": {
                "label": I18n.t("Лирика", "Lyrics"),
                "icon": "mic"
            },
            // «Забег» (services/Waiting): the cat runs here while a build or an update runs,
            // the lyrics step aside; nothing the rest of the time. Hidden = off
            "runner": {
                "label": I18n.t("Забег", "Build run"),
                "icon": "gamepad",
                "section": "center"
            },
            "media": {
                "label": I18n.t("Плеер", "Player"),
                "icon": "music"
            },
            "more": {
                "label": I18n.t("Ещё (свёрнутые значки)", "More (folded icons)"),
                "icon": "layers"
            },
            "aiGroup": {
                "label": I18n.t("Нейросети (группа)", "AI (group)"),
                "icon": "bot",
                "before": "media"
            },
            "tray": {
                "label": I18n.t("Трей", "Tray"),
                "icon": "sparkle"
            },
            "layout": {
                "label": I18n.t("Раскладка", "Layout"),
                "icon": "keyboard"
            },
            "volume": {
                "label": I18n.t("Громкость", "Volume"),
                "icon": "speaker"
            },
            "eq": {
                "label": I18n.t("Эквалайзер", "Equalizer"),
                "icon": "music",
                "before": "volume"
            },
            // a cup of coffee: «Stay awake» (services/Awake) on and off, steaming while on
            "awake": {
                "label": I18n.t("Не выключать", "Stay awake"),
                "icon": "coffee",
                "before": "volume"
            },
            // Desktop or the Strip (services/WindowConfig): angel-niri's, not in Golden Gate
            "winmode": {
                "label": I18n.t("Режим окон", "Window mode"),
                "icon": "layers",
                "before": "awake"
            },
            "scratchpad": {
                "label": I18n.t("Карман окон", "Scratchpad"),
                "icon": "layers",
                "before": "quick"
            },
            // the thin strip at the very end: show the desktop (services/DeskMenu.showDesktop)
            "showdesk": {
                "label": I18n.t("Показать рабочий стол", "Show the desktop"),
                "icon": "monitor"
            },
            "bell": {
                "label": I18n.t("Уведомления", "Notifications"),
                "icon": "bell"
            },
            // issue #19: network status with a panel each; hidden where there is no such hardware
            "wired": {
                "label": I18n.t("Проводная сеть", "Wired network"),
                "icon": "ethernet",
                "before": "volume"
            },
            "wifi": {
                "label": "Wi-Fi",
                "icon": "wifi",
                "before": "volume"
            },
            "bluetooth": {
                "label": "Bluetooth",
                "icon": "bluetooth",
                "before": "volume"
            },
            // laptops: hidden where there is no battery
            "battery": {
                "label": I18n.t("Батарея", "Battery"),
                "icon": "battery",
                "before": "volume"
            },
            // the mouse's, the keyboard's, the headphones' charge: hidden where none reports it
            "peripherals": {
                "label": I18n.t("Заряд беспроводных", "Wireless charge"),
                "icon": "ampoule",
                "before": "volume"
            },
            "quick": {
                "label": I18n.t("Быстрые настройки", "Quick Settings"),
                "icon": "sparkle",
                "before": "clock"
            },
            "clock": {
                "label": I18n.t("Часы", "Clock"),
                "icon": "calendar"
            }
        })

    readonly property var pluginIds: Plugins.barWidgets.map(p => "plugin:" + p.id)
    function isAiPlugin(p) {
        if (!p || !p.id)
            return false;
        const id = String(p.id).toLowerCase();
        return p.icon === "bot" || /(?:companion|celestia|open-llm|ollama|claude|codex|opencode|gemini|chatgpt|openai)/.test(id);
    }
    // the «more» key: the rarely used widgets fold behind it (Config.bar.moreIds) and show
    // in a popup on click. One alone is no group, so then there is no fold and no key
    readonly property var foldedIds: {
        if (!Config.bar.groupMore)
            return [];
        const r = unfurled.right;
        const fold = Config.bar.moreIds || [];
        const mem = r.filter(id => id !== "more" && fold.includes(id));
        return mem.length >= 2 ? mem : [];
    }
    readonly property int moreCount: foldedIds.length
    // Mosaic keeps one arrow: the folded widgets stand in the tray's panel (parts/Tray)
    readonly property bool moreInTray: Theme.mosaic && !hell && !vertical && moreCount > 0 && all.includes("tray")
    readonly property var aiPlugins: Plugins.barWidgets.filter(p => isAiPlugin(p))
    readonly property bool aiGrouped: Config.bar.groupAi && aiPlugins.length > 0
    readonly property var hidden: (Config.bar.hidden || []).filter(id => valid(id))
    // tray icons pinned to the bar (#136): "tray:<the app's StatusNotifier id>", there while the app runs
    readonly property var trayIds: SystemTray.items.values.map(t => "tray:" + t.id)
    function trayItem(id) {
        return SystemTray.items.values.find(t => "tray:" + t.id === id) || null;
    }
    function pinned(t) {
        return !!t && all.includes("tray:" + t.id);
    }
    // pin: next to the tray's arrow (the start of the right side without one); unpin: out of the layout
    function pinTray(t, on) {
        const id = "tray:" + t.id;
        if (!on) {
            const cfg = Config.bar.layout || {};
            const out = {};
            for (const s of sections)
                out[s] = (cfg[s] || effective[s]).filter(x => x !== id);
            Config.bar.layout = out;
            return;
        }
        for (const s of sections) {
            const at = effective[s].indexOf("tray");
            if (at >= 0)
                return move(id, s, at);
        }
        move(id, "right", 0);
    }

    function valid(id) {
        // the equalizer: not with a RØDECaster plugged in (services/Eq, `offered`)
        if (id === "eq" && !Eq.offered)
            return false;
        if (id === "aiGroup")
            return aiGrouped;
        if (id === "more")
            return !!Config.bar.groupMore && moreCount >= 2;
        if (id.startsWith("tray:"))
            return trayIds.includes(id);
        if (id.startsWith("plugin:")) {
            if (!pluginIds.includes(id))
                return false;
            if (aiGrouped && isAiPlugin(Plugins.byId(id.slice(7))))
                return false;
            return true;
        }
        return !!meta[id];
    }
    function info(id) {
        if (id.startsWith("tray:")) {
            const t = trayItem(id);
            return {
                "label": t ? (t.tooltipTitle || t.title || t.id) : id.slice(5),
                "icon": "layers"
            };
        }
        if (id.startsWith("plugin:")) {
            const p = Plugins.byId(id.slice(7));
            return {
                "label": p ? I18n.label(p.name) : id.slice(7),
                "icon": p ? (p.icon || "plug") : "plug"
            };
        }
        return meta[id] || {
            "label": id,
            "icon": "heart"
        };
    }

    // the layout before folding: newly enabled plugins land at the start of the right side,
    // built-ins missing from an older saved layout at their place or at its end
    readonly property var unfurled: {
        const cfg = Config.bar.layout || {};
        const base = cfg.left || cfg.center || cfg.right ? cfg : defaults;
        const hid = Config.bar.hidden || [];
        const out = {};
        const placed = {};
        for (const s of sections) {
            out[s] = (base[s] || []).filter(id => id !== "more" && valid(id) && !hid.includes(id) && !placed[id]);
            for (const id of out[s])
                placed[id] = true;
        }
        const custom = !!(cfg.left || cfg.center || cfg.right);
        const fresh = pluginIds.filter(id => valid(id) && !placed[id] && !hid.includes(id));
        const missing = custom ? Object.keys(meta).filter(id => id !== "more" && valid(id) && !placed[id] && !hid.includes(id)) : [];
        out.right = fresh.concat(out.right);
        for (const id of missing) {
            if (meta[id].section && out[meta[id].section]) {
                out[meta[id].section].unshift(id);
                continue;
            }
            const at = meta[id].before ? out.right.indexOf(meta[id].before) : -1;
            if (at >= 0)
                out.right.splice(at, 0, id);
            else
                out.right.push(id);
        }
        return out;
    }
    // the folded ones: behind one «more» key where the first of them stood
    readonly property var effective: {
        const out = {
            "left": unfurled.left.slice(),
            "center": unfurled.center.slice(),
            "right": unfurled.right.slice()
        };
        const mem = foldedIds;
        if (mem.length >= 2) {
            const at = out.right.findIndex(id => mem.includes(id));
            out.right = out.right.filter(id => !mem.includes(id));
            out.right.splice(at, 0, "more");
        }
        return out;
    }
    readonly property var all: effective.left.concat(effective.center, effective.right)
    function has(id) {
        return all.includes(id);
    }

    // move `id` to `section` ("left" | "center" | "right" | "hidden") at `index`
    function move(id, section, index) {
        const cur = {
            "left": effective.left.slice(),
            "center": effective.center.slice(),
            "right": effective.right.slice()
        };
        for (const s of sections)
            cur[s] = cur[s].filter(x => x !== id);
        let hid = (Config.bar.hidden || []).filter(x => x !== id);
        if (section === "hidden")
            hid.push(id);
        else {
            const list = cur[section];
            list.splice(Math.max(0, Math.min(index, list.length)), 0, id);
        }
        Config.bar.layout = cur;
        Config.bar.hidden = hid;
    }
    function reset() {
        Config.bar.layout = ({});
        Config.bar.hidden = [];
    }
}

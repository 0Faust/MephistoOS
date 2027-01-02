pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "../config/Mosaic.js" as Mosaic

// The tiles of Mosaic's Start: which there are, their sizes (Config.bar.startTiles: {id: "small" |
// "medium" | "wide" | "large" | "off"}) and their groups (Config.bar.startGroups: [{name, ids}]).
// An id is an app's, or «~…» for a live one; drawn by modules/bar/StartTileBoard.
Singleton {
    id: root

    readonly property var spans: ({ "small": [1, 1], "medium": [2, 2], "wide": [4, 2], "large": [4, 4] })
    readonly property var chosen: Config.bar.startTiles || ({})
    // every live one: there at once, or only when asked for («Добавить плитку»)
    readonly property var live: [
        {
            "id": "~clock",
            "name": I18n.t("Часы", "Clock"),
            "icon": "clock",
            "there": true
        },
        {
            "id": "~weather",
            "name": I18n.t("Погода", "Weather"),
            "icon": "cloudSun",
            "size": "large",
            "there": Forecast.ok
        },
        {
            "id": "~event",
            "name": I18n.t("Ближайшее событие", "Next event"),
            "icon": "calendar",
            "there": events.length > 0
        },
        {
            "id": "~agents",
            "name": I18n.t("Агенты ИИ", "AI agents"),
            "icon": "bot",
            "there": AiAgents.agents.length > 0
        },
        {
            "id": "~music",
            "name": I18n.t("Музыка", "Music"),
            "icon": "music",
            "there": !!Lyrics.player && Lyrics.title !== ""
        },
        {
            "id": "~battery",
            "name": I18n.t("Батарея", "Battery"),
            "icon": "battery",
            "size": "medium",
            "asked": true,
            "there": Power.hasBattery
        },
        {
            "id": "~load",
            "name": I18n.t("Загрузка", "Load"),
            "icon": "gauge",
            "size": "medium",
            "asked": true,
            "there": true
        },
        {
            "id": "~photo",
            "name": I18n.t("Фото из папки…", "Photos from a folder…"),
            "icon": "image",
            "size": "large",
            "asked": true,
            "there": !!Config.bar.startPhotos
        }
    ]
    readonly property var events: {
        CalendarEvents.revision;
        return CalendarEvents.upcoming();
    }
    // {id: {id, name, app, size}} of what stands in Start now
    readonly property var tiles: {
        const out = {};
        for (const l of live) {
            const s = chosen[l.id];
            if (l.there && s !== "off" && (!l.asked || s))
                out[l.id] = { "id": l.id, "name": l.name, "app": null, "size": spans[s] && s !== "small" ? s : l.size || "wide" };
        }
        StartApps.pinned.slice(0, 24).forEach((a, i) => {
            const s = chosen[a.id];
            if (s !== "off")
                out[a.id] = { "id": a.id, "name": a.name, "app": a, "size": spans[s] && s !== "large" ? s : i >= 2 && i <= 5 || i > 13 ? "small" : "medium" };
        });
        return out;
    }
    readonly property var groups: Mosaic.grouped(Config.bar.startGroups, Object.keys(tiles))
    function groupName(name) {
        return name === "~now" ? I18n.t("Сейчас", "Now") : name === "~apps" ? I18n.t("Программы", "Apps") : name;
    }
    function keep(groups) {
        Config.bar.startGroups = groups;
    }
    function rename(at, name) {
        const old = groups[at], n = name.trim();
        if (old && n && n !== groupName(old.name))
            keep(groups.map((g, i) => i === at ? { "name": n, "ids": g.ids } : g));
    }
    function setSize(id, size) {
        const m = Object.assign({}, chosen);
        m[id] = size;
        Config.bar.startTiles = m;
    }

    function sizesOf(t) {
        return [["small", I18n.t("Маленькая плитка", "Small tile")], ["medium", I18n.t("Средняя плитка", "Medium tile")], ["wide", I18n.t("Широкая плитка", "Wide tile")], ["large", I18n.t("Большая плитка", "Large tile")]].filter(s => s[0] !== (t.app ? "large" : "small"));
    }
    function menuFor(t) {
        const out = sizesOf(t).map(s => ({ "label": s[1], "checkable": true, "checked": t.size === s[0], "run": () => root.setSize(t.id, s[0]) }));
        if (t.id === "~photo")
            out.push({ "label": I18n.t("Другая папка…", "Another folder…"), "icon": "folder", "run": () => root.pickPhotos() });
        out.push({ "label": I18n.t("Убрать плитку", "Remove the tile"), "icon": "close", "run": () => root.setSize(t.id, "off") });
        return out;
    }
    // «Добавить плитку»: the live ones that are not in Start, the apps taken out of it
    function addMenu() {
        const out = live.filter(l => (l.there || l.id === "~photo") && !tiles[l.id]).map(l => ({
                    "label": l.name,
                    "icon": l.icon,
                    "run": () => l.there ? root.setSize(l.id, l.size || "wide") : root.pickPhotos()
                }));
        for (const a of StartApps.pinned.slice(0, 24))
            if (chosen[a.id] === "off")
                out.push({ "label": a.name, "icon": "plus", "run": () => root.setSize(a.id, "medium") });
        out.push({ "label": I18n.t("Программу закрепите правой кнопкой в списке", "Pin an app with a right click in the list"), "icon": "info", "enabled": false });
        return out;
    }

    // the photos' folder, from the desktop's own chooser; Start has to be out of its way
    function pickPhotos() {
        if (picker.running)
            return;
        Shell.closeStart();
        picker.running = true;
    }
    Process {
        id: picker
        command: ["python3", Quickshell.shellDir + "/scripts/pick-file.py", "--dir", I18n.t("MephistoOS: папка с фотографиями для «Пуска»", "MephistoOS: a folder of photos for Start")]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = text.trim();
                if (!d)
                    return;
                Config.bar.startPhotos = d;
                root.setSize("~photo", "large");
            }
        }
    }
}

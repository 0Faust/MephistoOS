pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "BatteryRules.js" as BatteryRules

// Monitor configuration through niri: live apply via `niri msg output`, persist to monitor.kdl.
// The main screen: MephistoOS's own (Config.system.primaryScreen → Shell.primaryScreen), and
// niri focuses it at login (`focus-at-startup`, scripts/primary-output.py).
Singleton {
    id: root

    property var niriFocused: []      // outputs with focus-at-startup in niri's config
    property string primaryLog: ""
    // "" = automatic (the widest screen); niri is left as it is then
    function setPrimary(name) {
        if (nested && DemoGuard.block("primary monitor"))
            return;
        Config.system.primaryScreen = name;
        primaryLog = "";
    }
    Process {
        id: loginPrimary
    }
    Process {
        id: primary
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.error)
                        root.primaryLog = I18n.t("Umbriel: ", "Umbriel: ") + r.error;
                    else if (r.focused)
                        root.niriFocused = r.focused;
                    else if (r.ok)
                        root.primaryLog = r.changed.length ? I18n.t("Umbriel теперь фокусирует его при входе (", "Umbriel now focuses it at login (") + r.changed.join(", ") + ")" : "";
                } catch (e) {}
            }
        }
        onExited: if (command[2] === "set")
            Qt.callLater(root.primaryStatus)
    }
    function primaryStatus() {
        if (nested)
            return;
        if (primary.running)
            return;
        primary.command = ["python3", Quickshell.shellDir + "/scripts/primary-output.py", "status"];
        primary.running = true;
    }

    // niri runs a monitor nobody picked a mode for at its preferred mode — 60 Hz on most 144 Hz
    // screens. At every start (and when a monitor is plugged in) those get their fastest refresh
    // rate at the same size, live and saved (scripts/niri_outputs.py best); a mode the user chose
    // in Settings → Monitor or wrote in monitor.kdl is never touched.
    function autoRefresh() {
        // Umbriel manages output modes via umbriel-desktop.toml; never invoke niri_outputs.py.
    }
    Timer {
        running: Config.ready && !Shell.dev
        interval: 6000
        onTriggered: root.autoRefresh()
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (!Shell.dev)
                hotplugRate.restart();
        }
    }
    Timer {
        id: hotplugRate
        interval: 4000
        onTriggered: root.autoRefresh()
    }
    // ---- a rate held over the settings off the charger (services/BatteryRate) ----
    readonly property string inner: BatteryRules.innerName(Object.keys(outputs))
    property string heldMode: ""        // "" = nothing is held
    property string configuredMode: ""  // the user's own mode of that screen, from the settings
    signal ownRatePicked()              // another rate was picked by hand meanwhile
    Timer {
        id: refreshLater
        interval: 1500
        onTriggered: root.refresh()
    }

    readonly property string monitorFile: Config.dir + "/umbriel-outputs.toml"
    property var outputs: ({})        // name -> niri output json
    property var draft: ({})          // name -> {mode, scale, transform, x, y, vrr, off}
    property var live: ({})           // the same as niri runs it now (the last query)
    property string log: ""
    readonly property bool busy: worker.running || undo !== null

    readonly property var transforms: [
        {
            "label": I18n.t("обычная", "Normal"),
            "value": "normal"
        },
        {
            "label": "90°",
            "value": "90"
        },
        {
            "label": "180°",
            "value": "180"
        },
        {
            "label": "270°",
            "value": "270"
        },
        {
            "label": I18n.t("зеркально", "Flipped"),
            "value": "flipped"
        },
        {
            "label": I18n.t("зеркально 90°", "Flipped 90°"),
            "value": "flipped-90"
        },
        {
            "label": I18n.t("зеркально 180°", "Flipped 180°"),
            "value": "flipped-180"
        },
        {
            "label": I18n.t("зеркально 270°", "Flipped 270°"),
            "value": "flipped-270"
        }
    ]

    // how the monitor stands: the turn without the mirror, and the mirror on its own
    readonly property var turns: [
        {
            "label": I18n.t("Как обычно", "Normal"),
            "hint": I18n.t("горизонтально", "landscape"),
            "value": "0"
        },
        {
            "label": I18n.t("На боку ↻", "On its side ↻"),
            "hint": I18n.t("90°, вертикально", "90°, portrait"),
            "value": "90"
        },
        {
            "label": I18n.t("Вверх ногами", "Upside down"),
            "hint": "180°",
            "value": "180"
        },
        {
            "label": I18n.t("На боку ↺", "On its side ↺"),
            "hint": I18n.t("270°, вертикально", "270°, portrait"),
            "value": "270"
        }
    ]
    function turnOf(t) {
        const m = String(t || "normal").match(/(\d+)$/);
        return m ? m[1] : "0";
    }
    function mirroredOf(t) {
        return String(t || "").startsWith("flipped");
    }
    function transformOf(turn, mirrored) {
        return turn === "0" ? (mirrored ? "flipped" : "normal") : (mirrored ? "flipped-" : "") + turn;
    }
    // turn (or mirror) a monitor right away; it comes back unless kept (keep) within 15 s
    function turn(name, transform) {
        set(name, "transform", transform);
        apply();
    }

    // the refresh rates a monitor has at the size it runs now, fastest first (one per whole
    // hertz: 143.981 and 144.000 are the same choice to a person)
    function ratesOf(name) {
        const o = outputs[name];
        const d = draft[name];
        if (!o || !o.modes || !d || !d.mode)
            return [];
        const size = d.mode.split("@")[0];
        const seen = {};
        const out = [];
        for (const m of o.modes.slice().sort((a, b) => b.refresh_rate - a.refresh_rate)) {
            const hz = Math.round(m.refresh_rate / 1000);
            if (m.width + "x" + m.height !== size || seen[hz])
                continue;
            seen[hz] = true;
            out.push({
                "hz": hz,
                "mode": modeString(m)
            });
        }
        return out;
    }
    function rateOf(name) {
        const d = draft[name];
        return d && d.mode ? Math.round(parseFloat(d.mode.split("@")[1] || "0")) : 0;
    }
    // a refresh rate right away; like a turn it comes back unless kept within 15 s
    function setMode(name, mode) {
        set(name, "mode", mode);
        apply();
    }

    function transformFromJson(t) {
        return ({
                "Normal": "normal",
                "90": "90",
                "180": "180",
                "270": "270",
                "_90": "90",
                "_180": "180",
                "_270": "270",
                "Flipped": "flipped",
                "Flipped90": "flipped-90",
                "Flipped180": "flipped-180",
                "Flipped270": "flipped-270"
            })[t] || "normal";
    }
    function modeString(m) {
        return m.width + "x" + m.height + "@" + (m.refresh_rate / 1000).toFixed(3);
    }
    function modeLabel(m) {
        return m.width + "×" + m.height + " @ " + (m.refresh_rate / 1000).toFixed(2) + I18n.t(" Гц", " Hz") + (m.is_preferred ? " ★" : "");
    }

    // The nested session reads the adapter, not the host niri: a monitor change
    // must never reach the real machine.
    readonly property bool nested: DemoGuard.nested
    function syncNested(force = false) {
        const o = {};
        for (const item of ((Niri.state || {}).outputs || [])) {
            const size = item.logical_size || { "width": 1920, "height": 1080 };
            const modes = (item.modes || []).map(m => ({
                    "width": m.width,
                    "height": m.height,
                    "refresh_rate": m.refresh_mhz || 60000,
                    "is_preferred": !!m.preferred,
                    "current": !!m.current
                }));
            if (!modes.length)
                modes.push({ "width": size.width, "height": size.height, "refresh_rate": 60000, "current": true });
            o[item.name] = {
                "name": item.name,
                "make": item.make || "",
                "model": item.model || "Umbriel",
                "serial": item.serial || "",
                "modes": modes,
                "current_mode": Math.max(0, modes.findIndex(m => m.current)),
                "logical": { "scale": item.scale || 1, "x": (item.position || {}).x || 0, "y": (item.position || {}).y || 0, "transform": "Normal" },
                "vrr_enabled": false,
                "hdr": !!item.hdr,
                "adaptive_sync": item.adaptive_sync,
                "direct_scanout": item.direct_scanout || null,
                "hdr_active": !!item.hdr_active
            };
        }
        // Unrelated adapter updates must preserve pending edits in Settings.
        if (!force && JSON.stringify(o) === JSON.stringify(outputs))
            return;
        outputs = o;
        const d = {};
        for (const name in o) {
            const m = o[name].modes[o[name].current_mode];
            d[name] = {
                "mode": modeString(m),
                "scale": o[name].logical.scale,
                "transform": "normal",
                "x": o[name].logical.x,
                "y": o[name].logical.y,
                "vrr": false,
                "hdr": false,
                "off": false
            };
        }
        draft = d;
        live = JSON.parse(JSON.stringify(d));
    }
    Connections {
        target: Niri
        function onStateChanged() {
            root.syncNested();
        }
    }
    function refresh() {
        syncNested(true);
    }
    Component.onCompleted: refresh()

    function set(name, key, value) {
        const d = Object.assign({}, draft);
        d[name] = Object.assign({}, d[name]);
        d[name][key] = value;
        draft = d;
    }

    property var undo: null
    property var previewOutputs: ({})
    property string previewToken: ""
    property bool persistOnKeep: true
    property int confirmLeft: 0

    function apply(persist = true) {
        if (busy || (nested && DemoGuard.block("monitor change")))
            return;
        previewOutputs = JSON.parse(JSON.stringify(draft));
        // the calm rate held now is not the user's choice: their own goes into the settings
        if (heldMode && previewOutputs[inner] && !previewOutputs[inner].off) {
            const kept = BatteryRules.keptMode(previewOutputs[inner].mode, heldMode, configuredMode);
            previewOutputs[inner].mode = kept.mode;
            if (kept.own)
                ownRatePicked();
        }
        persistOnKeep = persist;
        run("apply", {outputs: previewOutputs});
    }
    function keep() {
        if (undo !== null && !worker.running)
            run("confirm", {token: previewToken, persist: persistOnKeep, outputs: previewOutputs});
    }
    function revert() {
        if (undo !== null && !worker.running)
            run("revert", {token: previewToken});
    }
    function run(action, payload) {
        worker.action = action;
        worker.command = ["python3", Quickshell.shellDir + "/../adapter/mephisto_outputs.py", action, JSON.stringify(payload)];
        worker.running = true;
    }
    function clearPreview() {
        confirmTimer.stop();
        confirmLeft = 0;
        previewToken = "";
        undo = null;
    }
    Timer {
        id: confirmTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.confirmLeft = Math.max(0, root.confirmLeft - 1);
            if (!root.confirmLeft && !worker.running) {
                stop();
                root.revert();
            }
        }
    }
    Process {
        id: worker
        property string action
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) {
                        if (result.expired)
                            root.clearPreview();
                        root.log = result.error;
                    } else if (worker.action === "apply") {
                        root.previewToken = result.confirm_token;
                        root.undo = root.live;
                        root.confirmLeft = result.confirm_timeout;
                        root.log = "";
                        confirmTimer.restart();
                    } else {
                        root.clearPreview();
                        if (worker.action === "revert")
                            root.log = I18n.t("Прежние настройки восстановлены.", "Previous settings restored.");
                        else
                            root.log = root.persistOnKeep ? I18n.t("Настройки монитора сохранены.", "Monitor settings saved.") : I18n.t("Режим оставлен до выхода из сеанса.", "Mode kept for this session.");
                    }
                } catch (e) {
                    root.log = text.trim() || String(e);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) root.log = text.trim()
        }
        onExited: refreshLater.restart()
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import "BatteryRules.js" as BatteryRules

// The laptop panel's backlight and the keyboard's light (/sys/class/backlight, …/leds/*kbd_backlight),
// set through logind (Session.SetBrightness: the session's owner may, no root, no brightnessctl).
// The brightness keys (cfg/mephistoos-laptop.kdl → `mephisto brightness up|down`), the OSD, the
// sliders (Settings → Display, the battery panel), and the dimming 30 s before the screens go
// off, lock or sleep (Settings → Power). Levels are perceived ones (the square root of the raw
// value): the keys' steps feel even, finer at the dark end. A desktop has none of it (`available`).
Singleton {
    id: root

    readonly property var dev: (Laptop.info.backlights || [])[0] || null
    readonly property bool available: !!dev || ddcAvailable
    readonly property bool laptopAvailable: !!dev
    readonly property var kbdDev: (Laptop.info.kbd || [])[0] || null
    readonly property bool kbdAvailable: !!kbdDev
    readonly property string sys: Quickshell.env("MEPHISTO_SYSFS") || "/sys"

    property int raw: dev ? dev.value : 0
    readonly property int max: dev ? dev.max : 1
    property bool ddcAvailable: false
    property string _ddcDisplaysJson: "[]"
    readonly property var ddcDisplays: JSON.parse(_ddcDisplaysJson)
    property bool _ddcScanning: false
    property int ddcLevel: 50
    property int _ddcWant: -1
    // 0…1 as the eye sees it
    readonly property real level: dev ? (max > 0 ? Math.sqrt(Math.max(0, raw) / max) : 0) : (ddcAvailable ? Math.max(0, Math.min(1, ddcLevel / 100)) : 0)
    property int kbd: kbdDev ? kbdDev.value : 0
    readonly property int kbdMax: kbdDev ? kbdDev.max : 1
    signal changed(string kind)              // "brightness" | "kbd": the OSD shows it

    function toRaw(l) {
        const floor = Math.max(1, Math.round((Config.laptop.minBrightness || 0.02) * max));
        return Math.max(floor, Math.min(max, Math.round(l * l * max)));
    }
    function set(l, quiet) {
        const clamped = Math.max(0, Math.min(1, l));
        if (dev) {
            raw = toRaw(clamped);
            _want = raw;
            push.restart();
        }
        if (ddcAvailable) {
            const pct = Math.max(0, Math.min(100, Math.round(clamped * 100)));
            ddcLevel = pct;
            _ddcWant = pct;
            ddcPush.restart();
        }
        if (!dev && !ddcAvailable)
            return;
        if (!quiet)
            changed("brightness");
    }
    function refreshDdc() {
        if (!_ddcScanning)
            _ddcScanning = true;
    }
    function setDdc(bus, pct) {
        const p = Math.max(0, Math.min(100, Math.round(pct)));
        Quickshell.execDetached(["ddcutil", "--bus", String(bus), "--noverify", "setvcp", "10", String(p)]);
    }
    function step(d) {
        const s = Math.max(1, Config.laptop.brightnessStep || 5) / 100;
        // land on the grid of steps, so up then down comes back to the same place
        set(Math.round(level / s + d) * s);
    }
    function up() {
        step(1);
    }
    function down() {
        step(-1);
    }
    function setKbd(v, quiet) {
        if (!kbdDev)
            return;
        kbd = Math.max(0, Math.min(kbdMax, Math.round(v)));
        logind(["leds", kbdDev.name, kbd]);
        if (!quiet)
            changed("kbd");
    }
    function kbdCycle() {
        setKbd(kbd >= kbdMax ? 0 : kbd + 1);
    }

    // one SetBrightness per frame at most while a slider is dragged
    property int _want: -1
    Timer {
        id: push
        interval: 16
        onTriggered: if (root.dev && root._want >= 0)
            root.logind(["backlight", root.dev.name, root._want])
    }
    Timer {
        id: ddcPush
        interval: 250
        onTriggered: {
            if (!root.ddcAvailable || root._ddcWant < 0)
                return;
            const p = String(root._ddcWant);
            for (let i = 0; i < root.ddcDisplays.length; i++)
                Quickshell.execDetached(["ddcutil", "--bus", String(root.ddcDisplays[i].bus), "--noverify", "setvcp", "10", p]);
        }
    }
    Process {
        id: ddcProbe
        running: root._ddcScanning
        command: ["sh", "-c", "command -v ddcutil >/dev/null && ddcutil detect --brief 2>/dev/null || true"]
        onExited: root._ddcScanning = false
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                const found = [];
                let curBus = "";
                for (let i = 0; i < lines.length; i++) {
                    const bm = lines[i].match(/\/dev\/i2c-(\d+)/);
                    if (bm)
                        curBus = bm[1];
                    const mm = lines[i].match(/Monitor:\s*(.+)$/);
                    if (mm && curBus) {
                        found.push({ "bus": curBus, "model": mm[1].trim() });
                        curBus = "";
                    }
                }
                root._ddcDisplaysJson = JSON.stringify(found);
                root.ddcAvailable = found.length > 0;
            }
        }
    }
    Timer {
        running: true
        interval: 6000
        onTriggered: root.refreshDdc()
    }
    function logind(args) {
        Quickshell.execDetached(["busctl", "call", "--system", "org.freedesktop.login1", "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session", "SetBrightness", "ssu", String(args[0]), String(args[1]), String(args[2])]);
    }

    // the firmware may move it too (a key handled by the EC, an ambient sensor): look now and then
    FileView {
        id: now
        path: root.dev ? root.sys + "/class/backlight/" + root.dev.name + "/brightness" : ""
        onLoaded: {
            const v = parseInt(text());
            if (!isNaN(v) && !push.running && !dimmer.dimmed)
                root.raw = v;
        }
    }
    FileView {
        id: kbdNow
        path: root.kbdDev ? root.sys + "/class/leds/" + root.kbdDev.name + "/brightness" : ""
        onLoaded: {
            const v = parseInt(text());
            if (!isNaN(v) && !dimmer.dimmed)
                root.kbd = v;
        }
    }
    Timer {
        running: root.available || root.kbdAvailable
        repeat: true
        interval: 4000
        onTriggered: {
            if (root.available)
                now.reload();
            if (root.kbdAvailable)
                kbdNow.reload();
        }
    }

    // ---- darker off the charger, the old brightness back on it (Settings → Battery) ----
    // Only the built-in panel, only down; a level set by hand meanwhile stays. What to come back
    // to is on disk: the shell or the computer may restart before the charger is back.
    property var held: null                  // {before, set}: raw values
    function put(v) {
        if (dimmer.dimmed) {
            dimmer.raw = v;                  // the screen sleeps dimmed: it wakes up at this
            return;
        }
        raw = v;
        _want = v;
        push.restart();
    }
    function hold(h) {
        held = h;
        heldFile.setText(h ? JSON.stringify(h) : "");
    }
    function giveBack() {
        if (!held || !dev)
            return;
        const back = BatteryRules.restored(held, dimmer.dimmed ? dimmer.raw : raw);
        if (back > 0)
            put(Math.min(back, max));
        hold(null);
    }
    Connections {
        target: Power
        enabled: !Shell.dev && !DemoGuard.nested
        function onUnplugged() {
            if (!Power.settled || !root.dev || !Config.laptop.batteryDim)
                return;
            const h = BatteryRules.dimmed(dimmer.dimmed ? dimmer.raw : root.raw, root.toRaw(Config.laptop.batteryBrightness / 100));
            root.hold(h);
            if (h)
                root.put(h.set);
        }
        function onPluggedIn() {
            if (Power.settled)
                root.giveBack();
        }
        // the charger came back while the shell was away
        function onSettledChanged() {
            if (Power.hasBattery && Power.plugged)
                root.giveBack();
        }
    }
    FileView {
        id: heldFile
        path: Config.stateDir + "/battery-brightness"
        printErrors: false
        onLoaded: {
            if (root.held || !text().trim())
                return;
            try {
                root.held = JSON.parse(text());
            } catch (e) {}
        }
    }

    // ---- dim before the first idle step (Power.firstIdleMinutes), back on any input ----
    QtObject {
        id: dimmer
        property bool dimmed: false
        property int raw: -1
        property int kbd: -1
    }
    IdleWatch {
        enabled: Power.idleWatch && Config.power.dim && (root.available || root.kbdAvailable && Config.laptop.kbdAuto) && Power.firstIdleMinutes < 0x7fffffff
        timeout: Math.max(15, Power.firstIdleMinutes * 60 - 30)
        respectInhibitors: true
        onIsIdleChanged: isIdle ? root.dim() : root.undim()
    }
    function dim() {
        if (dimmer.dimmed || Shell.locked)
            return;
        dimmer.dimmed = true;
        dimmer.raw = raw;
        dimmer.kbd = kbd;
        if (available)
            set(level / Math.sqrt(3), true);
        if (kbdAvailable && Config.laptop.kbdAuto && kbd > 0)
            setKbd(0, true);
    }
    function undim() {
        if (!dimmer.dimmed)
            return;
        dimmer.dimmed = false;
        if (available && dimmer.raw > 0) {
            raw = dimmer.raw;
            _want = raw;
            push.restart();
        }
        if (kbdAvailable && dimmer.kbd > 0)
            setKbd(dimmer.kbd, true);
    }
}

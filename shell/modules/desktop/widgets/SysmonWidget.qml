pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets

// CPU / GPU / RAM / temperatures / network (paused while the desk is out of sight: locked or
// under a fullscreen window):
//   S  four numbers in a little grid
//   M  pixel meters
//   L  the meters, the last minute of CPU and GPU in columns, the three busiest programs
//      (scripts/top-procs.py, running only while an L is on show)
// In hell (Theme.realm) the same numbers as Heat, Inferno, Souls and Cauldron, in meters of fire.
Item {
    id: root

    property string screenName
    property var widget
    property string size: "m"
    property string frameKind: "window"
    property bool face: true
    readonly property bool passive: true     // nothing to click: no input copy needed
    // false: kept but nobody looks (the closed sidebar: its 2 s timer and a second nvidia-smi ran
    // all day, 16.10)
    property bool awake: true
    readonly property bool seen: visible && awake && !Shell.hiddenScreen(screenName)
    // Hysteresis for helper processes: 350ms settle on start, 4s cooldown before stopping
    // so quick fullscreen/workspace transitions never kill & cold-respawn 3 Python processes.
    property bool procActive: false
    Timer {
        id: procGate
        interval: root.seen ? 350 : 4000
        onTriggered: root.procActive = root.seen
    }
    onSeenChanged: {
        if (seen === procActive)
            procGate.stop();
        else
            procGate.restart();
    }
    Component.onCompleted: if (seen)
        procGate.restart()
    // the last minute (a reading every 2 s) of CPU and GPU, for L's columns
    readonly property int histLen: 30
    property var cpuHist: []
    property var gpuHist: []
    function pushHist(list, v) {
        const out = list.concat([Math.max(0, v)]);
        return out.length > histLen ? out.slice(out.length - histLen) : out;
    }
    // L: the three busiest programs
    property var busiest: []

    property real cpu: 0
    property real cpuTemp: -1
    property real ram: 0
    property string ramText: ""
    property real gpu: -1
    property real gpuTemp: -1
    property real intelGpu: -1
    property bool hasIntelGpu: false
    property int gpuCount: 0
    readonly property bool showIntelGpu: hasIntelGpu && (Config.desktop.sysmonGpus || "auto") !== "off" && ((Config.desktop.sysmonGpus || "auto") === "on" || gpuCount > 1)
    property string vramText: ""
    property real rx: 0
    property real tx: 0
    property var _cpuLast: null
    property var _netLast: null
    property string cpuTempPath: ""
    onCpuTempPathChanged: if (cpuTempPath)
        temp.reload()

    implicitWidth: size === "s" ? sGrid.implicitWidth : Theme.u * (size === "l" ? 150 : 130)
    implicitHeight: size === "s" ? sGrid.implicitHeight : col.implicitHeight

    function human(bps) {
        const k = bps / 1024;
        return k < 1024 ? k.toFixed(0) + " " + I18n.t("КБ/с", "KB/s") : (k / 1024).toFixed(1) + " " + I18n.t("МБ/с", "MB/s");
    }

    // perf (issue #168 #4): /proc reloads every 2 s made ~1.7 MB/min of QString
    // garbage; 5 s keeps the widget readable at a third of the churn
    Timer {
        interval: 5000
        running: root.seen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.size === "l") {
                root.cpuHist = root.pushHist(root.cpuHist, root.cpu);
                root.gpuHist = root.pushHist(root.gpuHist, root.gpu);
            }
            stat.reload();
            mem.reload();
            net.reload();
            if (root.cpuTempPath)
                temp.reload();
        }
    }
    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4], total = f.reduce((a, b) => a + b, 0);
            if (root._cpuLast && total > root._cpuLast.t)
                root.cpu = Math.max(0, Math.min(1, 1 - (idle - root._cpuLast.i) / (total - root._cpuLast.t)));
            root._cpuLast = {
                "t": total,
                "i": idle
            };
        }
    }
    FileView {
        id: mem
        path: "/proc/meminfo"
        onLoaded: {
            const t = text();
            const g = k => parseInt((t.match(new RegExp(k + ":\\s+(\\d+)")) || [0, 0])[1]);
            const total = g("MemTotal"), avail = g("MemAvailable");
            root.ram = 1 - avail / Math.max(1, total);
            root.ramText = ((total - avail) / 1048576).toFixed(1) + " / " + (total / 1048576).toFixed(0) + " " + I18n.t("ГБ", "GB");
        }
    }
    FileView {
        id: net
        path: "/proc/net/dev"
        onLoaded: {
            let rx = 0, tx = 0;
            for (const l of text().split("\n").slice(2)) {
                const m = l.trim().split(/[:\s]+/);
                if (!m[0] || m[0] === "lo" || m[0].startsWith("veth") || m[0].startsWith("docker"))
                    continue;
                rx += parseInt(m[1]) || 0;
                tx += parseInt(m[9]) || 0;
            }
            const now = Date.now();
            if (root._netLast) {
                const dt = (now - root._netLast.at) / 1000;
                root.rx = Math.max(0, (rx - root._netLast.rx) / dt);
                root.tx = Math.max(0, (tx - root._netLast.tx) / dt);
            }
            root._netLast = {
                "rx": rx,
                "tx": tx,
                "at": now
            };
        }
    }
    FileView {
        id: temp
        path: root.cpuTempPath
        printErrors: false
        onLoaded: root.cpuTemp = parseInt(text()) / 1000
    }
    // find the CPU sensor once (k10temp / coretemp / zenpower)
    Process {
        running: true
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in k10temp|coretemp|zenpower|cpu_thermal) echo $h/temp1_input; exit;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: root.cpuTempPath = text.trim()
        }
    }
    // Unified monitor process (replaces 3 separate Python processes: top-procs, gpu-intel-read, gpu-stats)
    Process {
        id: sysmonProc
        running: root.procActive
        command: root.size === "l" ? ["python3", "-u", Quickshell.shellDir + "/scripts/sysmon-watch.py", "--procs", "--interval", "5"] : ["python3", "-u", Quickshell.shellDir + "/scripts/sysmon-watch.py", "--interval", "5"]
        stdout: SplitParser {
            onRead: line => {
                let msg;
                try {
                    msg = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (!msg || !msg.t)
                    return;
                if (msg.t === "procs" && Array.isArray(msg.v)) {
                    root.busiest = msg.v;
                } else if (msg.t === "intel" && msg.v) {
                    root.hasIntelGpu = msg.v.intel === true;
                    root.gpuCount = msg.v.count || 0;
                    root.intelGpu = msg.v.load >= 0 ? msg.v.load / 100 : -1;
                } else if (msg.t === "gpu" && Array.isArray(msg.v) && msg.v.length >= 4 && !isNaN(msg.v[0])) {
                    root.gpu = Math.max(0, Math.min(1, msg.v[0] / 100));
                    root.gpuTemp = msg.v[1];
                    if (msg.v[3] > 0)
                        root.vramText = (msg.v[2] / 1024).toFixed(1) + " / " + (msg.v[3] / 1024).toFixed(0) + " " + I18n.t("ГБ", "GB");
                    else if (msg.v[1] < 0)
                        root.vramText = I18n.t("сон", "sleep");
                }
            }
        }
        onExited: root.intelGpu = -1
    }

    readonly property var sReadings: [...root.readings.filter(r => r.id === "cpu" || r.id === "gpu" || r.id === "ram"), {
        "k": I18n.t("Сеть", "Net"),
        "id": "net",
        "big": "↓ " + root.human(root.rx).replace(/ .*/, ""),
        "c": Theme.ok
    }]

    // ---- pixel and hell ----
    function vramOf() {
        return root.vramText ? parseFloat(root.vramText) / Math.max(1, parseFloat(root.vramText.split("/")[1])) : 0;
    }
    readonly property var readings: [
        {
            "k": "CPU",
            "id": "cpu",
            "v": root.cpu,
            "t": Math.round(root.cpu * 100) + "%" + (root.cpuTemp > 0 ? "  " + Math.round(root.cpuTemp) + "°" : ""),
            "c": Theme.accent,
            "hist": "cpu"
        },
        {
            "k": "GPU",
            "id": "gpu",
            "v": Math.max(0, root.gpu),
            "t": root.gpu < 0 ? "—" : Math.round(root.gpu * 100) + "%" + (root.gpuTemp > 0 ? "  " + Math.round(root.gpuTemp) + "°" : ""),
            "c": Theme.accent2,
            "hist": "gpu"
        },
        ...(root.showIntelGpu ? [{
            "k": "Intel GPU", "id": "gpu2", "v": Math.max(0, root.intelGpu),
            "t": root.intelGpu < 0 ? "—" : Math.round(root.intelGpu * 100) + "%",
            "c": Theme.accent3
        }] : []),
        {
            "k": "RAM",
            "id": "ram",
            "v": root.ram,
            "t": root.ramText,
            "c": Theme.accent4
        },
        {
            "k": "VRAM",
            "id": "vram",
            "v": root.vramOf(),
            "t": root.vramText || "—",
            "c": Theme.accent3
        }
    ]
    readonly property string labelFont: Theme.hell ? Theme.fontHellText : Theme.fontBody
    readonly property int labelPx: Theme.hell ? Theme.hellTextPx(Theme.fs) : Theme.sizeBody
    readonly property bool cozyCompact: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine
    function labelOf(r) {
        // hell: the reading's plain name first, the circle's word after it (HellLook.label)
        return Theme.hell ? HellLook.label(r.id, r.k) : r.k;
    }

    // S: four numbers, two by two
    Grid {
        id: sGrid
        visible: root.size === "s"
        columns: 2
        columnSpacing: Theme.u * 6
        rowSpacing: Theme.u * 2
        Repeater {
            model: root.sReadings.length
            Column {
                id: cell
                required property int index
                readonly property var modelData: root.sReadings[index]
                spacing: 0
                PxText {
                    text: Theme.hell && cell.modelData.id !== "net" ? root.labelOf(cell.modelData) : cell.modelData.k
                    kind: "tiny"
                    font.family: root.labelFont
                    color: Theme.hell ? Theme.hellTextDim : Theme.textDim
                }
                PxText {
                    text: cell.modelData.big || (cell.modelData.id === "gpu" && root.gpu < 0 ? "—" : Math.round(cell.modelData.v * 100) + "%")
                    font.family: Theme.hell ? Theme.fontHellText : Theme.fontTitle
                    font.pixelSize: Theme.hell ? Theme.hellTextPx(Theme.fs * 1.6) : Theme.fontPx(20, Theme.fontTitle)
                    color: Theme.hell ? Theme.hellText : cell.modelData.c
                }
            }
        }
    }

    // M and L: the meters (L: the last minute under CPU and GPU, the busiest programs at the end)
    Column {
        id: col
        visible: root.size !== "s"
        width: parent.width
        spacing: root.cozyCompact ? Theme.u * 2 : Theme.u * 3

        Repeater {
            model: root.readings.length
            Column {
                id: r
                required property int index
                readonly property var modelData: root.readings[index]
                width: col.width
                spacing: Theme.u
                // Classic cozy mockup: compact single-line horizontal row (LABEL | chunky segmented bar | VALUE)
                Row {
                    visible: root.cozyCompact
                    width: parent.width
                    spacing: Theme.u * 3
                    PxText {
                        width: Theme.u * 26
                        anchors.verticalCenter: parent.verticalCenter
                        text: r.modelData.id === "gpu2" ? "iGPU" : r.modelData.k
                        color: Theme.text
                        elide: Text.ElideRight
                        font {
                            bold: true
                            family: root.labelFont
                            pixelSize: root.labelPx
                        }
                    }
                    PxBox {
                        width: Math.max(Theme.u * 32, parent.width - Theme.u * 26 - Theme.u * 40 - parent.spacing * 2)
                        height: Theme.u * 8
                        anchors.verticalCenter: parent.verticalCenter
                        flat: true
                        outline: true
                        edgeColor: Theme.edge
                        color: Theme.sunken
                        Row {
                            spacing: Math.max(1, Theme.u / 2)
                            anchors {
                                fill: parent
                                margins: Math.max(1, Theme.u / 2)
                            }
                            Repeater {
                                model: 14
                                Rectangle {
                                    required property int index
                                    readonly property bool lit: index < Math.round(r.modelData.v * 14)
                                    width: parent ? (parent.width - 13 * parent.spacing) / 14 : 0
                                    height: parent ? parent.height : 0
                                    color: !lit ? Theme.mix(Theme.sunken, Theme.face, 0.25) : Theme.mix(Theme.accent, Theme.accent2, index / 13)
                                    Rectangle {
                                        visible: parent.lit
                                        width: parent.width
                                        height: Math.max(1, Theme.u / 2)
                                        color: "#ffffff"
                                        opacity: 0.35
                                    }
                                }
                            }
                        }
                    }
                    PxText {
                        width: Theme.u * 40
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text: r.modelData.t
                        font.family: root.labelFont
                        font.pixelSize: root.labelPx
                        color: Theme.text
                        elide: Text.ElideLeft
                    }
                }
                // Non-cozy skins (Hell, Relic, Mephisto, Zine): stacked label + full-width meter
                Row {
                    visible: !root.cozyCompact
                    width: parent.width
                    PxText {
                        width: parent.width / 2
                        text: root.labelOf(r.modelData)
                        font.bold: !Theme.hell
                        font.family: root.labelFont
                        font.pixelSize: root.labelPx
                        color: Theme.hell ? Theme.hellTextDim : Theme.relic ? Theme.relicGold : Theme.text
                        elide: Text.ElideRight
                    }
                    PxText {
                        width: parent.width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text: r.modelData.t
                        font.family: root.labelFont
                        font.pixelSize: root.labelPx
                        color: Theme.hell ? Theme.hellText : Theme.relic ? Theme.relicInk : Theme.textDim
                    }
                }
                PxBox {
                    visible: !root.cozyCompact
                    width: parent.width
                    height: Theme.u * 7
                    sunken: true
                    hell: Theme.hell
                    edgeColor: Theme.relic ? Theme.relicBronze : Theme.edge
                    color: Theme.hell ? Theme.hellSunken : Theme.sunken
                    Row {
                        anchors.fill: parent
                        spacing: Math.max(1, Theme.u / 2)
                        Repeater {
                            model: 16
                            Rectangle {
                                required property int index
                                readonly property bool lit: index < Math.round(r.modelData.v * 16)
                                width: parent ? (parent.width - 15 * parent.spacing) / 16 : 0
                                height: parent ? parent.height : 0
                                opacity: lit || Theme.relic || !Theme.hell ? 1 : 0
                                // hell: dried blood along the meter; relic: crimson -> gold; others: accent -> accent2
                                color: !lit ? (Theme.relic ? (Theme.relicDark ? "#261016" : Qt.alpha(Theme.lo, 0.55)) : !Theme.hell ? Theme.mix(Theme.sunken, Theme.face, 0.42) : Theme.sunken) : Theme.relic ? Theme.mix(Theme.relicCrimson, Theme.relicGold, index / 15) : !Theme.hell ? Theme.mix(Theme.accent, Theme.accent2, index / 15) : index === Math.round(r.modelData.v * 16) - 1 && r.modelData.v > 0.8 ? Theme.hellAccent : Theme.hellBlood
                                Rectangle {
                                    visible: (Theme.relic || !Theme.hell) && parent.lit
                                    width: parent.width
                                    height: Math.max(1, Theme.u / 2)
                                    color: Theme.relic ? "#faecc8" : "#ffffff"
                                    opacity: Theme.relic ? 0.45 : 0.28
                                }
                            }
                        }
                    }
                }
                // L: the last minute, a column every 2 s, the newest on the right (kept for non-cozy skins)
                Item {
                    id: hist
                    visible: !root.cozyCompact && root.size === "l" && !!r.modelData.hist
                    readonly property var values: r.modelData.hist === "gpu" ? root.gpuHist : root.cpuHist
                    readonly property real colW: (width - (root.histLen - 1) * Math.max(1, Theme.u / 2)) / root.histLen
                    width: parent.width
                    height: visible ? Theme.u * 10 : 0
                    Repeater {
                        model: hist.visible ? hist.values.length : 0
                        Rectangle {
                            required property int index
                            readonly property real v: hist.values[index] || 0
                            x: hist.width - (hist.values.length - index) * (hist.colW + Math.max(1, Theme.u / 2)) + Math.max(1, Theme.u / 2)
                            width: hist.colW
                            // whole art pixels, at least one so a quiet minute still shows
                            height: Math.max(Theme.u, Math.round(v * hist.height / Theme.u) * Theme.u)
                            y: hist.height - height
                            color: Theme.hell ? (v > 0.8 ? Theme.hellAccent : Theme.hellBlood) : Qt.alpha(r.modelData.c, 0.45 + v * 0.55)
                        }
                    }
                }
            }
        }
        Row {
            spacing: Theme.u * 6
            PxText {
                text: "↓ " + root.human(root.rx)
                font.family: root.labelFont
                font.pixelSize: root.labelPx
                color: Theme.hell ? Theme.hellTextDim : Theme.ok
            }
            PxText {
                text: "↑ " + root.human(root.tx)
                font.family: root.labelFont
                font.pixelSize: root.labelPx
                color: Theme.hell ? Theme.hellTextDim : Theme.accent2
            }
        }
        // L: the three busiest programs
        Rectangle {
            visible: root.size === "l"
            width: parent.width
            height: Math.max(1, Theme.u / 2)
            color: Theme.hell ? Theme.hellRim : Qt.alpha(Theme.text, 0.2)
        }
        // L: fixed-height slot for the top 5 busiest programs so height never jumps on startup
        Item {
            visible: root.size === "l"
            width: parent.width
            implicitHeight: visible ? Math.max(procsCol.implicitHeight, 5 * (root.labelPx + Theme.u * 2) + Theme.u * 4) : 0
            Column {
                id: procsCol
                width: parent.width
                spacing: Theme.u
                Repeater {
                    model: root.size === "l" ? root.busiest : []
                    Row {
                        id: proc
                        required property var modelData
                        required property int index
                        width: procsCol.width
                        PxText {
                            width: parent.width * 0.7
                            text: (proc.index + 1) + ". " + proc.modelData.name
                            elide: Text.ElideRight
                            font.family: root.labelFont
                            font.pixelSize: root.labelPx
                            color: Theme.hell ? Theme.hellText : Theme.text
                        }
                        PxText {
                            width: parent.width * 0.3
                            horizontalAlignment: Text.AlignRight
                            text: (proc.modelData.cpu >= 10 ? Math.round(proc.modelData.cpu) : proc.modelData.cpu.toFixed(1)) + "%"
                            font.family: root.labelFont
                            font.pixelSize: root.labelPx
                            color: Theme.hell ? Theme.hellTextDim : Theme.textDim
                        }
                    }
                }
                PxText {
                    visible: root.size === "l" && root.busiest.length === 0
                    text: I18n.t("считаю, кто занят…", "seeing who is busy…")
                    kind: "tiny"
                    font.family: root.labelFont
                    color: Theme.hell ? Theme.hellTextDim : Theme.textDim
                }
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// The numbers the studio's little monitor shows (widgets/ClassicStudio): read only while it can
// be seen, and the slow ones only while their page is up.
//   on, net: what to read · cpu, ram, gpu, disk 0…1 · *Text · down, up bytes a second · *Past: the graphs
Item {
    id: root

    property bool on: false
    property bool net: false
    readonly property int keep: 34

    property real cpu: 0
    property real ram: 0
    property real gpu: 0
    property real disk: 0
    property int gpuTemp: -1
    property string ramText: ""
    property string diskText: ""
    property real down: 0
    property real up: 0
    property var cpuPast: []
    property var downPast: []
    property var upPast: []

    property var _cpu: null
    property var _net: null
    function push(list, v) {
        return list.concat([v]).slice(-keep);
    }
    function rate(b) {
        return b >= 1048576 ? (b / 1048576).toFixed(b >= 10485760 ? 0 : 1) + "M" : Math.round(b / 1024) + "K";
    }
    onNetChanged: {
        _net = null;
        if (on && net)
            netFile.reload();
    }

    Timer {
        interval: 2000
        running: root.on
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            cpuFile.reload();
            memFile.reload();
            if (root.net)
                netFile.reload();
        }
    }
    Timer {
        interval: 120000
        running: root.on
        repeat: true
        triggeredOnStart: true
        onTriggered: diskRead.running = true
    }
    FileView {
        id: cpuFile
        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
            const idle = f[3] + f[4], total = f.reduce((a, b) => a + b, 0);
            if (root._cpu && total > root._cpu.total) {
                root.cpu = Math.max(0, Math.min(1, 1 - (idle - root._cpu.idle) / (total - root._cpu.total)));
                root.cpuPast = root.push(root.cpuPast, root.cpu);
            }
            root._cpu = { "idle": idle, "total": total };
        }
    }
    FileView {
        id: memFile
        path: "/proc/meminfo"
        onLoaded: {
            const t = text(), g = k => Number((t.match(new RegExp(k + ":\\s+(\\d+)")) || [0, 0])[1]);
            const total = g("MemTotal"), used = Math.max(0, total - g("MemAvailable"));
            root.ram = total > 0 ? used / total : 0;
            root.ramText = (used / 1048576).toFixed(1) + "G";
        }
    }
    FileView {
        id: netFile
        path: "/proc/net/dev"
        onLoaded: {
            let rx = 0, tx = 0;
            for (const line of text().split("\n").slice(2)) {
                const p = line.trim().split(/[:\s]+/);
                // the machine's own cards: a bridge or a tunnel would count the same bytes twice
                if (p.length > 9 && /^(en|eth|wl|ww|usb)/.test(p[0])) {
                    rx += Number(p[1]) || 0;
                    tx += Number(p[9]) || 0;
                }
            }
            const now = Date.now(), was = root._net;
            if (was && now - was.at > 200) {
                const s = (now - was.at) / 1000;
                root.down = Math.max(0, (rx - was.rx) / s);
                root.up = Math.max(0, (tx - was.tx) / s);
                root.downPast = root.push(root.downPast, root.down);
                root.upPast = root.push(root.upPast, root.up);
            }
            if (!was || now - was.at > 200)
                root._net = { "rx": rx, "tx": tx, "at": now };
        }
    }
    Process {
        id: diskRead
        command: ["df", "-B1", "--output=used,pcent", "/"]
        stdout: SplitParser {
            onRead: line => {
                const m = line.trim().match(/^(\d+)\s+(\d+)%/);
                if (m) {
                    root.diskText = Math.round(Number(m[1]) / 1073741824) + "G";
                    root.disk = Math.min(1, Number(m[2]) / 100);
                }
            }
        }
    }
    Process {
        running: root.on
        command: ["python3", Quickshell.shellDir + "/scripts/sysmon-watch.py", "--interval", "5"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const m = JSON.parse(line);
                    if (m.t === "gpu" && Array.isArray(m.v) && m.v.length > 1) {
                        root.gpu = Math.max(0, Math.min(1, (Number(m.v[0]) || 0) / 100));
                        root.gpuTemp = Math.round(Number(m.v[1]) || -1);
                    }
                } catch (e) {}
            }
        }
    }
}

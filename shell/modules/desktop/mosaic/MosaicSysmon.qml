pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The system monitor as stained glass (widgets/SysmonWidget gives the numbers, `src`):
//   S  the processor, the video card, the memory, the network
//   M  the same with their last minutes, the cores, the temperatures, the video memory, ↓ and ↑
//   L  the same and the three busiest programs
// The memory fills its pane from below. Without a video card its neighbours take the room.
PaneSheet {
    id: root

    readonly property string size: src.size
    readonly property bool small: size === "s"
    readonly property bool large: size === "l"
    readonly property bool gpu: !src.noGpu
    cols: small ? 2 : 4
    rows: small ? 2 : large ? 4 : 3

    // the lines between the panes, in parts of the sheet
    readonly property real cx: small ? 0.5 : large ? 0.46 : 0.5
    readonly property real y1: small ? 0.5 : large ? 0.42 : 0.62       // under the video card
    readonly property real y2: small ? 0.5 : large ? 0.66 : 0.62       // under the processor

    function pct(v) {
        return v < 0 ? "—" : Math.round(v * 100) + "%";
    }
    function threadsWord(n) {
        const ten = n % 10, hundred = n % 100;
        return ten === 1 && hundred !== 11 ? "поток" : ten >= 2 && ten <= 4 && (hundred < 12 || hundred > 14) ? "потока" : "потоков";
    }
    // "1.2 МБ/с" in two: the number, the unit
    function speed(bps) {
        const t = src.human(bps), i = t.indexOf(" ");
        return [t.slice(0, i), t.slice(i + 1)];
    }

    component Name: PaneText {
        font.bold: true
        elide: Text.ElideRight
    }
    component Graph: MosaicGraph {
        property var on
        slots: root.src.histLen
        line: Qt.alpha(on.ink, 0.8)
        grid: "transparent"
        round: 0
    }

    Pane {
        id: cpu
        tone: "a"
        at: Qt.rect(0, 0, root.cx, root.y2)
        Graph {
            on: cpu
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.small ? 0 : cores.height + cpu.pad * 2
            height: parent.height * (root.small ? 0.4 : 0.3)
            values: root.src.cpuHist
        }
        Name {
            id: cpuName
            on: cpu
            x: cpu.pad
            y: cpu.pad - Theme.u
            width: parent.width - cpu.pad * 2 - cpuTemp.width
            text: root.small ? I18n.t("ЦП", "CPU") : I18n.t("Процессор", "Processor")
        }
        PaneText {
            id: cpuTemp
            on: cpu
            anchors.right: parent.right
            anchors.rightMargin: cpu.pad
            y: cpuName.y
            visible: root.src.cpuTemp > 0
            text: Math.round(root.src.cpuTemp) + "°"
        }
        PaneText {
            on: cpu
            x: cpu.pad
            anchors.top: cpuName.bottom
            width: parent.width - cpu.pad * 2
            px: root.small ? 26 : root.large ? 66 : 46
            thin: !root.small
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 12
            text: root.pct(root.src.cpu)
        }
        Column {
            id: cores
            visible: !root.small
            x: cpu.pad
            width: parent.width - cpu.pad * 2
            anchors.bottom: parent.bottom
            anchors.bottomMargin: cpu.pad - Theme.u
            spacing: Theme.u * 2
            Row {
                id: bars
                // more than 32 threads: two or four of them to a bar
                readonly property int per: Math.ceil(root.src.cores.length / 32) || 1
                readonly property int count: Math.ceil(root.src.cores.length / per)
                readonly property int gap: count > 20 ? 1 : 3
                width: parent.width
                height: Theme.u * 11
                spacing: gap
                Repeater {
                    model: root.small ? 0 : bars.count
                    Rectangle {
                        required property int index
                        readonly property var part: root.src.cores.slice(index * bars.per, (index + 1) * bars.per)
                        readonly property real load: part.length ? part.reduce((a, b) => a + b, 0) / part.length : 0
                        anchors.bottom: parent ? parent.bottom : undefined
                        width: (bars.width - bars.gap * (bars.count - 1)) / bars.count
                        height: Math.max(2, load * bars.height)
                        radius: Math.min(2, width / 2)
                        color: cpu.ink
                        opacity: 0.8
                    }
                }
            }
            Item {
                width: parent.width
                height: threads.implicitHeight
                PaneText {
                    id: threads
                    on: cpu
                    soft: true
                    kind: "tiny"
                    text: root.src.cores.length ? root.src.cores.length + " " + I18n.t(root.threadsWord(root.src.cores.length), "threads") : ""
                }
                PaneText {
                    on: cpu
                    soft: true
                    kind: "tiny"
                    anchors.right: parent.right
                    text: root.src.cpuFreqGhz > 0 ? root.src.cpuFreqGhz.toFixed(1) + " " + I18n.t("ГГц", "GHz") : ""
                }
            }
        }
    }

    Pane {
        id: card
        visible: root.gpu
        tone: "b"
        at: Qt.rect(root.cx, 0, 1 - root.cx, root.y1)
        Graph {
            on: card
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height * 0.4
            values: root.src.gpuHist
        }
        Name {
            id: cardName
            on: card
            x: card.pad
            y: card.pad - Theme.u
            width: parent.width - card.pad * 2 - cardTemp.width
            text: root.small ? I18n.t("Видео", "GPU") : I18n.t("Видеокарта", "Video card")
        }
        PaneText {
            id: cardTemp
            on: card
            anchors.right: parent.right
            anchors.rightMargin: card.pad
            y: cardName.y
            visible: root.src.gpuTemp > 0
            text: Math.round(root.src.gpuTemp) + "°"
        }
        PaneText {
            id: cardLoad
            on: card
            x: card.pad
            anchors.top: cardName.bottom
            px: root.small ? 26 : 46
            thin: !root.small
            text: root.pct(root.src.gpu)
        }
        PaneText {
            on: card
            soft: true
            kind: "tiny"
            visible: !root.small && root.src.vramText !== ""
            anchors.right: parent.right
            anchors.rightMargin: card.pad
            anchors.verticalCenter: cardLoad.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: root.src.vramText.includes("/") ? I18n.t("память", "memory") + "\n" + root.src.vramText.replace(" / ", I18n.t(" из ", " of ")) : root.src.vramText
        }
    }

    // ---- the network: one pane at S, ↓ and ↑ at M and L ----
    component Net: Pane {
        id: net
        property bool up: false
        readonly property var v: root.speed(up ? root.src.tx : root.src.rx)
        tone: up ? "glass" : "tc"
        Column {
            x: net.pad
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - net.pad * 2
            PaneText {
                on: net
                soft: true
                kind: "tiny"
                width: parent.width
                elide: Text.ElideRight
                text: (net.up ? "↑ " : "↓ ") + I18n.t("сеть", "net")
            }
            PaneText {
                on: net
                px: 21
                text: net.v[0]
            }
            PaneText {
                on: net
                soft: true
                kind: "tiny"
                text: net.v[1]
            }
        }
    }
    readonly property rect netAt: small ? (gpu ? Qt.rect(0.5, 0.5, 0.5, 0.5) : Qt.rect(0.5, 0, 0.5, 0.5))
        : large ? (gpu ? Qt.rect(cx, y1, 1 - cx, y2 - y1) : Qt.rect(cx, 0, 1 - cx, y2))
        : gpu ? Qt.rect(0.5, y1, 0.5, 1 - y1) : Qt.rect(cx, 0, 1 - cx, y2)
    Net {
        at: Qt.rect(root.netAt.x, root.netAt.y, root.small ? root.netAt.width : root.netAt.width / 2, root.netAt.height)
    }
    Net {
        visible: !root.small
        up: true
        at: Qt.rect(root.netAt.x + root.netAt.width / 2, root.netAt.y, root.netAt.width / 2, root.netAt.height)
    }

    Pane {
        id: mem
        tone: "ta"
        level: root.src.ram
        at: root.small ? Qt.rect(0, 0.5, root.gpu ? 0.5 : 1, 0.5) : root.large ? Qt.rect(root.cx, root.y2, 1 - root.cx, 1 - root.y2) : Qt.rect(0, root.y2, root.gpu ? 0.5 : 1, 1 - root.y2)
        readonly property var parts: root.src.ramText.split(" / ")
        Name {
            id: memName
            on: mem
            x: mem.pad
            y: mem.pad - Theme.u
            text: I18n.t("Память", "Memory")
        }
        PaneText {
            on: mem
            visible: !root.small
            anchors.right: parent.right
            anchors.rightMargin: mem.pad
            y: memName.y
            text: root.pct(root.src.ram)
        }
        PaneText {
            id: used
            on: mem
            x: mem.pad
            anchors.top: memName.bottom
            px: root.small ? 26 : 38
            thin: !root.small
            text: root.small ? root.pct(root.src.ram) : mem.parts[0]
        }
        PaneText {
            on: mem
            soft: true
            visible: !root.small && mem.parts.length > 1
            anchors.left: used.right
            anchors.leftMargin: Theme.u * 3
            anchors.baseline: used.baseline
            text: I18n.t("из ", "of ") + (mem.parts[1] || "")
        }
    }

    // ---- L: the busiest programs ----
    Pane {
        id: busy
        visible: root.large
        at: Qt.rect(0, root.y2, root.cx, 1 - root.y2)
        PaneText {
            on: busy
            soft: true
            visible: !root.src.busiest.length
            anchors.centerIn: parent
            text: I18n.t("считаю, кто занят…", "seeing who is busy…")
        }
        Column {
            x: busy.pad
            width: parent.width - busy.pad * 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.u * 4
            Repeater {
                model: root.large ? Math.min(3, root.src.busiest.length) : 0
                Column {
                    id: prog
                    required property int index
                    readonly property var p: root.src.busiest[index] || ({})
                    width: parent ? parent.width : 0
                    spacing: Theme.u
                    Item {
                        width: parent.width
                        height: progName.implicitHeight
                        PaneText {
                            id: progName
                            on: busy
                            width: parent.width - progMem.width - Theme.u * 3
                            elide: Text.ElideRight
                            text: prog.p.name || ""
                        }
                        PaneText {
                            id: progMem
                            on: busy
                            soft: true
                            kind: "tiny"
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: Number(prog.p.cpu || 0).toFixed(prog.p.cpu >= 10 ? 0 : 1) + "%" + (prog.p.ram_mb > 0 ? "  " + root.src.fmtRamMb(prog.p.ram_mb) : "")
                        }
                    }
                    Rectangle {
                        width: parent.width
                        height: 3
                        radius: 1.5
                        color: Qt.alpha(busy.ink, 0.14)
                        Rectangle {
                            width: Math.max(3, parent.width * Math.min(1, (prog.p.cpu || 0) / 50))
                            height: parent.height
                            radius: parent.radius
                            color: MosaicGlass.colours.marka
                        }
                    }
                }
            }
        }
    }
}

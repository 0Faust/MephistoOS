pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The system monitor in the Mosaic look (widgets/SysmonWidget gives the numbers, `src`):
//   S  three loads with a line each
//   M  the processor and the graphics card with their last minutes, memory, network and disk
//   L  the same and the busiest programs
Item {
    id: root

    required property var src
    readonly property bool small: src.size === "s"
    readonly property int gap: Theme.u * 4
    readonly property int pad: Theme.u * 5

    implicitWidth: Theme.u * (small ? 84 : 172)
    implicitHeight: small ? sCol.implicitHeight : col.implicitHeight

    component Small: PxText {
        kind: "tiny"
        color: Theme.textDim
    }

    Column {
        id: sCol
        visible: root.small
        width: parent.width
        spacing: Theme.u * 4
        Repeater {
            model: root.small ? 3 : 0
            Column {
                id: sRow
                required property int index
                readonly property var r: [
                    ["CPU", root.src.cpu, MosaicGlass.a],
                    ["GPU", root.src.gpu, MosaicGlass.b],
                    ["RAM", root.src.ram, MosaicGlass.c]
                ][index]
                width: sCol.width
                spacing: Theme.u
                Item {
                    width: parent.width
                    height: sVal.implicitHeight
                    Small {
                        anchors.verticalCenter: parent.verticalCenter
                        text: sRow.r[0]
                    }
                    PxText {
                        id: sVal
                        anchors.right: parent.right
                        text: sRow.r[1] < 0 ? "—" : Math.round(sRow.r[1] * 100) + "%"
                        font.bold: true
                    }
                }
                MosaicLine {
                    width: parent.width
                    value: sRow.r[1]
                    fill: sRow.r[1] > 0.9 ? Theme.danger : sRow.r[2]
                }
            }
        }
    }

    Column {
        id: col
        visible: !root.small
        width: parent.width
        spacing: root.gap

        // ---- the processor and the graphics card ----
        Row {
            spacing: root.gap
            Repeater {
                model: root.small ? 0 : 2
                MosaicCard {
                    id: card
                    color: Qt.alpha(Theme.text, 0.045)
                    required property int index
                    readonly property bool gpu: index === 1
                    readonly property real load: gpu ? root.src.gpu : root.src.cpu
                    readonly property real temp: gpu ? root.src.gpuTemp : root.src.cpuTemp
                    width: (col.width - root.gap) / 2
                    height: Theme.u * 60
                    MosaicGraph {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Theme.u * 29
                        values: card.gpu ? root.src.gpuHist : root.src.cpuHist
                        slots: root.src.histLen
                        line: card.gpu ? MosaicGlass.b : MosaicGlass.a
                        round: card.radius
                    }
                    Row {
                        id: head
                        x: root.pad
                        y: root.pad - Theme.u
                        spacing: Theme.u * 2
                        MosaicIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: card.gpu ? "monitor" : "cpu"
                            size: Theme.u * 7
                            ink: card.gpu ? MosaicGlass.b : MosaicGlass.a
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: card.gpu ? "GPU" : "CPU"
                            font.bold: true
                        }
                    }
                    Small {
                        anchors.right: parent.right
                        anchors.rightMargin: root.pad
                        anchors.verticalCenter: head.verticalCenter
                        visible: card.temp > 0
                        text: Math.round(card.temp) + "°"
                        color: card.temp >= 85 ? Theme.danger : Theme.textDim
                    }
                    PxText {
                        id: big
                        x: root.pad
                        anchors.top: head.bottom
                        text: card.load < 0 ? "—" : Math.round(card.load * 100) + "%"
                        font.family: Theme.fontTitle
                        font.pixelSize: Theme.fontPx(24, Theme.fontTitle)
                    }
                    Small {
                        anchors.right: parent.right
                        anchors.rightMargin: root.pad
                        anchors.baseline: big.baseline
                        text: card.gpu ? root.src.vramText : root.src.cpuFreqGhz > 0 ? root.src.cpuFreqGhz.toFixed(1) + " " + I18n.t("ГГц", "GHz") : ""
                    }
                }
            }
        }

        // ---- the memory (and the second graphics card) ----
        MosaicCard {
            color: Qt.alpha(Theme.text, 0.045)
            width: parent.width
            height: lines.implicitHeight + root.pad * 2 - Theme.u * 2
            Column {
                id: lines
                x: root.pad
                y: root.pad - Theme.u
                width: parent.width - root.pad * 2
                spacing: Theme.u * 4
                Repeater {
                    model: root.small ? [] : root.src.showIntelGpu ? ["ram", "gpu2"] : ["ram"]
                    Column {
                        id: row
                        required property string modelData
                        readonly property bool ram: modelData === "ram"
                        readonly property real v: ram ? root.src.ram : root.src.intelGpu
                        width: lines.width
                        spacing: Theme.u
                        Item {
                            width: parent.width
                            height: name.implicitHeight
                            PxText {
                                id: name
                                text: row.ram ? I18n.t("Память", "Memory") : "Intel GPU"
                            }
                            Small {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.ram ? root.src.ramText : row.v < 0 ? "—" : Math.round(row.v * 100) + "%"
                            }
                        }
                        MosaicLine {
                            width: parent.width
                            value: row.v
                            fill: row.v > 0.9 ? Theme.danger : row.ram ? MosaicGlass.a : MosaicGlass.b
                        }
                    }
                }
            }
        }

        // ---- the network, the disk, the time since the start ----
        Row {
            spacing: root.gap
            Repeater {
                model: root.small ? 0 : 4
                MosaicCard {
                    id: cell
                    color: Qt.alpha(Theme.text, 0.045)
                    required property int index
                    width: (col.width - root.gap * 3) / 4
                    height: cellCol.implicitHeight + Theme.u * 6
                    Column {
                        id: cellCol
                        anchors.centerIn: parent
                        Small {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ["↓ " + I18n.t("сеть", "net"), "↑ " + I18n.t("сеть", "net"), I18n.t("диск", "disk"), I18n.t("работает", "up")][cell.index]
                        }
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: [root.src.human(root.src.rx), root.src.human(root.src.tx), root.src.diskPct >= 0 ? root.src.diskPct + "%" : "—", root.src.uptimeSec > 0 ? root.src.fmtUptime(root.src.uptimeSec) : "—"][cell.index]
                        }
                    }
                }
            }
        }

        // ---- L: the busiest programs ----
        MosaicCard {
            color: Qt.alpha(Theme.text, 0.045)
            visible: root.src.size === "l"
            width: parent.width
            height: procs.implicitHeight + root.pad * 2 - Theme.u * 2
            Column {
                id: procs
                x: root.pad - Theme.u * 2
                y: root.pad - Theme.u
                width: parent.width - x * 2
                // room for all five from the start: the widget does not jump when they come
                height: implicitHeight
                Small {
                    x: Theme.u * 2
                    bottomPadding: Theme.u * 2
                    text: I18n.t("Самые занятые программы", "Busiest programs")
                }
                Repeater {
                    model: root.src.size === "l" ? 5 : 0
                    Item {
                        id: proc
                        required property int index
                        readonly property var p: root.src.busiest[index] || null
                        width: procs.width
                        height: Theme.u * 11
                        Rectangle {
                            visible: !!proc.p && proc.p.cpu >= 0.5
                            width: proc.p ? Math.max(Theme.u * 4, parent.width * Math.min(1, (proc.p.cpu || 0) / 25)) : 0
                            height: parent.height - 2
                            radius: Theme.u * 2
                            color: Qt.alpha(MosaicGlass.a, 0.16)
                        }
                        PxText {
                            x: Theme.u * 2
                            width: parent.width - Theme.u * 64
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -1
                            text: proc.p ? proc.p.name : proc.index === 0 && !root.src.busiest.length ? I18n.t("считаю, кто занят…", "seeing who is busy…") : ""
                            elide: Text.ElideRight
                        }
                        Small {
                            anchors.right: load.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -1
                            text: proc.p && proc.p.ram_mb > 0 ? root.src.fmtRamMb(proc.p.ram_mb) : ""
                        }
                        PxText {
                            id: load
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.u * 2
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -1
                            width: Theme.u * 24
                            horizontalAlignment: Text.AlignRight
                            text: !proc.p ? "" : (proc.p.cpu >= 10 ? Math.round(proc.p.cpu) : Number(proc.p.cpu || 0).toFixed(1)) + "%"
                        }
                    }
                }
            }
        }
    }
}

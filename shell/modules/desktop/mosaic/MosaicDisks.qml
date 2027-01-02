pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import "../../../config/Panes.js" as Panes

// The disks as stained glass (widgets/DisksWidget, `src`): the area of a pane is the room it takes.
//   S  used and free on the system disk
//   M  the same disk by kinds of files (services/DiskKinds; until counted: used and free)
//   L  the same, the other disks and the everyday folders a click away
PaneSheet {
    id: root

    readonly property string size: src.size
    readonly property bool large: size === "l"
    readonly property var disk: src.disks[0] || null
    readonly property var others: large ? src.disks.slice(1, 5) : []
    readonly property var icons: ({
            "HOME": "house",
            "DOWNLOAD": "download",
            "DOCUMENTS": "file-text",
            "PICTURES": "image",
            "MUSIC": "music",
            "VIDEOS": "camera"
        })
    cols: size === "s" ? 2 : 4
    rows: size === "s" ? 1 : large ? 3 : 2

    readonly property var cut: {
        if (!disk)
            return [];
        const free = Math.max(0, disk.size - disk.used), kinds = size === "s" ? [] : DiskKinds.of(disk.source);
        const out = Panes.disk(kinds, free, disk.size);
        // nobody has counted yet: all that is used is one pane
        return kinds.length ? out : out.map(k => k.id === "rest" ? Object.assign({}, k, {"id": "used"}) : k);
    }
    // the largest is the bright one
    readonly property var tones: {
        const out = {"free": "glass"};
        cut.filter(k => k.id !== "free").sort((a, b) => b.size - a.size).forEach((k, i) => out[k.id] = ["a", "b", "c", "ta", "tb"][i] || "tc");
        return out;
    }
    readonly property real part: !large ? 1 : others.length ? 0.6 : 0.76

    Pane {
        id: wait
        visible: !root.cut.length
        at: Qt.rect(0, 0, 1, root.part)
        PaneText {
            on: wait
            soft: true
            anchors.centerIn: parent
            text: I18n.t("смотрю диски…", "looking at the disks…")
        }
    }

    Repeater {
        model: root.cut
        Pane {
            id: k
            required property var modelData
            readonly property bool free: modelData.id === "free"
            readonly property bool full: free && root.disk && root.disk.used / root.disk.size > 0.9
            readonly property var words: root.src.gb(modelData.size).split(" ")
            tone: root.tones[modelData.id] || "glass"
            at: Qt.rect(modelData.x, modelData.y * root.part, modelData.w, modelData.h * root.part)
            // what fits: the name and a big number, one line, the name or nothing
            readonly property bool big: width > Theme.u * 42 && height > Theme.u * 34
            readonly property bool two: !big && width > Theme.u * 30 && height > Theme.u * 26
            PaneText {
                id: name
                on: k
                x: k.big || k.two ? k.pad : Theme.u * 4
                y: k.big || k.two ? k.pad - Theme.u : (parent.height - height) / 2
                width: parent.width - x * 2
                visible: k.height >= implicitHeight && k.width > Theme.u * 18
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10
                elide: Text.ElideRight
                font.bold: !k.free
                text: DiskKinds.label(k.modelData.id) + (k.big || k.two ? "" : " " + k.words[0])
            }
            PaneText {
                id: amount
                on: k
                visible: k.big || k.two
                x: k.pad
                anchors.top: name.bottom
                px: !k.big ? 19 : k.free && k.width > Theme.u * 90 ? 62 : k.width > Theme.u * 62 ? 42 : 27
                thin: k.big
                text: k.words[0]
            }
            PaneText {
                on: k
                visible: amount.visible
                anchors.left: amount.right
                anchors.leftMargin: Theme.u * 2
                anchors.baseline: amount.baseline
                text: k.words.slice(1).join(" ")
            }
            PaneText {
                on: k
                soft: true
                visible: k.free && k.big && k.height > Theme.u * 70
                x: k.pad
                anchors.bottom: parent.bottom
                anchors.bottomMargin: k.pad
                width: parent.width - k.pad * 2
                elide: Text.ElideRight
                text: k.full ? I18n.t("Место кончается", "Running out of room") : I18n.t("из ", "of ") + root.src.gb(root.disk.size)
            }
        }
    }

    // ---- L: the folders, a click opens one ----
    Repeater {
        model: root.large ? root.src.folders : []
        Pane {
            id: f
            required property var modelData
            required property int index
            at: Qt.rect(index / 6, root.part, 1 / 6, root.others.length ? 0.2 : 1 - root.part)
            hot: area.containsMouse
            Accessible.role: Accessible.Button
            Accessible.name: modelData.label
            Column {
                anchors.centerIn: parent
                width: parent.width - Theme.u * 4
                spacing: Theme.u * 2
                MosaicIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: root.icons[f.modelData.key] || "folder"
                    size: Theme.u * 10
                    ink: f.ink
                }
                PaneText {
                    on: f
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    kind: "tiny"
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    elide: Text.ElideRight
                    text: f.modelData.key === "PICTURES" ? I18n.t("Картинки", "Pictures") : f.modelData.label
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DesktopActions.openDirectory(f.modelData.key)
            }
        }
    }

    // ---- L: the other disks, each filled as far as it is used ----
    Repeater {
        model: root.others
        Pane {
            id: d
            required property var modelData
            required property int index
            tone: "ta"
            at: Qt.rect(index / root.others.length, 0.8, 1 / root.others.length, 0.2)
            level: modelData.used / Math.max(1, modelData.size)
            Column {
                x: d.pad
                width: parent.width - d.pad * 2
                anchors.verticalCenter: parent.verticalCenter
                PaneText {
                    on: d
                    width: parent.width
                    elide: Text.ElideRight
                    font.bold: true
                    text: d.modelData.name
                }
                PaneText {
                    on: d
                    soft: true
                    kind: "tiny"
                    width: parent.width
                    elide: Text.ElideRight
                    text: I18n.t("свободно ", "free ") + root.src.gb(Math.max(0, d.modelData.size - d.modelData.used))
                }
            }
        }
    }
}

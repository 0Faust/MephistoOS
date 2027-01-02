pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The disks in the Mosaic look (widgets/DisksWidget, `src`): what is free on each and, at L, the
// everyday folders as tiles.
Item {
    id: root

    required property var src
    readonly property var icons: ({
            "HOME": "house",
            "DOWNLOAD": "download",
            "DOCUMENTS": "file-text",
            "PICTURES": "image",
            "MUSIC": "music",
            "VIDEOS": "camera"
        })

    readonly property var inks: [MosaicGlass.a, MosaicGlass.b, MosaicGlass.c]

    implicitWidth: Theme.u * (src.size === "s" ? 108 : src.size === "l" ? 156 : 136)
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: Theme.u * 5
        Repeater {
            model: root.src.shown
            Item {
                id: d
                required property var modelData
                // the three kinds that take the most, as parts of the disk (S: how full is enough)
                readonly property var kinds: {
                    const all = root.src.size === "s" ? [] : DiskKinds.of(modelData.source).filter(k => k.size > 0), sum = all.reduce((a, k) => a + k.size, 0);
                    const fit = Math.min(1, modelData.used / Math.max(1, sum));
                    return all.filter(k => k.id !== "rest").sort((a, b) => b.size - a.size).slice(0, 3).map(k => ({
                                "id": k.id,
                                "size": k.size * fit,
                                "part": k.size * fit / Math.max(1, modelData.size)
                            }));
                }
                readonly property real width0: lineCol.width
                readonly property real v: modelData.used / Math.max(1, modelData.size)
                width: col.width
                height: Math.max(badge.height, lineCol.implicitHeight)
                Rectangle {
                    id: badge
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.u * 20
                    height: width
                    radius: Theme.radius
                    color: Qt.alpha(d.v > 0.9 ? Theme.danger : MosaicGlass.a, 0.18)
                    MosaicIcon {
                        anchors.centerIn: parent
                        name: "hdd"
                        size: Theme.u * 11
                        ink: d.v > 0.9 ? Theme.danger : MosaicGlass.a
                    }
                }
                Column {
                    id: lineCol
                    anchors.left: badge.right
                    anchors.leftMargin: Theme.u * 5
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.u * 2
                    Item {
                        width: parent.width
                        height: title.implicitHeight
                        PxText {
                            id: title
                            width: parent.width - left.implicitWidth - Theme.u * 3
                            text: d.modelData.name
                            elide: Text.ElideRight
                            font.bold: true
                        }
                        PxText {
                            id: left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            color: Theme.textDim
                            text: root.src.size === "s" ? Math.round(d.v * 100) + "%" : I18n.t("свободно ", "free ") + root.src.gb(Math.max(0, d.modelData.size - d.modelData.used)) + I18n.t(" из ", " of ") + root.src.gb(d.modelData.size)
                        }
                    }
                    // how full it is; once the files are counted (services/DiskKinds) by their kinds
                    MosaicLine {
                        width: parent.width
                        height: Theme.u * 3
                        value: d.v
                        fill: d.v > 0.9 ? Theme.danger : d.kinds.length ? Qt.alpha(Theme.text, 0.3) : MosaicGlass.a
                        Row {
                            height: parent.height
                            Repeater {
                                model: d.kinds
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: Math.round(d.width0 * modelData.part)
                                    height: parent ? parent.height : 0
                                    topLeftRadius: index ? 0 : height / 2
                                    bottomLeftRadius: topLeftRadius
                                    color: root.inks[index]
                                }
                            }
                        }
                    }
                    Row {
                        id: legend
                        visible: d.kinds.length > 0
                        spacing: Theme.u * 5
                        Repeater {
                            model: d.kinds
                            Row {
                                id: kind
                                required property var modelData
                                required property int index
                                spacing: Theme.u * 2
                                // only whole words: the narrow widget names two kinds
                                opacity: x + width <= lineCol.width ? 1 : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Theme.u * 3
                                    height: width
                                    radius: width / 2
                                    color: root.inks[kind.index]
                                }
                                PxText {
                                    kind: "tiny"
                                    color: Theme.textDim
                                    text: DiskKinds.label(kind.modelData.id) + " " + root.src.gb(kind.modelData.size).split(" ")[0]
                                }
                            }
                        }
                    }
                }
            }
        }
        PxText {
            visible: root.src.disks.length === 0
            text: I18n.t("смотрю диски…", "looking at the disks…")
            color: Theme.textDim
        }
        Grid {
            visible: root.src.size === "l"
            columns: 3
            spacing: Theme.u * 4
            Repeater {
                model: root.src.size === "l" ? root.src.folders : []
                MosaicCard {
                    id: f
                    required property var modelData
                    width: (col.width - Theme.u * 8) / 3
                    height: Theme.u * 30
                    color: area.containsMouse ? Theme.mix(Theme.faceAlt, MosaicGlass.a, 0.22) : Qt.alpha(Theme.text, 0.045)
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - Theme.u * 4
                        spacing: Theme.u * 2
                        MosaicIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: root.icons[f.modelData.key] || "folder"
                            size: Theme.u * 11
                            ink: MosaicGlass.a
                        }
                        PxText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            kind: "tiny"
                            elide: Text.ElideRight
                            text: f.modelData.label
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
        }
    }
}

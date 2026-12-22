import QtQuick
import qs.config
import qs.services
import "GemHeart.js" as GemHeart

// Battery / level meter (value 0..1): crisp integer-pixel Alchemical Vial (default) or classic hearts.
Item {
    id: root

    property real value: 0
    property int count: 10
    property int pixel: Theme.u
    property color fill: Theme.accent
    property string icon: "heart"
    readonly property bool vial: icon === "heart" && (Config.power.batteryStyle || "hearts") === "vial"
    readonly property bool gem: icon === "heart" && !Theme.relic && !Theme.mephisto && !Theme.hell && !Serp.on
    readonly property var gemFull: GemHeart.fullPalette(Theme.hex(root.fill))
    readonly property int u: Math.max(1, Theme.u)
    readonly property real clamped: Math.max(0, Math.min(1, value))

    implicitWidth: vial ? vialBox.width : gem ? gemRow.implicitWidth : heartsRow.implicitWidth
    implicitHeight: vial ? vialBox.height : gem ? gemRow.implicitHeight : heartsRow.implicitHeight

    // Crisp integer-pixel Alchemical Energy Ampoule (zero PNG scaling blur, 100% wallpaper-adaptive)
    Item {
        id: vialBox
        visible: root.vial
        width: root.u * (root.count > 5 ? 42 : 28)
        height: root.u * 8
        anchors.verticalCenter: parent.verticalCenter

        readonly property int capW: root.u * 3
        readonly property int tubeX: capW - root.u
        readonly property int tubeW: width - (capW - root.u) * 2
        readonly property int innerW: Math.max(0, tubeW - root.u * 2)
        readonly property int fillW: Math.round(innerW * root.clamped)
        readonly property color cStart: root.fill === Theme.danger ? Theme.danger : Theme.accent
        readonly property color cEnd: root.fill === Theme.danger ? Theme.mix(Theme.danger, "#ffd080", 0.45) : Theme.accent2

        // Glass tube outer dark outline
        Rectangle {
            x: vialBox.tubeX
            y: root.u
            width: vialBox.tubeW
            height: vialBox.height - root.u * 2
            color: "#09070a"
        }
        // Glass tube dark recessed interior
        Rectangle {
            id: tubeInner
            x: vialBox.tubeX + root.u
            y: root.u * 2
            width: vialBox.innerW
            height: vialBox.height - root.u * 4
            color: Theme.mix(Theme.sunken, "#09070a", 0.55)

            // Glowing liquid fill (accent -> accent2)
            Rectangle {
                visible: vialBox.fillW > 0
                x: 0
                y: 0
                width: vialBox.fillW
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: vialBox.cStart }
                    GradientStop { position: 1.0; color: vialBox.cEnd }
                }
                // Top liquid luminance strip
                Rectangle {
                    width: parent.width
                    height: root.u
                    color: "#ffffff"
                    opacity: 0.36
                }
                // Bottom liquid depth shadow
                Rectangle {
                    y: parent.height - root.u
                    width: parent.width
                    height: root.u
                    color: "#000000"
                    opacity: 0.32
                }
                // Bright meniscus edge at current level
                Rectangle {
                    visible: parent.width >= root.u * 2 && root.clamped < 0.99
                    x: parent.width - root.u
                    width: root.u
                    height: parent.height
                    color: "#ffffff"
                    opacity: 0.65
                }
                // Crisp pixel bubbles inside the liquid
                Rectangle {
                    visible: parent.width > root.u * 6
                    x: root.u * 3
                    y: root.u * 2
                    width: root.u
                    height: root.u
                    color: "#ffffff"
                    opacity: 0.65
                }
                Rectangle {
                    visible: parent.width > root.u * 13
                    x: root.u * 10
                    y: root.u
                    width: root.u
                    height: root.u
                    color: "#ffffff"
                    opacity: 0.50
                }
                Rectangle {
                    visible: parent.width > root.u * 19
                    x: root.u * 16
                    y: root.u * 2
                    width: root.u
                    height: root.u
                    color: "#ffffff"
                    opacity: 0.58
                }
            }

            // Glass specular highlight across top of tube
            Rectangle {
                x: root.u
                y: 0
                width: Math.max(0, parent.width - root.u * 2)
                height: root.u
                color: "#ffffff"
                opacity: 0.16
            }
        }

        // Left metallic end-cap (beveled pixel metal + center rivet)
        Rectangle {
            x: 0
            y: 0
            width: vialBox.capW
            height: vialBox.height
            color: "#09070a"
            Rectangle {
                x: root.u
                y: root.u
                width: parent.width - root.u * 2
                height: parent.height - root.u * 2
                color: Theme.mix(Theme.faceAlt, Theme.textDim, 0.25)
                Rectangle {
                    width: parent.width
                    height: root.u
                    color: Theme.mix(Theme.hi, "#ffffff", 0.35)
                }
                Rectangle {
                    y: parent.height - root.u
                    width: parent.width
                    height: root.u
                    color: Theme.lo
                }
            }
        }

        // Right metallic end-cap (beveled pixel metal)
        Rectangle {
            x: vialBox.width - vialBox.capW
            y: 0
            width: vialBox.capW
            height: vialBox.height
            color: "#09070a"
            Rectangle {
                x: root.u
                y: root.u
                width: parent.width - root.u * 2
                height: parent.height - root.u * 2
                color: Theme.mix(Theme.faceAlt, Theme.textDim, 0.25)
                Rectangle {
                    width: parent.width
                    height: root.u
                    color: Theme.mix(Theme.hi, "#ffffff", 0.35)
                }
                Rectangle {
                    y: parent.height - root.u
                    width: parent.width
                    height: root.u
                    color: Theme.lo
                }
            }
        }
    }

    Row {
        id: gemRow
        visible: !root.vial && root.gem
        spacing: root.pixel
        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            model: root.count
            Item {
                id: gemCell
                required property int index
                readonly property real part: Math.max(0, Math.min(1, root.value * root.count - index))
                width: gemEmpty.width
                height: gemEmpty.height
                PxIcon {
                    id: gemEmpty
                    bitmap: GemHeart.rows
                    palette: GemHeart.emptyPalette
                    pixel: root.pixel
                }
                Item {
                    width: Math.round(parent.width * (gemCell.part >= 1 ? 1 : gemCell.part > 0 ? 0.5 : 0))
                    height: parent.height
                    clip: gemCell.part > 0 && gemCell.part < 1
                    PxIcon {
                        bitmap: GemHeart.rows
                        palette: root.gemFull
                        pixel: root.pixel
                    }
                }
            }
        }
    }

    Row {
        id: heartsRow
        visible: !root.vial && !root.gem
        spacing: root.pixel
        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            model: root.count
            Item {
                id: cell
                required property int index
                readonly property real part: Math.max(0, Math.min(1, root.value * root.count - index))
                width: empty.width
                height: empty.height
                PxIcon {
                    id: empty
                    name: root.icon
                    pixel: root.pixel
                    hollow: true
                }
                Item {
                    width: Math.round(parent.width * (cell.part >= 1 ? 1 : cell.part > 0 ? 0.5 : 0))
                    height: parent.height
                    clip: cell.part > 0 && cell.part < 1
                    PxIcon {
                        name: root.icon
                        pixel: root.pixel
                        fill: root.fill
                    }
                }
            }
        }
    }
}

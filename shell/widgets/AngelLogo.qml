import QtQuick
import qs.config
import "Logos.js" as Logos

// MephistoOS logo: the horned sigil emblem and the "Mephisto" + OS plate wordmark
// (Settings → Bar → Logo; widgets/Logos.js).
//   wordmarks: classic — "Mephisto" + a Win98 "OS" plate · windose — sticker letters,
//              the O is a pill · chrome — Y2K silver-to-pink
//   emblems:   sigil (the horned mark) · pill · star · cd · kitty
Item {
    id: root

    property bool emblemOnly: false
    property bool hell: false
    property int pixel: Theme.u
    readonly property var variants: ["classic", "windose", "chrome"]
    readonly property var emblemNames: ["sigil", "pill", "star", "cd", "kitty"]
    property string variant: !variants.includes(Config.bar.logoStyle) ? "classic" : Config.bar.logoStyle
    property string emblemName: emblemNames.includes(Config.bar.logoEmblem) ? Config.bar.logoEmblem : "sigil"
    property int fontSize: Theme.sizeTitle
    // one art pixel of a pixel wordmark: the pixel of the 9 px title font at this size,
    // whole (crisp), so the letters match "Mephisto" set in it (scripts/wordmark-art.py)
    property int wordPixel: Math.max(1, Math.round(fontSize / 9))
    readonly property var wordArt: Logos.wordmark(variant)
    // kept for calls from the old look API; the sigil has no halo
    property bool horns: false

    readonly property var emblemRows: Logos.emblem(emblemName)

    implicitWidth: emblemOnly ? emblem.width : row.implicitWidth
    implicitHeight: Math.max(emblem.height, emblemOnly ? 0 : wordArt ? art.height : wordmark.implicitHeight)

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.pixel * 4

        PxIcon {
            id: emblem
            anchors.verticalCenter: parent.verticalCenter
            bitmap: root.emblemRows
            pixel: root.pixel
            ink: root.hell ? Theme.hellEdge : Theme.dark ? Theme.mix(Theme.accent, Theme.edge, 0.55) : Theme.edge
            fill: root.hell ? Theme.hellBlood : Theme.accent
            fill2: root.hell ? Theme.hellRim : Theme.accent2
            light: root.hell ? Theme.hellText : "#ffffff"
            fill3: root.hell ? Theme.hellTextDim : Theme.mix(Theme.accent3, Qt.color("#ffd84a"), 0.6)
            bad: root.hell ? Theme.hellAccent : "#e0203a"
            palette: root.hell ? ({
                    "p": Theme.hex(Theme.hellTextDim),
                    "x": Theme.hex(Theme.hellBlood)
                }) : ({
                    "p": Theme.hex(Theme.mix(Theme.accent, "#ffffff", 0.45)),
                    "x": Theme.hex(Theme.accent2)
                })
        }

        // pixel wordmarks (windose, chrome)
        PxIcon {
            id: art
            visible: !root.emblemOnly && !!root.wordArt
            anchors.verticalCenter: parent.verticalCenter
            bitmap: root.wordArt || []
            pixel: Math.max(1, Math.round(root.wordPixel * Logos.wordmarkScale(root.variant)))
            ink: Theme.dark ? Theme.mix(Theme.accent, Theme.edge, 0.55) : Theme.edge
            fill: Theme.accent
            fill2: Theme.accent2
            fill3: Theme.mix(Theme.accent3, Qt.color("#ffd84a"), 0.6)
            light: "#ffffff"
            body: Theme.mix(Theme.accent2, "#ffffff", 0.55)
            palette: {
                "k": Theme.hex(Theme.dark ? Theme.mix(Theme.accent, Theme.edge, 0.55) : Theme.edge),
                "s": "#c8c8d7",
                "g": "#9696aa",
                "p": Theme.hex(Theme.mix(Theme.accent, "#ffffff", 0.45))
            }
        }

        Row {
            id: wordmark
            visible: !root.emblemOnly && !root.wordArt
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.pixel * 2

            PxText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Mephisto"
                font.family: Theme.fontTitle
                font.pixelSize: root.fontSize
                color: Theme.text
            }

            // "OS" on a bevelled plate
            PxBox {
                anchors.verticalCenter: parent.verticalCenter
                width: os.implicitWidth + root.pixel * 6
                height: root.fontSize + root.pixel * 2
                color: Theme.accent
                hiColor: Theme.mix(Theme.accent, "#ffffff", 0.45)
                loColor: Theme.mix(Theme.accent, Theme.edge, 0.5)
                PxText {
                    id: os
                    anchors.centerIn: parent
                    text: "OS"
                    font.family: Theme.fontTitle
                    font.pixelSize: root.fontSize
                    font.bold: true
                    color: Theme.selectText
                }
            }
        }
    }
}

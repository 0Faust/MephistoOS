import QtQuick
import qs.config
import qs.services
import qs.modules.serp
import "../../widgets/Logos.js" as Logos

// Mosaic's boot screen: small tiles fly together into the system's sign over the wallpaper seen
// through frosted glass, then the picture itself parts into tiles onto the desktop
// (shaders/mosaic_boot). The glass's backdrop is serp's: it only loads the wallpaper.
Item {
    id: root
    property real p: 0
    property string screenName: ""
    readonly property bool opensDesktop: true

    SerpBackdrop {
        id: wallBack
        screenName: root.screenName
        active: true
        blur: 0
    }
    ShaderEffect {
        anchors.fill: parent
        property real p: root.p
        property size resolution: Qt.size(width, height)
        property color accent: Theme.accent
        property color base: Theme.face
        property real wallOn: wallBack.ready ? 1 : 0
        property variant wall: wallBack.texture
        fragmentShader: Qt.resolvedUrl("shaders/mosaic_boot.frag.qsb")
    }

    Item {
        id: sign
        readonly property var rows: Logos.emblem("sigil")
        readonly property int cols: rows[0].length
        readonly property real step: Math.round(root.height * 0.24 / rows.length)
        // [column, row, letter] of every tile
        readonly property var cells: {
            const out = [];
            rows.forEach((r, y) => {
                for (let x = 0; x < r.length; x++)
                    if (r[x] !== ".")
                        out.push([x, y, r[x]]);
            });
            return out;
        }
        width: cols * step
        height: rows.length * step
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.42 - height / 2)
        opacity: 1 - Math.max(0, Math.min(1, (root.p - 0.78) / 0.08))

        Repeater {
            model: sign.cells.length
            Rectangle {
                id: tile
                required property int index
                readonly property var c: sign.cells[index]
                // each from its own side, a little after the one before
                readonly property real chance: Math.abs(Math.sin((c[0] + 1) * 12.9898 + (c[1] + 1) * 78.233) * 43758.5453) % 1
                readonly property real t: Math.max(0, Math.min(1, (root.p - 0.05 - chance * 0.22) / 0.26))
                readonly property real away: Math.pow(1 - t, 3)
                x: c[0] * sign.step + (c[0] - sign.cols / 2) * sign.step * 2.2 * away
                y: c[1] * sign.step + (c[1] - sign.rows.length / 2) * sign.step * 2.2 * away
                width: sign.step - Math.max(1, sign.step * 0.1)
                height: width
                radius: width * 0.18
                scale: 1 - away * 0.6
                opacity: Math.min(1, t * 2.5)
                color: c[2] === "#" ? Theme.text : c[2] === "r" ? Theme.danger : c[2] === "y" ? Theme.mix(Theme.accent, Theme.text, 0.4) : Theme.accent
            }
        }
    }
    BootWords {
        width: parent.width * 0.8
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.62
        size: parent.height * 0.042
        p: root.p
        until: 0.76
    }
}

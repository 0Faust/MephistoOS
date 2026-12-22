import QtQuick
import QtQuick.Shapes
import qs.config

// Win98-style bevelled box. raised by default, `sunken` for inputs/pressed.
// By day (Theme.zine) it is flat: the outline alone, no bevels.
// `hell: Theme.hell` gives it hell's obsidian bevels (Theme.realm).
Item {
    id: root

    property bool hell: false
    readonly property string settingsSkin: hell ? "classic" : Theme.settingsSkinFor(root.parent)
    // the P5 settings window: a flat paper plate with a black outline
    readonly property bool p5: settingsSkin === "p5"
    readonly property bool relic: Theme.relic && !hell && !p5
    readonly property bool mephisto: Theme.mephisto && !hell && !p5
    readonly property bool nocturne: Theme.nocturne && !hell && !p5
    readonly property int effectiveCornerStep: cornerStep > 0 ? cornerStep : (nocturne && outline && !flat && width >= Theme.u * 10 && height >= Theme.u * 10 ? Theme.u : 0)
    property color color: hell ? Theme.hellFace : p5 ? Theme.p5Paper2 : Theme.face
    property int bevel: Theme.u
    property bool sunken: false
    property bool outline: true
    property int cornerStep: 0           // optional two-step pixel corners
    property bool prominent: false
    readonly property color relicFrame: prominent ? Theme.relicGold : Theme.relicBronze
    property bool flat: !relic && (p5 || (Theme.zine && !hell))
    property bool shadow: false
    property int shadowSize: Theme.u * 2
    property color shadowColor: Qt.alpha(Theme.shadow, Theme.shadowAlpha)
    property color hiColor: hell ? Theme.hellHi : Theme.hi
    property color loColor: hell ? Theme.hellLo : Theme.lo
    property color edgeColor: hell ? Theme.hellEdge : p5 ? Theme.p5Black : Theme.edge
    readonly property int ob: outline ? bevel : 0
    // Crisp 1u obsidian outline + 1u gold/bronze rim (2u inset on buttons, 3u on large panels).
    property bool largeRelicFrame: width >= Theme.u * 60 && height >= Theme.u * 50
    readonly property int relicInset: outline ? (largeRelicFrame ? Theme.u * 3 : Theme.u * 2) : Theme.u
    readonly property int inset: relic ? relicInset : ob + (flat ? 0 : bevel)
    default property alias content: inner.data

    // hard pixel shadow (right + bottom strips so translucent boxes stay clean)
    Rectangle {
        visible: root.shadow
        x: root.width
        y: root.shadowSize
        width: root.shadowSize
        height: root.height
        color: root.shadowColor
    }
    Rectangle {
        visible: root.shadow
        x: root.shadowSize
        y: root.height
        width: root.width
        height: root.shadowSize
        color: root.shadowColor
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.relic && root.effectiveCornerStep === 0
        color: root.color
        border.width: root.ob
        border.color: root.edgeColor
    }
    // Classic / Hell Win98 bevel: raised (hi top/left, lo bottom/right) or sunken (reversed)
    Item {
        visible: !root.relic && !root.mephisto && !root.flat && root.effectiveCornerStep === 0 && root.bevel > 0 && root.width > (root.ob + root.bevel) * 2 && root.height > (root.ob + root.bevel) * 2
        anchors.fill: parent
        anchors.margins: root.ob
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.bevel
            color: root.sunken ? root.loColor : root.hiColor
        }
        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: root.bevel
            color: root.sunken ? root.loColor : root.hiColor
        }
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.bevel
            color: root.sunken ? root.hiColor : root.loColor
        }
        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            width: root.bevel
            color: root.sunken ? root.hiColor : root.loColor
        }
    }
    Loader {
        active: !root.relic && root.effectiveCornerStep > 0
        anchors.fill: parent
        sourceComponent: Shape {
            ShapePath {
                fillColor: root.color
                strokeColor: root.edgeColor
                strokeWidth: root.ob || -1
                joinStyle: ShapePath.MiterJoin

                PathPolyline {
                    path: {
                        const step = root.effectiveCornerStep;
                        const edge = root.ob / 2;
                        const w = root.width - 2 * edge;
                        const h = root.height - 2 * edge;
                        // Upper-left, then mirror it around the other three corners.
                        const corner = [[0, 2], [1, 2], [1, 1], [2, 1], [2, 0]];
                        const reverse = corner.slice().reverse();
                        const points = corner.map(([x, y]) => Qt.point(edge + x * step, edge + y * step));
                        return points.concat(
                            reverse.map(([x, y]) => Qt.point(edge + w - x * step, edge + y * step)),
                            corner.map(([x, y]) => Qt.point(edge + w - x * step, edge + h - y * step)),
                            reverse.map(([x, y]) => Qt.point(edge + x * step, edge + h - y * step)),
                            points[0]);
                    }
                }
            }
        }
    }
    // Pure QML crisp 16-bit bevels: 1u obsidian outer outline + 1u gold/bronze inner rim (no thick stacked bricks).
    Rectangle {
        visible: root.relic
        anchors.fill: parent
        color: root.color
        border.width: root.outline ? Theme.u : 0
        border.color: root.edgeColor === Theme.relicGold ? Theme.edge : root.edgeColor
        Rectangle {
            visible: root.outline && root.width >= Theme.u * 6 && root.height >= Theme.u * 6
            anchors.fill: parent
            anchors.margins: Theme.u
            color: "transparent"
            border.width: Theme.u
            border.color: root.prominent && root.edgeColor === Theme.relicGold ? Theme.relicGold : root.sunken ? root.loColor : (root.prominent ? Theme.relicGold : Theme.relicBronze)
        }
        // Inner 1u forged bevel highlight/shadow on medium/large panels
        Rectangle {
            visible: root.outline && root.width >= Theme.u * 20 && root.height >= Theme.u * 18
            x: Theme.u * 2
            y: Theme.u * 2
            width: parent.width - Theme.u * 4
            height: Theme.u
            color: root.sunken ? root.loColor : root.hiColor
        }
        Rectangle {
            visible: root.outline && root.width >= Theme.u * 20 && root.height >= Theme.u * 18
            x: Theme.u * 2
            y: Theme.u * 2
            width: Theme.u
            height: parent.height - Theme.u * 4
            color: root.sunken ? root.loColor : root.hiColor
        }
        Rectangle {
            visible: root.outline && root.width >= Theme.u * 20 && root.height >= Theme.u * 18
            x: Theme.u * 2
            y: parent.height - Theme.u * 3
            width: parent.width - Theme.u * 4
            height: Theme.u
            color: root.sunken ? root.hiColor : root.loColor
        }
        Rectangle {
            visible: root.outline && root.width >= Theme.u * 20 && root.height >= Theme.u * 18
            x: parent.width - Theme.u * 3
            y: Theme.u * 2
            width: Theme.u
            height: parent.height - Theme.u * 4
            color: root.sunken ? root.hiColor : root.loColor
        }
    }
    Repeater {
        model: root.relic && root.outline && root.width >= Theme.u * 60 && root.height >= Theme.u * 50 ? 4 : 0
        Item {
            required property int index
            readonly property int s: Theme.u
            readonly property bool isRight: index % 2 === 1
            readonly property bool isBottom: index >= 2
            x: isRight ? root.width - s * 6 : 0
            y: isBottom ? root.height - s * 6 : 0
            width: s * 6
            height: s * 6
            // Carved outer L-arm (1u gold/bronze filigree)
            Rectangle {
                y: parent.isBottom ? parent.height - parent.s : 0
                width: parent.width
                height: parent.s
                color: root.relicFrame
            }
            Rectangle {
                x: parent.isRight ? parent.width - parent.s : 0
                width: parent.s
                height: parent.height
                color: root.relicFrame
            }
            // Inner stepped bracket notch
            Rectangle {
                x: parent.isRight ? parent.s * 3 : parent.s
                y: parent.isBottom ? parent.s * 3 : parent.s
                width: parent.s * 2
                height: parent.s * 2
                color: Theme.relicDark ? Theme.edge : Theme.relicBronze
            }
            // Crimson enamel jewel + bright ivory highlight dot
            Rectangle {
                x: parent.isRight ? parent.width - parent.s * 3 : parent.s * 2
                y: parent.isBottom ? parent.height - parent.s * 3 : parent.s * 2
                width: parent.s
                height: parent.s
                color: Theme.relicCrimson
            }
            Rectangle {
                x: parent.isRight ? parent.width - parent.s * 2 : parent.s
                y: parent.isBottom ? parent.height - parent.s * 2 : parent.s
                width: parent.s
                height: parent.s
                color: Theme.relicDark ? "#ffe39e" : Theme.hi
            }
        }
    }

    // Mephisto v6 pure pixel-art 9-slice forged plate (panel_card.png, 24x24, border=6)
    BorderImage {
        visible: root.mephisto && root.outline && !root.flat && !root.sunken && root.width >= 20 && root.height >= 20 && root.color.a > 0
        anchors.fill: parent
        source: visible ? Qt.resolvedUrl("../assets/mephisto/panel_card.png") : ""
        border {
            left: 6
            top: 6
            right: 6
            bottom: 6
        }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
    }

    // Nocturne wallpaper-adaptive pixel bevel highlights + subtle monochrome pixel weave
    Rectangle {
        visible: root.nocturne && root.effectiveCornerStep > 0 && root.width > Theme.u * 12 && root.height > Theme.u * 10
        x: root.effectiveCornerStep * 2
        y: root.ob
        width: Math.max(0, root.width - root.effectiveCornerStep * 4)
        height: Theme.u
        color: root.sunken ? root.loColor : Theme.mix(root.hiColor, Theme.accent, root.prominent ? 0.35 : 0.12)
    }
    Rectangle {
        visible: root.nocturne && root.effectiveCornerStep > 0 && root.width > Theme.u * 12 && root.height > Theme.u * 10
        x: root.effectiveCornerStep * 2
        y: root.height - root.ob - Theme.u
        width: Math.max(0, root.width - root.effectiveCornerStep * 4)
        height: Theme.u
        color: root.sunken ? root.hiColor : root.loColor
    }
    Image {
        visible: root.nocturne && !root.sunken && root.color.a > 0 && root.width >= 48 && root.height >= 40
        anchors.fill: parent
        anchors.margins: root.effectiveCornerStep + root.ob
        source: visible ? Qt.resolvedUrl("../assets/nocturne/dither_tile.png") : ""
        sourceSize: Qt.size(32, 32)
        fillMode: Image.Tile
        opacity: Theme.dark ? 0.07 : 0.05
        smooth: false
        mipmap: false
    }

    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: root.inset
    }
}

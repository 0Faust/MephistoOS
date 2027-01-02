import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.config

// Win98-style bevelled box. raised by default, `sunken` for inputs/pressed.
// By day (Theme.zine) it is flat: the outline alone, no bevels.
Item {
    id: root
    property bool hell: false              // nothing any more: plugins of the old look API still set it
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    // the P5 settings window: a flat paper plate with a black outline
    readonly property bool p5: settingsSkin === "p5"
    readonly property bool relic: Theme.relic && !p5
    readonly property bool mephisto: Theme.mephisto && !p5
    // Mosaic: a flat surface with soft corners and a hairline
    readonly property bool mosaic: Theme.mosaic && !p5
    // Serpantinum: a small plate of glass
    readonly property bool glass: Theme.serp && !p5
    readonly property bool soft: mosaic || glass
    property real corner: Math.min(Theme.radius, Math.round(Math.min(width, height) / (glass ? 2.8 : 4)))
    // Mosaic's glass: a card of the theme's plain colours lets the panel's glass through;
    // `solid`: not this one (it floats over other things)
    property bool solid: false
    readonly property color ground: mosaic && Theme.glass && !solid && (Qt.colorEqual(color, Theme.faceAlt) || Qt.colorEqual(color, Theme.sunken)) ? Theme.card : color
    property color color: p5 ? Theme.p5Paper2 : Theme.face
    property int bevel: Theme.u
    property bool sunken: false
    property bool outline: true
    property int cornerStep: 0           // optional two-step pixel corners
    property bool prominent: false
    // the theme's painted rim over the box's own colour (SkinPlate); a flat box or one of the P5
    // window's keeps its lines
    readonly property bool plated: Theme.plates !== "" && !p5 && (!flat || relic) && outline && cornerStep === 0
    readonly property bool lit: prominent || !Qt.colorEqual(edgeColor, Theme.edge) && edgeColor.a > 0.5
    readonly property color relicFrame: prominent ? Theme.relicGold : Theme.relicBronze
    property bool flat: !relic && (p5 || soft || Theme.zine)
    property bool shadow: false
    property int shadowSize: Theme.u * 2
    property color shadowColor: Qt.alpha(Theme.shadow, Theme.shadowAlpha)
    property color hiColor: Theme.hi
    property color loColor: Theme.lo
    property color edgeColor: p5 ? Theme.p5Black : Theme.edge
    readonly property int ob: outline ? bevel : 0
    // Crisp 1u obsidian outline + 1u gold/bronze rim (2u inset on buttons, 3u on large panels).
    property bool largeRelicFrame: !plated && width >= Theme.u * 60 && height >= Theme.u * 50
    readonly property int relicInset: outline ? (largeRelicFrame ? Theme.u * 3 : Theme.u * 2) : Theme.u
    readonly property int inset: relic ? relicInset : ob + (flat ? 0 : bevel)
    default property alias content: inner.data

    // hard pixel shadow (right + bottom strips so translucent boxes stay clean)
    // (each look's parts are made for that look only: a page holds hundreds of these boxes)
    Loader {
        anchors.fill: parent
        active: root.shadow && !root.soft
        sourceComponent: Item {
            Rectangle {
                x: root.width
                y: root.shadowSize
                width: root.shadowSize
                height: root.height
                color: root.shadowColor
            }
            Rectangle {
                x: root.shadowSize
                y: root.height
                width: root.width
                height: root.shadowSize
                color: root.shadowColor
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.soft
        sourceComponent: Item {
            Loader {
                anchors.fill: parent
                active: root.shadow
                sourceComponent: RectangularShadow {
                    radius: root.corner
                    blur: 18
                    offset: Qt.vector2d(0, 4)
                    color: Qt.rgba(0, 0, 0, Theme.dark ? 0.45 : 0.22)
                }
            }
            Loader {
                anchors.fill: parent
                active: root.glass
                sourceComponent: GlassPlate {
                    radius: root.corner
                    sunken: root.sunken
                    fill: root.color
                    rim: !root.outline ? "transparent" : root.lit ? root.edgeColor : Qt.alpha(Theme.text, 0.13)
                }
            }
            Rectangle {
                visible: root.mosaic
                anchors.fill: parent
                radius: root.corner
                color: root.ground
                border.width: root.outline && !rimLight.active ? 1 : 0
                border.color: !Qt.colorEqual(root.edgeColor, Theme.edge) ? root.edgeColor : Qt.alpha(Theme.text, Theme.dark ? 0.1 : 0.12)
                Loader {
                    id: rimLight
                    anchors.fill: parent
                    active: Theme.liquid && root.corner > 0 && Qt.colorEqual(root.ground, Theme.glassPanel)
                    sourceComponent: LiquidRim { radius: root.corner }
                }
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: !root.relic && !root.soft && !root.plated && root.cornerStep === 0
        color: root.color
        border.width: root.ob
        border.color: root.edgeColor
    }
    // Classic Win98 bevel: raised (hi top/left, lo bottom/right) or sunken (reversed)
    Loader {
        anchors.fill: parent
        active: !root.plated && !root.relic && !root.mephisto && !root.soft && !root.flat && root.cornerStep === 0 && root.bevel > 0
        sourceComponent: Item {
                visible: !root.relic && !root.mephisto && !root.soft && !root.flat && root.cornerStep === 0 && root.bevel > 0 && root.width > (root.ob + root.bevel) * 2 && root.height > (root.ob + root.bevel) * 2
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
    }
    Loader {
        active: !root.relic && !root.soft && root.cornerStep > 0
        anchors.fill: parent
        sourceComponent: Shape {
            ShapePath {
                fillColor: root.color
                strokeColor: root.edgeColor
                strokeWidth: root.ob || -1
                joinStyle: ShapePath.MiterJoin

                PathPolyline {
                    path: {
                        const step = root.cornerStep;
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
    Loader {
        anchors.fill: parent
        active: root.plated
        sourceComponent: Item {
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.plateScale
                color: root.color
            }
            SkinPlate {
                anchors.fill: parent
                plate: root.sunken ? (root.lit ? "fieldRimOn" : "fieldRim") : root.lit ? "rimOn" : "rim"
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: root.relic && !root.plated
        sourceComponent: Rectangle {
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
    }
    Repeater {
        model: root.relic && !root.plated && root.outline && root.width >= Theme.u * 60 && root.height >= Theme.u * 50 ? 4 : 0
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

    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: root.inset
    }
}

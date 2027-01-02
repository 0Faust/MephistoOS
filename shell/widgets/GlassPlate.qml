import QtQuick
import qs.config

// A surface of the smooth looks. Serpantinum: a plate of coloured glass (shaders/glass_plate) —
// two soft lights of the palette inside, a sheen, a rim lit from the top left. Mosaic: the same
// place as a flat plate with a hairline.
//   fill, rim     the ground and its edge, with their own alpha
//   lit           Serpantinum: the ground runs from the accent to the second accent (fill's alpha)
//   sunken        a well (fields, troughs)
//   aurora        how strong the lights inside are; 0 for small parts
//   scales        Serpantinum: a serpent's scales in the glass, where the lights fall
//   sheen         Mosaic: the white of the hair under the top edge
Item {
    id: root

    property real radius: Theme.radius
    property color fill: Theme.panel
    property color rim: Qt.alpha(Theme.text, 0.14)
    property bool lit: false
    property bool sunken: false
    property real aurora: 0
    property real sheen: 0
    property real sheenInset: Math.min(radius, width / 2)
    property color toneA: Theme.accent
    property color toneB: Theme.accent2
    property color toneC: Theme.accent3
    property real scales: aurora             // the serpent's scales in the glass
    property real scaleSize: 18
    // new wallpaper, new colours: the glass flows into them
    Behavior on fill {
        enabled: Theme.glassFlows && Theme.serp
        ColorAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutQuad
        }
    }
    Behavior on toneA {
        enabled: Theme.glassFlows && Theme.serp
        ColorAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutQuad
        }
    }
    Behavior on toneB {
        enabled: Theme.glassFlows && Theme.serp
        ColorAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutQuad
        }
    }
    Behavior on toneC {
        enabled: Theme.glassFlows && Theme.serp
        ColorAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutQuad
        }
    }

    Loader {
        anchors.fill: parent
        active: !Theme.mosaic
        sourceComponent: ShaderEffect {
            readonly property real radius: root.radius
            readonly property real fillAlpha: root.fill.a
            readonly property real rimAlpha: root.rim.a
            readonly property real aurora: root.aurora
            readonly property real lit: root.lit ? 1 : 0
            readonly property real sunken: root.sunken ? 1 : 0
            readonly property real light: Theme.dark ? 0 : 1
            readonly property vector2d itemSize: Qt.vector2d(width, height)
            // opaque: the alphas go on their own, a colour comes to a shader premultiplied
            readonly property color fill: Qt.rgba(root.fill.r, root.fill.g, root.fill.b, 1)
            readonly property color rim: Qt.rgba(root.rim.r, root.rim.g, root.rim.b, 1)
            readonly property color toneA: Qt.rgba(root.toneA.r, root.toneA.g, root.toneA.b, 1)
            readonly property color toneB: Qt.rgba(root.toneB.r, root.toneB.g, root.toneB.b, 1)
            readonly property color toneC: Qt.rgba(root.toneC.r, root.toneC.g, root.toneC.b, 1)
            readonly property real scales: root.scales
            readonly property real scaleSize: root.scaleSize
            fragmentShader: Qt.resolvedUrl("../shaders/glass_plate.frag.qsb")
        }
    }
    Loader {
        anchors.fill: parent
        active: Theme.mosaic
        sourceComponent: Rectangle {
            radius: root.radius
            color: root.fill
            border.width: root.rim.a > 0 && !rimLight.active ? 1 : 0
            border.color: root.rim
            Loader {
                id: rimLight
                anchors.fill: parent
                // a panel over the blur, or one of the big sheets (they ask for the strongest aurora)
                active: Theme.liquid && (Qt.colorEqual(root.fill, Theme.glassPanel) || root.aurora >= 1)
                sourceComponent: LiquidRim { radius: root.radius }
            }
            Rectangle {
                visible: root.sheen > 0
                height: 1
                radius: 1
                color: Qt.rgba(1, 1, 1, root.sheen)
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: root.sheenInset
                    rightMargin: root.sheenInset
                    topMargin: 1
                }
            }
        }
    }
}

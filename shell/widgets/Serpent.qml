import QtQuick
import qs.config

// Serpantinum's own sign (shaders/serpent): a serpent from `tail` to `head`, px along its path —
// a wave through the middle of the item, or a circle when `ring`. On a circle `value` 0..1 is
// how far round it has crept: a whole one holds its tail in its mouth.
// It draws only when something changes: a serpent at rest costs nothing.
ShaderEffect {
    id: root

    property bool coil: false                // round a circle
    property real value: 1
    property real girth: 3
    property real amp: 3
    property real wave: 22
    property real tail: 0
    property real head: width
    property real dir: 1
    property real tongue: 0
    property real glow: 0
    property color toneA: Theme.accent2
    property color toneB: Theme.accent
    property color toneC: Theme.accent3
    Behavior on toneA {
        enabled: Theme.glassFlows
        ColorAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutQuad
        }
    }
    Behavior on toneB {
        enabled: Theme.glassFlows
        ColorAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutQuad
        }
    }
    Behavior on toneC {
        enabled: Theme.glassFlows
        ColorAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutQuad
        }
    }

    readonly property real round: 2 * Math.PI * turn
    readonly property real turn: Math.min(width, height) / 2 - girth * 1.5 - 0.5
    readonly property real ring: coil ? 1 : 0
    readonly property real light: Theme.dark ? 0 : 1
    readonly property vector2d itemSize: Qt.vector2d(width, height)
    fragmentShader: Qt.resolvedUrl("../shaders/serpent.frag.qsb")

    Binding {
        target: root
        when: root.coil
        property: "head"
        // never shorter than its head; whole, it stops at the tail's tip
        value: Math.max(root.girth * 5.5, Math.min(1, root.value) * (root.round - root.girth * 0.6))
    }
}

import QtQuick
import qs.config
import qs.services

// One of the everyday actions in a pixel menu's top row (PxMenuList.quick): its icon, its short
// name under it; lit while on (a checked toggle); with `choices` (a widget's S M L) small
// buttons under the icon instead of the name. The colours of the menu it stands in.
Item {
    id: root

    property var entry: null
    property real scale_: 1
    property bool highlighted: false
    readonly property var t: MenuLook.tokensFor(root.parent)
    readonly property var choices: entry && entry.choices ? Array.from(entry.choices) : []
    readonly property bool on: !!entry && MenuLook.on(entry.checked, false)
    readonly property bool usable: !!entry && MenuLook.on(entry.enabled, true)
    readonly property bool lit: (mouse.containsMouse || highlighted) && usable
    readonly property bool serpMenu: Theme.smooth && !Theme.hell && !root.t.hellBox
    readonly property bool cozyDark: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && !root.t.hellBox && Theme.dark
    signal triggered
    signal choiceTriggered(int index)

    Accessible.role: Accessible.Button
    Accessible.name: entry ? entry.label || "" : ""
    Accessible.onPressAction: if (usable)
        triggered()

    // as wide as its name needs, within reason (a long one elides)
    width: Math.round(Math.max(Theme.u * 30 * scale_, Math.min(Theme.u * 48, caption.implicitWidth + Theme.u * 4)))
    height: col.implicitHeight + Theme.u * 4
    opacity: usable ? 1 : 0.45

    // Classic Dark: crisp flush studio tile highlight inside the recessed quick-action bay
    Rectangle {
        visible: root.cozyDark && (root.lit || root.on)
        color: root.on ? Theme.mix(Theme.faceAlt, Theme.accent, 0.28) : Theme.mix(Theme.faceAlt, Theme.accent, 0.18)
        border.width: 1
        border.color: root.on ? Qt.alpha(Theme.accent, 0.72) : Qt.alpha(Theme.mix(Theme.text, Theme.accent, 0.5), 0.45)
        anchors {
            fill: parent
            margins: 1
        }
        Rectangle {
            visible: !mouse.pressed
            height: 1
            color: "#fff8e6"
            opacity: 0.22
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 1
            }
        }
        Rectangle {
            visible: root.on || root.lit
            width: Math.max(Theme.u * 4, Math.min(parent.width - Theme.u * 4, Theme.u * 8))
            height: 2
            color: root.on ? Theme.accent : "#f0c45e"
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 1
            }
        }
    }
    // Serpantinum Liquid Glass rounded quick-action tile
    Rectangle {
        visible: root.serpMenu && (root.lit || root.on)
        radius: 10
        color: root.on ? Qt.alpha(Theme.accent, 0.24) : Qt.alpha(Theme.text, 0.08)
        border.width: 1
        border.color: root.on ? Qt.alpha(Theme.accent, 0.58) : Qt.alpha(Theme.text, 0.14)
        anchors {
            fill: parent
            margins: 1
        }
    }
    PxBox {
        anchors.fill: parent
        visible: !root.cozyDark && !root.serpMenu && (root.lit || root.on)
        sunken: mouse.pressed || root.on
        hell: root.t.hellBox
        color: root.on ? Theme.mix(root.t.tileBg, Theme.accent, 0.35) : root.t.tileBg
    }
    Column {
        id: col
        anchors.centerIn: parent
        spacing: Theme.u
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.u * 12 * root.scale_
            height: width
            PxIcon {
                anchors.centerIn: parent
                name: root.entry ? root.entry.icon || "heart" : "heart"
                pixel: root.scale_ > 1.1 ? Theme.u * 2 : Theme.u
                ink: root.t.ink
            }
        }
        PxText {
            id: caption
            visible: root.choices.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.width - Theme.u * 2
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.entry ? root.entry.short || root.entry.label || "" : ""
            kind: "tiny"
            color: root.cozyDark && (root.lit || root.on) ? "#fff4dc" : root.t.text
        }
        Row {
            visible: root.choices.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.max(1, Theme.u / 2)
            Repeater {
                model: root.choices
                Rectangle {
                    id: chip
                    required property var modelData
                    required property int index
                    readonly property bool sel: MenuLook.on(modelData.checked, false)
                    width: Math.max(Theme.u * 7, chipText.implicitWidth + Theme.u * 2)
                    height: Theme.u * 7
                    color: sel ? Theme.accent : chipMouse.containsMouse ? Qt.alpha(Theme.accent, 0.3) : Qt.alpha(root.t.lo, 0.5)
                    border.width: Math.max(1, Theme.u / 2)
                    border.color: root.t.edge
                    PxText {
                        id: chipText
                        anchors.centerIn: parent
                        kind: "tiny"
                        text: chip.modelData.label || ""
                        color: chip.sel ? Theme.selectText : root.t.text
                    }
                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.choiceTriggered(chip.index)
                    }
                }
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        enabled: root.usable
        cursorShape: Qt.PointingHandCursor
        onClicked: root.triggered()
    }
}

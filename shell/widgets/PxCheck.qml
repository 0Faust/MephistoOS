import QtQuick
import qs.config
import qs.services
import "A11y.js" as A11y

Item {
    id: root
    // inside the P5 settings window: its colours (Theme.tone)
    readonly property bool p5: settingsSkin === "p5"
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)

    property bool checked: false
    // the flip just made, shown until the owner's binding answers (as PxSlider): `checked` is
    // never assigned — that cut the binding, and a switch whose service refused or failed
    // stayed flipped as if it were saved. Not taken within 2 s: the truth shows again
    property var _held: undefined
    readonly property bool shown: _held === undefined ? checked : _held
    onCheckedChanged: _held = undefined
    property string text: ""
    signal toggled(bool checked)

    function flip() {
        const next = !shown;
        _held = next;
        letGo.restart();
        toggled(next);
    }
    Accessible.role: Accessible.CheckBox
    Accessible.name: A11y.name(text, root)
    Accessible.checkable: true
    Accessible.checked: shown
    Accessible.focusable: true
    Accessible.onPressAction: flip()
    Accessible.onToggleAction: flip()

    implicitWidth: box.width + (text !== "" ? label.implicitWidth + Theme.u * 4 : 0)
    implicitHeight: Math.max(box.height, label.implicitHeight)
    opacity: enabled ? 1 : 0.45

    readonly property bool serpCheck: Theme.smooth && !Theme.hell && !root.p5

    PxBox {
        id: box
        width: Theme.u * 10
        height: width
        sunken: !root.serpCheck
        flat: root.serpCheck
        outline: !root.serpCheck
        color: root.serpCheck ? Qt.rgba(0, 0, 0, 0) : Theme.toneOf(root.settingsSkin, "sunken")
        edgeColor: root.shown || Theme.plates !== "" && mouse.containsMouse ? (Theme.plates !== "" ? Theme.accent : Theme.toneOf(root.settingsSkin, "edge")) : Theme.toneOf(root.settingsSkin, "edge")
        anchors.verticalCenter: parent.verticalCenter

        // Serpantinum Liquid Glass rounded checkbox
        GlassPlate {
            visible: root.serpCheck
            radius: 6
            lit: root.shown
            sunken: !root.shown
            fill: root.shown ? Qt.alpha(Theme.accent, 0.28) : Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.72)
            rim: root.shown ? Qt.alpha(Theme.accent, 0.75) : mouse.containsMouse ? Qt.alpha(Theme.accent, 0.45) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
            anchors.fill: parent
        }

        PxIcon {
            anchors.centerIn: parent
            visible: root.shown
            name: "check"
            pixel: Math.max(1, Theme.u - 1)
            ink: Theme.relic ? Theme.relicGold : Theme.accent
        }
    }
    PxText {
        id: label
        text: root.text
        anchors.left: box.right
        anchors.leftMargin: Theme.u * 4
        anchors.verticalCenter: parent.verticalCenter
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.flip()
    }
    Timer {
        id: letGo
        interval: 2000
        onTriggered: root._held = undefined
    }
}

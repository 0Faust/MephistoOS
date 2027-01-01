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
    readonly property bool cozyCheck: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && !Theme.smooth && !root.p5 && Theme.dark

    PxBox {
        id: box
        width: Theme.u * 10
        height: width
        sunken: !root.cozyCheck && !root.serpCheck
        flat: root.cozyCheck || root.serpCheck
        outline: !root.cozyCheck && !root.serpCheck
        color: root.serpCheck ? Qt.rgba(0, 0, 0, 0) : Theme.toneOf(root.settingsSkin, "sunken")
        edgeColor: Theme.relic && root.shown ? Theme.relicGold : Theme.toneOf(root.settingsSkin, "edge")
        anchors.verticalCenter: parent.verticalCenter

        // Serpantinum Liquid Glass rounded checkbox
        Rectangle {
            visible: root.serpCheck
            radius: 6
            color: root.shown ? Qt.alpha(Theme.accent, 0.28) : Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.72)
            border.width: 1
            border.color: root.shown ? Qt.alpha(Theme.accent, 0.75) : mouse.containsMouse ? Qt.alpha(Theme.accent, 0.45) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
            anchors.fill: parent
        }

        // Classic 16-bit Pixelorama recessed checkbox socket (10x10 native at exact Theme.u scale)
        Image {
            visible: root.cozyCheck
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/classic/" + (mouse.containsMouse ? "check_box_hover.png" : "check_box.png")) : ""
            sourceSize: Qt.size(10, 10)
            smooth: false
            mipmap: false
        }
        Rectangle {
            visible: root.cozyCheck && root.shown
            color: Qt.alpha(Theme.accent, 0.22)
            anchors {
                fill: parent
                margins: Theme.u
            }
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

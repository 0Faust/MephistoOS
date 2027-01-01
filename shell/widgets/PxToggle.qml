import QtQuick
import qs.config
import qs.services
import "A11y.js" as A11y

// Pixel switch with a heart knob.
Item {
    id: root

    property bool checked: false
    property bool flatChrome: false
    // the flip just made, shown until the owner's binding answers (as PxSlider): `checked` is
    // never assigned — that cut the binding, and a switch whose service refused or failed
    // stayed flipped as if it were saved. Not taken within 2 s: the truth shows again
    property var _held: undefined
    readonly property bool shown: _held === undefined ? checked : _held
    onCheckedChanged: _held = undefined
    property string text: ""
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    // the P5 settings window: two plates, ВКЛ and ВЫКЛ, the one that holds black
    readonly property bool p5: settingsSkin === "p5"
    signal toggled(bool checked)

    function flip() {
        const next = !shown;
        _held = next;
        letGo.restart();
        toggled(next);
        Sounds.play("toggle");
    }
    Accessible.role: Accessible.CheckBox
    Accessible.name: A11y.name(text, root)
    Accessible.checkable: true
    Accessible.checked: shown
    Accessible.focusable: true
    Accessible.onPressAction: flip()
    Accessible.onToggleAction: flip()
    Keys.enabled: activeFocusOnTab
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
            if (!e.isAutoRepeat)
                flip();
            e.accepted = true;
        }
    }
    Rectangle {
        anchors.fill: parent
        z: 1
        visible: root.activeFocusOnTab && root.activeFocus
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
    }

    // Long labels wrap instead of running off a narrow page (the grimoire's right
    // page): inside a box marked `fixedWidth` (SettingRow's control slot, PxGroup's
    // column) the switch is no wider than what is left of that box.
    readonly property real room: {
        let dx = 0;
        for (let p = root; p && p.parent; p = p.parent) {
            dx += p.x;
            if (p.parent.fixedWidth === true)
                return p.parent.width - dx;
        }
        return Infinity;
    }

    readonly property string shownText: text
    readonly property bool plated: Theme.plates !== "" && !root.flatChrome && !root.p5
    // a bare switch: a row of Mosaic stands it at its right edge (SettingRow.loneSwitch)
    readonly property bool bareSwitch: text === ""
    implicitWidth: track.width + (label.visible ? label.implicitWidth + Theme.u * 5 : 0)
    implicitHeight: Math.max(track.height, label.implicitHeight)
    width: Math.max(track.width, Math.min(implicitWidth, room))
    opacity: enabled ? 1 : 0.45

    // the theme's painted switch
    SkinPlate {
        id: painted
        visible: root.plated
        plate: root.shown ? "switchOn" : "switchOff"
        width: naturalWidth
        height: naturalHeight
        anchors.verticalCenter: parent.verticalCenter
    }

    // Serpantinum Liquid Glass pill switch
    GlassPlate {
        id: serpToggleTrack
        visible: track.serpToggle
        width: 40
        height: 22
        radius: 11
        anchors.verticalCenter: parent.verticalCenter
        lit: root.shown
        sunken: !root.shown
        fill: root.shown ? Qt.alpha(Theme.accent, Theme.mosaic ? 0.85 : 1) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
        rim: root.shown ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
        Behavior on fill {
            ColorAnimation {
                duration: Motion.ms(140)
            }
        }
        Rectangle {
            width: 16
            height: 16
            radius: 8
            x: root.shown ? parent.width - width - 3 : 3
            anchors.verticalCenter: parent.verticalCenter
            color: root.shown ? Theme.selectText : Theme.text
            Behavior on x {
                NumberAnimation {
                    duration: Motion.ms(140)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    PxBox {
        id: track
        readonly property bool serpToggle: Theme.smooth && !Theme.hell && !root.flatChrome && !root.p5
        visible: !root.plated && !root.flatChrome && !root.p5 && !serpToggle
        width: root.flatChrome ? Theme.fit(22) : root.p5 ? p5Row.implicitWidth : root.plated ? painted.naturalWidth : Theme.mosaic && serpToggle ? Theme.u * 20 : Theme.u * 26
        height: root.flatChrome ? Theme.fit(11) : root.p5 ? p5Row.implicitHeight : root.plated ? painted.naturalHeight : Theme.u * 13
        anchors.verticalCenter: parent.verticalCenter
        sunken: true
        color: root.shown ? Theme.mix(Theme.sunken, Theme.accent, 0.55) : Theme.sunken
        edgeColor: Theme.edge




        PxBox {
            id: knob
            width: parent.height
            height: width
            x: root.shown ? parent.width - width : 0
            color: root.shown ? Theme.accent : Theme.face
            edgeColor: Theme.edge
            Behavior on x {
                NumberAnimation {
                    duration: Motion.ms(Theme.fast)
                    easing.type: Easing.OutBack
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: Theme.u * 2
                height: Theme.u * 2
                color: root.shown ? "#ffffff" : Theme.textDim
            }
        }
    }

    Rectangle {
        visible: root.flatChrome
        width: track.width
        height: track.height
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: root.shown ? Theme.accent : "transparent"
        border.width: root.shown ? 0 : 1
        border.color: Theme.textDim
        Rectangle {
            width: parent.height - 8
            height: width
            radius: width / 2
            y: 4
            x: root.shown ? parent.width - width - 4 : 4
            color: root.shown ? Theme.inkOn(Theme.accent) : Theme.text
            Behavior on x { NumberAnimation { duration: Motion.ms(140) } }
        }
    }

    Row {
        id: p5Row
        visible: root.p5
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.u * 2
        Repeater {
            model: root.p5 ? [true, false] : []
            Item {
                id: sw
                required property bool modelData
                readonly property bool on: root.shown === modelData
                width: swText.implicitWidth + Theme.u * 8
                height: swText.implicitHeight + Theme.u * 3
                P5Slant {
                    anchors.fill: parent
                    color: sw.on ? Theme.p5Black : Theme.p5Paper2
                }
                PxText {
                    id: swText
                    anchors.centerIn: parent
                    text: sw.modelData ? I18n.t("ВКЛ", "ON") : I18n.t("ВЫКЛ", "OFF")
                    color: sw.on ? Theme.p5Paper : Theme.p5Black
                    font.bold: true
                }
            }
        }
    }
    PxText {
        id: label
        visible: root.shownText !== ""
        text: root.shownText
        width: Math.min(implicitWidth, Math.max(0, root.width - track.width - Theme.u * 5))
        wrapMode: Text.Wrap
        anchors.left: track.right
        anchors.leftMargin: Theme.u * 5
        anchors.verticalCenter: parent.verticalCenter
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.flip()
    }
    Timer {
        id: letGo
        interval: 2000
        onTriggered: root._held = undefined
    }
}

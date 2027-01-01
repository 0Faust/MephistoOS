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
    // a bare switch: a row of Mosaic stands it at its right edge (SettingRow.loneSwitch)
    readonly property bool bareSwitch: text === ""
    implicitWidth: track.width + (label.visible ? label.implicitWidth + Theme.u * 5 : 0)
    implicitHeight: Math.max(track.height, label.implicitHeight)
    width: Math.max(track.width, Math.min(implicitWidth, room))
    opacity: enabled ? 1 : 0.45

    Image {
        id: mephistoToggleImg
        visible: Theme.mephisto && !root.flatChrome && !root.p5
        anchors.verticalCenter: parent.verticalCenter
        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
        width: Theme.snapPx(44 * ps, Screen.devicePixelRatio)
        height: Theme.snapPx(20 * ps, Screen.devicePixelRatio)
        source: visible ? Qt.resolvedUrl(root.shown ? "../assets/mephisto/toggle_on.png" : "../assets/mephisto/toggle_off.png") : ""
        sourceSize: Qt.size(44, 20)
        smooth: false
        mipmap: false
    }

    // Serpantinum Liquid Glass pill switch
    Rectangle {
        id: serpToggleTrack
        visible: track.serpToggle
        width: 40
        height: 22
        radius: 11
        anchors.verticalCenter: parent.verticalCenter
        color: root.shown ? Qt.alpha(Theme.accent, 0.85) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
        border.width: 1
        border.color: root.shown ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
        Behavior on color {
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
        readonly property bool cozy: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && !Theme.smooth && !root.flatChrome && !root.p5
        readonly property bool cozyPixel: cozy && Theme.dark
        visible: !Theme.mephisto && !root.flatChrome && !root.p5 && !serpToggle
        width: root.flatChrome ? Theme.fit(22) : root.p5 ? p5Row.implicitWidth : Theme.mephisto ? mephistoToggleImg.width : cozy || Theme.mosaic && serpToggle ? Theme.u * 20 : Theme.u * 26
        height: root.flatChrome ? Theme.fit(11) : root.p5 ? p5Row.implicitHeight : Theme.mephisto ? mephistoToggleImg.height : cozy ? Theme.u * 10 : Theme.u * 13
        anchors.verticalCenter: parent.verticalCenter
        sunken: !cozy
        flat: cozy
        outline: !cozyPixel
        cornerStep: cozy && !cozyPixel ? Theme.u : 0
        prominent: Theme.relic && root.shown
        color: cozyPixel ? Qt.rgba(0, 0, 0, 0) : cozy ? (root.shown ? Theme.accent : Theme.mix(Theme.sunken, "#000000", 0.36)) : root.shown ? (Theme.relic ? Theme.mix(Theme.sunken, Theme.relicCrimson, 0.65) : Theme.mix(Theme.sunken, Theme.accent, 0.55)) : Theme.sunken
        edgeColor: Theme.relic && root.shown ? Theme.relicGold : Theme.edge

        // Wallpaper-adaptive inset fill inside the chamfered 20x10 toggle_track.png (zero corner bleed)
        Rectangle {
            visible: track.cozyPixel
            color: root.shown ? Theme.accent : Theme.sunken
            anchors {
                fill: parent
                margins: Theme.u
            }
        }
        // Classic 16-bit Pixelorama recessed toggle channel (20x10 native at exact Theme.u scale)
        Image {
            visible: track.cozyPixel
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/classic/toggle_track.png") : ""
            sourceSize: Qt.size(20, 10)
            smooth: false
            mipmap: false
        }

        // Cozy clean single-hue accent track when ON + crisp inner rim when OFF
        Rectangle {
            visible: track.cozy && root.shown
            color: Theme.accent
            anchors {
                fill: parent
                margins: track.cozyPixel ? Theme.u : 1
            }
            Rectangle {
                height: track.cozyPixel ? Theme.u : 1
                color: "#ffffff"
                opacity: 0.30
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }
            }
            Rectangle {
                visible: track.cozyPixel
                height: Theme.u
                color: "#000000"
                opacity: 0.22
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
            }
        }
        Rectangle {
            visible: track.cozy && !track.cozyPixel && !root.shown
            color: Qt.rgba(0, 0, 0, 0)
            border.width: 1
            border.color: Qt.alpha(Theme.text, 0.22)
            anchors {
                fill: parent
                margins: 1
            }
        }

        // Sanctum 2-state seal indicators (I / O)
        PxText {
            visible: Theme.relic
            anchors.verticalCenter: parent.verticalCenter
            x: Theme.u * 4
            text: "I"
            kind: "tiny"
            font.bold: true
            color: root.shown ? Theme.relicGold : Theme.textDim
            opacity: root.shown ? 0.9 : 0.35
        }
        PxText {
            visible: Theme.relic
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width - width - Theme.u * 4
            text: "O"
            kind: "tiny"
            font.bold: true
            color: root.shown ? Theme.textDim : Theme.relicGold
            opacity: root.shown ? 0.35 : 0.75
        }

        PxBox {
            id: knob
            width: track.cozy ? parent.height - Theme.u * 2 : parent.height
            height: width
            y: track.cozy ? Theme.u : 0
            x: track.cozy ? (root.shown ? parent.width - width - Theme.u : Theme.u) : (root.shown ? parent.width - width : 0)
            flat: track.cozy
            outline: !track.cozyPixel
            prominent: Theme.relic && root.shown
            color: track.cozyPixel ? Qt.rgba(0, 0, 0, 0) : track.cozy ? (root.shown ? Theme.accent : Theme.face) : root.shown ? (Theme.relic ? Theme.relicCrimson : Theme.accent) : Theme.face
            edgeColor: Theme.relic && root.shown ? Theme.relicGold : Theme.edge
            Behavior on x {
                NumberAnimation {
                    duration: Motion.ms(Theme.fast)
                    easing.type: Easing.OutBack
                }
            }
            Rectangle {
                visible: track.cozyPixel
                color: root.shown ? Theme.accent : Theme.face
                anchors {
                    fill: parent
                    margins: Theme.u
                }
            }
            Image {
                visible: track.cozyPixel
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../assets/classic/" + (root.shown ? "toggle_knob_on.png" : "toggle_knob.png")) : ""
                sourceSize: Qt.size(8, 8)
                smooth: false
                mipmap: false
            }
            Rectangle {
                visible: !track.cozy
                anchors.centerIn: parent
                width: Theme.u * 2
                height: Theme.u * 2
                color: root.shown ? (Theme.relic ? Theme.relicGold : "#ffffff") : Theme.textDim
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

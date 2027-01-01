import QtQuick
import qs.config
import qs.services
import "A11y.js" as A11y

// Pixel slider: sunken track, pink fill, heart thumb.
Item {
    id: root
    // inside the P5 settings window: its colours (Theme.tone)
    readonly property bool p5: settingsSkin === "p5"
    // the filled part (a caller in another colour scheme passes its own, e.g. the Halo)
    property color fill: Theme.accent
    property bool flatChrome: false

    property real from: 0
    property real to: 1
    property real value: 0
    // what the pointer (or a wheel step) set, shown until the owner's binding answers. `value`
    // itself is never assigned: that cut the owner's binding (Config, a service), and after one
    // drag an Undo, a reset, a clamp or another window no longer moved the slider — it showed a
    // value that was not the one saved. A value the owner didn't take shows as it is once let go
    property real _held: NaN
    readonly property real shown: isNaN(_held) ? value : _held
    onValueChanged: if (!mouse.pressed)
        _held = NaN
    property real stepSize: 0
    property bool live: true
    property string suffix: ""
    property int decimals: 0
    property bool showValue: true
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    readonly property bool plated: Theme.plates !== "" && !root.p5 && !root.flatChrome
    property real valueScale: 1
    readonly property bool dragging: mouse.pressed
    signal moved(real value)
    signal released(real value)

    // steps up (1) or down (-1): the wheel, a screen reader's increase / decrease
    function nudge(dir) {
        const step = stepSize > 0 ? stepSize : (to - from) / 50;
        const v = Math.max(Math.min(from, to), Math.min(Math.max(from, to), shown + dir * step));
        _held = v;
        moved(v);
        released(v);
        letGo.restart();
    }
    Accessible.role: Accessible.Slider
    Accessible.name: A11y.rowLabel(root)
    Accessible.description: (shown * valueScale).toFixed(decimals) + suffix
    Accessible.focusable: true
    Accessible.onIncreaseAction: nudge(1)
    Accessible.onDecreaseAction: nudge(-1)
    Keys.enabled: activeFocusOnTab
    Keys.onLeftPressed: nudge(-1)
    Keys.onRightPressed: nudge(1)

    Rectangle {
        anchors.fill: parent
        visible: root.activeFocusOnTab && root.activeFocus
        color: "transparent"
        border.color: Theme.accent
    }

    // in a box marked fixedWidth (SettingRow's control column) no wider than it, as PxSegmented
    implicitWidth: parent && parent.fixedWidth === true ? Math.min(Theme.u * 110, parent.width) : Theme.u * 110
    implicitHeight: Theme.u * 12

    readonly property real frac: to === from ? 0 : Math.max(0, Math.min(1, (shown - from) / (to - from)))
    property real _drag: frac

    function valueAt(x) {
        let f = Math.max(0, Math.min(1, (x - thumb.width / 2) / (track.width - thumb.width)));
        let v = from + f * (to - from);
        if (stepSize > 0)
            v = Math.round((v - from) / stepSize) * stepSize + from;
        return Math.max(Math.min(from, to), Math.min(Math.max(from, to), v));
    }

    // Mosaic: a thin line filled up to a round handle
    readonly property bool mosaic: Theme.mosaic && !root.p5 && !root.flatChrome
    Rectangle {
        visible: root.mosaic
        x: track.x
        width: track.width
        height: 4
        radius: 2
        anchors.verticalCenter: track.verticalCenter
        color: Qt.alpha(Theme.text, 0.2)
        Rectangle {
            width: thumb.x - track.x + thumb.width / 2
            height: parent.height
            radius: 2
            color: root.fill
        }
    }
    readonly property bool glass: Theme.serp && !root.p5 && !root.flatChrome
    Loader {
        active: root.glass
        x: track.x
        width: track.width
        height: 10
        anchors.verticalCenter: track.verticalCenter
        sourceComponent: GlassPlate {
            radius: height / 2
            sunken: true
            fill: Qt.alpha(Theme.text, 0.14)
            rim: Qt.alpha(Theme.text, 0.10)
            GlassPlate {
                width: Math.max(height, thumb.x - track.x + thumb.width / 2 + 5)
                height: parent.height
                radius: height / 2
                lit: Qt.colorEqual(root.fill, Theme.accent)
                fill: root.fill
                rim: "transparent"
            }
        }
    }
    Rectangle {
        visible: root.glass
        anchors.centerIn: thumb
        width: mouse.containsMouse || mouse.pressed ? 20 : 18
        height: width
        radius: width / 2
        color: "#ffffff"
        border.width: 4
        border.color: root.fill
        Behavior on width {
            NumberAnimation {
                duration: Motion.ms(120)
            }
        }
    }
    Rectangle {
        visible: root.mosaic
        anchors.centerIn: thumb
        width: mouse.containsMouse || mouse.pressed ? 20 : 16
        height: width
        radius: width / 2
        color: root.fill
        Behavior on width {
            NumberAnimation {
                duration: Motion.ms(120)
            }
        }
    }

    PxBox {
        id: track
        opacity: root.mosaic || root.glass || root.plated ? 0 : 1
        anchors.left: parent.left
        anchors.right: valueLabel.visible ? valueLabel.left : parent.right
        anchors.rightMargin: valueLabel.visible ? Theme.u * 4 : 0
        anchors.verticalCenter: parent.verticalCenter
        height: root.flatChrome ? 4 : root.plated ? 12 * Theme.plateScale : Theme.u * 6
        flat: root.flatChrome || root.p5 || Theme.zine
        outline: !root.flatChrome
        sunken: true
        color: root.flatChrome ? Theme.edge : Theme.toneOf(root.settingsSkin, "sunken")
        edgeColor: Theme.toneOf(root.settingsSkin, "edge")


        Rectangle {
            height: parent.height
            width: Math.max(0, Math.min(parent.width, thumb.x + thumb.width / 2 - track.inset))
            color: root.fill
            clip: true
        }
    }

    PxBox {
        id: thumb
        opacity: root.mosaic || root.glass || root.plated ? 0 : 1
        width: root.flatChrome ? Theme.fit(5) : root.plated ? 18 * Theme.plateScale : Theme.u * 9
        height: root.flatChrome ? Theme.fit(10) : root.plated ? 24 * Theme.plateScale : Theme.u * 12
        flat: root.flatChrome || root.p5 || Theme.zine
        outline: !root.flatChrome
        anchors.verticalCenter: track.verticalCenter
        x: track.x + root.frac * (track.width - width)
        color: root.flatChrome ? root.fill : mouse.containsMouse || mouse.pressed ? Theme.toneOf(root.settingsSkin, "faceAlt") : Theme.toneOf(root.settingsSkin, "face")
        edgeColor: Theme.toneOf(root.settingsSkin, "edge")
        Rectangle {
            visible: !root.flatChrome
            anchors.centerIn: parent
            width: Theme.u
            height: Theme.u * 4
            color: Theme.mix(Theme.edge, Theme.accent, 0.45)
        }
    }
    // the theme's painted fader: a groove, its lit level, the cap
    SkinPlate {
        visible: root.plated
        plate: "groove"
        anchors.fill: track
    }
    Item {
        visible: root.plated
        clip: true
        x: track.x + 2 * Theme.plateScale
        width: Math.max(0, thumb.x - track.x + thumb.width / 2 - 2 * Theme.plateScale)
        height: level.naturalHeight
        anchors.verticalCenter: track.verticalCenter
        Rectangle {
            visible: Theme.plates === "classic"
            anchors.fill: parent
            color: root.fill
        }
        SkinPlate {
            id: level
            plate: "level"
            width: parent.width
            height: naturalHeight
        }
    }
    SkinPlate {
        visible: root.plated
        plate: mouse.containsMouse || mouse.pressed ? "thumbHover" : "thumb"
        anchors.fill: thumb
    }
    PxText {
        id: valueLabel
        visible: root.showValue
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.u * 26
        horizontalAlignment: Text.AlignRight
        text: (root.shown * root.valueScale).toFixed(root.decimals) + root.suffix
    }

    MouseArea {
        id: mouse
        anchors.fill: track
        anchors.topMargin: -Theme.u * 4
        anchors.bottomMargin: -Theme.u * 4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function apply(mx) {
            const v = root.valueAt(mx);
            if (root.live)
                root._held = v;
            root.moved(v);
        }
        // a drag ends with `released` however it ends: a press taken away (an overlay that
        // grabs the pointer, the window losing it) never sends onReleased, and a page that
        // saves on release would keep the old value (the keyboard's repeat sliders)
        property bool dragOpen: false
        onPressed: m => {
            dragOpen = true;
            apply(m.x);
        }
        onPositionChanged: m => {
            if (pressed)
                apply(m.x);
        }
        onReleased: m => {
            dragOpen = false;
            root.released(root.valueAt(m.x));
            letGo.restart();
        }
        onCanceled: {
            if (!dragOpen)
                return;
            dragOpen = false;
            root.released(root.shown);
            letGo.restart();
        }
        // only once the pointer rests on it or it was pressed: scrolling the page past it
        // doesn't turn it (#93)
        onWheel: w => {
            const n = wheelGate.steps(w);
            if (n !== 0)
                root.nudge(n);
        }
        WheelGate {
            id: wheelGate
            hovered: mouse.containsMouse
            held: mouse.pressed
        }
    }
    Timer {
        id: letGo
        interval: 2000
        onTriggered: if (!mouse.pressed)
            root._held = NaN
    }
}

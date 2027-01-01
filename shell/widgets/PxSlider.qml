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
    readonly property bool cozySlider: !Theme.mephisto && !Theme.relic && !Theme.hell && !root.p5 && !Theme.zine && !Theme.mosaic && !root.flatChrome && Theme.dark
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
        opacity: root.mosaic ? 0 : 1
        anchors.left: parent.left
        anchors.right: valueLabel.visible ? valueLabel.left : parent.right
        anchors.rightMargin: valueLabel.visible ? Theme.u * 4 : 0
        anchors.verticalCenter: parent.verticalCenter
        height: root.flatChrome ? 4 : Theme.mephisto ? 12 : Theme.u * 6
        flat: root.flatChrome || root.p5 || Theme.zine || root.cozySlider
        outline: !root.flatChrome && !root.cozySlider
        sunken: !root.cozySlider
        color: root.flatChrome ? Theme.edge : Theme.mephisto ? "#0a0607" : Theme.toneOf(root.settingsSkin, "sunken")
        edgeColor: Theme.mephisto ? "#3d2a28" : Theme.toneOf(root.settingsSkin, "edge")

        // Classic 16-bit Pixelorama 9-slice sunken fader groove
        BorderImage {
            visible: root.cozySlider
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/classic/slider_track.png") : ""
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
            asynchronous: true
            border {
                left: 4
                top: 3
                right: 4
                bottom: 3
            }
        }

        Rectangle {
            x: root.cozySlider ? 2 : 0
            y: root.cozySlider ? 2 : 0
            height: root.cozySlider ? Math.max(0, parent.height - 4) : parent.height
            width: Math.max(0, Math.min(parent.width - (root.cozySlider ? 4 : 0), (Theme.mephisto ? mephistoThumbImg.x + mephistoThumbImg.width / 2 : thumb.x + thumb.width / 2) - track.inset - (root.cozySlider ? 2 : 0)))
            color: Theme.mephisto ? "#240e0e" : Theme.relic ? Theme.relicCrimson : root.fill
            clip: true
            Rectangle {
                visible: !Theme.mephisto && !Theme.relic && !root.flatChrome && parent.width > 0
                width: parent.width
                height: 1
                color: "#ffffff"
                opacity: root.cozySlider ? 0.36 : 0.30
            }
            Rectangle {
                visible: root.cozySlider && parent.width > 0
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: "#000000"
                opacity: 0.22
            }
            Image {
                visible: Theme.mephisto && parent.width > 0
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../assets/mephisto/lava_fill.png") : ""
                sourceSize: Qt.size(32, 16)
                fillMode: Image.TileHorizontally
                smooth: false
                mipmap: false
            }
            Rectangle {
                visible: Theme.mephisto && parent.width > 0
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 2
                color: "#ffd660"
            }
            Rectangle {
                visible: Theme.relic && parent.width > 0
                width: parent.width
                height: Theme.u
                color: Theme.relicGold
            }
        }
    }

    PxBox {
        id: thumb
        opacity: root.mosaic ? 0 : 1
        visible: !Theme.mephisto && !root.cozySlider
        width: root.flatChrome ? Theme.fit(5) : Theme.u * 9
        height: root.flatChrome ? Theme.fit(10) : Theme.u * 12
        flat: root.flatChrome || root.p5 || Theme.zine
        outline: !root.flatChrome
        anchors.verticalCenter: track.verticalCenter
        x: track.x + root.frac * (track.width - width)
        color: root.flatChrome ? root.fill : mouse.containsMouse || mouse.pressed ? Theme.toneOf(root.settingsSkin, "faceAlt") : Theme.toneOf(root.settingsSkin, "face")
        edgeColor: Theme.relic && (mouse.containsMouse || mouse.pressed) ? Theme.relicGold : Theme.toneOf(root.settingsSkin, "edge")
        Rectangle {
            visible: !root.flatChrome
            anchors.centerIn: parent
            width: Theme.u
            height: Theme.u * 4
            color: Theme.relic ? Theme.relicGold : Theme.mix(Theme.edge, Theme.accent, 0.45)
        }
    }
    // Wallpaper-adaptive base fill behind Classic 16-bit fader cap
    Rectangle {
        visible: root.cozySlider
        width: Math.max(0, thumb.width - 2)
        height: Math.max(0, thumb.height - 2)
        anchors.verticalCenter: track.verticalCenter
        x: thumb.x + 1
        color: mouse.containsMouse || mouse.pressed ? Theme.accent : Theme.face
    }
    // Classic 16-bit Pixelorama fader cap (9x12 native at exact Theme.u integer scale)
    Image {
        visible: root.cozySlider
        width: thumb.width
        height: thumb.height
        anchors.verticalCenter: track.verticalCenter
        x: thumb.x
        source: visible ? Qt.resolvedUrl("../assets/classic/" + (mouse.containsMouse || mouse.pressed ? "slider_thumb_hover.png" : "slider_thumb.png")) : ""
        sourceSize: Qt.size(9, 12)
        smooth: false
        mipmap: false
    }
    Image {
        id: mephistoThumbImg
        visible: Theme.mephisto
        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
        width: Theme.snapPx(20 * ps, Screen.devicePixelRatio)
        height: Theme.snapPx(20 * ps, Screen.devicePixelRatio)
        anchors.verticalCenter: track.verticalCenter
        x: Theme.snapPx(track.x + root.frac * (track.width - width), Screen.devicePixelRatio)
        source: visible ? Qt.resolvedUrl("../assets/mephisto/slider_thumb.png") : ""
        sourceSize: Qt.size(20, 20)
        smooth: false
        mipmap: false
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

pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.desktop.mosaic
import "EqMotion.js" as EqMotion

// The equalizer's panel in the Mosaic look (parts/EqButton): the switch, what plays through it
// and where, the presets, and one card with the curve over its ten faders. The state and the
// commands are services/Eq's.
Column {
    id: root

    property var choices: []            // [{id, label}] the presets
    property real pulseProgress: -1
    signal presetPicked(string id)

    readonly property bool live: Eq.ready && Eq.active
    readonly property color ink: live ? Theme.accent : Theme.textDim
    spacing: Theme.u * 6

    component Label: PxText {
        kind: "tiny"
        color: Theme.textDim
    }

    Item {
        width: parent.width
        height: Math.max(state.implicitHeight, Theme.u * 14)
        Column {
            id: state
            anchors.left: parent.left
            anchors.right: power.left
            anchors.rightMargin: Theme.u * 6
            anchors.verticalCenter: parent.verticalCenter
            PxText {
                text: !Eq.ready ? I18n.t("Эквалайзер не готов", "The equalizer is not ready") : Eq.active ? I18n.t("Включён", "On") : I18n.t("Выключен", "Off")
                font.family: Theme.fontTitle
            }
            PxText {
                width: parent.width
                wrapMode: Text.Wrap
                kind: "tiny"
                readonly property string trouble: Eq.routingError || Eq.error
                color: trouble ? Theme.danger : Theme.textDim
                text: trouble || (Eq.routeActive ? Eq.routedApp + " → " + (Eq.outputChoices.find(o => o.value === Eq.routedOutput)?.label || Eq.routedOutput) : I18n.t("Выберите приложение и выход", "Choose an app and an output"))
            }
        }
        PxToggle {
            id: power
            visible: Eq.ready
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: Eq.active
            Accessible.name: I18n.t("Эквалайзер", "Equalizer")
            onToggled: Eq.send("toggle")
        }
        PxButton {
            visible: !Eq.ready
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            compact: true
            accent: true
            text: I18n.t("Запустить", "Start")
            onClicked: Eq.send("start")
        }
    }

    Row {
        width: parent.width
        spacing: Theme.u * 6
        Column {
            width: (parent.width - parent.spacing) / 2
            spacing: Theme.u * 2
            Label {
                text: I18n.t("Приложение", "App")
            }
            PxCombo {
                width: parent.width
                model: Eq.sourceChoices
                currentValue: Eq.selectedSource
                placeholder: I18n.t("ничего не играет", "nothing is playing")
                onActivated: value => {
                    Eq.selectedSource = value;
                    Eq.routingError = "";
                    if (!Eq.outputExplicit) {
                        const preferred = Eq.defaultOutputFor(value);
                        if (preferred)
                            Eq.selectedOutput = preferred;
                    }
                }
            }
        }
        Column {
            width: (parent.width - parent.spacing) / 2
            spacing: Theme.u * 2
            Label {
                text: Eq.rode ? "RØDE" : I18n.t("Выход", "Output")
            }
            PxCombo {
                width: parent.width
                model: Eq.outputChoices
                currentValue: Eq.selectedOutput
                placeholder: I18n.t("нет выхода", "no output")
                onActivated: value => {
                    Eq.selectedOutput = value;
                    Eq.outputExplicit = true;
                    Eq.routingError = "";
                }
            }
        }
    }

    Row {
        spacing: Theme.u * 3
        PxButton {
            compact: true
            accent: true
            text: I18n.t("Пустить через эквалайзер", "Send through the equalizer")
            enabled: Eq.ready && !!Eq.selectedSource && !!Eq.selectedOutput
            onClicked: Eq.routeCommand("route")
        }
        PxButton {
            compact: true
            text: I18n.t("Напрямую", "Direct")
            enabled: !!Eq.selectedSource && !!Eq.selectedOutput
            onClicked: Eq.routeCommand("direct")
        }
        PxButton {
            visible: Eq.routeActive
            compact: true
            text: I18n.t("Вернуть", "Restore")
            onClicked: Eq.releaseRoute()
        }
    }

    Column {
        visible: Eq.ready
        width: parent.width
        spacing: Theme.u * 2
        Label {
            text: Eq.preset ? I18n.t("Профиль", "Preset") : I18n.t("Профиль: свой", "Preset: custom")
        }
        MosaicCard {
            width: parent.width
            height: Theme.u * 17
            Row {
                anchors.fill: parent
                anchors.margins: Theme.u * 1.5
                Repeater {
                    model: root.choices
                    Rectangle {
                        id: seg
                        required property var modelData
                        readonly property bool on: Eq.preset === modelData.id
                        width: parent.width / Math.max(1, root.choices.length)
                        height: parent.height
                        radius: Theme.radius - 2
                        color: on ? Theme.accent : segHit.containsMouse ? Qt.alpha(Theme.text, 0.1) : "transparent"
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: segText.text
                        Accessible.checked: on
                        Accessible.onPressAction: root.presetPicked(modelData.id)
                        PxText {
                            id: segText
                            anchors.centerIn: parent
                            text: seg.modelData.label.charAt(0) + seg.modelData.label.slice(1).toLowerCase()
                            color: seg.on ? Theme.selectText : Theme.text
                        }
                        MouseArea {
                            id: segHit
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.presetPicked(seg.modelData.id)
                        }
                    }
                }
            }
        }
    }

    MosaicCard {
        id: card
        visible: Eq.ready
        width: parent.width
        height: Theme.u * 136
        opacity: root.live ? 1 : 0.6

        // the curve, its points straight over the faders
        Canvas {
            id: curve
            x: Theme.u * 4
            y: Theme.u * 5
            width: parent.width - x * 2
            height: Theme.u * 46
            function at(i) {
                return width * (i + 0.5) / 10;
            }
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.lineWidth = 1;
                ctx.strokeStyle = Theme.text;
                for (let row = 0; row < 5; row++) {
                    const y = Math.round((height - 1) * row / 4) + 0.5;
                    ctx.globalAlpha = row === 2 ? 0.22 : 0.08;
                    ctx.beginPath();
                    ctx.moveTo(0, y);
                    ctx.lineTo(width, y);
                    ctx.stroke();
                }
                ctx.fillStyle = Theme.accent2;
                ctx.globalAlpha = 0.35;
                const bar = Theme.u * 8;
                for (let i = 0; i < 10; i++) {
                    const h = EqMotion.displayLevel(Eq.spectrumLevels[i] || 0) * height * 0.7;
                    if (h > 0)
                        ctx.fillRect(at(i) - bar / 2, height - h, bar, h);
                }
                const pts = [];
                for (let i = 0; i < 10; i++) {
                    const fader = faders.itemAt(i);
                    pts.push([at(i), height * (0.5 - (fader ? fader.shown : Eq.levels[i] || 0) / 28)]);
                }
                ctx.beginPath();
                ctx.moveTo(pts[0][0], pts[0][1]);
                for (let i = 1; i < 10; i++) {
                    const mid = (pts[i - 1][0] + pts[i][0]) / 2;
                    ctx.bezierCurveTo(mid, pts[i - 1][1], mid, pts[i][1], pts[i][0], pts[i][1]);
                }
                ctx.globalAlpha = 1;
                ctx.lineWidth = Theme.u;
                ctx.strokeStyle = root.ink;
                ctx.stroke();
                ctx.lineTo(pts[9][0], height);
                ctx.lineTo(pts[0][0], height);
                ctx.closePath();
                ctx.globalAlpha = 0.12;
                ctx.fillStyle = root.ink;
                ctx.fill();
                ctx.globalAlpha = 1;
            }
            Connections {
                target: Eq
                function onLevelsChanged() {
                    curve.requestPaint();
                }
                function onSpectrumLevelsChanged() {
                    curve.requestPaint();
                }
            }
            Connections {
                target: root
                function onInkChanged() {
                    curve.requestPaint();
                }
            }
        }

        Row {
            x: curve.x
            y: curve.y + curve.height + Theme.u * 6
            Repeater {
                id: faders
                model: 10
                Item {
                    id: band
                    required property int index
                    width: curve.width / 10
                    height: Theme.u * 74
                    readonly property real gain: Eq.levels[index] || 0
                    property real shown: gain
                    readonly property int freq: Eq.frequencies[index] || 0
                    readonly property real pulse: EqMotion.pulseStrength(root.pulseProgress, index)
                    onGainChanged: if (!drag.pressed)
                        shown = gain
                    onShownChanged: curve.requestPaint()
                    Behavior on shown {
                        enabled: !drag.pressed && !Motion.still
                        NumberAnimation {
                            duration: Motion.ms(360)
                            easing.type: Easing.OutCubic
                        }
                    }
                    function nudge(step) {
                        if (!root.live)
                            return;
                        shown = Math.max(-12, Math.min(12, shown + step));
                        Eq.changeBand(index, shown);
                    }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Slider
                    Accessible.name: freq >= 1000 ? (freq / 1000) + " kHz" : freq + " Hz"
                    Accessible.description: shown.toFixed(1) + " dB"
                    Accessible.focusable: true
                    Accessible.onIncreaseAction: nudge(0.5)
                    Accessible.onDecreaseAction: nudge(-0.5)
                    Keys.onUpPressed: nudge(0.5)
                    Keys.onDownPressed: nudge(-0.5)

                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        kind: "tiny"
                        text: (band.shown > 0.4 ? "+" : "") + Math.round(band.shown)
                    }
                    Rectangle {
                        id: rail
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Theme.u * 14
                        width: Theme.u * 2
                        height: Theme.u * 44
                        radius: width / 2
                        color: Qt.alpha(Theme.text, 0.2)
                        // from the middle to the knob: how far from flat
                        Rectangle {
                            readonly property real mid: parent.height / 2
                            readonly property real to: parent.height * (12 - band.shown) / 24
                            width: parent.width
                            radius: width / 2
                            y: Math.min(mid, to)
                            height: Math.abs(mid - to)
                            color: root.ink
                        }
                    }
                    Rectangle {
                        id: knob
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: rail.y + rail.height * (12 - band.shown) / 24 - height / 2
                        width: Theme.u * 8
                        height: width
                        radius: width / 2
                        color: root.ink
                        scale: 1 + band.pulse * 0.3 + (drag.containsMouse || band.activeFocus ? 0.15 : 0)
                    }
                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        kind: "tiny"
                        color: Theme.textDim
                        text: band.freq >= 1000 ? (band.freq / 1000) + "k" : String(band.freq)
                    }
                    MouseArea {
                        id: drag
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        enabled: root.live
                        cursorShape: Qt.SizeVerCursor
                        function moveTo(at) {
                            const value = Math.max(-12, Math.min(12, Math.round((12 - (at - rail.y) * 24 / rail.height) * 2) / 2));
                            if (value !== band.shown) {
                                band.shown = value;
                                Eq.changeBand(band.index, value);
                            }
                        }
                        onPressed: mouse => moveTo(mouse.y)
                        onPositionChanged: mouse => {
                            if (pressed)
                                moveTo(mouse.y);
                        }
                        onWheel: wheel => band.nudge(wheel.angleDelta.y > 0 ? 0.5 : -0.5)
                    }
                }
            }
        }
    }
}

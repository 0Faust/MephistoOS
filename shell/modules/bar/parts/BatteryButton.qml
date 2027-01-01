pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

// The laptop's battery on the bar as hit points: five hearts (coals while the demon rules,
// Theme.realm), pulsing while it charges, red and blinking low. The percentage takes their place
// while the pointer rests on the key when asked (Settings → Battery); always in the tooltip and the panel. The panel: the charge,
// the time left, the battery's wear, the power profile, the eco mode and the charge limit.
// Shown only where there is a laptop battery (BarItem).
PxButton {
    id: root

    // screen readers (widgets/A11y.js): what this icon is
    Accessible.name: I18n.t("Батарея", "Battery")
    Accessible.description: Power.percent + "%" + (Power.charging ? I18n.t(", заряжается", ", charging") : "") + (root.saver ? I18n.t(", эконом (CPU ограничен)", ", power-saver (CPU throttled)") : "")

    property bool above: true
    readonly property bool hell: Theme.realm === "hell"
    readonly property bool mephistoHearts: Theme.mephisto && !hell && !barInk
    readonly property bool cozyBattery: !mephistoHearts && !hell && !Theme.relic && !barInk && !Theme.zine && !Theme.mosaic
    readonly property bool mosaicBattery: Theme.mosaic && !hell && !barInk
    readonly property bool heartsRow: !mephistoHearts && !cozyBattery && !mosaicBattery
    readonly property bool mephistoAnim: mephistoHearts && Config.appearance.mephistoAnim !== false && !Motion.still
    readonly property real mephistoPs: Theme.artScaleV5(Screen.devicePixelRatio)
    readonly property int mephistoHeartW: Math.round(28 * mephistoPs)
    readonly property int mephistoHeartH: Math.round(26 * mephistoPs)
    readonly property int mephistoRuneW: Math.round(12 * mephistoPs)
    readonly property int mephistoRuneH: Math.round(26 * mephistoPs)
    property int mephistoTick: 0
    property int energyTick: 0
    property bool pulseUp: false
    property bool blinkDim: false
    readonly property bool energyAnim: cozyBattery && (Power.charging || root.low) && !Motion.still
    readonly property bool low: Power.discharging && Power.percent <= Config.power.lowAt
    readonly property bool blink: Power.discharging && Power.percent <= Config.power.veryLowAt && !Motion.calm
    readonly property bool saver: Power.profilesAvailable && Power.profile === "power-saver"

    // a switch's line: the icon in its own column, the name, the switch at the right edge
    component SwitchRow: Item {
        id: sr
        property string icon: ""
        property string label: ""
        property string note: ""
        property bool on: false
        signal flipped(bool checked)
        width: parent ? parent.width : 0
        height: Math.max(srSwitch.implicitHeight, srText.implicitHeight, Theme.u * 13)
        PxIcon {
            x: Math.round((Theme.u * 12 - width) / 2)
            anchors.verticalCenter: parent.verticalCenter
            name: sr.icon
        }
        Column {
            id: srText
            anchors {
                left: parent.left
                leftMargin: Theme.u * 16
                right: srSwitch.left
                rightMargin: Theme.u * 4
                verticalCenter: parent.verticalCenter
            }
            PxText {
                width: parent.width
                wrapMode: Text.Wrap
                text: sr.label
            }
            PxText {
                visible: sr.note !== ""
                width: parent.width
                wrapMode: Text.Wrap
                kind: "tiny"
                dim: true
                text: sr.note
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: srSwitch.flip()
        }
        PxToggle {
            id: srSwitch
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            Accessible.name: sr.label
            checked: sr.on
            onToggled: c => sr.flipped(c)
        }
    }

    compact: true
    flat: !Theme.barKeyFrame
    icon: ""
    text: ""
    checked: pop.visible
    // the key keeps the glyphs' width: the hovered percentage is drawn in the same place, so the bar doesn't shift
    implicitWidth: Math.max(icons.implicitWidth, pct.implicitWidth) + (hpad >= 0 ? hpad : Theme.u * 6)
    onClicked: pop.toggle()
    onMiddleClicked: if (Power.profilesAvailable)
        Power.setProfile(root.saver ? "balanced" : "power-saver")
    onRightClicked: Power.toggleEco()

    Row {
        id: icons
        anchors.centerIn: parent
        spacing: Theme.u * 2
        opacity: pct.visible ? 0 : 1
        // MephistoOS: 5 Thorny Soul-Hearts (22x24 GPU sprite sheet, 8 frames) + animated S-rune charging sigil
        Row {
            id: mephistoRow
            visible: root.mephistoHearts
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0
            Repeater {
                model: 5
                Item {
                    id: mhCell
                    required property int index
                    readonly property real part: Math.max(0, Math.min(1, (Power.percent / 100) * 5 - index))
                    readonly property bool isFull: part >= 0.85
                    readonly property bool isHalf: part > 0.05 && part < 0.85
                    readonly property bool surge: Power.charging && root.mephistoAnim && (root.mephistoTick % 7 === index)
                    readonly property int frameIdx: {
                        if (!isFull && !isHalf)
                            return 5; // empty dead cracked obsidian husk
                        if (root.low)
                            return (root.mephistoAnim && root.mephistoTick % 2 === 1) ? 2 : 6;
                        if (root.saver && isFull)
                            return 7; // alchemical emerald
                        if (isHalf)
                            return surge ? 4 : 3;
                        if (surge)
                            return 2; // charging heartbeat surge
                        if (!Power.charging && root.mephistoAnim && (root.mephistoTick % 4 === 1))
                            return 1; // gentle idle magma breath
                        return 0;
                    }
                    width: root.mephistoHeartW
                    height: root.mephistoHeartH
                    clip: true
                    Image {
                        x: -mhCell.frameIdx * root.mephistoHeartW
                        y: 0
                        width: root.mephistoHeartW * 8
                        height: root.mephistoHeartH
                        source: root.mephistoHearts ? Qt.resolvedUrl("../../../assets/mephisto/battery_hearts_sheet.png") : ""
                        sourceSize: Qt.size(224, 26)
                        fillMode: Image.Stretch
                        smooth: false
                        mipmap: false
                    }
                }
            }
        }
        Item {
            id: mephistoRune
            visible: root.mephistoHearts && (Power.charging || Power.holding)
            anchors.verticalCenter: parent.verticalCenter
            width: root.mephistoRuneW
            height: root.mephistoRuneH
            opacity: Power.holding ? 0.55 : 1.0
            clip: true
            Image {
                x: -(Power.charging && root.mephistoAnim ? (root.mephistoTick % 4) : 0) * root.mephistoRuneW
                y: 0
                width: root.mephistoRuneW * 4
                height: root.mephistoRuneH
                source: mephistoRune.visible ? Qt.resolvedUrl("../../../assets/mephisto/battery_rune_sheet.png") : ""
                sourceSize: Qt.size(48, 26)
                fillMode: Image.Stretch
                smooth: false
                mipmap: false
            }
        }
        // Classic Cozy Option 1: Energy Core Capsule (stepped steel end-caps, glass chamber, 4 glowing cells + charging energy surge)
        Item {
            id: cozyBatt
            visible: root.cozyBattery
            width: Theme.u * 19
            height: Theme.u * 9
            anchors.verticalCenter: parent.verticalCenter
            opacity: root.blink && root.blinkDim ? 0.25 : 1

            // Left outer stepped metallic terminal cap
            Rectangle {
                x: 0
                width: Theme.u
                height: parent.height - Theme.u * 2
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.mix(Theme.hi, Theme.face, 0.35)
                border.width: 1
                border.color: Theme.edge
            }
            // Left inner metallic collar
            Rectangle {
                x: Theme.u
                y: 0
                width: Theme.u * 2
                height: parent.height
                color: Theme.mix(Theme.hi, Theme.face, 0.45)
                border.width: 1
                border.color: Theme.edge
                Rectangle {
                    x: 1
                    y: 1
                    width: parent.width - 2
                    height: 1
                    color: "#ffffff"
                    opacity: 0.45
                }
            }
            // Center recessed glass chamber + 4 glowing energy cells
            Rectangle {
                x: Theme.u * 3 - 1
                y: 1
                width: parent.width - Theme.u * 6 + 2
                height: parent.height - 2
                color: Theme.sunken
                border.width: 1
                border.color: Theme.edge

                Row {
                    spacing: 1
                    anchors {
                        fill: parent
                        margins: Theme.u
                    }
                    Repeater {
                        model: 4
                        Rectangle {
                            id: eCell
                            required property int index
                            readonly property real cellFill: Math.max(0, Math.min(1, (Power.percent / 100) * 4 - index))
                            readonly property bool lit: cellFill > 0.12
                            readonly property bool surge: Power.charging && root.energyAnim && (root.energyTick % 6 === index)
                            readonly property bool warnPulse: root.low && root.energyAnim && (root.energyTick % 2 === 0)
                            width: parent ? Math.max(1, (parent.width - 3) / 4) : 0
                            height: parent ? parent.height : 0
                            color: surge ? "#ffffff" : !lit ? Theme.mix(Theme.sunken, Theme.face, 0.24) : root.low ? (warnPulse ? Qt.lighter(Theme.danger, 1.25) : Theme.danger) : Theme.mix(Theme.accent, "#ffffff", (index / 3) * 0.20)
                            Rectangle {
                                visible: eCell.lit || eCell.surge
                                width: parent.width
                                height: 1
                                color: "#ffffff"
                                opacity: eCell.surge ? 0.9 : 0.48
                            }
                        }
                    }
                }
                // Subtle glass specular top reflection across the chamber
                Rectangle {
                    x: 1
                    y: 1
                    width: parent.width - 2
                    height: 1
                    color: "#ffffff"
                    opacity: 0.22
                }
                // Centered electric charging bolt overlay when charging
                PxIcon {
                    visible: Power.charging
                    anchors.centerIn: parent
                    name: "bolt"
                    pixel: Math.max(1, Math.floor(Theme.u * 0.5))
                    ink: Theme.edge
                    fill: "#ffffff"
                    fill3: Theme.accent2
                    opacity: root.energyAnim && (root.energyTick % 6 < 4) ? 1.0 : 0.72
                }
            }
            // Right inner metallic collar
            Rectangle {
                x: parent.width - Theme.u * 3
                y: 0
                width: Theme.u * 2
                height: parent.height
                color: Theme.mix(Theme.hi, Theme.face, 0.45)
                border.width: 1
                border.color: Theme.edge
                Rectangle {
                    x: 1
                    y: 1
                    width: parent.width - 2
                    height: 1
                    color: "#ffffff"
                    opacity: 0.45
                }
            }
            // Right outer stepped metallic terminal cap
            Rectangle {
                x: parent.width - Theme.u
                width: Theme.u
                height: parent.height - Theme.u * 2
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.mix(Theme.hi, Theme.face, 0.35)
                border.width: 1
                border.color: Theme.edge
            }
        }
        // Mosaic: an ordinary battery, filled as far as it is charged; a bolt over it on the mains
        Item {
            visible: root.mosaicBattery
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.u * 14
            height: Theme.u * 7
            opacity: root.blink && root.blinkDim ? 0.35 : 1
            Rectangle {
                id: shellBox
                width: parent.width - Theme.u - 1
                height: parent.height
                radius: 4
                color: "transparent"
                border.width: 1.5
                border.color: Theme.text
                Rectangle {
                    x: 3
                    y: 3
                    width: Math.max(2, Math.round((parent.width - 6) * Math.max(0, Math.min(1, Power.percent / 100))))
                    height: parent.height - 6
                    radius: 1.5
                    color: root.low ? Theme.danger : Power.charging || Power.holding ? Theme.ok : root.saver ? Theme.accent3 : Theme.text
                }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.u
                height: Theme.u * 3
                radius: 1
                color: Theme.text
            }
            // on the mains: a solid bolt with an edge of the bar's colour, so it reads on any charge
            Image {
                visible: Power.charging || Power.holding
                anchors.centerIn: shellBox
                width: Theme.u * 9
                height: width
                sourceSize: Qt.size(width * 2, height * 2)
                mipmap: true
                source: !root.mosaicBattery ? "" : "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M14 1 4.5 13.5H11L9.5 23 19.5 10H13Z" stroke="' + Theme.hex(Theme.face) + '" stroke-width="5" stroke-linejoin="round"/><path d="M14 1 4.5 13.5H11L9.5 23 19.5 10H13Z" fill="' + Theme.hex(Theme.text) + '"/></svg>')
            }
        }
        PxHearts {
            id: hearts
            visible: root.heartsRow
            anchors.verticalCenter: parent.verticalCenter
            count: 5
            pixel: Math.max(1, Theme.u - 1)
            value: Power.percent / 100
            icon: root.hell ? "coal" : "star"
            fill: root.low ? Theme.danger : root.hell ? Theme.hellAccent : root.barInk ? Theme.hellBarIcon : Theme.accent
            opacity: root.blink && root.blinkDim ? 0.25 : 1
            scale: root.pulseUp ? 1.08 : 1
        }
        PxIcon {
            id: bolt
            visible: root.heartsRow && (Power.charging || Power.holding)
            anchors.verticalCenter: parent.verticalCenter
            name: "bolt"
            pixel: Math.max(1, Theme.u - 1)
            fill3: root.barInk ? Theme.hellAccent : Theme.accent3
            opacity: Power.holding ? 0.5 : 1
        }
        PxIcon {
            id: saverIco
            visible: !root.mephistoHearts && !root.mosaicBattery && root.saver
            anchors.verticalCenter: parent.verticalCenter
            name: "leaf"
            pixel: Math.max(1, Theme.u - 1)
            fill3: root.barInk ? Theme.hellAccent : Theme.accent2
        }
    }
    PxText {
        id: pct
        visible: Config.power.barPercent && root.hovered
        anchors.centerIn: parent
        text: Power.percent + "%"
        kind: "tiny"
        color: root.low ? Theme.danger : root.barInk ? Theme.hellText : Theme.text
    }
    // MephistoOS thorny-heart animation driver (pauses when locked/idle, calmer charging cadence)
    Timer {
        interval: Power.charging ? 260 : (root.low ? 360 : 1200)
        repeat: true
        running: root.mephistoAnim && root.visible && !Shell.locked && !Idle.active
        onTriggered: root.mephistoTick = (root.mephistoTick + 1) % 28
    }
    // Cozy Energy Core Capsule animation driver: small discrete steps, pauses when locked/idle
    Timer {
        interval: Power.charging ? 550 : 700
        repeat: true
        running: root.energyAnim && root.visible && !Shell.locked && !Idle.active
        onTriggered: root.energyTick = (root.energyTick + 1) % 24
    }
    // the hearts pulse in steps while charging and blink in steps when very low;
    // calm motion has neither, and Mephisto's hearts have their own timer above
    Timer {
        interval: 450
        repeat: true
        running: root.heartsRow && Power.charging && !Motion.calm && root.visible && !Shell.locked && !Idle.active
        onRunningChanged: if (!running)
            root.pulseUp = false
        onTriggered: root.pulseUp = !root.pulseUp
    }
    Timer {
        interval: 850
        repeat: true
        running: !root.mephistoHearts && root.blink && root.visible
        onRunningChanged: if (!running)
            root.blinkDim = false
        onTriggered: root.blinkDim = !root.blinkDim
    }

    // built when the pointer comes to the button, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: "battery"
        anchorItem: root
        warm: root.hovered
        BarPopup {
            id: panel
            panelId: "battery"
            anchorItem: root
            above: root.above
            title: I18n.exe(I18n.t("батарея", "battery"))
            icon: "battery"
            contentWidth: Theme.u * (root.mephistoHearts ? 166 : 158)
            contentHeight: root.mosaicBattery ? (mosaicView.item ? mosaicView.item.implicitHeight : 0) : col.implicitHeight
            Loader {
                id: mosaicView
                active: root.mosaicBattery
                width: parent.width
                sourceComponent: MosaicBattery {
                    low: root.low
                    onSettingsAsked: {
                        panel.visible = false;
                        Shell.openSettings("battery");
                    }
                }
            }
            Column {
                id: col
                visible: !root.mosaicBattery
                width: parent.width
                spacing: Theme.u * 4

                // the charge: the theme's own gauge, the number and what it means
                PxBox {
                    width: parent.width
                    height: heroCol.implicitHeight + Theme.u * 12
                    sunken: Theme.plates !== ""
                    flat: Theme.plates === ""
                    color: Theme.well
                    Column {
                        id: heroCol
                        spacing: Theme.u * 3
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: Theme.u * 3
                            rightMargin: Theme.u * 3
                        }
                        // Large 8-cell animated Energy Core Capsule centered
                        Item {
                            visible: root.cozyBattery && !Theme.serp
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Theme.u * 96
                            height: Theme.u * 18
                            Rectangle {
                                x: 0
                                width: Theme.u * 2
                                height: parent.height - Theme.u * 6
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.mix(Theme.hi, Theme.face, 0.35)
                                border.width: 1
                                border.color: Theme.edge
                            }
                            Rectangle {
                                x: Theme.u * 2
                                y: 0
                                width: Theme.u * 3
                                height: parent.height
                                color: Theme.mix(Theme.hi, Theme.face, 0.45)
                                border.width: 1
                                border.color: Theme.edge
                                Rectangle {
                                    x: 1
                                    y: 1
                                    width: parent.width - 2
                                    height: 2
                                    color: "#ffffff"
                                    opacity: 0.4
                                }
                            }
                            Rectangle {
                                x: Theme.u * 5 - 1
                                y: Theme.u
                                width: parent.width - Theme.u * 10 + 2
                                height: parent.height - Theme.u * 2
                                color: Theme.sunken
                                border.width: 1
                                border.color: Theme.edge
                                Row {
                                    spacing: 2
                                    anchors {
                                        fill: parent
                                        margins: Theme.u
                                    }
                                    Repeater {
                                        model: 8
                                        Rectangle {
                                            id: heroCell
                                            required property int index
                                            readonly property bool lit: index < Math.round((Power.percent / 100) * 8)
                                            readonly property bool surge: Power.charging && root.energyAnim && (root.energyTick % 10 === index)
                                            width: parent ? Math.max(2, (parent.width - 14) / 8) : 0
                                            height: parent ? parent.height : 0
                                            color: surge ? "#ffffff" : !lit ? Theme.mix(Theme.sunken, Theme.face, 0.22) : root.low ? Theme.danger : Theme.mix(Theme.accent, "#ffffff", (index / 7) * 0.20)
                                            Rectangle {
                                                visible: heroCell.lit || heroCell.surge
                                                width: parent.width
                                                height: 2
                                                color: "#ffffff"
                                                opacity: heroCell.surge ? 0.9 : 0.42
                                            }
                                        }
                                    }
                                }
                                PxIcon {
                                    visible: Power.charging
                                    anchors.centerIn: parent
                                    name: "bolt"
                                    pixel: Theme.u
                                    ink: Theme.edge
                                    fill: "#ffffff"
                                    fill3: Theme.accent2
                                }
                            }
                            Rectangle {
                                x: parent.width - Theme.u * 5
                                y: 0
                                width: Theme.u * 3
                                height: parent.height
                                color: Theme.mix(Theme.hi, Theme.face, 0.45)
                                border.width: 1
                                border.color: Theme.edge
                                Rectangle {
                                    x: 1
                                    y: 1
                                    width: parent.width - 2
                                    height: 2
                                    color: "#ffffff"
                                    opacity: 0.4
                                }
                            }
                            Rectangle {
                                x: parent.width - Theme.u * 2
                                width: Theme.u * 2
                                height: parent.height - Theme.u * 6
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.mix(Theme.hi, Theme.face, 0.35)
                                border.width: 1
                                border.color: Theme.edge
                            }
                        }
                        // Serpantinum: a vial of light
                        GlassPlate {
                            id: vial
                            visible: root.cozyBattery && Theme.serp
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - Theme.u * 8
                            height: 30
                            radius: 15
                            sunken: true
                            fill: Qt.alpha(Theme.text, 0.1)
                            rim: Qt.alpha(Theme.text, 0.2)
                            Rectangle {
                                x: 3
                                y: 3
                                width: Math.max(height, (parent.width - 6) * Power.percent / 100)
                                height: parent.height - 6
                                radius: height / 2
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop {
                                        position: 0
                                        color: root.low ? Theme.danger : Theme.accent
                                    }
                                    GradientStop {
                                        position: 1
                                        color: root.low ? Theme.danger : Theme.accent2
                                    }
                                }
                                Rectangle {
                                    x: height
                                    y: 3
                                    width: parent.width - height * 2
                                    height: 5
                                    radius: 2.5
                                    visible: width > 0
                                    color: Qt.rgba(1, 1, 1, 0.35)
                                }
                            }
                            PxIcon {
                                visible: Power.charging
                                anchors.centerIn: parent
                                name: "bolt"
                                ink: Theme.selectText
                                fill: Theme.selectText
                                fill3: Theme.selectText
                            }
                        }
                        // MephistoOS: ten thorny hearts at their own size, one picture pixel to a screen pixel
                        Row {
                            visible: root.mephistoHearts
                            anchors.horizontalCenter: parent.horizontalCenter
                            Repeater {
                                model: root.mephistoHearts ? 10 : 0
                                Item {
                                    id: popHeart
                                    required property int index
                                    readonly property real part: Math.max(0, Math.min(1, Power.percent / 10 - index))
                                    readonly property bool isFull: part >= 0.85
                                    readonly property bool isHalf: part > 0.05 && part < 0.85
                                    readonly property bool surge: Power.charging && root.mephistoAnim && (root.mephistoTick % 12 === index)
                                    readonly property int frameIdx: {
                                        if (!isFull && !isHalf)
                                            return 5;
                                        if (root.low)
                                            return (root.mephistoAnim && root.mephistoTick % 2 === 1) ? 2 : 6;
                                        if (root.saver && isFull)
                                            return 7;
                                        if (isHalf)
                                            return surge ? 4 : 3;
                                        if (surge)
                                            return 2;
                                        if (!Power.charging && root.mephistoAnim && (root.mephistoTick % 4 === 1))
                                            return 1;
                                        return 0;
                                    }
                                    width: 28
                                    height: 26
                                    clip: true
                                    Image {
                                        x: -popHeart.frameIdx * popHeart.width
                                        width: popHeart.width * 8
                                        height: popHeart.height
                                        source: Qt.resolvedUrl("../../../assets/mephisto/battery_hearts_sheet.png")
                                        sourceSize: Qt.size(224, 26)
                                        fillMode: Image.Stretch
                                        smooth: false
                                    }
                                }
                            }
                        }
                        PxHearts {
                            visible: root.heartsRow
                            anchors.horizontalCenter: parent.horizontalCenter
                            count: 10
                            pixel: Theme.u
                            value: Power.percent / 100
                            icon: root.hell ? "coal" : Theme.relic ? "star" : "heart"
                            fill: root.low ? Theme.danger : root.hell ? Theme.hellAccent : Theme.accent
                        }
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Power.percent + "%"
                            kind: "big"
                            // the gothic faces have no percent sign: the figure in the text's face, whole
                            font.family: Theme.plates ? Theme.fontBody : Theme.fontTitle
                            font.pixelSize: Theme.plates ? Theme.fontPx(32, Theme.fontBody) : Theme.sizeBig
                            font.bold: !Theme.plates
                            color: root.low ? Theme.danger : Theme.text
                        }
                        PxText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: Power.statusText
                        }
                        PxText {
                            visible: text !== ""
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            kind: "tiny"
                            dim: true
                            text: [Power.health > 0 ? I18n.t("ёмкость " + Power.health + " %", "health " + Power.health + "%") : "", Power.cycles > 0 ? I18n.t(Power.cycles + " циклов", Power.cycles + " cycles") : "", Power.watts > 0.5 ? Power.watts.toFixed(1) + I18n.t(" Вт", " W") : ""].filter(s => s).join(" · ")
                        }
                    }
                }
                // what can be set: one grid, icon | name | switch
                PxBox {
                    width: parent.width
                    height: ctrlCol.implicitHeight + Theme.u * 12
                    sunken: Theme.plates !== ""
                    flat: Theme.plates === ""
                    color: Theme.well
                    Column {
                        id: ctrlCol
                        spacing: Theme.u * 3
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: Theme.u * 3
                            rightMargin: Theme.u * 3
                        }
                        PxText {
                            visible: Power.profilesAvailable
                            kind: "tiny"
                            color: Theme.textDim
                            font.bold: true
                            text: I18n.t("РЕЖИМ ПИТАНИЯ", "POWER PROFILE")
                        }
                        // Sheet 2: 3 equal full-width stepped power profile buttons (Эко | Баланс | Макс)
                        Row {
                            visible: Power.profilesAvailable
                            width: parent.width
                            spacing: Theme.u * 2
                            Repeater {
                                model: 3
                                PxButton {
                                    required property int index
                                    readonly property string pVal: index === 0 ? "power-saver" : index === 1 ? "balanced" : "performance"
                                    readonly property string pLbl: index === 0 ? I18n.t("Эко", "Eco") : index === 1 ? I18n.t("Баланс", "Balanced") : I18n.t("Макс", "Max")
                                    width: Math.floor((parent.width - parent.spacing * 2) / 3)
                                    compact: true
                                    checked: Power.profile === pVal
                                    text: pLbl
                                    onClicked: Power.setProfile(pVal)
                                }
                            }
                        }
                        Row {
                            visible: root.saver
                            width: parent.width
                            spacing: Theme.u * 3
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - quickBal.implicitWidth - Theme.u * 3
                                wrapMode: Text.Wrap
                                kind: "tiny"
                                color: Theme.danger
                                text: I18n.t("Эконом-режим ограничивает частоту CPU", "Power-saver throttles CPU frequency")
                            }
                            PxButton {
                                id: quickBal
                                anchors.verticalCenter: parent.verticalCenter
                                compact: true
                                accent: true
                                text: I18n.t("Баланс", "Balanced")
                                onClicked: Power.setProfile("balanced")
                            }
                        }
                        SwitchRow {
                            icon: "leaf"
                            label: I18n.t("Режим экономии", "Eco mode")
                            note: Power.eco && Config.power.eco === "auto" ? Power.ecoWhy : ""
                            on: Power.eco
                            onFlipped: Power.toggleEco()
                        }
                        SwitchRow {
                            visible: Power.profilesAvailable
                            icon: "plug"
                            label: I18n.t("Баланс от сети", "Balanced on AC")
                            on: Config.power.acBalanced
                            onFlipped: c => Config.power.acBalanced = c
                        }
                        SwitchRow {
                            visible: Laptop.limitSupported
                            icon: "bolt"
                            label: I18n.t("Заряжать до 80 %", "Charge to 80%")
                            on: Config.power.chargeLimit < 100
                            onFlipped: c => Config.power.chargeLimit = c ? 80 : 100
                        }
                        PxText {
                            visible: Laptop.limitStatus !== ""
                            width: parent.width
                            wrapMode: Text.Wrap
                            kind: "tiny"
                            color: Theme.danger
                            text: Laptop.limitStatus === "nohelper" ? I18n.t("нужен помощник лимита: Настройки → Батарея", "the limit's helper is missing: Settings → Battery") : Laptop.limitStatus
                        }
                    }
                }
                PxButton {
                    width: parent.width
                    compact: true
                    icon: "gear"
                    text: I18n.t("Настройки батареи", "Battery settings")
                    onClicked: {
                        panel.visible = false;
                        Shell.openSettings("battery");
                    }
                }
            }
        }
    }
}

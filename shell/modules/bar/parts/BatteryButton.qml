pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

// The laptop's battery on the bar as hit points: five hearts (coals while the demon rules,
// Theme.realm), pulsing while it charges, red and blinking low. The percentage next to them
// when asked (Settings → Battery), always in the tooltip and the panel. The panel: the charge,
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
    readonly property bool cozyBattery: !mephistoHearts && !hell && !Theme.relic && !barInk && !Theme.zine
    readonly property bool mephistoAnim: mephistoHearts && Config.appearance.mephistoAnim !== false && !Motion.still
    readonly property real mephistoPs: Theme.artScaleV5(Screen.devicePixelRatio)
    readonly property int mephistoHeartW: Math.round(28 * mephistoPs)
    readonly property int mephistoHeartH: Math.round(26 * mephistoPs)
    readonly property int mephistoRuneW: Math.round(12 * mephistoPs)
    readonly property int mephistoRuneH: Math.round(26 * mephistoPs)
    property int mephistoTick: 0
    readonly property bool low: Power.discharging && Power.percent <= Config.power.lowAt
    readonly property bool blink: Power.discharging && Power.percent <= Config.power.veryLowAt && !Motion.calm
    readonly property bool saver: Power.profilesAvailable && Power.profile === "power-saver"

    compact: true
    flat: true
    icon: ""
    text: ""
    checked: pop.visible
    implicitWidth: (mephistoHearts ? mephistoRow.width : cozyBattery ? cozyBatt.width : hearts.width) + (pct.visible ? pct.implicitWidth + Theme.u * 2 : 0) + (!mephistoHearts && bolt.visible ? bolt.width + Theme.u * 2 : 0) + (mephistoHearts && mephistoRune.visible ? mephistoRune.width + Theme.u : 0) + (!mephistoHearts && saverIco.visible ? saverIco.width + Theme.u * 2 : 0) + (hpad >= 0 ? hpad : Theme.u * 6)
    onClicked: pop.toggle()
    onMiddleClicked: if (Power.profilesAvailable)
        Power.setProfile(root.saver ? "balanced" : "power-saver")
    onRightClicked: Power.toggleEco()

    Row {
        anchors.centerIn: parent
        spacing: Theme.u * 2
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
        // Classic Cozy: sleek 5-cell pixel battery icon (wallpaper-adaptive, zero hearts)
        Item {
            id: cozyBatt
            visible: root.cozyBattery
            width: Theme.u * 15
            height: Theme.u * 8
            anchors.verticalCenter: parent.verticalCenter
            opacity: root.blink ? blinker.value : 1
            // Outer pixel battery shell
            Rectangle {
                x: 0
                y: 0
                width: parent.width - Theme.u
                height: parent.height
                color: Theme.sunken
                border.width: Math.max(1, Theme.u / 2)
                border.color: root.low ? Theme.danger : Theme.mix(Theme.text, Theme.accent, 0.35)
                Row {
                    spacing: 1
                    anchors {
                        fill: parent
                        margins: Theme.u
                    }
                    Repeater {
                        model: 5
                        Rectangle {
                            required property int index
                            readonly property bool lit: index < Math.round((Power.percent / 100) * 5)
                            width: parent ? Math.max(1, (parent.width - 4) / 5) : 0
                            height: parent ? parent.height : 0
                            color: !lit ? Theme.mix(Theme.sunken, Theme.face, 0.25) : root.low ? Theme.danger : Theme.mix(Theme.accent, Theme.accent2, index / 4)
                        }
                    }
                }
            }
            // Battery positive terminal nub
            Rectangle {
                x: parent.width - Theme.u
                width: Theme.u
                height: Theme.u * 4
                anchors.verticalCenter: parent.verticalCenter
                color: root.low ? Theme.danger : Theme.mix(Theme.text, Theme.accent, 0.35)
            }
        }
        PxHearts {
            id: hearts
            visible: !root.mephistoHearts && !root.cozyBattery
            anchors.verticalCenter: parent.verticalCenter
            count: 5
            pixel: Math.max(1, Theme.u - 1)
            value: Power.percent / 100
            icon: root.hell ? "coal" : "heart"
            fill: root.low ? Theme.danger : root.hell ? Theme.hellAccent : root.barInk ? Theme.hellBarIcon : Theme.accent
            opacity: root.blink ? blinker.value : 1
            scale: Power.charging && !Motion.still ? pulse.value : 1
        }
        PxIcon {
            id: bolt
            visible: !root.mephistoHearts && (Power.charging || Power.holding)
            anchors.verticalCenter: parent.verticalCenter
            name: "bolt"
            pixel: Math.max(1, Theme.u - 1)
            fill3: root.barInk ? Theme.hellAccent : Theme.accent3
            opacity: Power.holding ? 0.5 : 1
        }
        PxIcon {
            id: saverIco
            visible: !root.mephistoHearts && root.saver
            anchors.verticalCenter: parent.verticalCenter
            name: "leaf"
            pixel: Math.max(1, Theme.u - 1)
            fill3: root.barInk ? Theme.hellAccent : Theme.accent2
        }
        PxText {
            id: pct
            visible: Config.power.barPercent
            anchors.verticalCenter: parent.verticalCenter
            text: Power.percent + "%"
            kind: "body"
            color: root.low ? Theme.danger : root.barInk ? Theme.hellText : Theme.text
        }
    }
    // MephistoOS thorny-heart animation driver (fast magma surge while charging, calm slow breath at rest, 0% when off)
    Timer {
        interval: Power.charging ? 150 : (root.low ? 320 : 1100)
        repeat: true
        running: root.mephistoAnim && root.visible
        onTriggered: root.mephistoTick = (root.mephistoTick + 1) % 28
    }
    // the hearts beat while charging, blink when it is very low (calm motion: neither)
    QtObject {
        id: pulse
        property real value: 1
    }
    SequentialAnimation {
        running: !root.mephistoHearts && Power.charging && !Motion.still && root.visible
        loops: Animation.Infinite
        onRunningChanged: if (!running)
            pulse.value = 1
        NumberAnimation {
            target: pulse
            property: "value"
            to: 1.12
            duration: 260
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: pulse
            property: "value"
            to: 1
            duration: 420
            easing.type: Easing.InQuad
        }
        PauseAnimation {
            duration: 1300
        }
    }
    QtObject {
        id: blinker
        property real value: 1
    }
    SequentialAnimation {
        running: root.blink && root.visible
        loops: Animation.Infinite
        onRunningChanged: if (!running)
            blinker.value = 1
        NumberAnimation {
            target: blinker
            property: "value"
            to: 0.25
            duration: 500
        }
        NumberAnimation {
            target: blinker
            property: "value"
            to: 1
            duration: 500
        }
        PauseAnimation {
            duration: 700
        }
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
            title: I18n.t("Батарея", "Battery")
            icon: "battery"
            contentWidth: Theme.u * 150
            contentHeight: col.implicitHeight
            Column {
                id: col
                width: parent.width
                spacing: Theme.u * 4
                Row {
                    spacing: Theme.u * 3
                    Row {
                        visible: root.mephistoHearts
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Repeater {
                            model: 10
                            Item {
                                id: popHeart
                                required property int index
                                readonly property int cellW: Math.round(23 * root.mephistoPs)
                                readonly property int cellH: Math.round(21 * root.mephistoPs)
                                readonly property real part: Math.max(0, Math.min(1, (Power.percent / 100) * 10 - index))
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
                                width: cellW
                                height: cellH
                                clip: true
                                Image {
                                    x: -popHeart.frameIdx * popHeart.cellW
                                    y: 0
                                    width: popHeart.cellW * 8
                                    height: popHeart.cellH
                                    source: root.mephistoHearts ? Qt.resolvedUrl("../../../assets/mephisto/battery_hearts_sheet.png") : ""
                                    sourceSize: Qt.size(224, 26)
                                    fillMode: Image.Stretch
                                    smooth: false
                                    mipmap: false
                                }
                            }
                        }
                    }
                    // Classic Cozy: crisp 10-segment pixel battery meter in popup (no hearts)
                    Rectangle {
                        visible: root.cozyBattery
                        width: Theme.u * 72
                        height: Theme.u * 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.edge
                        border.width: 1
                        border.color: Theme.edge
                        Row {
                            spacing: 1
                            anchors {
                                fill: parent
                                margins: 1
                            }
                            Repeater {
                                model: 10
                                Rectangle {
                                    required property int index
                                    readonly property bool lit: index < Math.round((Power.percent / 100) * 10)
                                    width: parent ? (parent.width - 9) / 10 : 0
                                    height: parent ? parent.height : 0
                                    color: !lit ? Theme.mix(Theme.sunken, Theme.face, 0.22) : root.low ? Theme.danger : Theme.mix(Theme.accent, Theme.accent2, index / 9)
                                    Rectangle {
                                        visible: parent.lit
                                        width: parent.width
                                        height: 1
                                        color: "#ffffff"
                                        opacity: 0.35
                                    }
                                }
                            }
                        }
                    }
                    PxHearts {
                        visible: !root.mephistoHearts && !root.cozyBattery
                        anchors.verticalCenter: parent.verticalCenter
                        count: 10
                        pixel: Theme.u
                        value: Power.percent / 100
                        icon: root.hell ? "coal" : "heart"
                        fill: root.low ? Theme.danger : root.hell ? Theme.hellAccent : Theme.accent
                    }
                    PxText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Power.percent + " %"
                        kind: "title"
                    }
                }
                PxText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Power.statusText
                }
                PxText {
                    visible: Power.health > 0 || Power.cycles > 0
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    dim: true
                    text: [Power.health > 0 ? I18n.t("ёмкость " + Power.health + " % от новой", "capacity " + Power.health + "% of new") : "", Power.cycles > 0 ? I18n.t(Power.cycles + " циклов", Power.cycles + " cycles") : "", Power.watts > 0.5 ? Power.watts.toFixed(1) + I18n.t(" Вт", " W") : ""].filter(s => s).join(" · ")
                }
                PxSegmented {
                    visible: Power.profilesAvailable
                    width: parent.width
                    model: [
                        {
                            "label": I18n.t("Эконом", "Saver"),
                            "value": "power-saver"
                        },
                        {
                            "label": I18n.t("Баланс", "Balanced"),
                            "value": "balanced"
                        },
                        {
                            "label": I18n.t("Макс", "Max"),
                            "value": "performance"
                        }
                    ]
                    currentValue: Power.profile
                    onActivated: v => Power.setProfile(v)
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
                Row {
                    spacing: Theme.u * 3
                    PxIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "leaf"
                    }
                    PxToggle {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.t("Режим экономии", "Eco mode") + (Power.eco && Config.power.eco === "auto" ? " · " + Power.ecoWhy : "")
                        checked: Power.eco
                        onToggled: Power.toggleEco()
                    }
                }
                PxToggle {
                    visible: Power.profilesAvailable
                    text: I18n.t("Баланс от сети", "Balanced on AC")
                    checked: Config.power.acBalanced
                    onToggled: c => Config.power.acBalanced = c
                }
                Row {
                    visible: Laptop.limitSupported
                    spacing: Theme.u * 3
                    PxIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "bolt"
                        pixel: Theme.u * 2
                    }
                    PxToggle {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.t("Заряжать до 80 %", "Charge to 80%")
                        checked: Config.power.chargeLimit < 100
                        onToggled: c => Config.power.chargeLimit = c ? 80 : 100
                    }
                }
                PxText {
                    visible: Laptop.limitStatus !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    color: Theme.danger
                    text: Laptop.limitStatus === "nohelper" ? I18n.t("нужен помощник лимита: Настройки → Батарея", "the limit's helper is missing: Settings → Battery") : Laptop.limitStatus
                }
                PxButton {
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

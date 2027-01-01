pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

// The laptop's battery on the bar as hit points: a tube of light, blood or lava (SkinVial; Mephisto
// has five hearts, hell its coals), running while it charges, red and blinking low. The percentage takes their place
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
    readonly property bool vialBattery: !mephistoHearts && Theme.plates !== "" && !hell && !barInk
    // the panel shows the same tube, big
    readonly property bool heroBattery: Theme.plates !== "" && !hell && !barInk
    readonly property bool mosaicBattery: Theme.mosaic && !hell && !barInk
    readonly property bool heartsRow: !mephistoHearts && !vialBattery && !mosaicBattery
    readonly property bool mephistoAnim: mephistoHearts && Config.appearance.mephistoAnim !== false && !Motion.still
    readonly property real mephistoPs: Theme.artScaleV5(Screen.devicePixelRatio)
    readonly property int mephistoHeartW: Math.round(28 * mephistoPs)
    readonly property int mephistoHeartH: Math.round(26 * mephistoPs)
    readonly property int mephistoRuneW: Math.round(12 * mephistoPs)
    readonly property int mephistoRuneH: Math.round(26 * mephistoPs)
    property int mephistoTick: 0
    property bool pulseUp: false
    property bool blinkDim: false
    readonly property bool low: Power.discharging && Power.percent <= Config.power.lowAt
    readonly property bool blink: Power.discharging && Power.percent <= Config.power.veryLowAt && !Motion.calm
    readonly property bool saver: Power.profilesAvailable && Power.profile === "power-saver"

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
        SkinVial {
            visible: root.vialBattery
            anchors.verticalCenter: parent.verticalCenter
            value: Power.percent / 100
            flowing: Power.charging
            opacity: root.blink && root.blinkDim ? 0.35 : 1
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
            visible: (root.heartsRow || root.vialBattery) && (Power.charging || Power.holding)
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
            contentWidth: Theme.u * 158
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

                // the charge: the tube, the percent, how it stands
                PxBox {
                    id: batHeroCard
                    visible: root.heroBattery
                    width: parent.width
                    height: heroCol.implicitHeight + Theme.u * 8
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
                            leftMargin: Theme.u * 4
                            rightMargin: Theme.u * 4
                        }
                        SkinVial {
                            k: Theme.plateScale * 2
                            width: parent.width - Theme.u * 8
                            value: Power.percent / 100
                            flowing: Power.charging
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Power.percent + "%"
                            kind: "big"
                            font.bold: true
                            color: root.low ? Theme.danger : Theme.text
                        }
                        PxText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            kind: "tiny"
                            dim: true
                            text: Power.statusText
                        }
                        PxText {
                            visible: Power.health > 0 || Power.cycles > 0
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            kind: "tiny"
                            dim: true
                            text: [Power.health > 0 ? I18n.t("ёмкость " + Power.health + "%", "health " + Power.health + "%") : "", Power.cycles > 0 ? I18n.t(Power.cycles + " циклов", Power.cycles + " cycles") : "", Power.watts > 0.5 ? Power.watts.toFixed(1) + I18n.t(" Вт", " W") : ""].filter(s => s).join(" · ")
                        }
                    }
                }

                // the flat looks
                Row {
                    visible: !root.heroBattery
                    spacing: Theme.u * 3
                    PxHearts {
                        anchors.verticalCenter: parent.verticalCenter
                        count: 10
                        pixel: Theme.u
                        value: Power.percent / 100
                        icon: root.hell ? "coal" : "star"
                        fill: root.low ? Theme.danger : root.hell ? Theme.hellAccent : Theme.accent
                    }
                    PxText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Power.percent + " %"
                        kind: "title"
                    }
                }
                PxText {
                    visible: !root.heroBattery
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Power.statusText
                }
                PxText {
                    visible: !root.heroBattery && (Power.health > 0 || Power.cycles > 0)
                    width: parent.width
                    wrapMode: Text.Wrap
                    kind: "tiny"
                    dim: true
                    text: [Power.health > 0 ? I18n.t("ёмкость " + Power.health + " % от новой", "capacity " + Power.health + "% of new") : "", Power.cycles > 0 ? I18n.t(Power.cycles + " циклов", Power.cycles + " cycles") : "", Power.watts > 0.5 ? Power.watts.toFixed(1) + I18n.t(" Вт", " W") : ""].filter(s => s).join(" · ")
                }
                // Sheet 2 Bottom Sunken Controls Card
                PxBox {
                    id: batCtrlCard
                    width: parent.width
                    height: ctrlCol.implicitHeight + Theme.u * 6
                    sunken: Theme.plates !== ""
                    flat: Theme.plates === ""
                    color: Theme.well
                    Column {
                        id: ctrlCol
                        spacing: Theme.u * 3
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: Theme.u * 3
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

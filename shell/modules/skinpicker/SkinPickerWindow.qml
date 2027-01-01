pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Quick skin switcher overlay (Mod+Ctrl+T, `angelos skinpicker`): switch between
// Relic and Classic with arrow keys + Enter or a single click, without opening Settings.
Scope {
    // kept a while after it closes: a quick reopen has nothing to build
    Linger {
        id: keep
        when: Shell.skinPickerOpen
        ms: 30000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property var skins: ["relic", "classic", "mephisto", "serp", "mosaic"]
            readonly property int cols: Math.max(2, Math.min(5, Math.floor((width - u * 28) / (u * 96))))
            property int cursor: Math.max(0, skins.indexOf(Config.settingsUi.skin || "classic"))

            function pick(id) {
                Config.settingsUi.skin = id;
                Config.settingsUi.skinChosen = true;
                Shell.skinPickerOpen = false;
            }
            function moveVertical(delta) {
                const n = skins.length;
                const next = cursor + delta * cols;
                if (next >= 0 && next < n) {
                    cursor = next;
                    return;
                }
                const col = cursor % cols;
                if (delta > 0) {
                    cursor = col;
                } else {
                    const lastRowStart = Math.floor((n - 1) / cols) * cols;
                    cursor = Math.min(n - 1, lastRowStart + col);
                }
            }

            screen: Shell.focusedScreen
            visible: Shell.skinPickerOpen
            onVisibleChanged: if (visible) {
                cursor = Math.max(0, skins.indexOf(Config.settingsUi.skin || "classic"));
                sheet.forceActiveFocus();
                openAnim.restart();
            }
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-skinpicker"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: the skin switcher — arrows and Enter pick a skin, Esc or a click outside closes it
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.5)
                MouseArea {
                    anchors.fill: parent
                    onClicked: Shell.skinPickerOpen = false
                }
            }
            ParallelAnimation {
                id: openAnim
                NumberAnimation {
                    target: backdrop
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Motion.calm ? 0 : 140
                }
                NumberAnimation {
                    target: sheet
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Motion.calm ? 0 : 160
                }
                NumberAnimation {
                    target: sheetRise
                    property: "y"
                    from: win.u * 14
                    to: 0
                    duration: Motion.calm ? 0 : 180
                    easing.type: Easing.OutCubic
                }
            }

            Shortcut {
                sequence: "Escape"
                onActivated: Shell.skinPickerOpen = false
            }
            Shortcut {
                sequences: ["Return", "Enter"]
                onActivated: win.pick(win.skins[win.cursor])
            }
            Shortcut {
                sequence: "Left"
                onActivated: win.cursor = (win.cursor + win.skins.length - 1) % win.skins.length
            }
            Shortcut {
                sequence: "Right"
                onActivated: win.cursor = (win.cursor + 1) % win.skins.length
            }
            Shortcut {
                sequence: "Up"
                onActivated: win.moveVertical(-1)
            }
            Shortcut {
                sequence: "Down"
                onActivated: win.moveVertical(1)
            }
            Shortcut { sequence: "1"; onActivated: win.pick(win.skins[0]) }
            Shortcut { sequence: "2"; onActivated: win.pick(win.skins[1]) }
            Shortcut { sequence: "3"; onActivated: win.pick(win.skins[2]) }
            Shortcut { sequence: "4"; onActivated: win.pick(win.skins[3]) }
            Shortcut { sequence: "5"; onActivated: win.pick(win.skins[4]) }

            PxBox {
                id: sheet
                readonly property bool serpSheet: Theme.smooth && !Theme.hell
                readonly property bool cozySheet: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 20, grid.implicitWidth + (serpSheet ? 28 : win.u * 12))
                height: Math.min(parent.height - win.u * 20, head.height + grid.implicitHeight + (serpSheet ? 36 : win.u * 16))
                prominent: Theme.relic
                flat: cozySheet || serpSheet
                outline: !Theme.mephisto && !cozySheet && !serpSheet
                color: (Theme.mephisto || serpSheet) ? Qt.rgba(0, 0, 0, 0) : Theme.face
                shadow: !Theme.mephisto && !cozySheet && !serpSheet
                transform: Translate {
                    id: sheetRise
                }

                // Serpantinum Specular Liquid Glass sheet
                Rectangle {
                    visible: sheet.serpSheet
                    radius: 22
                    color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.94)
                    border.width: 1
                    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    anchors.fill: parent
                    Rectangle {
                        height: 1
                        radius: 1
                        color: Qt.rgba(1, 1, 1, 0.16)
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 22
                            rightMargin: 22
                            topMargin: 1
                        }
                    }
                }

                BorderImage {
                    visible: sheet.cozySheet
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/classic/window_frame.png") : ""
                    horizontalTileMode: BorderImage.Stretch
                    verticalTileMode: BorderImage.Stretch
                    smooth: false
                    asynchronous: true
                    border {
                        left: 8
                        right: 8
                        top: 8
                        bottom: 8
                    }
                    Rectangle {
                        height: 1
                        color: Theme.accent
                        opacity: 0.50
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 3
                            rightMargin: 3
                            topMargin: 2
                        }
                    }
                }

                MephistoFrame {
                    visible: Theme.mephisto
                    anchors.fill: parent
                    anchors.margins: -win.u * 3
                    active: true
                }
                Image {
                    visible: Theme.relic
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/relic/sanctum_damask_64x64.png") : ""
                    fillMode: Image.Tile
                    opacity: 0.35
                    smooth: false
                    asynchronous: true
                }

                MouseArea {
                    anchors.fill: parent
                }

                Item {
                    id: head
                    x: win.u * 6
                    y: win.u * 5
                    width: parent.width - win.u * 12
                    height: Math.max(titleRow.implicitHeight, closeBtn.height)
                    Row {
                        id: titleRow
                        anchors.left: parent.left
                        anchors.right: modeBtn.left
                        anchors.rightMargin: win.u * 3
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 2
                        clip: true
                        PxIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "sparkle"
                            pixel: Math.max(1, Math.round(win.u / 2))
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "title"
                            color: Theme.relic ? Theme.relicGold : Theme.text
                            text: I18n.t("Быстрая смена скина", "Quick skin switcher")
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            dim: true
                            elide: Text.ElideRight
                            text: I18n.t("←→, 1–5 и Enter · Esc — закрыть", "←→, 1–5 & Enter · Esc closes")
                        }
                    }
                    PxButton {
                        id: modeBtn
                        anchors.right: closeBtn.left
                        anchors.rightMargin: win.u * 2
                        anchors.verticalCenter: parent.verticalCenter
                        compact: true
                        icon: Theme.dark ? "sun" : "moon"
                        text: Theme.dark ? I18n.t("Светлая", "Light") : I18n.t("Тёмная", "Dark")
                        onClicked: Config.appearance.mode = Theme.dark ? "light" : "dark"
                    }
                    PxButton {
                        id: closeBtn
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        compact: true
                        icon: "close"
                        onClicked: Shell.skinPickerOpen = false
                    }
                }

                Grid {
                    id: grid
                    x: win.u * 6
                    anchors.top: head.bottom
                    anchors.topMargin: win.u * 5
                    columns: win.cols
                    spacing: win.u * 4
                    Repeater {
                        model: win.skins
                        Item {
                            id: cell
                            required property string modelData
                            required property int index
                            readonly property bool focused: index === win.cursor
                            readonly property bool hasBoundWall: WallPicker.bindBySkin && !!WallPicker.skinWalls[modelData]
                            width: card.implicitWidth
                            height: card.implicitHeight
                            SettingsSkinCard {
                                id: card
                                anchors.fill: parent
                                skin: cell.modelData
                                onPicked: Shell.skinPickerOpen = false
                            }
                            HoverHandler {
                                onHoveredChanged: if (hovered)
                                    win.cursor = cell.index
                            }
                            Rectangle {
                                visible: cell.focused
                                anchors.fill: parent
                                radius: sheet.serpSheet ? 10 : 0
                                color: "transparent"
                                border.width: sheet.serpSheet ? 2 : win.u * 2
                                border.color: Theme.relic ? Theme.relicGold : Theme.accent
                            }
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: win.u * 2
                                width: win.u * 9
                                height: win.u * 9
                                radius: sheet.serpSheet ? 6 : 0
                                color: Qt.alpha(Theme.face, 0.88)
                                border.width: sheet.cozySheet ? 0 : 1
                                border.color: cell.focused ? (Theme.relic ? Theme.relicGold : Theme.accent) : Theme.edge
                                BorderImage {
                                    visible: sheet.cozySheet
                                    anchors.fill: parent
                                    source: visible ? Qt.resolvedUrl("../../assets/classic/" + (cell.focused ? "keycap_hover.png" : "keycap_idle.png")) : ""
                                    horizontalTileMode: BorderImage.Stretch
                                    verticalTileMode: BorderImage.Stretch
                                    smooth: false
                                    asynchronous: true
                                    border {
                                        left: 5
                                        top: 5
                                        right: 5
                                        bottom: 5
                                    }
                                }
                                PxText {
                                    anchors.centerIn: parent
                                    kind: "tiny"
                                    font.bold: cell.focused
                                    color: cell.focused ? (Theme.relic ? Theme.relicGold : Theme.accent) : Theme.textDim
                                    text: String(cell.index + 1)
                                }
                            }
                            Rectangle {
                                visible: cell.hasBoundWall
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: win.u * 3
                                width: win.u * 4
                                height: win.u * 4
                                radius: width / 2
                                color: Theme.relic ? Theme.relicGold : Theme.accent
                                border.width: 1
                                border.color: Theme.face
                            }
                        }
                    }
                }
            }
            RightClickGuard {}
        }
    }
}

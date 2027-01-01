pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// System Modes overlay (Mod+Ctrl+P, `angelos modes`): switch between Work, Code,
// Gaming, Night, Cinema, and custom user-saved modes in one click or with arrows + Enter.
Scope {
    // kept a while after it closes: a quick reopen has nothing to build
    Linger {
        id: keep
        when: Modes.open
        ms: 30000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property var items: Modes.all
            readonly property int cols: Math.max(2, Math.min(3, Math.floor((width - u * 24) / (u * 110))))
            property int cursor: Math.max(0, items.findIndex(m => m.id === Modes.activeId))
            readonly property bool typing: nameField.input.activeFocus

            function profileLabel(p) {
                return p === "performance" ? I18n.t("Макс CPU", "Max CPU") : p === "power-saver" ? I18n.t("Эконом", "Saver") : I18n.t("Баланс", "Balanced");
            }

            screen: Shell.focusedScreen
            visible: Modes.open
            onVisibleChanged: if (visible) {
                cursor = Math.max(0, items.findIndex(m => m.id === Modes.activeId));
                nameField.text = "";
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
            WlrLayershell.namespace: "mephistoos-modes"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: modal overlay, Esc or click outside closes it
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.5)
                MouseArea {
                    anchors.fill: parent
                    onClicked: Modes.close()
                }
            }
            ParallelAnimation {
                id: openAnim
                NumberAnimation { target: backdrop; property: "opacity"; from: 0; to: 1; duration: Motion.ms(140) }
                NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: Motion.ms(150) }
                NumberAnimation { target: sheetSlide; property: "y"; from: win.u * 10; to: 0; duration: Motion.ms(160); easing.type: Easing.OutCubic }
            }

            Shortcut {
                sequence: "Escape"
                onActivated: Modes.close()
            }
            Shortcut {
                sequence: "Left"
                enabled: !win.typing && win.items.length > 0
                onActivated: win.cursor = (win.cursor - 1 + win.items.length) % win.items.length
            }
            Shortcut {
                sequence: "Right"
                enabled: !win.typing && win.items.length > 0
                onActivated: win.cursor = (win.cursor + 1) % win.items.length
            }
            Shortcut {
                sequence: "Up"
                enabled: !win.typing && win.items.length > 0
                onActivated: win.cursor = Math.max(0, win.cursor - win.cols)
            }
            Shortcut {
                sequence: "Down"
                enabled: !win.typing && win.items.length > 0
                onActivated: win.cursor = Math.min(win.items.length - 1, win.cursor + win.cols)
            }
            Shortcut {
                sequences: ["Return", "Enter"]
                enabled: !win.typing && win.cursor >= 0 && win.cursor < win.items.length
                onActivated: Modes.apply(win.items[win.cursor].id)
            }

            PxBox {
                id: sheet
                readonly property bool serpSheet: Theme.smooth && !Theme.hell
                readonly property bool cozySheet: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 20, win.u * 350)
                height: Math.min(parent.height - win.u * 20, col.implicitHeight + win.u * 14)
                color: (Theme.mephisto || serpSheet) ? Qt.rgba(0, 0, 0, 0) : Theme.relic ? Theme.desk : Theme.face
                flat: cozySheet || serpSheet
                outline: !Theme.mephisto && !cozySheet && !serpSheet
                prominent: Theme.relic
                shadow: !Theme.mephisto && !serpSheet
                focus: true
                transform: Translate {
                    id: sheetSlide
                }
                Rectangle {
                    visible: sheet.serpSheet
                    radius: 20
                    color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.94)
                    border.width: 1
                    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    anchors.fill: parent
                    Rectangle {
                        height: 1
                        radius: 1
                        color: Qt.rgba(1, 1, 1, 0.15)
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 20
                            rightMargin: 20
                            topMargin: 1
                        }
                    }
                }
                MephistoFrame {
                    visible: Theme.mephisto && !Theme.hell
                    anchors.fill: parent
                    anchors.margins: -win.u * 3
                    active: true
                }
                Image {
                    visible: Theme.relic && !Theme.hell
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/relic/sanctum_damask_64x64.png") : ""
                    sourceSize: Qt.size(64, 64)
                    fillMode: Image.Tile
                    opacity: 0.35
                    smooth: false
                    asynchronous: true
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
                    Image {
                        source: parent.visible ? Qt.resolvedUrl("../../assets/classic/surface_grain.png") : ""
                        sourceSize: Qt.size(16, 16)
                        fillMode: Image.Tile
                        smooth: false
                        mipmap: false
                        opacity: 0.72
                        anchors {
                            fill: parent
                            margins: 5
                        }
                    }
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

                Column {
                    id: col
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: win.u * 6
                    spacing: win.u * 5

                    // Header
                    Item {
                        width: parent.width
                        height: Math.max(mHeadL.implicitHeight, mClose.implicitHeight)
                        Row {
                            id: mHeadL
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: win.u * 3
                            PxIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "sparkle"
                                lineBox: Theme.mosaic ? win.u * 9 : 0
                            }
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                kind: "title"
                                font.bold: true
                                text: I18n.t("Режимы системы", "System Modes")
                            }
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                kind: "tiny"
                                dim: true
                                text: "Mod+Ctrl+P"
                            }
                        }
                        PxButton {
                            id: mClose
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            compact: true
                            icon: "close"
                            onClicked: Modes.close()
                        }
                    }

                    // Mode cards grid
                    Grid {
                        width: parent.width
                        columns: win.cols
                        spacing: win.u * 4
                        Repeater {
                            model: win.items
                            Rectangle {
                                id: card
                                required property var modelData
                                required property int index
                                readonly property bool isActive: Modes.activeId === modelData.id
                                readonly property bool isCursor: win.cursor === index
                                width: Math.floor((col.width - win.u * 4 * (win.cols - 1)) / win.cols)
                                height: win.u * 56
                                radius: Theme.mosaic ? Theme.radius : 0
                                clip: true
                                color: isActive || cardMa.containsMouse || isCursor ? Theme.faceAlt : Theme.face
                                border.width: isActive || isCursor ? 2 : 1
                                border.color: isActive ? (Theme.relic ? Theme.relicGoldBright : Theme.accent) : isCursor ? Theme.accent2 : Theme.edge

                                MouseArea {
                                    id: cardMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: win.cursor = card.index
                                    onClicked: Modes.apply(card.modelData.id)
                                }

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: win.u * 4
                                    spacing: win.u * 2
                                    Item {
                                        width: parent.width
                                        height: Math.max(win.u * 12, cardTitle.implicitHeight)
                                        Row {
                                            anchors.left: parent.left
                                            anchors.right: cardAct.left
                                            anchors.rightMargin: win.u * 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: win.u * 3
                                            PxIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                name: card.modelData.icon || "sparkle"
                                                lineBox: Theme.mosaic ? win.u * 9 : 0
                                            }
                                            PxText {
                                                id: cardTitle
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - win.u * 12
                                                elide: Text.ElideRight
                                                font.bold: true
                                                color: card.isActive ? (Theme.relic ? Theme.relicGoldBright : Theme.accent) : Theme.text
                                                text: card.modelData.name
                                            }
                                        }
                                        Row {
                                            id: cardAct
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: win.u * 2
                                            PxText {
                                                visible: card.isActive
                                                anchors.verticalCenter: parent.verticalCenter
                                                kind: "tiny"
                                                font.bold: true
                                                color: Theme.relic ? Theme.relicGoldBright : Theme.accent
                                                text: "●"
                                            }
                                            PxButton {
                                                visible: !card.modelData.builtin
                                                compact: true
                                                kind: "tiny"
                                                text: "×"
                                                onClicked: Modes.removeCustom(card.modelData.id)
                                            }
                                        }
                                    }
                                    PxText {
                                        width: parent.width
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        kind: "tiny"
                                        dim: true
                                        text: card.modelData.desc || ""
                                    }
                                    Flow {
                                        width: parent.width
                                        spacing: win.u * 2
                                        PxText {
                                            kind: "tiny"
                                            color: Theme.accent
                                            text: win.profileLabel(card.modelData.profile)
                                        }
                                        PxText {
                                            visible: !!card.modelData.dnd
                                            kind: "tiny"
                                            dim: true
                                            text: "· DND"
                                        }
                                        PxText {
                                            visible: !!card.modelData.nightlight
                                            kind: "tiny"
                                            dim: true
                                            text: "· " + I18n.t("Ночь", "Night")
                                        }
                                        PxText {
                                            visible: !!card.modelData.wallpaper
                                            kind: "tiny"
                                            dim: true
                                            text: "· " + I18n.t("Обои", "Wall")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Save current environment as a custom mode
                    Row {
                        width: parent.width
                        spacing: win.u * 3
                        PxField {
                            id: nameField
                            width: parent.width - saveBtn.implicitWidth - win.u * 3
                            icon: "plus"
                            placeholder: I18n.t("Сохранить текущие настройки как режим…", "Save current setup as a mode…")
                            onAccepted: saveBtn.clicked()
                        }
                        PxButton {
                            id: saveBtn
                            compact: true
                            accent: true
                            icon: "check"
                            text: I18n.t("Сохранить", "Save")
                            enabled: nameField.text.trim() !== ""
                            onClicked: {
                                Modes.saveCurrent(nameField.text);
                                nameField.text = "";
                            }
                        }
                    }
                }
            }

            RightClickGuard {}
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// AI Command Hub overlay (Mod+Ctrl+A, `angelos aihub`): unified dashboard for
// OpenCode, Codex, Claude, Celestia, and live Niri AI sessions.
Scope {
    // kept a while after it closes: a quick reopen has nothing to build
    Linger {
        id: keep
        when: AiHub.open
        ms: 30000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property int u: Theme.u

            screen: Shell.focusedScreen
            visible: AiHub.open
            onVisibleChanged: if (visible) {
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
            WlrLayershell.namespace: "mephistoos-aihub"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: modal overlay, Esc or click outside closes it
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.5)
                MouseArea {
                    anchors.fill: parent
                    onClicked: AiHub.close()
                }
            }
            Shortcut {
                sequence: "Escape"
                onActivated: AiHub.close()
            }
            ParallelAnimation {
                id: openAnim
                NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: Motion.ms(150) }
                NumberAnimation { target: sheetSlide; property: "y"; from: win.u * 10; to: 0; duration: Motion.ms(160); easing.type: Easing.OutCubic }
            }
            Shortcut {
                sequence: "Ctrl+Tab"
                onActivated: AiHub.nextPlugin()
            }

            PxBox {
                id: sheet
                readonly property bool serpSheet: Theme.smooth && !Theme.hell
                readonly property bool cozySheet: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 16, win.u * 460)
                height: Math.min(parent.height - win.u * 20, win.u * 290)
                color: serpSheet ? Qt.rgba(0, 0, 0, 0) : Theme.mephisto ? "#160e10" : Theme.relic ? Theme.desk : Theme.panel
                flat: cozySheet || serpSheet
                outline: !cozySheet && !serpSheet
                prominent: Theme.relic
                shadow: !serpSheet
                focus: true
                transform: Translate {
                    id: sheetSlide
                }
                // Serpantinum Specular Liquid Glass AI Hub sheet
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
                // Mephisto Obsidian & Molten-Ember rim
                Rectangle {
                    visible: Theme.mephisto && !Theme.hell
                    color: Qt.rgba(0, 0, 0, 0)
                    border.width: 1
                    border.color: "#8a2b25"
                    anchors.fill: parent
                    Rectangle {
                        height: 1
                        color: "#c94a1f"
                        opacity: 0.85
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 1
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

                // Header bar: left title, right actions (never overflows)
                Item {
                    id: head
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: win.u * 5
                    anchors.rightMargin: win.u * 5
                    anchors.topMargin: win.u * 5
                    height: Math.max(headLeft.implicitHeight, headRight.implicitHeight)

                    Row {
                        id: headLeft
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 3
                        PxIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "bot"
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "title"
                            font.bold: true
                            text: I18n.t("Центр ИИ", "AI Command Hub")
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            dim: true
                            text: "Mod+Ctrl+A · Ctrl+Tab"
                        }
                    }
                    Row {
                        id: headRight
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 2
                        PxButton {
                            compact: true
                            icon: "terminal"
                            text: "OpenCode"
                            onClicked: AiHub.launchCli("opencode")
                        }
                        PxButton {
                            compact: true
                            icon: "terminal"
                            text: "Codex"
                            onClicked: AiHub.launchCli("codex")
                        }
                        PxButton {
                            compact: true
                            icon: "close"
                            onClicked: AiHub.close()
                        }
                    }
                }

                // Left rail: AI plugins + live Niri AI windows (all clipped & elided)
                PxBox {
                    id: rail
                    anchors.left: parent.left
                    anchors.top: head.bottom
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: sheet.serpSheet ? 14 : win.u * 5
                    anchors.topMargin: sheet.serpSheet ? 12 : win.u * 4
                    anchors.bottomMargin: sheet.serpSheet ? 14 : win.u * 5
                    width: win.u * 145
                    sunken: !sheet.serpSheet
                    flat: sheet.serpSheet
                    outline: !sheet.serpSheet
                    color: sheet.serpSheet ? Qt.rgba(0, 0, 0, 0) : Theme.sunken
                    Rectangle {
                        visible: sheet.serpSheet
                        radius: 14
                        color: Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.55)
                        border.width: 1
                        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                        anchors.fill: parent
                    }

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: win.u * 4
                        clip: true
                        contentWidth: width
                        contentHeight: railCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: railCol
                            width: parent.width
                            spacing: win.u * 2

                            PxText {
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Агенты и спутники", "Agents & companions")
                            }
                            Repeater {
                                model: AiHub.plugins
                                Rectangle {
                                    id: plugRow
                                    required property var modelData
                                    readonly property bool active: !!AiHub.activePlugin && AiHub.activePlugin.id === modelData.id
                                    width: railCol.width
                                    height: win.u * 16
                                    clip: true
                                    radius: Theme.radius
                                    color: active ? (Theme.relic ? Theme.faceAlt : Theme.accent) : (plugMa.containsMouse ? Theme.faceAlt : Theme.face)
                                    border.width: 1
                                    border.color: active ? (Theme.relic ? Theme.relicGoldBright : Theme.accent) : Theme.edge

                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: win.u * 3
                                        anchors.rightMargin: win.u * 3
                                        spacing: win.u * 3
                                        PxIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: plugRow.modelData.icon || "bot"
                                            Binding on ink {
                                                when: Theme.mosaic && plugRow.active
                                                value: Theme.selectText
                                            }
                                        }
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - win.u * 14
                                            elide: Text.ElideRight
                                            font.bold: plugRow.active
                                            color: plugRow.active ? (Theme.relic ? Theme.relicGoldBright : Theme.mosaic ? Theme.selectText : Theme.desk) : Theme.text
                                            text: AiHub.shortName(plugRow.modelData)
                                        }
                                    }
                                    MouseArea {
                                        id: plugMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AiHub.activeId = plugRow.modelData.id
                                    }
                                }
                            }
                            PxText {
                                visible: AiHub.plugins.length === 0
                                width: parent.width
                                wrapMode: Text.Wrap
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Нет активных ИИ-плагинов", "No active AI plugins")
                            }

                            Item {
                                width: 1
                                height: win.u * 2
                            }
                            Rectangle {
                                width: parent.width
                                height: 1
                                color: Theme.edge
                                opacity: 0.45
                            }
                            Item {
                                width: 1
                                height: win.u * 1
                            }

                            PxText {
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Открытые окна ИИ", "Open AI windows") + " (" + AiHub.aiWindows.length + ")"
                            }
                            Repeater {
                                model: AiHub.aiWindows.slice(0, 8)
                                Rectangle {
                                    id: winRow
                                    required property var modelData
                                    width: railCol.width
                                    height: win.u * 15
                                    clip: true
                                    color: winMa.containsMouse ? Theme.faceAlt : "transparent"
                                    border.width: winMa.containsMouse ? 1 : 0
                                    border.color: Theme.edge

                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: win.u * 2
                                        anchors.rightMargin: win.u * 2
                                        spacing: win.u * 3
                                        AppIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            appId: winRow.modelData.app_id || ""
                                            size: win.u * 8
                                        }
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - win.u * 12
                                            elide: Text.ElideRight
                                            kind: "tiny"
                                            text: Niri.titleOf(winRow.modelData) || winRow.modelData.app_id || "?"
                                        }
                                    }
                                    MouseArea {
                                        id: winMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AiHub.jumpToWindow(winRow.modelData.id)
                                    }
                                }
                            }
                            PxText {
                                visible: AiHub.aiWindows.length === 0
                                width: parent.width
                                wrapMode: Text.Wrap
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Сейчас нет открытых ИИ-окон", "No open AI windows right now")
                            }
                        }
                    }
                }

                // Main panel: active AI plugin's Panel.qml inside PxScroll with exact flick.width
                PxBox {
                    id: mainBox
                    anchors.left: rail.right
                    anchors.right: parent.right
                    anchors.top: head.bottom
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: sheet.serpSheet ? 10 : win.u * 4
                    anchors.rightMargin: sheet.serpSheet ? 14 : win.u * 5
                    anchors.topMargin: sheet.serpSheet ? 12 : win.u * 4
                    anchors.bottomMargin: sheet.serpSheet ? 14 : win.u * 5
                    sunken: !sheet.serpSheet
                    flat: sheet.serpSheet
                    outline: !sheet.serpSheet
                    color: sheet.serpSheet ? Qt.rgba(0, 0, 0, 0) : Theme.sunken
                    Rectangle {
                        visible: sheet.serpSheet
                        radius: 14
                        color: Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.55)
                        border.width: 1
                        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                        anchors.fill: parent
                    }

                    PxScroll {
                        id: mainScroll
                        anchors.fill: parent
                        anchors.margins: win.u * 4
                        compactScrollbar: true
                        contentHeight: hubLoader.item ? hubLoader.item.implicitHeight : win.u * 60

                        Loader {
                            id: hubLoader
                            width: mainScroll.flick.width
                            property int stage: 0
                            readonly property var cur: AiHub.activePlugin

                            function loadCur() {
                                source = "";
                                stage = 0;
                                if (!cur)
                                    return;
                                setSource(Plugins.url(cur, "Panel.qml"), {
                                    "plugin": Plugins.context(cur)
                                });
                            }
                            onCurChanged: loadCur()
                            Component.onCompleted: loadCur()
                            onStatusChanged: {
                                if (!cur)
                                    return;
                                if (status === Loader.Error) {
                                    if (stage === 0 && cur.sidebarWidget) {
                                        stage = 1;
                                        setSource(Plugins.url(cur, cur.sidebarWidget), {
                                            "plugin": Plugins.context(cur)
                                        });
                                    } else if (stage <= 1 && cur.barWidget) {
                                        stage = 2;
                                        setSource(Plugins.url(cur, cur.barWidget), {
                                            "plugin": Plugins.context(cur),
                                            "screenName": win.screen ? win.screen.name : "",
                                            "barWindow": win
                                        });
                                    }
                                } else if (status === Loader.Ready && item && stage < 2) {
                                    item.width = Qt.binding(() => mainScroll.flick.width);
                                }
                            }
                        }
                    }
                }
            }

            RightClickGuard {}
        }
    }
}

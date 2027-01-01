pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Niri Projects & Workspaces Hub overlay (Mod+Ctrl+S, `angelos projects`):
// global window search across all Niri workspaces, click to jump, inline workspace
// rename, and saved Niri window layout management.
Scope {
    // kept a while after it closes: a quick reopen has nothing to build
    Linger {
        id: keep
        when: ProjectsHub.open
        ms: 30000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            property string query: ""
            readonly property string screenName: Niri.focusedOutput || (win.screen ? win.screen.name : "")
            readonly property var workspaces: Niri.workspacesOn(screenName)
            readonly property var matchedWindows: {
                const q = query.trim().toLowerCase();
                if (!q)
                    return [];
                return Niri.windows.filter(w => (String(w.app_id || "") + " " + String(w.title || "")).toLowerCase().includes(q));
            }

            screen: Shell.focusedScreen
            visible: ProjectsHub.open
            onVisibleChanged: if (visible) {
                query = "";
                searchField.text = "";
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
            WlrLayershell.namespace: "mephistoos-projects"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: modal overlay, Esc or click outside closes it
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.5)
                MouseArea {
                    anchors.fill: parent
                    onClicked: ProjectsHub.close()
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
                onActivated: ProjectsHub.close()
            }

            PxBox {
                id: sheet
                readonly property bool serpSheet: Theme.smooth && !Theme.hell
                readonly property bool cozySheet: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 16, win.u * 460)
                height: Math.min(parent.height - win.u * 20, win.u * 280)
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

                // Header bar: anchored left, center search, right close (never overflows)
                Item {
                    id: head
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: win.u * 5
                    anchors.rightMargin: win.u * 5
                    anchors.topMargin: win.u * 5
                    height: Math.max(pHeadL.implicitHeight, searchField.implicitHeight, pClose.implicitHeight)

                    Row {
                        id: pHeadL
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 3
                        PxIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "layers"
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "title"
                            font.bold: true
                            text: I18n.t("Проекты и столы", "Projects & Workspaces")
                        }
                    }
                    PxField {
                        id: searchField
                        anchors.left: pHeadL.right
                        anchors.right: pClose.left
                        anchors.leftMargin: win.u * 6
                        anchors.rightMargin: win.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "search"
                        placeholder: I18n.t("Поиск по всем открытым окнам…", "Search all open windows…")
                        onEdited: win.query = text
                    }
                    PxButton {
                        id: pClose
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        compact: true
                        icon: "close"
                        onClicked: ProjectsHub.close()
                    }
                }

                // Main: Workspaces & clipped window rows (or search results)
                PxBox {
                    id: wsBox
                    anchors.left: parent.left
                    anchors.right: layoutRail.left
                    anchors.top: head.bottom
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: win.u * 5
                    anchors.topMargin: win.u * 4
                    anchors.bottomMargin: win.u * 5
                    anchors.rightMargin: win.u * 4
                    sunken: true

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: win.u * 4
                        clip: true
                        contentWidth: width
                        contentHeight: wsCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: wsCol
                            width: parent.width
                            spacing: win.u * 4

                            // Search results mode
                            Column {
                                visible: win.query.trim() !== ""
                                width: parent.width
                                spacing: win.u * 2
                                PxText {
                                    kind: "tiny"
                                    dim: true
                                    text: I18n.t("Найденные окна: ", "Matching windows: ") + win.matchedWindows.length
                                }
                                Repeater {
                                    model: win.matchedWindows
                                    Rectangle {
                                        id: mRow
                                        required property var modelData
                                        width: wsCol.width
                                        height: win.u * 16
                                        clip: true
                                        color: mMa.containsMouse ? Theme.faceAlt : Theme.face
                                        radius: Theme.mosaic ? Theme.radius : 0
                                        border.width: 1
                                        border.color: mMa.containsMouse ? Theme.accent : Theme.edge
                                        Row {
                                            anchors.fill: parent
                                            anchors.leftMargin: win.u * 3
                                            anchors.rightMargin: win.u * 3
                                            spacing: win.u * 3
                                            AppIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                appId: mRow.modelData.app_id || ""
                                                size: win.u * 8
                                            }
                                            PxText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - win.u * 12
                                                elide: Text.ElideRight
                                                text: (mRow.modelData.app_id || "?") + " · " + (Niri.titleOf(mRow.modelData) || "")
                                            }
                                        }
                                        MouseArea {
                                            id: mMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Niri.focusWindow(mRow.modelData.id);
                                                ProjectsHub.close();
                                            }
                                        }
                                    }
                                }
                            }

                            // Workspaces grid mode
                            Flow {
                                visible: win.query.trim() === ""
                                width: parent.width
                                spacing: win.u * 4
                                Repeater {
                                    model: win.workspaces
                                    Rectangle {
                                        id: wsCard
                                        required property var modelData
                                        readonly property var wsWins: Niri.windowsOn(modelData.id)
                                        readonly property string customName: ProjectsHub.workspaceName(modelData.output, modelData.idx)
                                        width: Math.max(win.u * 120, Math.floor((wsCol.width - win.u * 4) / 2))
                                        height: Math.max(win.u * 50, wsCardCol.implicitHeight + win.u * 8)
                                        clip: true
                                        color: modelData.is_active ? Theme.faceAlt : Theme.face
                                        radius: Theme.mosaic ? Theme.radius : 0
                                        border.width: modelData.is_active ? 2 : 1
                                        border.color: modelData.is_active ? (Theme.relic ? Theme.relicGoldBright : Theme.accent) : Theme.edge

                                        Column {
                                            id: wsCardCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: win.u * 4
                                            spacing: win.u * 2

                                            Item {
                                                width: parent.width
                                                height: wsHdrBtn.implicitHeight
                                                PxButton {
                                                    id: wsHdrBtn
                                                    anchors.left: parent.left
                                                    compact: true
                                                    accent: wsCard.modelData.is_active
                                                    text: "#" + wsCard.modelData.idx + (wsCard.customName ? " · " + wsCard.customName : "")
                                                    onClicked: {
                                                        Niri.focusWorkspace(wsCard.modelData.id);
                                                        ProjectsHub.close();
                                                    }
                                                }
                                                PxText {
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    kind: "tiny"
                                                    dim: true
                                                    text: wsCard.wsWins.length + " " + I18n.t("ок.", "win")
                                                }
                                            }
                                            Repeater {
                                                model: wsCard.wsWins.slice(0, 6)
                                                Rectangle {
                                                    id: wItem
                                                    required property var modelData
                                                    width: wsCardCol.width
                                                    height: win.u * 14
                                                    clip: true
                                                    color: wMa.containsMouse || modelData.is_focused ? Theme.desk : "transparent"
                                                    radius: Theme.mosaic ? Theme.radius : 0
                                                    border.width: modelData.is_focused ? 1 : 0
                                                    border.color: Theme.accent
                                                    Row {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: win.u * 2
                                                        anchors.rightMargin: win.u * 2
                                                        spacing: win.u * 3
                                                        AppIcon {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            appId: wItem.modelData.app_id || ""
                                                            size: win.u * 8
                                                        }
                                                        PxText {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            width: parent.width - win.u * 12
                                                            elide: Text.ElideRight
                                                            kind: "tiny"
                                                            font.bold: wItem.modelData.is_focused
                                                            text: Niri.titleOf(wItem.modelData) || wItem.modelData.app_id || "?"
                                                        }
                                                    }
                                                    MouseArea {
                                                        id: wMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            Niri.focusWindow(wItem.modelData.id);
                                                            ProjectsHub.close();
                                                        }
                                                    }
                                                }
                                            }
                                            PxText {
                                                visible: wsCard.wsWins.length === 0
                                                kind: "tiny"
                                                dim: true
                                                text: I18n.t("Пустой стол", "Empty workspace")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Right rail: Saved Niri Layouts + quick rename active desk (scrollable)
                PxBox {
                    id: layoutRail
                    anchors.right: parent.right
                    anchors.top: head.bottom
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: win.u * 5
                    anchors.topMargin: win.u * 4
                    anchors.bottomMargin: win.u * 5
                    width: win.u * 142
                    sunken: true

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
                            spacing: win.u * 3

                            PxText {
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Раскладки Umbriel", "Umbriel Layouts")
                            }
                            Row {
                                width: parent.width
                                spacing: win.u * 2
                                PxField {
                                    id: layName
                                    width: parent.width - laySave.implicitWidth - win.u * 2
                                    placeholder: I18n.t("Имя раскладки", "Layout name")
                                    onAccepted: laySave.clicked()
                                }
                                PxButton {
                                    id: laySave
                                    compact: true
                                    accent: true
                                    icon: "plus"
                                    enabled: layName.text.trim() !== ""
                                    onClicked: {
                                        ProjectsHub.saveLayout(layName.text);
                                        layName.text = "";
                                    }
                                }
                            }
                            PxText {
                                visible: ProjectsHub.statusMsg !== ""
                                width: parent.width
                                wrapMode: Text.Wrap
                                kind: "tiny"
                                color: Theme.accent
                                text: ProjectsHub.statusMsg
                            }
                            Repeater {
                                model: ProjectsHub.layouts
                                Row {
                                    id: lrow
                                    required property string modelData
                                    width: railCol.width
                                    spacing: win.u * 2
                                    Rectangle {
                                        width: lrow.width - ldel.implicitWidth - win.u * 2
                                        height: ldel.implicitHeight
                                        clip: true
                                        color: lMa.containsMouse ? Theme.faceAlt : Theme.face
                                        radius: Theme.mosaic ? Theme.radius : 0
                                        border.width: 1
                                        border.color: Theme.edge
                                        Row {
                                            anchors.fill: parent
                                            anchors.leftMargin: win.u * 3
                                            anchors.rightMargin: win.u * 3
                                            spacing: win.u * 2
                                            PxIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                name: "play"
                                                pixel: Math.max(1, Theme.u - 1)
                                            }
                                            PxText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - win.u * 10
                                                elide: Text.ElideRight
                                                kind: "tiny"
                                                text: lrow.modelData
                                            }
                                        }
                                        MouseArea {
                                            id: lMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ProjectsHub.restoreLayout(lrow.modelData)
                                        }
                                    }
                                    PxButton {
                                        id: ldel
                                        compact: true
                                        kind: "tiny"
                                        text: "×"
                                        onClicked: ProjectsHub.deleteLayout(lrow.modelData)
                                    }
                                }
                            }
                            PxText {
                                visible: ProjectsHub.layouts.length === 0
                                width: parent.width
                                wrapMode: Text.Wrap
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Нет сохранённых раскладок — введи имя выше и нажми +", "No saved layouts yet — enter a name above and click +")
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: Theme.edge
                                opacity: 0.45
                            }

                            PxText {
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Переименовать текущий стол", "Rename active workspace")
                            }
                            Row {
                                width: parent.width
                                spacing: win.u * 2
                                PxField {
                                    id: deskName
                                    width: parent.width - deskSave.implicitWidth - win.u * 2
                                    placeholder: I18n.t("Код / Игры / Медиа", "Code / Games / Media")
                                    onAccepted: deskSave.clicked()
                                }
                                PxButton {
                                    id: deskSave
                                    compact: true
                                    icon: "check"
                                    onClicked: {
                                        const cur = Niri.activeWorkspace(win.screenName);
                                        if (cur)
                                            ProjectsHub.renameWorkspace(cur.output, cur.idx, deskName.text);
                                        deskName.text = "";
                                    }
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

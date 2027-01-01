pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Theme & Rice Studio overlay (Mod+Ctrl+R, `angelos themestudio`):
// live theme tuner (skin, flavor, accent, opacity, blur, shadows, pixel/font scale)
// + 1-click JSON rice preset manager (~/.config/mephistoos/themes/).
Scope {
    // kept a while after it closes: a quick reopen has nothing to build
    Linger {
        id: keep
        when: ThemeStudio.open
        ms: 30000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property string curWall: {
                const scr = Niri.focusedOutput || (win.screen ? win.screen.name : "");
                const ws = Niri.activeWorkspace(scr);
                return scr ? Wallpapers.raw(scr, ws ? ws.idx : 1) : "";
            }
            readonly property var swatches: {
                const base = ["#c77dff", "#e05561", "#e5b34b", "#57b875", "#4b9be5", "#ff79c6", "#994353"];
                const wallPal = curWall ? Wallpapers.paletteOf(curWall) : [];
                return wallPal.concat(base).filter((v, i, a) => v && a.indexOf(v) === i).slice(0, 10);
            }

            screen: Shell.focusedScreen
            visible: ThemeStudio.open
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
            WlrLayershell.namespace: "mephistoos-themestudio"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: modal overlay, Esc or click outside closes it
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.4)
                MouseArea {
                    anchors.fill: parent
                    onClicked: ThemeStudio.close()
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
                onActivated: ThemeStudio.close()
            }

            PxBox {
                id: sheet
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 16, win.u * 420)
                height: Math.min(parent.height - win.u * 20, win.u * 260)
                prominent: Theme.relic
                shadow: true
                focus: true
                transform: Translate {
                    id: sheetSlide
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

                // Header
                Item {
                    id: head
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: win.u * 5
                    anchors.rightMargin: win.u * 5
                    anchors.topMargin: win.u * 5
                    height: Math.max(tsHeadL.implicitHeight, tsHeadR.implicitHeight)
                    Row {
                        id: tsHeadL
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 3
                        PxIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "palette"
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "title"
                            font.bold: true
                            text: I18n.t("Студия тем", "Theme studio")
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "tiny"
                            dim: true
                            text: "Mod+Ctrl+D"
                        }
                    }
                    Row {
                        id: tsHeadR
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.u * 2
                        PxButton {
                            compact: true
                            icon: "folder"
                            text: I18n.t("Папка", "Folder")
                            onClicked: Quickshell.execDetached(["xdg-open", ThemeStudio.themesDir])
                        }
                        PxButton {
                            compact: true
                            icon: "close"
                            onClicked: ThemeStudio.close()
                        }
                    }
                }

                // Left: Live controls
                PxBox {
                    id: tuneBox
                    anchors.left: parent.left
                    anchors.right: presetRail.left
                    anchors.top: head.bottom
                    anchors.bottom: parent.bottom
                    anchors.margins: win.u * 5
                    anchors.topMargin: win.u * 4
                    anchors.rightMargin: win.u * 4
                    sunken: true

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: win.u * 4
                        clip: true
                        contentWidth: width
                        contentHeight: tuneCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: tuneCol
                            width: parent.width
                            spacing: win.u * 4

                            // Skins
                            Column {
                                width: parent.width
                                spacing: win.u * 2
                                PxText {
                                    kind: "tiny"
                                    dim: true
                                    text: I18n.t("Скин", "Skin")
                                }
                                Flow {
                                    width: parent.width
                                    spacing: win.u * 2
                                    Repeater {
                                        model: [["classic", "Classic"], ["relic", "Relic"], ["mephisto", "Mephisto"], ["serp", "Serpantinum"], ["mosaic", "Mosaic"]]
                                        PxButton {
                                            required property var modelData
                                            compact: true
                                            text: modelData[1]
                                            checked: (Config.settingsUi.skin || "classic") === modelData[0]
                                            onClicked: Config.settingsUi.skin = modelData[0]
                                        }
                                    }
                                }
                            }

                            // Flavors
                            Column {
                                width: parent.width
                                spacing: win.u * 2
                                PxText {
                                    kind: "tiny"
                                    dim: true
                                    text: I18n.t("Палитра", "Flavor")
                                }
                                Flow {
                                    width: parent.width
                                    spacing: win.u * 2
                                    Repeater {
                                        model: Object.keys(Theme.flavors).slice(0, 10)
                                        PxButton {
                                            required property string modelData
                                            compact: true
                                            text: Theme.flavors[modelData] ? Theme.flavors[modelData].name : modelData
                                            checked: Config.appearance.flavor === modelData
                                            onClicked: Config.appearance.flavor = modelData
                                        }
                                    }
                                }
                            }

                            // Accent swatches (wallpaper palette + curated)
                            Column {
                                width: parent.width
                                spacing: win.u * 2
                                PxText {
                                    kind: "tiny"
                                    dim: true
                                    text: I18n.t("Акцент (палитра обоев + пресеты)", "Accent (wallpaper palette + presets)") + " · " + Config.appearance.customAccent
                                }
                                Flow {
                                    width: parent.width
                                    spacing: win.u * 2
                                    Repeater {
                                        model: win.swatches
                                        Rectangle {
                                            id: sw
                                            required property string modelData
                                            readonly property bool active: (Config.appearance.customAccent || "").toLowerCase() === modelData.toLowerCase()
                                            width: win.u * 12
                                            height: win.u * 12
                                            radius: Theme.mosaic ? 6 : 0
                                            color: modelData
                                            border.width: active ? 2 : 1
                                            border.color: active ? (Theme.relic ? Theme.relicGoldBright : Theme.text) : Theme.edge
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Config.appearance.customAccent = sw.modelData;
                                                    Config.appearance.flavor = "wallpaper";
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Opacity + Font scale sliders
                            Column {
                                width: parent.width
                                spacing: win.u * 2
                                PxText {
                                    kind: "tiny"
                                    dim: true
                                    text: I18n.t("Непрозрачность панелей", "Panel opacity")
                                }
                                PxSlider {
                                    width: parent.width
                                    from: 0.45
                                    to: 1.0
                                    stepSize: 0.05
                                    value: Config.appearance.opacity
                                    valueScale: 100
                                    suffix: "%"
                                    onMoved: v => Config.appearance.opacity = v
                                }
                            }

                            // Toggles: Blur & Shadows
                            Row {
                                spacing: win.u * 5
                                PxToggle {
                                    text: I18n.t("Размытие", "Blur")
                                    checked: Config.appearance.blur
                                    onToggled: c => Config.appearance.blur = c
                                }
                                PxToggle {
                                    text: I18n.t("Тени", "Shadows")
                                    checked: Config.appearance.shadows
                                    onToggled: c => Config.appearance.shadows = c
                                }
                            }

                            // Extended palette sync (terminals, GTK, Qt, Java Swing)
                            Column {
                                width: parent.width
                                spacing: win.u * 2
                                Item {
                                    width: parent.width
                                    height: Math.max(syncTitle.implicitHeight, syncNowBtn.implicitHeight)
                                    PxText {
                                        id: syncTitle
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        kind: "tiny"
                                        dim: true
                                        text: I18n.t("Синхронизация палитры", "Palette sync") + " · " + (!Config.appearance.themeApps ? I18n.t("выкл", "off") : ThemeExport.settled ? I18n.t("актуально", "synced") : I18n.t("обновление…", "syncing…"))
                                    }
                                    PxButton {
                                        id: syncNowBtn
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        compact: true
                                        kind: "tiny"
                                        icon: "refresh"
                                        enabled: Config.appearance.themeApps
                                        text: I18n.t("Обновить", "Sync")
                                        onClicked: ThemeExport.apply()
                                    }
                                }
                                PxToggle {
                                    text: I18n.t("Красить терминалы и приложения", "Theme terminals & apps")
                                    checked: Config.appearance.themeApps
                                    onToggled: c => Config.appearance.themeApps = c
                                }
                                Flow {
                                    visible: Config.appearance.themeApps
                                    width: parent.width
                                    spacing: win.u * 2
                                    Repeater {
                                        model: [
                                            { "id": "kitty", "label": "kitty" },
                                            { "id": "foot", "label": "foot" },
                                            { "id": "alacritty", "label": "Alacritty" },
                                            { "id": "ghostty", "label": "Ghostty" },
                                            { "id": "gtk3", "label": "GTK 3" },
                                            { "id": "gtk4", "label": "GTK 4" },
                                            { "id": "qt", "label": "Qt" },
                                            { "id": "java-swing", "label": "Java Swing" }
                                        ]
                                        PxButton {
                                            required property var modelData
                                            readonly property bool isOn: !(Config.appearance.disabledTemplates || []).includes(modelData.id)
                                            compact: true
                                            kind: "tiny"
                                            checked: isOn
                                            text: modelData.label
                                            onClicked: {
                                                const cur = (Config.appearance.disabledTemplates || []).slice();
                                                if (isOn)
                                                    Config.appearance.disabledTemplates = cur.concat([modelData.id]);
                                                else
                                                    Config.appearance.disabledTemplates = cur.filter(x => x !== modelData.id);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Right: Saved Rice Presets (scrollable + elided)
                PxBox {
                    id: presetRail
                    anchors.right: parent.right
                    anchors.top: head.bottom
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: win.u * 5
                    anchors.topMargin: win.u * 4
                    anchors.bottomMargin: win.u * 5
                    width: win.u * 144
                    sunken: true

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: win.u * 4
                        clip: true
                        contentWidth: width
                        contentHeight: presetCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: presetCol
                            width: parent.width
                            spacing: win.u * 3

                            PxText {
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Сохранённые наборы", "Saved presets")
                            }
                            Row {
                                width: parent.width
                                spacing: win.u * 2
                                PxField {
                                    id: presetName
                                    width: parent.width - presetSave.implicitWidth - win.u * 2
                                    placeholder: I18n.t("Название темы", "Theme name")
                                    onAccepted: presetSave.clicked()
                                }
                                PxButton {
                                    id: presetSave
                                    compact: true
                                    accent: true
                                    icon: "plus"
                                    enabled: presetName.text.trim() !== ""
                                    onClicked: {
                                        ThemeStudio.savePreset(presetName.text);
                                        presetName.text = "";
                                    }
                                }
                            }
                            PxText {
                                visible: ThemeStudio.statusMsg !== ""
                                width: parent.width
                                wrapMode: Text.Wrap
                                kind: "tiny"
                                color: Theme.accent
                                text: ThemeStudio.statusMsg
                            }
                            Repeater {
                                model: ThemeStudio.presets
                                Row {
                                    id: prow
                                    required property var modelData
                                    width: presetCol.width
                                    spacing: win.u * 2
                                    Rectangle {
                                        width: prow.width - pdel.implicitWidth - win.u * 2
                                        height: pdel.implicitHeight
                                        clip: true
                                        radius: Theme.mosaic ? Theme.radius : 0
                                        color: pMa.containsMouse ? Theme.faceAlt : Theme.face
                                        border.width: 1
                                        border.color: Theme.edge
                                        Row {
                                            anchors.fill: parent
                                            anchors.leftMargin: win.u * 2
                                            anchors.rightMargin: win.u * 2
                                            spacing: win.u * 2
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: win.u * 5
                                                height: win.u * 5
                                                color: prow.modelData.customAccent || Theme.accent
                                                border.width: 1
                                                border.color: Theme.edge
                                            }
                                            PxText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - win.u * 10
                                                elide: Text.ElideRight
                                                kind: "tiny"
                                                text: prow.modelData.name || prow.modelData.slug
                                            }
                                        }
                                        MouseArea {
                                            id: pMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ThemeStudio.applyPreset(prow.modelData)
                                        }
                                    }
                                    PxButton {
                                        id: pdel
                                        compact: true
                                        kind: "tiny"
                                        text: "×"
                                        onClicked: ThemeStudio.deletePreset(prow.modelData.slug)
                                    }
                                }
                            }
                            PxText {
                                visible: ThemeStudio.presets.length === 0
                                width: parent.width
                                wrapMode: Text.Wrap
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Сохрани текущий вид как JSON-пресет — им можно делиться или переключаться в 1 клик.", "Save your current look as a JSON preset to share or switch in 1 click.")
                            }
                        }
                    }
                }
            }

            RightClickGuard {}
        }
    }
}

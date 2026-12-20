pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Umbriel 1.1.0 live HUD: shows active keybind submap (e.g. RESIZE) and/or dynamic
// screencast quick controls. Loaded lazily by shell.qml only while active.
Scope {
    id: root

    readonly property bool hasSubmap: Niri.submap !== ""
    readonly property bool hasCast: Niri.screencastControlled
    readonly property string castLabel: {
        const sc = Niri.screencast;
        if (!sc || typeof sc !== "object")
            return "";
        if (sc.kind === "window")
            return I18n.t("окно", "window");
        if (sc.kind === "output")
            return sc.output || I18n.t("экран", "output");
        if (sc.kind === "follow_window")
            return I18n.t("за окном", "following window");
        if (sc.kind === "follow_output")
            return I18n.t("за экраном", "following output");
        if (sc.kind === "follow_stop")
            return I18n.t("пауза", "paused");
        return "";
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: hud
            required property var modelData
            screen: modelData
            visible: (root.hasSubmap || root.hasCast) && (Niri.focusedOutput === "" || modelData.name === Niri.focusedOutput)

            anchors {
                bottom: true
            }
            margins {
                bottom: (Serp.on ? Serp.px(72) : Theme.u * 26)
            }
            implicitWidth: pill.implicitWidth
            implicitHeight: pill.implicitHeight
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-umbriel-hud"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Item {
                id: pill
                implicitWidth: row.implicitWidth + (Serp.on ? Serp.px(24) : Theme.u * 12)
                implicitHeight: row.implicitHeight + (Serp.on ? Serp.px(14) : Theme.u * 8)

                // Serpantinum frosted pill
                Rectangle {
                    visible: Serp.on
                    anchors.fill: parent
                    radius: Serp.radius
                    color: Serp.solid
                    border.width: 1
                    border.color: Qt.alpha(Serp.accent, 0.55)
                }

                // Classic / Relic / Mephisto pixel box
                PxBox {
                    visible: !Serp.on
                    anchors.fill: parent
                    prominent: true
                    shadow: Config.appearance.shadows
                    color: Theme.panel
                    edgeColor: Theme.accent
                }

                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: Theme.u * 4

                    // Active Submap indicator
                    Row {
                        visible: root.hasSubmap
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.u * 3

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.u * 3
                            height: Theme.u * 3
                            radius: Serp.on ? width / 2 : 0
                            color: Serp.on ? Serp.accent : Theme.accent
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.t("РЕЖИМ: ", "MODE: ") + Niri.submap.toUpperCase()
                            font.bold: true
                            color: Serp.on ? Serp.accent : Theme.accent
                        }
                        PxText {
                            visible: Niri.submap === "resize"
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.t("hjkl / ←↓↑→ размер · C центр · F плав.", "hjkl / ←↓↑→ size · C center · F float")
                            kind: "tiny"
                            dim: true
                        }
                        PxButton {
                            compact: true
                            text: "Esc"
                            onClicked: Niri.setSubmap("reset")
                        }
                    }

                    // Active Dynamic Screencast controls
                    Row {
                        visible: root.hasCast
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.u * 3

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.u * 3
                            height: Theme.u * 3
                            radius: width / 2
                            color: Theme.danger
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.t("ТРАНСЛЯЦИЯ", "CAST") + (root.castLabel ? " · " + root.castLabel : "")
                            font.bold: true
                            color: Theme.danger
                        }
                        PxButton {
                            compact: true
                            text: I18n.t("За окном", "Follow Win")
                            onClicked: Niri.screencastFollowWindow()
                        }
                        PxButton {
                            compact: true
                            text: I18n.t("Экран", "Output")
                            onClicked: Niri.screencastFollowOutput()
                        }
                        PxButton {
                            compact: true
                            text: I18n.t("Стоп", "Clear")
                            onClicked: Niri.screencastClear()
                        }
                    }
                }
            }

            RightClickGuard {}
        }
    }
}

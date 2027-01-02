pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.modules.serp
import qs.services
import qs.widgets

// "Shut down MephistoOS?" dialog.
PanelWindow {
    id: win

    screen: Shell.focusedScreen
    visible: Shell.sessionOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.alpha(Theme.shadow, 0.35)
    WlrLayershell.namespace: "mephistoos-session"
    WlrLayershell.layer: WlrLayer.Overlay
    // takes input: the power menu: a click beside it closes it
    WlrLayershell.keyboardFocus: visible ? (Shell.dev ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None

    property int current: 0
    readonly property var actions: [
        {
            "id": "lock",
            "label": I18n.t("Заблокировать", "Lock"),
            "icon": "lock",
            "key": "L"
        },
        {
            "id": "idle",
            "label": I18n.t("Заставка", "Idle"),
            "icon": "sparkle",
            "key": "I"
        },
        {
            "id": "suspend",
            "label": I18n.t("Сон", "Sleep"),
            "icon": "moon",
            "key": "S"
        },
        {
            "id": "logout",
            "label": I18n.t("Выйти", "Log out"),
            "icon": "logout",
            "key": "E"
        },
        {
            "id": "reboot",
            "label": I18n.t("Перезагрузка", "Restart"),
            "icon": "refresh",
            "key": "R"
        },
        {
            "id": "poweroff",
            "label": I18n.t("Выключение", "Shut down"),
            "icon": "power",
            "key": "P"
        }
    ]

    // the actions themselves live in Shell.sessionAction: logging out, restarting and shutting
    // down open its own dialog (SessionConfirm) whichever way they are picked here
    function run(id) {
        Shell.sessionOpen = false;
        Shell.sessionAction(id);
    }

    // built when it opens (shell.qml: LazyLoader), so the first showing is the creation itself
    Component.onCompleted: if (visible)
        opened()
    onVisibleChanged: if (visible)
        opened()
    function opened() {
        current = 0;
        keys.forceActiveFocus();
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.sessionOpen = false
    }

    BackgroundEffect.blurRegion: Config.appearance.blur && !Serp.on ? blurRegion : null
    Region {
        id: blurRegion
        item: dialog
    }

    PxWindow {
        id: dialog
        glass: true
        opacity: Serp.on ? 0 : 1
        anchors.centerIn: parent
        popupChrome: true
        width: row.implicitWidth + Theme.pad * 2 + Theme.u * 12
        height: titleHeight + col.implicitHeight + Theme.pad * 2 + Theme.u * 14
        title: I18n.t("Завершение работы MephistoOS", "MephistoOS session")
        icon: "power"
        onCloseClicked: Shell.sessionOpen = false


        Item {
            id: keys
            focus: true
            Keys.onPressed: e => {
                // a held key's repeats pick nothing (the dialog after this one ignores them too)
                if (e.isAutoRepeat) {
                    e.accepted = true;
                    return;
                }
                if (e.key === Qt.Key_Escape)
                    Shell.sessionOpen = false;
                else if (e.key === Qt.Key_Left)
                    win.current = (win.current + win.actions.length - 1) % win.actions.length;
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab)
                    win.current = (win.current + 1) % win.actions.length;
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)
                    win.run(win.actions[win.current].id);
                else {
                    // the same key in the Russian layout too (#165): «Д» is L, «Ы» is S…
                    const t = e.text.toUpperCase(), sw = SettingsSearch.swapLayout(e.text).toUpperCase();
                    const a = win.actions.find(a => a.key === t || a.key === sw);
                    if (a)
                        win.run(a.id);
                }
                e.accepted = true;
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: col
            anchors.centerIn: parent
            spacing: Theme.u * 7

            PxText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: I18n.t("Что сделать с компьютером?", "What would you like to do?")
                kind: "title"
            }

            Item {
                width: row.implicitWidth + (dialog.plated ? 16 : 0)
                height: row.implicitHeight + (dialog.plated ? 16 : 0)
                SkinPlate {
                    visible: dialog.plated
                    anchors.fill: parent
                    plate: "fieldRim"
                }
                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: Theme.u * 4
                    Repeater {
                        model: win.actions.length
                        PxButton {
                            id: b
                            required property int index
                            readonly property string actionId: win.actions[index].id
                            readonly property string actionLabel: win.actions[index].label
                            readonly property string actionIcon: win.actions[index].icon
                            readonly property string actionKey: win.actions[index].key
                            readonly property bool selected: win.current === index
                            readonly property bool dangerAction: actionId === "poweroff" || actionId === "reboot"
                            // Uniform equal width across all 6 cards so the grid is 100% symmetrical
                            width: Theme.u * 58
                            height: Theme.u * 62
                            checked: selected
                            danger: actionId === "poweroff"
                            tint: actionId === "poweroff" ? Theme.danger : actionId === "reboot" ? "#f0c45e" : Theme.accent
                            onClicked: win.run(actionId)
                            onHoveredChanged: if (hovered)
                                win.current = index
                            Column {
                                id: btnCol
                                readonly property bool drawnArt: Theme.plates === "classic"
                                readonly property int iconPx: Theme.u * 32
                                readonly property string artFile: b.actionId === "poweroff" ? "power_off.png" : "power_" + b.actionId + ".png"
                                anchors.centerIn: parent
                                spacing: Theme.u * 3
                                Image {
                                    visible: btnCol.drawnArt
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: btnCol.iconPx
                                    height: btnCol.iconPx
                                    source: visible ? Qt.resolvedUrl("../../assets/classic/" + btnCol.artFile) : ""
                                    sourceSize: Qt.size(64, 64)
                                    smooth: btnCol.iconPx !== 64
                                    mipmap: btnCol.iconPx !== 64
                                }
                                PxIcon {
                                    visible: !btnCol.drawnArt
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    name: b.actionIcon
                                    Binding on ink {
                                        when: Theme.mosaic && b.danger
                                        value: "#ffffff"
                                    }
                                    pixel: Theme.u * 2
                                    lineBox: Theme.mosaic ? Theme.u * 15 : 0
                                }
                                PxText {
                                    id: lbl
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: b.actionLabel
                                    color: Theme.mosaic && b.danger ? "#ffffff" : Theme.text
                                }
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: keyLbl.implicitWidth + (dialog.plated ? 12 : 4)
                                    height: keyLbl.implicitHeight + (dialog.plated ? 4 : 0)
                                    color: dialog.plated ? (Qt.rgba(0, 0, 0, 0.35)) : Qt.rgba(0, 0, 0, 0)
                                    border.width: dialog.plated ? 1 : 0
                                    border.color: b.selected ? Qt.rgba(1, 0.93, 0.78, 0.4) : Qt.rgba(1, 1, 1, 0.12)
                                    PxText {
                                        id: keyLbl
                                        anchors.centerIn: parent
                                        text: dialog.plated ? b.actionKey : "[" + b.actionKey + "]"
                                        kind: "tiny"
                                        dim: !b.selected
                                        color: Theme.mosaic && b.danger ? "#ffffff" : b.selected ? (dialog.plated ? "#fff6e0" : b.tint) : Theme.textDim
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    SerpDialogSession {
        anchors.centerIn: parent
        host: win
    }

    RightClickGuard {}
}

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
        opacity: Serp.on ? 0 : 1
        anchors.centerIn: parent
        popupChrome: true
        width: row.implicitWidth + Theme.pad * 2 + Theme.u * 10
        height: titleHeight + col.implicitHeight + Theme.pad * 2 + Theme.u * 12
        title: I18n.t("Завершение работы MephistoOS", "MephistoOS session")
        icon: "power"
        onCloseClicked: Shell.sessionOpen = false

        Image {
            visible: Theme.relic
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../../assets/relic/sanctum_damask_64x64.png") : ""
            fillMode: Image.Tile
            opacity: Theme.relicDark ? 0.55 : 0.08
            smooth: false
            asynchronous: true
        }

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
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.u * 8

            PxText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: I18n.t("Что сделать с компьютером? ♡", "What would you like to do? ♡")
                kind: "title"
            }

            Row {
                id: row
                spacing: Theme.u * 5
                Repeater {
                    model: win.actions
                    PxButton {
                        id: b
                        required property var modelData
                        required property int index
                        // as wide as its word: «Перезагрузка» in full, not «Рестарт» cut to fit
                        width: Math.max(Theme.u * 46, lbl.implicitWidth + Theme.u * 10)
                        height: Math.max(Theme.u * 52, btnCol.implicitHeight + Theme.u * 10)
                        checked: win.current === index
                        danger: modelData.id === "poweroff"
                        onClicked: win.run(modelData.id)
                        onHoveredChanged: if (hovered)
                            win.current = index
                        Column {
                            id: btnCol
                            readonly property bool cozyArt: dialog.cozy
                            readonly property string artFile: b.modelData.id === "poweroff" ? "power_off.png" : "power_" + b.modelData.id + ".png"
                            anchors.centerIn: parent
                            spacing: Theme.u * 3
                            Image {
                                visible: btnCol.cozyArt
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Theme.u * 20
                                height: Theme.u * 20
                                source: visible ? Qt.resolvedUrl("../../assets/classic/" + btnCol.artFile) : ""
                                sourceSize: Qt.size(20, 20)
                                smooth: false
                                mipmap: false
                            }
                            PxIcon {
                                visible: !btnCol.cozyArt
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: b.modelData.icon
                                pixel: Theme.u * 2
                            }
                            PxText {
                                id: lbl
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: b.modelData.label
                                color: btnCol.cozyArt && b.checked && !b.danger ? Theme.selectText : Theme.text
                            }
                            PxText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "[" + b.modelData.key + "]"
                                kind: "tiny"
                                dim: !(btnCol.cozyArt && b.checked && !b.danger)
                                color: btnCol.cozyArt && b.checked && !b.danger ? Theme.selectText : Theme.textDim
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

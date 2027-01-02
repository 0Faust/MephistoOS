pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.config
import qs.modules.serp
import qs.services
import qs.widgets

// Polkit authentication agent.
Scope {
    id: root

    // re-created on demand so we can take over the session slot from a fallback agent
    LazyLoader {
        id: agentLoader
        active: true
        PolkitAgent {}
    }
    readonly property var agent: agentLoader.item
    readonly property var flow: agent ? agent.flow : null
    readonly property bool registered: agent ? agent.isRegistered : false

    function reregister() {
        agentLoader.active = false;
        Qt.callLater(() => agentLoader.active = true);
    }
    Component.onCompleted: Shell.polkitReregister = reregister
    onRegisteredChanged: Shell.polkitRegistered = registered
    // a password asked: the keys on screen keep quiet (services/KeyCast)
    readonly property bool asking: !!agent && agent.isActive && !!flow
    onAskingChanged: {
        KeyCast.polkitOpen = asking;
        Shell.polkitAsking = asking;
    }

    // PAM says nothing of a wrong password itself: the field only went empty. What it does say (the
    // account is locked for ten minutes after three misses) goes first
    property bool refused: false
    onFlowChanged: refused = false
    readonly property string said: flow && flow.supplementaryMessage ? flow.supplementaryMessage
        : refused ? I18n.t("Пароль не подошёл, попробуйте ещё раз", "That password didn't work, try again") : ""
    readonly property bool saidError: refused || !!(flow && flow.supplementaryIsError)

    LazyLoader {
        id: winLoader
        active: root.asking
        PanelWindow {
            id: win

            // over the setup wizard: on the screen its questions (and the keyboard) are on
            screen: Shell.setupLocked && Shell.setupHost ? Shell.setupHost : Shell.focusedScreen
            visible: root.asking
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: Qt.alpha(Theme.shadow, 0.35)
        WlrLayershell.namespace: "mephistoos-polkit"
        WlrLayershell.layer: WlrLayer.Overlay
        // takes input: the password dialog
        WlrLayershell.keyboardFocus: visible ? (Shell.dev ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None

        onVisibleChanged: if (visible) {
            field.text = "";
            field.focusField();
            focusLater.restart();
        }
        Timer {
            id: focusLater
            interval: 60
            onTriggered: if (win.visible)
                field.focusField()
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
            width: Theme.u * 200
            height: titleHeight + col.implicitHeight + Theme.pad * 2 + Theme.u * 8
            title: I18n.t("Нужен пароль", "Password required")
            icon: "lock"
            onCloseClicked: root.flow.cancelAuthenticationRequest()

            Column {
                id: col
                width: parent.width
                spacing: Theme.u * 5

                Row {
                    spacing: Theme.u * 5
                    width: parent.width
                    Image {
                        visible: dialog.cozy
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.u * 32
                        height: Theme.u * 32
                        source: visible ? Qt.resolvedUrl("../../assets/classic/power_lock.png") : ""
                        sourceSize: Qt.size(32, 32)
                        smooth: false
                        mipmap: false
                    }
                    PxIcon {
                        visible: !dialog.cozy
                        name: "warn"
                        pixel: Theme.u * 2
                    }
                    PxText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - (dialog.cozy ? Theme.u * 38 : Theme.u * 30)
                        text: root.flow ? root.flow.message : ""
                        wrapMode: Text.Wrap
                    }
                }
                PxText {
                    visible: text !== ""
                    width: parent.width
                    text: root.flow ? root.flow.actionId : ""
                    kind: "tiny"
                    dim: true
                    elide: Text.ElideMiddle
                }
                PxText {
                    text: root.flow ? (root.flow.inputPrompt || I18n.t("Пароль:", "Password:")) : ""
                }
                PxField {
                    id: field
                    keepFocus: true
                    width: parent.width
                    password: !(root.flow && root.flow.responseVisible)
                    enabled: root.flow && root.flow.isResponseRequired
                    onEnabledChanged: if (enabled && win.visible)
                        field.focusField()
                    onTextChanged: if (text !== "")
                        root.refused = false
                    onAccepted: if (text !== "")
                        root.flow.submit(text)
                    onKeyPressed: e => {
                        if (e.key === Qt.Key_Escape) {
                            root.flow.cancelAuthenticationRequest();
                            e.accepted = true;
                        }
                    }
                }
                PxText {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: root.said
                    color: root.saidError ? Theme.danger : Theme.textDim
                }
                Row {
                    anchors.right: parent.right
                    spacing: Theme.u * 4
                    PxButton {
                        text: I18n.t("Отмена", "Cancel")
                        onClicked: root.flow.cancelAuthenticationRequest()
                    }
                    PxButton {
                        text: "OK"
                        accent: true
                        enabled: field.text !== "" && !!(root.flow && root.flow.isResponseRequired)
                        onClicked: if (field.text !== "")
                            root.flow.submit(field.text)
                    }
                }
            }
        }

        SerpDialogPolkit {
            anchors.centerIn: parent
            flow: root.flow
            field: field
            said: root.said
            saidError: root.saidError
        }

        RightClickGuard {}

        Connections {
            target: root.flow
            ignoreUnknownSignals: true
            function onAuthenticationFailed() {
                field.text = "";
                root.refused = true;
            }
        }
    }
    }
}

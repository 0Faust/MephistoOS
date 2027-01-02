pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// The setup wizard, like macOS's Setup Assistant: one question a screen, big and centred,
// "Back" and "Continue", calm transitions (SetupAssistant.qml, the course in SetupFlow.qml).
// Only what one can't start without; everything else lives in Settings.
//
// Always full screen: it covers every screen (layer shell, overlay), takes the keyboard and
// holds the desktop (Shell.setupLocked: no Start, launcher, Settings, menus or shell hotkeys)
// and niri's own keys too (a shortcut inhibitor: Mod+T, Mod+Q, workspaces… wait; only the
// binds marked allow-inhibiting=false — media keys, Mod+Escape — still go to niri).
// The first run has no way out on screen: the questions to the end. The way out for when it
// is broken: `mephisto setup skip` from a text console, and when the questions themselves
// fail to load, the screens are let go at once. Opened again from Settings or `mephisto
// setup` it is the same full screen, with "Close" and Esc.
Scope {
    id: root

    SetupFlow {
        id: flow
    }

    // ---- the admin password (#62): pkexec asks through a polkit agent while the covers hold the
    // keyboard. The shell's own dialog comes up over them (modules/polkit: same overlay, on the
    // host screen) — and the covers let the keyboard go until it is answered: niri hands exclusive
    // focus to the oldest overlay that asks for it, so otherwise the keys stay with the questions.
    // Another agent holds the session (polkit-gnome, hyprpolkitagent…): its window is an ordinary
    // one, under any overlay — the covers step down below the windows while the install waits.
    readonly property bool foreignAuth: flow.installState.authWait && !Shell.polkitRegistered
    readonly property bool keysAway: Shell.polkitAsking || foreignAuth
    Binding {
        target: Shell
        property: "setupHost"
        value: Shell.setupLocked ? flow.host : null
    }

    // ---- every screen covered, the questions on one of them ----
    Variants {
        model: Shell.setupLocked ? Shell.screens : []

        PanelWindow {
            id: cover

            required property var modelData
            readonly property bool hosting: modelData === flow.host
            Component.onCompleted: Shell.setupCovers++
            Component.onDestruction: Shell.setupCovers--

            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: Theme.desk
            WlrLayershell.namespace: "mephistoos-setup"
            WlrLayershell.layer: root.foreignAuth ? WlrLayer.Bottom : WlrLayer.Overlay
            // takes input: the wizard holds the desktop until it is done (or closed, opened again);
            // the keys go to the questions (dev runs sit next to a live session: on demand) —
            // except while a password is asked (root.keysAway)
            WlrLayershell.keyboardFocus: hosting && !root.keysAway ? (Shell.dev ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None

            // niri's own keys wait too (Mod+T would open a terminal nobody sees under the
            // cover). Mod+Escape (toggle-keyboard-shortcuts-inhibit) switches the inhibitor
            // off; it is asked for again at once — a frozen shell can't, so there Mod+Escape
            // still gives niri back (dev runs sit next to a live session: never)
            ShortcutInhibitor {
                id: inhibitor
                property bool seen: false
                property bool rearming: false
                window: cover
                enabled: cover.hosting && !Shell.dev && !rearming && !root.keysAway
                onActiveChanged: {
                    if (active)
                        seen = true;
                    else if (seen && enabled)
                        rearm();
                }
                onCancelled: rearm()
                function rearm() {
                    seen = false;
                    rearming = true;
                    rearmTimer.restart();
                }
            }
            Timer {
                id: rearmTimer
                interval: 300
                onTriggered: inhibitor.rearming = false
            }

            // what the screen shows
            Item {
                id: scene
                anchors.fill: parent

                // Atmospheric MephistoOS studio backdrop: deep desk gradient with subtle bottom accent wash
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Theme.mix(Theme.desk, "#000000", Theme.dark ? 0.38 : 0.04)
                        }
                        GradientStop {
                            position: 0.6
                            color: Theme.desk
                        }
                        GradientStop {
                            position: 1.0
                            color: Theme.mix(Theme.desk, Theme.accent, Theme.dark ? 0.14 : 0.09)
                        }
                    }
                }
                // Crisp top accent hairline across the viewport
                Rectangle {
                    height: 2
                    color: Qt.alpha(Theme.accent, 0.55)
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                    }
                }
                // Top brand header bar (MephistoOS identity)
                Row {
                    visible: Shell.setupOpen
                    spacing: Theme.u * 4
                    anchors {
                        top: parent.top
                        left: parent.left
                        margins: Theme.u * 8
                    }
                    PxBox {
                        height: Theme.u * 13
                        width: brandRow.implicitWidth + Theme.u * 8
                        color: Theme.mix(Theme.face, Theme.desk, 0.35)
                        outline: true
                        edgeColor: Qt.alpha(Theme.accent, 0.55)
                        Row {
                            id: brandRow
                            anchors.centerIn: parent
                            spacing: Theme.u * 3
                            Rectangle {
                                width: Theme.u * 3
                                height: Theme.u * 3
                                radius: width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.accent
                            }
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                font.bold: true
                                text: "MEPHISTO OS"
                            }
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                kind: "tiny"
                                dim: true
                                text: "·  " + I18n.t("МАСТЕР НАСТРОЙКИ", "SETUP WIZARD")
                            }
                        }
                    }
                }
                // the questions (their own file: when it fails, the screens are let go)
                Loader {
                    id: questions
                    anchors.fill: parent
                    active: cover.hosting && Shell.setupOpen
                    source: "SetupAssistant.qml"
                    onLoaded: {
                        item.wizard = flow;
                        item.screenName = cover.modelData.name;
                        flow.assistant = item;
                    }
                    onStatusChanged: if (status === Loader.Error) {
                        console.warn("setup wizard: the questions did not load — the desktop is let go");
                        flow.close();
                    }
                }

                // another screen: where the questions are, and a way to bring them here
                Column {
                    visible: !cover.hosting && Shell.setupOpen
                    anchors.centerIn: parent
                    width: Math.min(parent.width - Theme.u * 24, Theme.u * 200)
                    spacing: Theme.u * 8
                    MephistoLogo {
                        anchors.horizontalCenter: parent.horizontalCenter
                        pixel: Theme.u * 2
                        fontSize: Theme.sizeHuge
                    }
                    PxText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        kind: "title"
                        text: I18n.t("Настройка идёт на экране ", "Setting up on screen ") + (flow.host ? flow.host.name : "")
                    }
                    PxButton {
                        anchors.horizontalCenter: parent.horizontalCenter
                        icon: "monitor"
                        text: I18n.t("Продолжить на этом экране", "Continue on this screen")
                        onClicked: flow.hostName = cover.modelData.name
                    }
                }

                // opened again (from Settings, `mephisto setup`): "Close" and Esc, on every screen.
                // The first run: «Skip setup» (a plain desktop, see SetupFlow.skipAll)
                PxButton {
                    visible: Shell.setupOpen && !Shell.setupFirstRun
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Theme.u * 8
                    compact: true
                    flat: true
                    icon: "close"
                    text: I18n.t("Закрыть", "Close")
                    onClicked: flow.close()
                }
                PxButton {
                    visible: Shell.setupFirstRun
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Theme.u * 8
                    compact: true
                    flat: true
                    icon: "close"
                    text: I18n.t("Пропустить настройку", "Skip setup")
                    onClicked: flow.skipAll()
                }
                PxText {
                    visible: Shell.setupFirstRun
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.u * 6
                    kind: "tiny"
                    dim: true
                    opacity: 0.7
                    text: I18n.t("Мастер не отвечает? Ctrl+Alt+F3, войди и набери: mephisto setup skip", "Wizard stuck? Ctrl+Alt+F3, log in and type: mephisto setup skip")
                }
            }
            Shortcut {
                sequence: "Escape"
                enabled: cover.hosting && Shell.setupOpen && !Shell.setupFirstRun
                onActivated: flow.close()
            }
            RightClickGuard {}
        }
    }
}

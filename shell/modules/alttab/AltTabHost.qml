pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.modules.serp
import qs.services
import qs.widgets

// The Alt+Tab switcher (services/AltTab) on the screen Alt+Tab was pressed on.
// It exists only while it is shown, so a quick Alt+Tab tap never takes the
// keyboard from the app. Keys: Tab / arrows move, Enter or letting Alt go
// picks, Esc cancels, Delete closes the highlighted window; the mouse picks too, and a
// click beside the switcher (on any screen) cancels it.
// The nested session uses the MephistoOS pixel switcher for both approved skins.
Scope {
    LazyLoader {
        active: AltTab.shown
        PanelWindow {
            id: win

            screen: Shell.screenByName(AltTab.screenName) || Shell.focusedScreen
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // takes input: the whole screen — a click beside the switcher cancels it (`outside`);
            // the settings' preview (demo) takes clicks on the switcher only
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            mask: AltTab.demo ? stageOnly : null
            Region {
                id: stageOnly
                item: stage
            }
            WlrLayershell.namespace: "mephistoos-alttab"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: AltTab.demo ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

            function appName(w) {
                const e = w && w.app_id ? DesktopEntries.heuristicLookup(w.app_id) : null;
                return e ? e.name : (w && w.app_id ? w.app_id : "?");
            }
            function place(w) {
                const ws = w ? Niri.workspaceById(w.workspace_id) : null;
                if (!ws)
                    return "";
                const names = Config.workspaces.names || {};
                const rawName = ws.name && ws.name !== String(ws.idx) ? ws.name : "";
                const name = names[ws.output + ":" + ws.idx] || rawName || "";
                return (name ? name : I18n.t("стол ", "desk ") + ws.idx) + (Quickshell.screens.length > 1 ? " · " + ws.output : "");
            }

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Component.onCompleted: forceActiveFocus()
                Window.onActiveChanged: if (Window.active) forceActiveFocus()

                function received(name) {
                    AltTab.inputReceipt = AltTab.serial + ":" + name;
                }
                Keys.onPressed: e => {
                    const k = e.key;
                    if (e.modifiers & (AltTab.modKey === "meta" ? Qt.MetaModifier : Qt.AltModifier))
                        AltTab.altSeen();
                    if (k === Qt.Key_Escape) {
                        keys.received("Escape");
                        AltTab.cancel();
                    } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                        keys.received("confirm");
                        AltTab.commit();
                    } else if (k === Qt.Key_Tab || k === Qt.Key_Right || k === Qt.Key_Down)
                        AltTab.select((AltTab.index + 1) % AltTab.items.length);
                    else if (k === Qt.Key_Backtab || k === Qt.Key_Left || k === Qt.Key_Up)
                        AltTab.select((AltTab.index - 1 + AltTab.items.length) % AltTab.items.length);
                    else if (k === Qt.Key_Delete && AltTab.current && AltTab.mode === "windows")
                        AltTab.closeItem(AltTab.current.id);
                    else
                        return;
                    e.accepted = true;
                }
                // the fallback when the keyboard watcher is not allowed to read keys
                Keys.onReleased: e => {
                    const mod = AltTab.modKey === "meta" ? [Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R] : [Qt.Key_Alt, Qt.Key_AltGr];
                    if (AltTab.modKey !== "manual" && mod.includes(e.key)) {
                        if (!AltTab.demo) {
                            keys.received("release");
                            AltTab.commit();
                        }
                        e.accepted = true;
                    }
                }
            }

            SerpBackdrop {
                id: serpBack
                screenName: win.screen ? win.screen.name : ""
                active: Serp.on && Serp.glassOn
            }
            MouseArea {
                id: outside
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: AltTab.cancel()
            }
            Item {
                id: stage
                property real _slideY: Motion.still ? 0 : -8
                anchors.centerIn: parent
                width: Math.min(implicitWidth, win.width - Theme.u * 16)
                height: implicitHeight
                implicitWidth: viewLoader.item ? viewLoader.item.implicitWidth : 0
                implicitHeight: viewLoader.item ? viewLoader.item.implicitHeight : 0
                opacity: Motion.still ? 1 : 0
                transform: Translate {
                    y: stage._slideY
                }
                Component.onCompleted: if (!Motion.still)
                    stageIn.restart()
                ParallelAnimation {
                    id: stageIn
                    OpacityAnimator {
                        target: stage
                        from: 0
                        to: 1
                        duration: Motion.ms(140)
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: stage
                        property: "_slideY"
                        from: -8
                        to: 0
                        duration: Motion.ms(150)
                        easing.type: Easing.OutCubic
                    }
                }
                // a click on the switcher between its cards is not one beside it
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }
                Loader {
                    id: viewLoader
                    anchors.fill: parent
                    sourceComponent: Serp.on ? serpAltTabComp : angelAltTabComp
                }
                Component {
                    id: angelAltTabComp
                    AltTabPixel {
                        host: win
                    }
                }
                Component {
                    id: serpAltTabComp
                    SerpAltTab {
                        host: win
                        backdrop: serpBack
                    }
                }
            }
            RightClickGuard {}
        }
    }
    // the other screens: a click there cancels it too (nothing drawn, gone with the switcher)
    Variants {
        model: AltTab.shown && !AltTab.demo ? Shell.screens.filter(s => s !== (Shell.screenByName(AltTab.screenName) || Shell.focusedScreen)) : []
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // takes input: a click anywhere here cancels the switcher
            WlrLayershell.namespace: "mephistoos-alttab-outside"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: AltTab.cancel()
            }
            RightClickGuard {}
        }
    }
}

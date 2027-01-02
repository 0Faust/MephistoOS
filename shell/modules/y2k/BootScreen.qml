pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// The loading screen with the startup chime, each theme's own (`look`): the cat's desk, a rose
// window, lava in the stone, a drop of light, tiles. Once per login (a marker in
// $XDG_RUNTIME_DIR, so crash restarts and `mephisto restart` skip it), on the screens picked in
// Settings → Loading screen. A click skips it.
// The login starts black: a cover goes up with the shell's very first windows and holds a
// second (the desktop loads under it, the sound player starts), then the show plays in the
// same window — the desktop is never seen before it. The marker used to be checked by a
// process whose answer came ~0.7 s after the desktop was drawn (2026-10-08).
Scope {
    id: root

    property real p: 0                       // 0..1 through the show
    readonly property string look: Theme.serp ? "../serp/SerpBoot.qml" : Theme.mosaic ? "MosaicBoot.qml" : Theme.relic ? "RelicBoot.qml" : Theme.mephisto ? "MephistoBoot.qml" : "ClassicBoot.qml"
    // MEPHISTO_DEV_BOOT=1: a dev instance does it too
    readonly property bool allowed: !Shell.dev || Quickshell.env("MEPHISTO_DEV_BOOT") === "1"

    function maybeStart() {
        if (!Shell.bootCover || cover.running || !Config.ready)
            return;
        if (Config.boot.screen && !Motion.still)
            Shell.bootOpen = true;           // the same windows: no gap between the black and the show
        Shell.bootCover = false;
    }
    function finish() {
        run.stop();
        cover.stop();
        Shell.bootCover = false;
        Shell.bootOpen = false;
    }

    // the first start of this login, known at once (a blocking read, no process)
    FileView {
        id: marker
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/mephistoos-booted"
        blockLoading: true
        blockWrites: true
        printErrors: false
    }
    Component.onCompleted: {
        if (!allowed)
            return;
        marker.text();                       // the read happens here: `loaded` says it is there
        if (marker.loaded)
            return;
        marker.setText("1\n");
        Shell.bootCover = true;
        cover.start();
    }
    // a second of black from its first frame (or 2.5 s from the start if no frame ever comes)
    Timer {
        id: cover
        interval: 2500
        onTriggered: root.maybeStart()
    }
    Connections {
        target: Shell
        function onBootCoverShownChanged() {
            if (Shell.bootCoverShown && Shell.bootCover) {
                cover.interval = 1000;
                cover.restart();
            }
        }
    }
    Connections {
        target: Config
        function onReadyChanged() {
            // the show is off: the black goes as soon as the settings say so
            if (Config.ready && Shell.bootCover && (!Config.boot.screen || Motion.still))
                root.finish();
            root.maybeStart();
        }
    }
    Connections {
        target: Shell
        function onBootOpenChanged() {
            if (!Shell.bootOpen)
                return;
            root.p = 0;
            run.restart();                   // its chime: Sounds.playBoot
        }
    }
    SequentialAnimation {
        id: run
        NumberAnimation {
            target: root
            property: "p"
            from: 0
            to: 1
            duration: Motion.ms(2500)
        }
        ScriptAction {
            script: root.finish()
        }
    }

    Variants {
        // before the settings are read every screen is covered (at login nothing streams yet)
        model: Shell.bootOpen || Shell.bootCover ? (Config.ready ? Shell.bootScreens : Shell.screens) : []

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                // a look that opens the desktop has the whole window to itself
                visible: !(Shell.bootOpen && look.item && look.item.opensDesktop)
                opacity: look.item ? look.opacity : 1
            }
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: the boot screen: a click skips it
            WlrLayershell.namespace: "mephistoos-boot"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            // the first frame out: the desktop may come up under it
            Connections {
                target: Shell.bootCoverShown ? null : coverProbe.Window.window
                function onFrameSwapped() {
                    Shell.bootCoverShown = true;
                }
            }
            Item {
                id: coverProbe
            }

            // the theme's own show; it opens the desktop under it by itself, or just fades
            Loader {
                id: look
                anchors.fill: parent
                active: Shell.bootOpen
                // only now: under the black cover the settings, and so the theme, aren't read yet
                function build() {
                    if (active)
                        setSource(Qt.resolvedUrl(root.look), {
                            "screenName": win.modelData.name
                        });
                }
                onActiveChanged: build()
                Component.onCompleted: build()
                opacity: !item ? 0 : item.opensDesktop || root.p < 0.9 ? 1 : Math.max(0, 1 - (root.p - 0.9) * 10)
                Binding {
                    target: look.item
                    property: "p"
                    value: root.p
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.finish()
            }
            RightClickGuard {}
        }
    }
}

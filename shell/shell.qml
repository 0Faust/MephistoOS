//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.modules
import qs.modules.background
import qs.modules.alttab
import qs.modules.mission
import qs.modules.bar
import qs.modules.serp
import qs.modules.workspace
import qs.modules.island
import qs.modules.halo
import qs.modules.capture
import qs.modules.clipboard
import qs.modules.convert
import qs.modules.keycast
import qs.modules.keysheet
import qs.modules.launcher
import qs.modules.lens
import qs.modules.lenssearch
import qs.modules.polkit
import qs.modules.quicklook
import qs.modules.settings
import qs.modules.skinpicker
import qs.modules.wallpicker
import qs.modules.notifications
import qs.modules.osd
import qs.modules.lock
import qs.modules.session
import qs.modules.y2k
import qs.widgets

// MephistoOS — real MephistoOS shell, adapted to Umbriel via the adapter.
ShellRoot {
    id: root
    settings.watchFiles: Quickshell.env("MEPHISTO_DEV") === "1"
    // Defer secondary overlay loaders until after Theme/Config/Bar finish startup
    // so no secondary singleton can trigger recursive Theme creation.
    property bool overlaysReady: false
    Timer {
        interval: 600
        running: true
        onTriggered: root.overlaysReady = true
    }
    // Reclaim one-shot startup parse/init garbage once the desktop settles
    Timer {
        interval: 8000
        running: true
        onTriggered: gc()
    }

    Component.onCompleted: Clipboard.history
    Component.onDestruction: {
        Config.persist();
        Save.persist();
    }

    // from the very first moment, never behind a loader: it decides by itself whether this login
    // gets a show, and covers the desktop before it is seen
    BootScreen {}
    Background {}
    Loader {
        active: !Serp.on
        sourceComponent: Bar {}
    }
    LazyLoader {
        active: Serp.on
        SerpWindows {}
    }
    LazyLoader {
        active: AltTab.shown
        AltTabHost {}
    }
    MissionControl {}
    Ipc {}
    LazyLoader {
        // after the boot screen, never over it
        active: Notifs.popups.length > 0 && !Shell.setupLocked && !Shell.bootOpen && !Shell.bootCover
        NotificationPopups {}
    }
    Loader {
        active: !Serp.on
        sourceComponent: Osd {}
    }
    LazyLoader {
        active: Niri.submap !== "" || Niri.screencastControlled
        UmbrielHud {}
    }
    Lock {}
    LazyLoader {
        active: DemoGuard.message !== ""
        DemoBanner {}
    }
    IslandProbe {}
    IslandEar {}
    HaloHost {}
    LazyLoader {
        active: !!ShotEdit.thumb
        ShotPreview {}
    }
    LazyLoader {
        active: ShotPins.pins.length > 0
        ShotPins {}
    }

    Loader {
        active: ShotEdit.editing
        sourceComponent: ShotEditor {}
    }
    LazyLoader {
        active: root.overlaysReady
        DesktopFeatures {}
    }

    // Sync skin from adapter only when `mephisto-ctl theme ...` actually changes
    // Niri.state.theme — never clobber the user's skin choice from SkinPicker / Settings.
    property string _lastAdapterTheme: ""
    Connections {
        target: Niri
        function onStateChanged() {
            const theme = Niri.state ? Niri.state.theme : "";
            if (theme !== "classic" && theme !== "relic" && theme !== "mephisto" && theme !== "serp" && theme !== "mosaic")
                return;
            if (root._lastAdapterTheme === "") {
                const skin = Config.settingsUi.skin;
                if (skin === "classic" || skin === "relic" || skin === "mephisto" || skin === "serp" || skin === "mosaic") {
                    root._lastAdapterTheme = skin;
                    if (skin !== theme)
                        Niri.setTheme(skin);
                } else {
                    root._lastAdapterTheme = theme;
                }
                return;
            }
            if (theme !== root._lastAdapterTheme) {
                root._lastAdapterTheme = theme;
                if (Config.settingsUi.skin !== theme)
                    Config.settingsUi.skin = theme;
            }
        }
    }
    Connections {
        target: Config.settingsUi
        function onSkinChanged() {
            const skin = Config.settingsUi.skin;
            if (skin !== "classic" && skin !== "relic" && skin !== "mephisto" && skin !== "serp" && skin !== "mosaic")
                return;
            if (skin === root._lastAdapterTheme)
                return;
            root._lastAdapterTheme = skin;
            Niri.setTheme(skin);
        }
    }
}

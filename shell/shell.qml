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
import qs.modules.workspace
import qs.modules.island
import qs.modules.halo
import qs.modules.capture
import qs.modules.chalk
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
import qs.modules.sidebar
import qs.modules.skinpicker
import qs.modules.themestudio
import qs.modules.wallpicker
import qs.modules.notifications
import qs.modules.osd
import qs.modules.lock
import qs.modules.session
import qs.widgets

// MephistoOS — real AngelOS shell, adapted to Umbriel via the adapter.
ShellRoot {
    id: root
    settings.watchFiles: Quickshell.env("ANGELOS_DEV") === "1"
    // Defer secondary overlay loaders until after Theme/Config/Bar finish startup
    // so no secondary singleton can trigger recursive Theme creation.
    property bool overlaysReady: false
    Timer {
        interval: 600
        running: true
        onTriggered: root.overlaysReady = true
    }

    Background {}
    Bar {}
    AltTabHost {}
    MissionControl {}
    // The real AngelOS Start: one overlay per screen, opened by the Start
    // button (Shell.toggleStart), closed by Esc or a click outside.
    StartOverlay {}
    Ipc {}
    // Settings opens over the desk (P5 look) or as a window, as AngelOS chooses.
    Loader {
        active: SettingsLook.overDesk
        sourceComponent: SettingsOverlay {}
    }
    Loader {
        active: !SettingsLook.overDesk
        sourceComponent: SettingsWindow {}
    }
    NotificationPopups {}
    Osd {}
    Lock {}
    SessionMenu {}
    SessionConfirm {}
    DemoBanner {}
    IslandProbe {}
    IslandEar {}
    HaloHost {}
    // Screenshot preview, editor & pinned screenshots
    ShotPreview {}
    Loader {
        active: ShotEdit.editing
        sourceComponent: ShotEditor {}
    }
    ShotPins {}
    // Launcher & Clipboard overlays (Stage 4 Phase C)
    Loader {
        active: Shell.launcherOpen
        sourceComponent: Launcher {}
    }
    Loader {
        active: Shell.clipboardOpen
        sourceComponent: ClipboardPicker {}
    }
    Loader {
        active: root.overlaysReady
        sourceComponent: WorkspaceFx {}
    }
    Loader {
        active: root.overlaysReady && Sidebar.open
        sourceComponent: SidebarHost {}
    }
    Loader {
        active: root.overlaysReady && KeySheet.shown
        sourceComponent: KeySheetWindow {}
    }
    Loader {
        active: root.overlaysReady && WallPicker.open
        sourceComponent: WallPickerWindow {}
    }
    Loader {
        active: root.overlaysReady && Shell.skinPickerOpen
        sourceComponent: SkinPickerWindow {}
    }
    Loader {
        active: root.overlaysReady && Lens.open
        sourceComponent: LensOverlay {}
    }
    Loader {
        active: root.overlaysReady && LensSearch.open
        sourceComponent: LensWindow {}
    }
    Loader {
        active: root.overlaysReady && (Chalk.held || Chalk.shown)
        sourceComponent: ChalkOverlay {}
    }
    Loader {
        active: root.overlaysReady && QuickLook.open
        sourceComponent: QuickLookWindow {}
    }
    Loader {
        active: root.overlaysReady && Convert.open
        sourceComponent: ConvertRing {}
    }
    Loader {
        active: root.overlaysReady && ThemeStudio.open
        sourceComponent: ThemeStudioWindow {}
    }
    Loader {
        active: root.overlaysReady && KeyCast.on
        sourceComponent: KeyCastOverlay {}
    }
    Loader {
        active: root.overlaysReady && !DemoGuard.nested
        sourceComponent: PolkitDialog {}
    }

    // The adapter owns the theme. Keep the AngelOS skin in step with it so a
    // `mephisto-ctl theme relic|classic` switches the real panel.
    Connections {
        target: Niri
        function onStateChanged() {
            const theme = Niri.state ? Niri.state.theme : "";
            if (theme !== "classic" && theme !== "relic")
                return;
            if (Config.settingsUi.skin !== theme)
                Config.settingsUi.skin = theme;
        }
    }
}

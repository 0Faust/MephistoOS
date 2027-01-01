import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import qs.modules
import qs.modules.aihub
import qs.modules.capture
import qs.modules.chalk
import qs.modules.convert
import qs.modules.idle
import qs.modules.installer
import qs.modules.keysheet
import qs.modules.lens
import qs.modules.lenssearch
import qs.modules.modes
import qs.modules.phonelink
import qs.modules.polkit
import qs.modules.projects
import qs.modules.quicklook
import qs.modules.quickshare
import qs.modules.session
import qs.modules.settings
import qs.modules.sidebar
import qs.modules.skinpicker
import qs.modules.themestudio
import qs.modules.voxtype
import qs.modules.wallpicker
import qs.modules.workspace
import qs.modules.y2k

Scope {
    id: scope

    // Smart Focus Mode (Umbriel runtime dim_unfocused) & Laptop Battery Autonomy (pause 144Hz screen FX)
    property bool _focusDimApplied: false
    property string _batterySavedFx: ""

    LazyLoader {
        active: Sidebar.enabled
        SidebarHost {}
    }
    WorkspaceFx {}
    VoxIndicator {}
    IdleScreen {}
    AwakeKeeper {}
    SleepFade {}
    LazyLoader {
        active: !DemoGuard.nested
        PolkitDialog {}
    }
    LazyLoader {
        active: !DemoGuard.nested && !!AskPass.current
        AskPassDialog {}
    }
    LazyLoader {
        active: !DemoGuard.nested
        BtAuthDialog {}
    }
    LazyLoader {
        active: !DemoGuard.nested
        WifiAuthDialog {}
    }
    LazyLoader {
        active: Shell.setupLocked || (Config.ready && !Config.setup.complete)
        SetupWizard {}
    }
    LazyLoader {
        active: !!Shell.installer
        Installer {}
    }
    PluginHost {}
    PrivacyCast {}
    LazyLoader {
        active: Shell.bootOpen || Shell.bootCover
        BootScreen {}
    }
    LazyLoader {
        active: Lens.open
        LensOverlay {}
    }
    LazyLoader {
        active: Chalk.shown
        ChalkOverlay {}
    }
    LiveCropOverlays {}
    // these two build their window when it opens and keep it a while by themselves (Linger):
    // a loader around them threw it away at once, closing animation and all
    KeySheetWindow {}
    WallPickerWindow {}
    LazyLoader {
        active: Shell.skinPickerOpen
        SkinPickerWindow {}
    }
    LazyLoader {
        active: Modes.open
        ModesWindow {}
    }
    LazyLoader {
        active: AiHub.open
        AiHubWindow {}
    }
    LazyLoader {
        active: ProjectsHub.open
        ProjectsWindow {}
    }
    LazyLoader {
        active: ThemeStudio.open
        ThemeStudioWindow {}
    }
    LazyLoader {
        active: PhoneLink.open
        PhoneLinkWindow {}
    }
    LazyLoader {
        active: LiveCrops.pickerVisible
        WindowCropPicker {}
    }
    LazyLoader {
        active: QuickShare.sheetOpen
        ShareSheet {}
    }
    LazyLoader {
        active: LensSearch.open
        LensWindow {}
    }
    LazyLoader {
        active: QuickLook.open
        QuickLookWindow {}
    }
    LazyLoader {
        active: Convert.open
        ConvertRing {}
    }
    IpcEvents {}
    LazyWindows {}

    // Keep dynamically loaded settings pages visible to Quickshell's static
    // QML importer. Without these type anchors, pages loaded later through a
    // Loader report "PxPositionPicker/BarLayoutEditor is not a type" (same for
    // the simple view's tiles and the settings previews).
    Component {
        id: positionPickerTypeAnchor
        PxPositionPicker {}
    }
    Component {
        id: barLayoutEditorTypeAnchor
        BarLayoutEditor {}
    }
    Component {
        id: startTunerTypeAnchor
        StartTuner {}
    }
    Component {
        id: textAreaTypeAnchor
        PxTextArea {}
    }
    Component {
        id: tileTypeAnchor
        PxTile {}
    }
    Component {
        id: previewTypeAnchor
        PxPreview {}
    }
    Component {
        id: grimoirePhotoTypeAnchor
        GrimoirePhoto {}
    }
    Component {
        id: fastfetchPreviewTypeAnchor
        FastfetchPreview {}
    }
    // the setup wizard's gloss and effects (its questions are loaded from a file)
    Component {
        id: setupGlossTypeAnchor
        SetupGloss {}
    }
    Component {
        id: setupFxTypeAnchor
        SetupFx {}
    }

    Connections {
        target: Timers
        function onFocusActiveChanged() {
            if (!Niri.ready)
                return;
            if (Timers.focusActive) {
                if (Config.umbriel.dimUnfocused < 0.55) {
                    scope._focusDimApplied = true;
                    Niri.configSet("animation.dim_unfocused.dim", "0.55");
                }
            } else if (scope._focusDimApplied) {
                scope._focusDimApplied = false;
                Niri.setDimUnfocused(Config.umbriel.dimUnfocused, true);
            }
        }
    }

    Connections {
        target: Power
        function onDischargingChanged() {
            if (!Niri.ready)
                return;
            if (Power.discharging) {
                if (Niri.activeScreenEffect !== "") {
                    scope._batterySavedFx = Niri.activeScreenEffect;
                    Niri.effectScreenReset(true);
                }
            } else if (scope._batterySavedFx !== "") {
                const fx = scope._batterySavedFx;
                scope._batterySavedFx = "";
                if (Niri.activeScreenEffect === "")
                    Niri.effectScreenSet(fx, true);
            }
        }
    }

    Component.onCompleted: {
        ThemeExport.signature; // wake the template exporter
        PaletteGenerator.auto; // follow wallpaper colours from startup
        Fonts.files; // register fonts installed into ~/.local/share/fonts/mephistoos
        Outputs.monitorFile; // monitors nobody picked a mode for: their full refresh rate, not niri's 60 Hz
        WorkspaceAnim.current; // control socket for `angelos ws`
        Sounds.ready; // Y2K sound pack (generated on first use)
        wakeInput.start();
        wakeDesktop.start();
        wakeBackground.start();
        if (!DemoGuard.nested)
            wakeMaintenance.start();
    }
    Timer {
        id: wakeInput
        interval: 650
        onTriggered: {
            MetaTap.status; // Meta tap → Start menu
            AltTab.ours; // Alt+Tab: windows in MRU order
            Gestures.status; // touchpad gestures
            Power.percent; // battery: alerts, eco mode, idle on battery
            Backlight.available; // backlight keys and dimming before idle
            SceneSound.on; // layered wallpaper sounds
        }
    }
    Timer {
        id: wakeDesktop
        interval: 1100
        onTriggered: {
            Idle.active; // idle-minutes watcher
            Wellbeing.loaded; // screen time and break reminders
            Timers.loaded; // timers and pomodoros
            Clipboard.history; // collect copies before first Win+V
            StreamMode.active; // OBS watcher: stream mode while live
            CircleHost.open; // screenshot overlay socket (on-demand process)
        }
    }
    Timer {
        id: wakeBackground
        interval: 2200
        onTriggered: {
            InputConfig.numlock; // NumLock on login
            FastfetchLogo.signature; // fastfetch emblem
            PluginStudio.loaded; // plugin studio worker
        }
    }
    // maintenance and periodic checks: start after the desktop and first animations settle
    Timer {
        id: wakeMaintenance
        interval: 4500
        onTriggered: {
            NautilusSetup.status; // Nautilus defaults
            StrataSetup.status; // Strata file manager theme
            Updates.state; // daily update check
            QsVersion.state; // Quickshell version check
            CommunityPlugins.entries; // plugin catalog
        }
    }
}

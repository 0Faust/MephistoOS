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
import qs.modules.cursor
import qs.modules.diary
import qs.modules.idle
import qs.modules.installer
import qs.modules.keysheet
import qs.modules.lens
import qs.modules.lenssearch
import qs.modules.modes
import qs.modules.novel
import qs.modules.phonelink
import qs.modules.polkit
import qs.modules.projects
import qs.modules.quicklook
import qs.modules.quickshare
import qs.modules.session
import qs.modules.settings
import qs.modules.sidebar
import qs.modules.skinpicker
import qs.modules.snap
import qs.modules.themestudio
import qs.modules.voxtype
import qs.modules.wallpicker
import qs.modules.workspace
import qs.modules.y2k

Scope {
    SidebarHost {}
    DiaryTab {}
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
        active: !DemoGuard.nested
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
    SetupWizard {}
    Installer {}
    PluginHost {}
    AngelHelper {}
    StreamerCast {}
    PrivacyCast {}
    NovelHost {}
    HeavenRays {}
    AchievementToast {}
    ScreenQuake {}
    HellFxOverlay {}
    CircleTransition {}
    BootScreen {}
    SnapAssistView {}
    SnapBarView {}
    ShakeCursor {}
    LensOverlay {}
    ChalkOverlay {}
    LiveCropOverlays {}
    KeySheetWindow {}
    WallPickerWindow {}
    SkinPickerWindow {}
    ModesWindow {}
    AiHubWindow {}
    ProjectsWindow {}
    ThemeStudioWindow {}
    PhoneLinkWindow {}
    WindowCropPicker {}
    ShareSheet {}
    LensWindow {}
    QuickLookWindow {}
    ConvertRing {}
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

    Component.onCompleted: {
        ThemeExport.signature; // wake the template exporter
        PaletteGenerator.auto; // follow wallpaper colours from startup
        Fonts.files; // register fonts installed into ~/.local/share/fonts/angelos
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
            AltTab.ours; // Alt+Tab: windows in MRU order, niri's binds follow the chosen style
            KeyProfile.want; // every theme its own niri keys, switched with the theme
            Gestures.status; // the touchpad's own gestures (scripts/gesture-watch.py)
            CursorShake.status; // shake the mouse to find the pointer (Settings → Cursor)
            WindowPulse.on; // the windows spring on the music's kicks (angel-niri, Settings → Windows)
            WindowDither.on; // Alt+wheel: a window see-through in dots (angel-niri, Settings → Windows)
            Power.percent; // a laptop's battery: alerts, eco mode, idle on battery (services/Power)
            Backlight.available; // the backlight keys and the dimming before idle
            SceneSound.on; // a layered wallpaper's sounds: its air and its night's event (Settings → Wallpaper)
        }
    }
    Timer {
        id: wakeDesktop
        interval: 1100
        onTriggered: {
            Idle.active; // idle-minutes watcher
            Angel.demon; // the corner helper's schedule (tips, the demon's pranks)
            Achievements.loaded; // the achievements: counting starts with the shell (the game on only)
            Diary.loaded; // the Angel's diary: a page written later comes as a card (the game on only)
            Novel.loaded; // the novel (~/AngelOs-Nov): chapters, the notes, her questions
            Wellbeing.loaded; // screen time and the breaks the angel reminds of (Settings → Wellbeing)
            Timers.loaded; // timers and pomodoros: one that ended while the shell was off still rings
            Clipboard.history; // collect copies before the first opening of Win+V
            StreamMode.active; // OBS watcher: stream mode while live
            StreamChat.on; // the stream's chat on screen, from a chat bot's log (Settings → Stream)
            CircleHost.open; // the screenshot overlay's own socket (scripts/circle-proc.sh): its process comes on the first shot
        }
    }
    Timer {
        id: wakeBackground
        interval: 2200
        onTriggered: {
            InputConfig.numlock; // NumLock on login: checked once per login (scripts/numlock.py)
            FastfetchLogo.signature; // fastfetch draws the chosen emblem (Settings → Bar → Logo)
            PluginStudio.loaded; // make the worker available to dynamically loaded pages
            Capture.sorting; // niri's screenshots into month folders (scripts/screenshot-sort.py)
            Cobweb.enabled; // cobwebs on windows nobody moved for a while (Settings → Windows → Cobwebs)
            Timelapse.on; // the day's timelapse: recording all day when on, glued at midnight (Settings → Screenshots)
        }
    }
    // maintenance and periodic checks: start after the desktop and first animations settle
    Timer {
        id: wakeMaintenance
        interval: 4500
        onTriggered: {
            NautilusSetup.status; // first run: Nautilus defaults + mediafix
            StrataSetup.status; // Strata (the file manager): angelOS's menu items + theme, once it is there
            Updates.state; // daily update check (Settings → Updates)
            AppsSync.count; // the author's new apps after an update: told once, installed only when asked
            QsVersion.state; // an outdated Quickshell: one notification per version (scripts/qs-version.sh)
            Care.rebar; // Resizable BAR off in the BIOS: one notification each time it goes off (scripts/game-doctor.py rebar)
            CommunityPlugins.entries; // the plugin catalog: a daily update check, the old store retired
            AppSleep.wanted; // programs nobody sees go to sleep (scripts/app-sleep.py)
        }
    }
}

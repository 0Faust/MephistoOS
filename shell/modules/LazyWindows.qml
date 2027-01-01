import QtQuick
import QtQml.Models
import Quickshell
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar
import qs.modules.clipboard
import qs.modules.cobweb
import qs.modules.desktop
import qs.modules.diary
import qs.modules.gametune
import qs.modules.keycast
import qs.modules.launcher
import qs.modules.laptop
import qs.modules.notes
import qs.modules.qr
import qs.modules.reaper
import qs.modules.session
import qs.modules.settings
import qs.modules.streamchat
import qs.modules.tour

// Windows that are closed most of the time: each is built when it opens and kept a
// little after it closes (Linger: a quick reopen keeps its state), then it goes with
// everything it held. A closed launcher, clipboard, session menu or Settings holds no memory.
Scope {
    id: root

    // Pre-warm frequently opened menus (Launcher + Start) asynchronously after startup settles
    // so Mod+Space and Start open instantaneously instead of cold-compiling on first click.
    property bool hotMenusReady: false
    readonly property bool hotMenusWarm: hotMenusReady && !Power.eco && !Shell.bootOpen && !Shell.bootCover && !Shell.setupOpen && !StreamMode.active

    // Reclaim V4 JS heap only after heavy Settings unloads, well after interaction finishes
    Timer {
        id: gcLater
        interval: 5000
        onTriggered: gc()
    }
    Timer {
        interval: 2500
        running: true
        onTriggered: root.hotMenusReady = true
    }
    function scheduleGc() {
        gcLater.restart();
    }

    Linger {
        id: launcherKeep
        when: Shell.launcherOpen
        ms: 180000
    }
    Connections {
        target: Shell
        function onLauncherOpenChanged() {
            if (Shell.launcherOpen)
                launcherLoader.active = true;
        }
    }
    LazyLoader {
        id: launcherLoader
        activeAsync: launcherKeep.alive || root.hotMenusWarm
        Launcher {}
    }

    // the Start menu: kept warm asynchronously for instant open on click/Super
    Linger {
        id: startKeep
        when: Shell.startScreen !== ""
        ms: 180000
    }
    LazyLoader {
        id: startLoader
        activeAsync: startKeep.alive || root.hotMenusWarm
        StartOverlay {}
    }

    // the people of the Discord call over the bar: only while there is a call to show
    LazyLoader {
        active: Config.discord.crew && DiscordVoice.state === "call"
        DiscordCrew {}
    }
    // the keys pressed on screen (Mod+Shift+K): only while it is on
    LazyLoader {
        active: KeyCast.on
        KeyCastOverlay {}
    }
    // a new Steam game's note (services/GameTune): only while one is open
    LazyLoader {
        active: !!GameTune.noteGame
        GameNote {}
    }

    Linger {
        id: clipboardKeep
        when: Shell.clipboardOpen
        ms: 120000
    }
    LazyLoader {
        active: !Serp.on && clipboardKeep.alive
        ClipboardPanel {}
    }

    Linger {
        id: sessionKeep
        when: Shell.sessionOpen
    }
    LazyLoader {
        active: sessionKeep.alive
        SessionMenu {}
    }

    Linger {
        id: sessionConfirmKeep
        when: Shell.sessionConfirm !== ""
    }
    LazyLoader {
        active: sessionConfirmKeep.alive
        SessionConfirm {}
    }

    Linger {
        id: projectKeep
        when: Shell.projectOpen
    }
    LazyLoader {
        active: projectKeep.alive
        ProjectMenu {}
    }

    // the tour: ~800 objects that are only of use while it runs
    Linger {
        id: tourKeep
        when: Tour.running
        ms: 10000
    }
    LazyLoader {
        active: tourKeep.alive
        TourOverlay {}
    }

    // 90 s linger: quick reopen is instant while still freeing RAM when idle
    Linger {
        id: settingsKeep
        when: Shell.settingsOpen
        ms: 90000
    }
    readonly property bool settingsLikely: Shell.startScreen !== "" || Sidebar.open || Object.keys(Shell.desktopMenus).some(k => {
        const m = Shell.desktopMenus[k];
        return !!m && (m.visible && !m.own || !!m.radial && m.radial.visible);
    })
    Linger {
        id: settingsLikelyKeep
        when: root.settingsLikely || Shell.settingsOpen
        ms: 35000
        onAliveChanged: if (!alive)
            Shell.settingsWarm = false
    }
    Connections {
        target: Power
        function onEcoChanged() {
            if (Power.eco)
                Shell.settingsWarm = false;
        }
    }
    Timer {
        // Opt-in only (MEPHISTO_SETTINGS_WARM=1): pre-building Settings on every Start open spiked ~120 MB RAM
        interval: 400
        running: Quickshell.env("MEPHISTO_SETTINGS_WARM") === "1" && root.settingsLikely && !Shell.settingsWarm && !Power.eco && !Shell.bootOpen && !Shell.bootCover && !Shell.setupOpen && !StreamMode.active
        onTriggered: {
            if (!Shell.settingsOpen) {
                Shell.settingsPage = "main";     // what opening without a page shows
                Shell.settingsSub = "";
            }
            Shell.settingsWarm = true;
        }
    }
    // built ahead in the background; opened, it is finished at once
    Connections {
        target: Shell
        function onSettingsOpenChanged() {
            if (Shell.settingsOpen)
                (root.settingsOverDesk ? settingsOverlayLoader : settingsLoader).active = true;
        }
    }
    // the P5 look opens over the whole desktop (SettingsOverlay), the others in a window (services/SettingsLook)
    readonly property bool settingsOverDesk: SettingsLook.overDesk
    LazyLoader {
        id: settingsLoader
        activeAsync: (settingsKeep.alive || Shell.settingsWarm) && !root.settingsOverDesk
        onActiveChanged: if (!active)
            root.scheduleGc()
        SettingsWindow {}
    }
    LazyLoader {
        id: settingsOverlayLoader
        activeAsync: (settingsKeep.alive || Shell.settingsWarm) && root.settingsOverDesk
        onActiveChanged: if (!active)
            root.scheduleGc()
        SettingsOverlay {}
    }
    // the other Settings windows (Shell.newSettingsWindow): each goes as soon as it is closed
    Instantiator {
        model: Shell.settingsMore
        delegate: SettingsWindow {
            id: more
            required property int key
            required property string page
            required property string sub
            nav: SettingsNav {
                settingsPage: more.page
                Component.onCompleted: settingsSub = more.sub
                onSettingsOpenChanged: if (!settingsOpen)
                    Qt.callLater(Shell.closeSettingsWindow, more.key)
            }
        }
    }

    // the game's debug panel: the author's only, its window comes with owner/debug
    // (services/GameDebug; no source, nothing looked for, in a public install)
    LazyLoader {
        source: GameDebug.windowUrl
        active: GameDebug.shown
    }

    // the live wallpaper's scene editor (modules/sceneeditor, services/SceneEditor)
    LazyLoader {
        source: SceneEditor.windowUrl
        active: SceneEditor.shown
    }

    // the wallpaper editor (modules/wallstudio, services/WallStudio)
    LazyLoader {
        source: WallStudio.windowUrl
        active: WallStudio.open
    }

    // the Angel's diary (services/Diary): its closing swing plays inside the window
    Linger {
        id: diaryKeep
        when: Shell.diaryOpen
        ms: 8000
    }
    LazyLoader {
        active: diaryKeep.alive
        DiaryBook {}
    }

    // the mini-game «Смерть на смене» (services/Reaper): the Halo's button «Смерть»
    LazyLoader {
        active: Reaper.open
        ReaperWindow {}
    }

    // Lazy rare windows (perf: issue #168 #1): built only while their trigger holds.
    LazyLoader {
        active: Updates.askRestart && !Shell.setupLocked
        UpdatePrompt {}
    }
    LazyLoader {
        active: Config.setup.complete && !Shell.dev && (Config.system.primaryScreen.startsWith("VIRTUAL-")
            || (Quickshell.screens.length > 1 && !Config.system.primaryAsked))
        MainScreenPrompt {}
    }
    LazyLoader {
        active: Config.ready && Config.setup.complete && Telemetry.consent === "" && Telemetry.hasEndpoint && !Shell.dev
        TelemetryPrompt {}
    }
    LazyLoader {
        active: Shell.settingsOpen
        SettingsLookPrompt {}
    }
    LazyLoader {
        active: AppsSync.open
        AppsSyncPrompt {}
    }
    LazyLoader {
        active: Cobweb.enabled
        CobwebOverlay {}
    }
    LazyLoader {
        active: StreamMode.onAir
        ChatRunners {}
    }
    LazyLoader {
        active: Shell.qrOpen
        QrPopup {}
    }
    Linger {
        id: notesKeep
        when: Shell.notesOpen
    }
    LazyLoader {
        active: notesKeep.alive
        NotesDrawer {}
    }
}

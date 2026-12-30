pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// How much moves on screen (Settings → Appearance → Motion, the setup wizard, `angelos motion`):
// one setting instead of three (C4).
//   full   everything as designed
//   calm   accessibility: no flashes, no screen shaking, no sudden loud sounds (what the game's
//          "calm mode" was); the rest moves gently
//   off    no animations at all, an optimisation mode: the shell's (transitions, menus,
//          wallpapers, the workspace and window effects), Umbriel's own (mephisto-game-mode sets
//          `[animation] enabled = false` while this is on, and while a game runs) and hell's
//          (the circle's splash, the quake, the glass, the flames, the weather). Heaven ⇄ hell
//          switches at once. Only the angel and the demon keep breathing: blink, wings, tail.
// The separate animation choices (menus, hearts, wallpaper transition…) stay for fine tuning;
// `off` wins over them without changing them.
Singleton {
    id: root

    readonly property var levels: ["full", "calm", "off"]
    // the laptop's eco mode (services/Power sets it): `off` for as long as it lasts, the setting
    // itself untouched; so is a game (mephisto-game-mode's state, the esports profile too)
    property bool eco: false
    property bool gaming: false // services/Shell sets it
    readonly property string chosen: levels.includes(Config.appearance.motion) ? Config.appearance.motion : "full"
    readonly property string level: eco || gaming ? "off" : chosen
    readonly property bool calm: level !== "full"
    readonly property bool still: level === "off"
    // Silk Motion tokens (GPU-only transforms: 0 extra RAM, 0ms when gaming/eco/off)
    readonly property int durMicro: still ? 0 : 90
    readonly property int durMenu: still ? 0 : 185
    readonly property int durPanel: still ? 0 : 230
    readonly property int durClose: still ? 0 : 120
    // an animation's length: nothing while `off`
    function ms(duration) {
        return still ? 0 : duration;
    }
    function set(v) {
        if (!levels.includes(v))
            return "full | calm | off";
        Config.appearance.motion = v;
        return v;
    }

    // the game's old "calm mode" (Config.game.calm) became `calm` here, once
    Connections {
        target: Config
        function onReadyChanged() {
            root.migrate();
        }
    }
    Component.onCompleted: migrate()
    function migrate() {
        if (!Config.ready || !Config.game || !Config.game.calm)
            return;
        if (level === "full")
            Config.appearance.motion = "calm";
        Config.game.calm = false;
    }

    // Umbriel's animations: mephisto-game-mode.py updates [animation] enabled transactionally.
    // Only a change of the motion setting itself starts it; gaming and eco already run the
    // script from Shell/Power, and a second concurrent run asked scxctl twice.
    readonly property bool settingStill: chosen === "off"
    onSettingStillChanged: if (Config.ready && !gaming && !eco)
        umbrielMotion.running = true
    Process {
        id: umbrielMotion
        command: ["python3", Quickshell.shellDir + "/scripts/mephisto-game-mode.py"]
    }
}

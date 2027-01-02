pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The lock screen's NGO "stream" (modules/lock/StreamOverlay): how long it has been
// going and what the chat may talk about.
//   days     the stream day: day 1 is the day MephistoOS came, every later day it runs
//            adds one (~/.local/state/mephistoos/lock-stream.json)
//   viewers  grow with the days: nobody on day 1 (a 1 or a 2 now and then), about
//            1000–1500 by day 30, slower after that
//   seen     what was on screen when it locked — the program's NAME only (never a
//            window title: that holds the page you read and who you write to), the
//            song, how many windows, the hour; and which programs sent notifications
//            while it was locked (names only, never their text)
// Nothing here leaves the computer.
Singleton {
    id: root

    property int days: 1
    property string lastDay: ""
    property bool loaded: false
    readonly property string file: Config.stateDir + "/lock-stream.json"

    function save() {
        store.write(JSON.stringify({
            "days": days,
            "lastDay": lastDay
        }));
    }
    function dayKey(d) {
        return d.getFullYear() + "-" + (d.getMonth() + 1) + "-" + d.getDate();
    }
    // a new day of MephistoOS counts once, whenever the shell first sees it
    function touch() {
        if (!loaded)
            return;
        const today = dayKey(new Date());
        if (today === lastDay)
            return;
        if (lastDay !== "")
            days++;
        lastDay = today;
        save();
    }
    AsyncFile {
        id: store
        path: root.file
        printErrors: false
        onLoaded: {
            try {
                const s = JSON.parse(text()) || {};
                root.days = Math.max(1, Math.floor(Number(s.days) || 1));
                root.lastDay = String(s.lastDay || "");
            } catch (e) {}
            root.loaded = true;
            root.touch();
        }
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                firstSeen.running = true;
        }
    }
    // no file yet: day 1 is the day the MephistoOS config appeared (an old install is not a newcomer)
    Process {
        id: firstSeen
        command: ["sh", "-c", 'stat -c "%W %Y" "$1" 2>/dev/null', "sh", Config.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const [born, changed] = String(text).trim().split(" ").map(Number);
                const t = (born > 0 ? born : changed || 0) * 1000;
                root.days = t > 0 ? Math.max(1, Math.floor((Date.now() - t) / 86400000) + 1) : 1;
                root.lastDay = "";
                root.loaded = true;
                root.touch();
            }
        }
    }
    Timer {
        interval: 600000
        repeat: true
        running: root.loaded
        onTriggered: root.touch()
    }

    // the audience of a stream day: 0 on day 1, ~1250 on day 30 (×0.8…1.2 per lock)
    function baseViewers(d) {
        if (d <= 1)
            return 0;
        if (d <= 30)
            return 1250 * Math.pow((d - 1) / 29, 1.6);
        return 1250 * (1 + 0.6 * Math.log2(d / 30));
    }
    // one look at the counter: day 1 is mostly 0, a 1 or a 2 slips in
    function rollViewers(d) {
        const base = baseViewers(d);
        if (base < 1) {
            const r = Math.random();
            return r < 0.7 ? 0 : r < 0.9 ? 1 : 2;
        }
        return Math.max(0, Math.round(base * (0.8 + Math.random() * 0.4) + (base < 8 ? Math.floor(Math.random() * 3) - 1 : 0)));
    }

    // followers: everyone who ever stayed, more with every day
    readonly property int followers: Math.round(baseViewers(days) * 2.4 + (days - 1) * 3)

    // ---- what the chat knows ----
    property var seen: ({})
    property var notified: []        // program names that sent a notification while locked
    readonly property bool watching: Shell.locked || Shell.lockPreview

    function appName(w) {
        const id = String(w && w.app_id || "");
        if (!id)
            return "";
        const e = DesktopEntries.heuristicLookup(id);
        return e && e.name ? e.name : id.replace(/^.*\./, "");
    }
    // a rough kind of program, for the chat's jokes
    function kindOf(appId, name) {
        const s = (String(appId) + " " + String(name)).toLowerCase();
        if (/steam_app|cs2|counter-strike|osu|minecraft|gamescope|lutris|heroic|dota|genshin|zenless|hoyo|wine|game/.test(s))
            return "game";
        if (/obs/.test(s))
            return "obs";
        if (/telegram|discord|vesktop|signal|element|whatsapp|vk/.test(s))
            return "chat";
        if (/code|zed|neovim|nvim|idea|kate|helix|pycharm|clion|jetbrains/.test(s))
            return "code";
        if (/kitty|alacritty|foot|wezterm|ghostty|konsole|terminal/.test(s))
            return "terminal";
        if (/helium|firefox|chrom|brave|zen|librewolf|vivaldi|browser/.test(s))
            return "browser";
        if (/spotify|music|yandex|deezer|tidal|rhythmbox|strawberry|mpv|vlc|celluloid/.test(s))
            return "media";
        if (/nautilus|strata|thunar|dolphin|files/.test(s))
            return "files";
        if (/blender|krita|gimp|aseprite|inkscape|resolve|kdenlive/.test(s))
            return "art";
        return name ? "app" : "";
    }
    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        printErrors: false
    }
    function snapshot() {
        const w = Niri.focusedWindow;
        uptimeFile.reload();
        const up = parseFloat(String(uptimeFile.text() || "0").split(" ")[0]) || 0;
        const app = appName(w);
        seen = {
            "app": app,
            "kind": kindOf(w ? w.app_id : "", app),
            "windows": Niri.windows.length,
            "song": Lyrics.title || "",
            "artist": Lyrics.artist || "",
            "playing": Lyrics.playing,
            "hour": new Date().getHours(),
            "uptimeMin": Math.floor(up / 60),
            "layout": Niri.layoutShort || ""
        };
        notified = [];
    }
    onWatchingChanged: if (watching) {
        touch();
        snapshot();
    }
    Connections {
        target: Notifs
        function onArrived(info) {
            if (!root.watching || !info)
                return;
            const name = String(info.appName || "").trim();
            if (name && !/screenshot|скриншот|mephistoos/i.test(name))
                root.notified = root.notified.concat([name]).slice(-12);
        }
    }
}

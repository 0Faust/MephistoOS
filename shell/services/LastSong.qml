pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The last song, for Mosaic's music widget in silence: its title, artist, cover and player, and
// «Играть», which opens the player again. Kept only on this computer
// (~/.local/state/mephistoos/last-song.json, last-song.cover); songs only: no messengers, calls or
// videos. «Забыть последнюю песню» in the widget's menu erases both.
Singleton {
    id: root

    readonly property bool wanted: Theme.mosaic && Config.ready && DesktopWidgets.widgets.some(w => w.type === "music")
    property var song: null                  // {title, artist, entry, cover (bool), at}
    readonly property bool known: !!song
    readonly property string title: song ? song.title : ""
    readonly property string artist: song ? song.artist : ""
    readonly property string cover: song && song.cover ? "file://" + coverFile + "?" + song.at : ""
    readonly property string coverFile: Config.stateDir + "/last-song.cover"
    readonly property var app: song && song.entry ? DesktopEntries.byId(song.entry) || DesktopEntries.heuristicLookup(song.entry) : null
    readonly property bool canPlay: !!app || !!Lyrics.player && Lyrics.player.canPlay
    property bool waiting: false             // the player was opened: play as soon as it is there

    // what plays now is a song worth keeping
    readonly property var player: Lyrics.player
    readonly property bool worth: wanted && Lyrics.playing && Lyrics.title !== "" && !!player && !Lyrics.notMusic.test((player.identity || "") + " " + (player.desktopEntry || "") + " " + (player.dbusName || "")) && Lyrics.kindOf(player) === "music"
    readonly property string now: worth ? Lyrics.title + "\n" + Lyrics.artist + "\n" + Lyrics.artUrl : ""
    onNowChanged: if (now)
        keep.restart()
    else
        keep.stop()
    Timer {
        id: keep
        interval: 2500                       // a song skipped at once is not the last one
        onTriggered: {
            if (!root.worth)
                return;
            const art = Lyrics.artUrl.startsWith("file://") ? decodeURIComponent(Lyrics.artUrl.slice(7)) : "";
            const same = root.song && root.song.title === Lyrics.title && root.song.artist === Lyrics.artist;
            root.song = {
                "title": Lyrics.title,
                "artist": Lyrics.artist,
                "entry": root.player.desktopEntry || "",
                "cover": !!same && !art && root.song.cover,
                "at": Date.now()
            };
            store.write(JSON.stringify(root.song));
            if (art) {
                copy.art = art;
                copy.at = root.song.at;
                copy.running = true;
            }
        }
    }
    Process {
        id: copy
        property string art: ""
        property double at: 0
        // a plain file up to 8 MB, over to the old one in one step
        command: ["sh", "-c", '[ -f "$1" ] && [ "$(stat -Lc %s -- "$1")" -le 8388608 ] && install -m600 -- "$1" "$2.part" && mv -f -- "$2.part" "$2"', "sh", art, root.coverFile]
        onExited: code => {
            if (code !== 0 || !root.song || root.song.at !== at)
                return;
            root.song = Object.assign({}, root.song, {
                "cover": true
            });
            store.write(JSON.stringify(root.song));
        }
    }

    function forget() {
        keep.stop();
        song = null;
        store.write("{}");
        Quickshell.execDetached(["rm", "-f", "--", coverFile]);
    }
    function play() {
        const p = Lyrics.player;
        if (p && p.canPlay) {
            p.play();
            return;
        }
        if (!app)
            return;
        StartApps.launch(app);
        waiting = true;
        patience.restart();
    }
    Timer {
        id: patience
        interval: 30000
        onTriggered: root.waiting = false
    }
    // the player that was opened says it can play
    readonly property bool there: waiting && !!player && player.canPlay && (!song || !song.entry || String(player.desktopEntry || player.identity).toLowerCase() === song.entry.toLowerCase())
    onThereChanged: if (there)
        start.restart()
    Timer {
        id: start
        interval: 1200                       // it loads its song first
        onTriggered: {
            root.waiting = false;
            if (root.player && !root.player.isPlaying && root.player.canPlay)
                root.player.play();
        }
    }

    AsyncFile {
        id: store
        path: root.wanted ? Config.stateDir + "/last-song.json" : ""
        printErrors: false
        onLoaded: {
            if (root.song)
                return;
            try {
                const d = JSON.parse(text());
                if (d && typeof d.title === "string" && d.title)
                    root.song = {
                        "title": d.title,
                        "artist": String(d.artist || ""),
                        "entry": String(d.entry || ""),
                        "cover": d.cover === true,
                        "at": Number(d.at) || 0
                    };
            } catch (e) {}
        }
    }
}

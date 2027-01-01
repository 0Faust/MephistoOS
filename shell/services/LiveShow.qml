pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Live wallpapers that change by themselves (the picker's «Живые» → «Плейлисты и время»,
// modules/wallpicker/LiveShows):
//  · a playlist: every so many minutes, or with every new song;
//  · by the time of day: morning, day, evening, night, each a wallpaper or a playlist;
//  · while music plays: a wallpaper or a playlist of its own, and back when it stops.
// Nothing is written over what the owner picked: `wall` goes before it (Wallpapers.showWall) and
// the pick is there again once this is off. Picking a wallpaper by hand turns this off.
// What a place shows is a `ref`: a still's path, "list:<id>", or "" (the owner's own pick).
// Kept in ~/.local/state/mephistoos/live-show.json.
Singleton {
    id: root

    // [{id, name, every (minutes, 0 = a new song), shuffle, items: [still]}]
    property var lists: []
    property string mode: "off"         // off | list | day
    property string listId: ""          // what plays in "list"
    property var day: [6, 11, 18, 22].map(h => ({
                "from": h,
                "ref": ""
            }))
    property bool music: false
    property string musicRef: ""
    property var at: ({})               // list id -> the still it stands at

    readonly property bool on: mode !== "off" || music
    readonly property var partNames: [I18n.t("Утро", "Morning"), I18n.t("День", "Day"), I18n.t("Вечер", "Evening"), I18n.t("Ночь", "Night")]

    // ---- what is up ----
    property int hour: new Date().getHours()
    readonly property int part: {
        // the one that began last; before the first of the day it is still last night's
        let best = -1, latest = -1;
        for (let i = 0; i < day.length; i++) {
            if (day[i].from <= hour && (best < 0 || day[i].from >= day[best].from))
                best = i;
            if (latest < 0 || day[i].from >= day[latest].from)
                latest = i;
        }
        return best < 0 ? latest : best;
    }
    readonly property string ref: music && musicOn && musicRef ? musicRef : mode === "list" ? (listId ? "list:" + listId : "") : mode === "day" && part >= 0 ? day[part].ref : ""
    readonly property var playingList: ref.startsWith("list:") ? listOf(ref.slice(5)) : null
    readonly property string wall: stillOf(ref)
    Binding {
        target: Wallpapers
        property: "showWall"
        value: root.wall
    }
    function listOf(id) {
        return lists.find(l => l.id === id) || null;
    }
    function stillOf(ref) {
        if (!ref.startsWith("list:"))
            return ref;
        const l = listOf(ref.slice(5));
        return !l || !l.items.length ? "" : l.items.includes(at[l.id]) ? at[l.id] : l.items[0];
    }
    function nameOf(ref) {
        if (!ref)
            return I18n.t("мои обои", "my wallpaper");
        const l = ref.startsWith("list:") ? listOf(ref.slice(5)) : null;
        return l ? l.name : ref.startsWith("list:") ? "" : Wallpapers.nameOf(ref);
    }

    // ---- the next one of a playlist ----
    property int _minutes: 0
    property int _failed: 0             // in a row: a list of broken ones must not spin
    readonly property string _listKey: playingList ? playingList.id : ""
    on_ListKeyChanged: _minutes = 0
    function next(step) {
        const l = playingList;
        if (!l || l.items.length < 2)
            return;
        const now = Math.max(0, l.items.indexOf(wall));
        let to = (now + (step || 1) + l.items.length) % l.items.length;
        if (l.shuffle && !step) {
            to = Math.floor(Math.random() * (l.items.length - 1));
            if (to >= now)
                to++;
        }
        _minutes = 0;
        at = Object.assign({}, at, {
            [l.id]: l.items[to]
        });
        _save();
    }
    // nobody looks, or a game needs the machine: the time does not run
    readonly property bool _held: Shell.locked || Idle.active || Motion.gaming || Config.wallpaper.enginePaused
    Timer {
        interval: 60000
        repeat: true
        running: root.on
        triggeredOnStart: true
        property bool first: true
        onRunningChanged: first = true
        onTriggered: {
            root.hour = new Date().getHours();
            if (first) {
                first = false;
                return;
            }
            const l = root.playingList;
            if (l && l.every > 0 && !root._held && ++root._minutes >= l.every)
                root.next();
        }
    }
    // one that cannot play: the next of its list
    Connections {
        target: LiveEngine
        enabled: root.playingList !== null
        function onErrorsChanged() {
            const l = root.playingList;
            if (!l || !LiveEngine.errorOf(root.wall) || root._failed >= l.items.length)
                return;
            root._failed++;
            skip.restart();
        }
        function onReadyChanged() {
            if (LiveEngine.playing(root.wall))
                root._failed = 0;
        }
    }
    Timer {
        id: skip
        interval: 4000
        onTriggered: if (LiveEngine.errorOf(root.wall))
            root.next(1)
    }

    // ---- music ----
    readonly property bool _songs: music || (playingList !== null && playingList.every === 0)
    readonly property bool _song: _songs && Lyrics.isSong
    property bool musicOn: false
    property bool musicHushed: false    // another one was picked by hand while this song plays
    // a pause between songs is not the end of the music
    on_SongChanged: {
        songTimer.interval = _song ? 1500 : 15000;
        songTimer.restart();
    }
    Timer {
        id: songTimer
        onTriggered: {
            if (!root._song)
                root.musicHushed = false;
            root.musicOn = root._song && !root.musicHushed;
        }
    }
    readonly property string _track: _song ? Lyrics.trackKey : ""
    property string _lastTrack: ""
    // the title and the artist of a new song do not come at once
    on_TrackChanged: if (_track)
        trackTimer.restart()
    Timer {
        id: trackTimer
        interval: 1500
        onTriggered: {
            if (!root._track || root._track === root._lastTrack)
                return;
            const first = root._lastTrack === "";
            root._lastTrack = root._track;
            if (!first && root.playingList && root.playingList.every === 0 && !root._held)
                root.next();
        }
    }

    // ---- on and off ----
    function playList(id) {
        listId = id;
        mode = "list";
        _started();
    }
    function playDay() {
        mode = "day";
        _started();
    }
    function stop() {
        mode = "off";
        _save();
    }
    function setMusic(yes) {
        music = yes;
        musicHushed = false;
        songTimer.interval = 300;
        songTimer.restart();
        if (yes)
            _started();
        else
            _save();
    }
    function _started() {
        _failed = 0;
        LiveEngine.checkForeign();
        LiveEngine.retry();
        Config.wallpaper.enginePaused = false;
        if (mode !== "off" && WallPicker.slideshowMode !== "off")
            WallPicker.stopSlideshow();
        _save();
    }
    // a wallpaper picked by hand is meant to stay
    Connections {
        target: Wallpapers
        function onPicked() {
            if (root.musicOn) {
                root.musicHushed = true;
                root.musicOn = false;
            }
            if (root.mode !== "off")
                root.stop();
        }
    }

    // ---- editing ----
    function addList(name) {
        const id = Date.now().toString(36);
        lists = lists.concat([{
                    "id": id,
                    "name": name || freeName(),
                    "every": 30,
                    "shuffle": false,
                    "items": []
                }]);
        _save();
        return id;
    }
    function freeName() {
        for (let n = lists.length + 1; ; n++) {
            const name = I18n.t("Плейлист ", "Playlist ") + n;
            if (!lists.some(l => l.name === name))
                return name;
        }
    }
    function setList(id, changes) {
        lists = lists.map(l => l.id === id ? Object.assign({}, l, changes) : l);
        _save();
    }
    function removeList(id) {
        const ref = "list:" + id;
        lists = lists.filter(l => l.id !== id);
        day = day.map(p => p.ref === ref ? Object.assign({}, p, {
                "ref": ""
            }) : p);
        if (musicRef === ref)
            musicRef = "";
        if (listId === id) {
            listId = "";
            if (mode === "list")
                mode = "off";
        }
        const a = Object.assign({}, at);
        delete a[id];
        at = a;
        _save();
    }
    function toggleItem(id, still) {
        const l = listOf(id);
        if (l && still)
            setList(id, {
                "items": l.items.includes(still) ? l.items.filter(s => s !== still) : l.items.concat([still])
            });
    }
    function moveItem(id, from, to) {
        const l = listOf(id);
        if (!l || to < 0 || to >= l.items.length)
            return;
        const items = l.items.slice();
        items.splice(to, 0, items.splice(from, 1)[0]);
        setList(id, {
            "items": items
        });
    }
    function setPart(i, changes) {
        day = day.map((p, n) => n === i ? Object.assign({}, p, changes) : p);
        _save();
    }
    function setMusicRef(ref) {
        musicRef = ref;
        _save();
    }
    // wallpapers that are no more (WallPicker.forget)
    function forget(gone) {
        lists = lists.map(l => Object.assign({}, l, {
                "items": l.items.filter(s => !gone.includes(s))
            }));
        day = day.map(p => gone.includes(p.ref) ? Object.assign({}, p, {
                "ref": ""
            }) : p);
        if (gone.includes(musicRef))
            musicRef = "";
        _save();
    }

    // ---- a wallpaper's still, made when there is none yet; one after another ----
    property var making: []             // the sources
    property string error: ""           // why the last one could not be taken
    property var _jobs: []
    function take(item, then) {
        if (item.still)
            return then(item.still);
        if (making.includes(item.source))
            return;
        making = making.concat([item.source]);
        _jobs = _jobs.concat([[item, then]]);
        _make();
    }
    function _make() {
        if (!_jobs.length || LiveEngine.preparing)
            return;
        const [item, then] = _jobs[0];
        _jobs = _jobs.slice(1);
        error = "";
        LiveEngine.prepare(item.source, WallPicker.screenName || Niri.focusedOutput, (made, error) => {
            making = making.filter(s => s !== item.source);
            if (made)
                then(made.still);
            else
                root.error = error;
            Qt.callLater(_make);
        });
    }
    Connections {
        target: LiveEngine
        function onPreparingChanged() {
            Qt.callLater(root._make);
        }
    }

    // ---- kept ----
    readonly property string _path: Config.home + "/.local/state/mephistoos/live-show.json"
    property bool _loaded: false
    function _save() {
        if (_loaded)
            file.setText(JSON.stringify({
                "lists": lists,
                "mode": mode,
                "list": listId,
                "day": day,
                "music": music,
                "musicRef": musicRef,
                "at": at
            }, null, 1));
    }
    FileView {
        id: file
        path: root._path
        printErrors: false
        // read at once: the owner's own pick must not flash by at the start
        blockLoading: true
        atomicWrites: true
    }
    Component.onCompleted: {
        let d = {};
        try {
            d = JSON.parse(file.text()) || {};
        } catch (e) {}
        const text = v => typeof v === "string" ? v : "";
        const stills = v => Array.isArray(v) ? v.filter(s => typeof s === "string" && s) : [];
        if (Array.isArray(d.lists))
            lists = d.lists.filter(l => l && text(l.id)).map(l => ({
                        "id": l.id,
                        "name": text(l.name) || I18n.t("Плейлист", "Playlist"),
                        "every": l.every >= 0 ? Math.round(l.every) : 30,
                        "shuffle": !!l.shuffle,
                        "items": stills(l.items)
                    }));
        if (Array.isArray(d.day) && d.day.length === 4)
            day = d.day.map((p, i) => ({
                        "from": p && p.from >= 0 && p.from < 24 ? Math.floor(p.from) : day[i].from,
                        "ref": text(p && p.ref)
                    }));
        if (d.at && typeof d.at === "object")
            at = d.at;
        listId = text(d.list);
        musicRef = text(d.musicRef);
        music = !!d.music;
        mode = ["list", "day"].includes(d.mode) ? d.mode : "off";
        _loaded = true;
    }
}

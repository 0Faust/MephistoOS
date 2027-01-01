pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The wallpaper picker (modules/wallpicker/WallPickerWindow, Mod+Ctrl+W, the desktop menu's
// «Обои»): the one place a picture is picked — for every screen, this monitor or this desk.
//   Мои    the wallpapers of the folder: a pointer on one shows it on the screens it would go
//          to (Wallpapers.setPreview: drawn only, the palette and the settings untouched),
//          a click puts it up, leaving puts back what was there
//   Найти  Wallhaven's safe search, MephistoOS's packs (MixaDoDs/PixelStreetArt_Wallpapers) or any
//          GitHub repository of pictures (scripts/wallfetch.py): «Поставить» downloads into
//          the folder's «Скачанные» and puts it up, «Сохранить» only downloads
// Settings → Wallpaper keeps the rest (the folder, transitions, time of day, scenes).
Singleton {
    id: root

    property bool open: false
    property string screenName: ""
    property string tab: "mine"              // mine | live | scenes | find
    property string target: "all"            // all | output | workspace

    // ---- favorites, per-skin wallpaper binding, slideshow & per-wallpaper accent overrides ----
    property var favorites: []
    property bool bindBySkin: false
    property string slideshowMode: "off"     // off | 15 | 30 | 60 | fav30
    property var skinWalls: ({})
    property var wallAccents: ({})
    signal wallAccentCleared(string path)
    property bool _prefsLoaded: false
    readonly property string _prefsPath: Config.home + "/.local/state/mephistoos/wallpicker-prefs.json"
    FileView {
        id: prefsFile
        path: root._prefsPath
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (Array.isArray(d.favorites))
                    root.favorites = d.favorites;
                root.bindBySkin = !!d.bindBySkin;
                if (typeof d.slideshowMode === "string" && ["off", "15", "30", "60", "fav30"].includes(d.slideshowMode))
                    root.slideshowMode = d.slideshowMode;
                if (d.skinWalls && typeof d.skinWalls === "object")
                    root.skinWalls = d.skinWalls;
                if (d.wallAccents && typeof d.wallAccents === "object")
                    root.wallAccents = d.wallAccents;
            } catch (e) {}
            root._prefsLoaded = true;
        }
        onLoadFailed: root._prefsLoaded = true
    }
    function _savePrefs() {
        const payload = JSON.stringify({
            "favorites": favorites,
            "bindBySkin": bindBySkin,
            "slideshowMode": slideshowMode,
            "skinWalls": skinWalls,
            "wallAccents": wallAccents
        }, null, 2);
        Quickshell.execDetached(["python3", "-c", "import os,sys; p=sys.argv[1]; os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w').write(sys.argv[2])", _prefsPath, payload]);
    }
    function cycleSlideshow() {
        const order = ["off", "15", "30", "60", "fav30"];
        const idx = order.indexOf(slideshowMode);
        slideshowMode = order[(idx + 1) % order.length];
        _savePrefs();
    }
    function stopSlideshow() {
        slideshowMode = "off";
        _savePrefs();
    }
    function slideshowLabel() {
        if (slideshowMode === "15")
            return I18n.t("Авто 15м", "Auto 15m");
        if (slideshowMode === "30")
            return I18n.t("Авто 30м", "Auto 30m");
        if (slideshowMode === "60")
            return I18n.t("Авто 1ч", "Auto 1h");
        if (slideshowMode === "fav30")
            return I18n.t("★ 30м", "★ 30m");
        return I18n.t("Слайд-шоу", "Slideshow");
    }
    Timer {
        id: slideshowTimer
        running: root.slideshowMode !== "off" && !Shell.locked && !Idle.active && !Motion.gaming
        repeat: true
        interval: root.slideshowMode === "15" ? 15 * 60000 : root.slideshowMode === "60" ? 60 * 60000 : 30 * 60000
        onTriggered: {
            const pool = root.slideshowMode === "fav30" && root.favorites.length > 0 ? root.favorites : Wallpapers.heads;
            if (!pool || pool.length < 2)
                return;
            const cur = SceneMaker.pictureOf(root.current);
            const candidates = pool.filter(p => SceneMaker.pictureOf(p) !== cur);
            if (!candidates.length)
                return;
            const next = candidates[Math.floor(Math.random() * candidates.length)];
            Wallpapers.setEverywhere(next);
        }
    }
    // the lock screen's own picture; the same one again gives it the desktop's back
    function setLockWallpaper(path) {
        if (path)
            Config.lock.wallpaper = isLockWallpaper(path) ? "" : path;
    }
    function isLockWallpaper(path) {
        return !!path && Config.expand(Config.lock.wallpaper || "") === path;
    }
    function openInFiles(path) {
        if (!path)
            return;
        const dir = path.replace(/\/[^/]*$/, "");
        Quickshell.execDetached(["xdg-open", dir]);
    }
    // ---- deleting a picture: to the trash, with the files that are the same wallpaper (its night,
    // its other shapes, its copies), or the card would come back with the next of them ----
    property string trashError: ""
    readonly property bool trashing: trasher.running
    function trashFiles(path) {
        const pic = SceneMaker.pictureOf(path);
        if (!pic)
            return [];
        const scene = Wallpapers.sceneOf(pic);
        if (scene && pic.startsWith(scene + "/"))
            return [scene];
        const set = Wallpapers.members(pic);
        const copies = Wallpapers.variantsOn ? Wallpapers.images.filter(p => set.includes((Wallpapers.meta[p] || {}).dup)) : [];
        return [...new Set([pic].concat(set, copies))];
    }
    function trashWallpaper(path) {
        if (!path || trasher.running)
            return;
        trashError = "";
        trasher.pic = SceneMaker.pictureOf(path);
        trasher.files = trashFiles(path);
        trasher.exec(["gio", "trash", "--"].concat(trasher.files));
    }
    Process {
        id: trasher
        property string pic
        property var files: []
        onExited: code => {
            if (code === 0) {
                if (root.selected === pic) {
                    root.selected = "";
                    Wallpapers.setPreview([], "");
                }
                root.forget(files.concat([pic]));
            } else {
                root.trashError = I18n.t("Не получилось перенести в корзину", "It could not be moved to the trash");
            }
            Wallpapers.scan();
        }
    }
    // wallpapers that are no more: out of every list, and another one where they were up
    function forget(gone) {
        const was = p => {
            const o = Wallpapers.origin(Config.expand(p || ""));
            return gone.includes(o) || gone.includes(SceneMaker.pictureOf(o));
        };
        const keep = (m, lost) => {
            const out = {};
            for (const k in (m || {}))
                if (!lost(k, m[k]))
                    out[k] = m[k];
            return out;
        };
        const next = recent.concat(Wallpapers.heads).find(p => !was(p)) || "";
        LiveShow.forget(gone);
        favorites = favorites.filter(p => !was(p));
        skinWalls = keep(skinWalls, (skin, p) => was(p));
        wallAccents = keep(wallAccents, p => was(p));
        _savePrefs();
        Config.wallpaper.recent = (Config.wallpaper.recent || []).filter(p => !was(p));
        if (was(Config.lock.wallpaper))
            Config.lock.wallpaper = "";
        const w = Wallpapers.heavenWall;
        if (was(w.fallback))
            w.fallback = next;
        for (const part of ["outputs", "workspaces"])
            for (const k in (w[part] || {}))
                if (was(w[part][k]))
                    Config.setIn(w, part, k, next);
    }
    function accentOf(path) {
        const pic = SceneMaker.pictureOf(Wallpapers.origin(path));
        return pic && wallAccents[pic] ? wallAccents[pic] : "";
    }
    function setWallAccent(path, hex) {
        const pic = SceneMaker.pictureOf(Wallpapers.origin(path));
        if (!pic || !/^#[0-9a-f]{6}$/i.test(hex))
            return;
        const m = Object.assign({}, wallAccents);
        m[pic] = hex;
        wallAccents = m;
        _savePrefs();
        if (!Wallpapers.hellOn) {
            if (Config.appearance.customAccent !== hex)
                Config.appearance.customAccent = hex;
            if (Config.appearance.flavor !== "wallpaper")
                Config.appearance.flavor = "wallpaper";
        }
    }
    function clearWallAccent(path) {
        const pic = SceneMaker.pictureOf(Wallpapers.origin(path));
        if (!pic || !wallAccents[pic])
            return;
        const m = Object.assign({}, wallAccents);
        delete m[pic];
        wallAccents = m;
        _savePrefs();
        wallAccentCleared(pic);
    }
    function isFav(path) {
        const pic = SceneMaker.pictureOf(path);
        return !!pic && favorites.includes(pic);
    }
    function toggleFav(path) {
        const pic = SceneMaker.pictureOf(path);
        if (!pic)
            return;
        favorites = favorites.includes(pic) ? favorites.filter(p => p !== pic) : [pic].concat(favorites);
        _savePrefs();
    }
    function setBindBySkin(on) {
        bindBySkin = !!on;
        if (bindBySkin && current) {
            const sk = Config.settingsUi.skin || "classic";
            const m = Object.assign({}, skinWalls);
            m[sk] = current;
            skinWalls = m;
        }
        _savePrefs();
    }
    Connections {
        target: Config.settingsUi
        function onSkinChanged() {
            if (!root._prefsLoaded || !root.bindBySkin || !Config.ready)
                return;
            const sk = Config.settingsUi.skin || "classic";
            const w = root.skinWalls[sk];
            if (w && w !== root.current)
                Wallpapers.setEverywhere(w);
        }
    }

    function toggle(screen) {
        if (open)
            close();
        else
            show(screen);
    }
    function show(screen) {
        if (Shell.locked || Shell.setupLocked)
            return;
        screenName = screen || Niri.focusedOutput || "";
        // Auto-select current wallpaper without flashing preview so inspector & arrow keys start here
        const cur = current;
        if (cur) {
            selected = SceneMaker.pictureOf(cur);
            effect = SceneMaker.effectOf(cur);
        }
        open = true;
        Achievements.note("explore", "wallpicker");
    }
    // «Живые»: put a live wallpaper up without the picker (the notification of a finished download)
    function putLive(source) {
        // the separate Frame Rust app is on: the tab asks about it first
        const f = LiveEngine.foreign;
        if (!f || f.running || f.autostart) {
            LiveSources.source = "mine";
            show(screenName);
            tab = "live";
            return;
        }
        LiveEngine.prepare(source, screenName, (made, error) => {
            if (!made) {
                liveNote = error;
                show(screenName);
                tab = "live";
                return;
            }
            LiveEngine.retry();
            Config.wallpaper.enginePaused = false;
            apply(made.still);
        });
    }
    // «Живые»: a video of one's own. The picker steps aside, the file chooser would open under it
    property string liveAdded: ""            // the added one's id, for LiveTab to pick
    property string liveNote: ""             // why it was not added
    function addLiveVideo() {
        const scr = screenName;
        close();
        LiveEngine.addVideo(file => {
            root.show(scr);
            root.tab = "live";
            if (file)
                LiveEngine.prepare(file, scr, (made, error) => {
                    root.liveNote = made ? "" : error;
                    root.liveAdded = made ? made.id : "";
                });
        });
    }
    // the cards' small copies (Wallpapers.thumbs), in the order the cards stand: the recent, the folder's
    function wantThumbs() {
        const pics = (Config.wallpaper.recent || []).map(p => SceneMaker.pictureOf(p)).concat(Wallpapers.heads.filter(p => !SceneMaker.originOf(p)));
        Wallpapers.makeThumbs(pics.map(p => Wallpapers.display(Wallpapers.pick(p, screenName))));
    }
    onOpenChanged: if (open)
        wantThumbs()
    Connections {
        target: Wallpapers
        function onHeadsChanged() {
            if (root.open)
                root.wantThumbs();
        }
    }
    function close() {
        open = false;
        selected = "";
        Wallpapers.setPreview([], "");
    }

    // ---- the picked card and its effect (the panel on the right) ----
    // a scene made from a picture is that picture's effect, not a wallpaper of its own
    property string selected: ""             // the picture (never a made scene)
    property string effect: "none"           // none | depth | parallax | spatial
    readonly property var variants: selected ? SceneMaker.variantsOf(selected) : ({})
    readonly property string selectedPath: !selected ? "" : effect === "none" ? selected : variants[effect] || ""
    readonly property bool making: SceneMaker.busy && !!SceneMaker.pending && SceneMaker.pending.photo === selected
    function select(path) {
        selected = SceneMaker.pictureOf(path);
        // what it is up as now, if it is up where a pick goes
        const cur = SceneMaker.pictureOf(current) === selected ? current : path;
        effect = SceneMaker.effectOf(cur);
        if (selectedPath)
            previewOn(selectedPath);
    }
    function setEffect(m) {
        effect = m;
        if (selectedPath) {
            previewOn(selectedPath);
            return;
        }
        const pic = selected;
        SceneMaker.make(pic, m, screenName, pic, ref => {
            if (root.open && root.selected === pic && root.effect === m)
                root.previewOn(ref);
        });
    }
    // the scene of that effect made again (another try of the networks)
    function remake() {
        if (effect === "none" || !selected)
            return;
        const pic = selected, m = effect;
        SceneMaker.make(pic, m, screenName, variants[m] || pic, ref => {
            if (root.open && root.selected === pic && root.effect === m)
                root.previewOn(ref);
        });
    }
    function applySelected() {
        if (selectedPath)
            apply(selectedPath);
    }
    function pickRandom(pool) {
        const list = (pool && pool.length) ? pool : Wallpapers.heads.filter(p => !SceneMaker.originOf(p));
        if (!list.length)
            return -1;
        const curPic = selected;
        const candidates = list.length > 1 ? list.filter(p => SceneMaker.pictureOf(p) !== curPic) : list;
        const chosen = candidates[Math.floor(Math.random() * candidates.length)];
        select(chosen);
        return list.indexOf(chosen);
    }
    // the cards a pick was made from, newest first (scenes stand as their picture)
    readonly property var recent: (Config.wallpaper.recent || []).filter(p => Wallpapers.heads.includes(SceneMaker.pictureOf(p)) || !!Wallpapers.sceneOf(p))

    // ---- where a pick goes ----
    readonly property int wsIdx: {
        const w = Niri.activeWorkspace(screenName);
        return w ? w.idx : 1;
    }
    readonly property var targetScreens: target === "all" ? Quickshell.screens.map(s => s.name) : [screenName]
    // a pointer running across the cards does not flash every picture by: a look 160 ms after
    function hoverLook(path) {
        lookTimer.path = path;
        lookTimer.restart();
    }
    Timer {
        id: lookTimer
        property string path: ""
        interval: 160
        onTriggered: root.previewOn(path)
    }
    // a look at a card; none: back to the picked one, if any
    function previewOn(path) {
        const p = path || selectedPath;
        Wallpapers.setPreview(p ? targetScreens : [], p);
    }
    // a pick: the picker goes and the screens play the full transition from what was up
    function apply(path) {
        const screens = targetScreens;
        open = false;
        selected = "";
        // the recent ones are the pictures' row; the live ones have a tab of their own
        if (!LiveEngine.isLive(path))
            Config.wallpaper.recent = [path].concat((Config.wallpaper.recent || []).filter(p => p !== path && SceneMaker.pictureOf(p) !== SceneMaker.pictureOf(path))).slice(0, 12);
        if (bindBySkin) {
            const sk = Config.settingsUi.skin || "classic";
            const m = Object.assign({}, skinWalls);
            m[sk] = path;
            skinWalls = m;
            _savePrefs();
        }
        if (target === "all")
            Wallpapers.setEverywhere(path);
        else if (target === "output")
            Wallpapers.setForOutput(screenName, path);
        else
            Wallpapers.setForWorkspace(screenName, wsIdx, path);
        const savedAccent = accentOf(path);
        if (savedAccent && !Wallpapers.hellOn && Config.appearance.customAccent !== savedAccent)
            Config.appearance.customAccent = savedAccent;
        Wallpapers.commitFromPreview(screens);
        Wallpapers.setPreview([], "");
    }
    // what is up now where a pick would go (the card with a heart)
    readonly property string current: target === "all" ? Wallpapers.raw(Quickshell.screens.length ? Quickshell.screens[0].name : "", 1) : target === "output" ? Wallpapers.raw(screenName, -1) : Wallpapers.raw(screenName, wsIdx)

    // ---- «Найти» ----
    readonly property string source: Config.wallpaper.pickerSource || "wallhaven"
    readonly property string packsRepo: "MixaDoDs/PixelStreetArt_Wallpapers"
    readonly property string repo: source === "packs" ? packsRepo : (Config.wallpaper.pickerRepo || "")
    property string query: ""
    property string ratio: ""                // "" | 16x9 | 21x9 | 9x16 (Wallhaven)
    property string category: ""             // "" | general | anime | people
    property string sorting: ""              // "" (fitting, or the month's best) | toplist | date_added | random
    property string atleast: ""              // "" (Full HD) | 2560x1440 | 3840x2160
    property int page: 1
    property int lastPage: 1
    property var items: []
    property string folderFilter: ""         // a GitHub repo's folder (a pack)
    property bool loading: false
    property string error: ""
    readonly property var folders: {
        const set = {};
        for (const i of items)
            if (i.folder)
                set[i.folder] = true;
        return Object.keys(set).sort();
    }
    readonly property var shownItems: source === "wallhaven" ? items : items.filter(i => !folderFilter || i.folder === folderFilter)
    readonly property string scriptPath: Quickshell.shellDir + "/scripts/wallfetch.py"
    readonly property string downloadDir: Wallpapers.heavenDir + "/" + I18n.t("Скачанные", "Downloaded")

    function setSource(s) {
        Config.wallpaper.pickerSource = s;
        folderFilter = "";
        search();
    }
    function setRepo(r) {
        Config.wallpaper.pickerRepo = r.trim();
        folderFilter = "";
        search();
    }
    // from the first page
    function search() {
        items = [];
        page = 1;
        lastPage = 1;
        _find();
    }
    function more() {
        if (loading || error || source !== "wallhaven" || page >= lastPage)
            return;
        page++;
        _find();
    }
    function _find() {
        error = "";
        finder.running = false;
        loading = source === "wallhaven" || repo !== "";
        if (!loading)
            return;
        finder.command = source === "wallhaven" ? ["python3", scriptPath, "wallhaven", query, String(page), ratio, category, sorting, atleast] : ["python3", scriptPath, "github", repo];
        finder.running = true;
    }
    function errorText(e) {
        switch (e) {
        case "offline":
            return I18n.t("Нет связи. Проверь интернет и попробуй ещё раз.", "No connection. Check the internet and try again.");
        case "busy":
            return I18n.t("Слишком много запросов подряд. Подожди минуту.", "Too many requests in a row. Wait a minute.");
        case "site":
            return I18n.t("Сайт не ответил как надо. Попробуй позже.", "The site did not answer properly. Try later.");
        case "disk":
            return I18n.t("Не получилось сохранить: проверь место на диске.", "Could not save: check the disk space.");
        }
        return e;
    }
    Process {
        id: finder
        stdout: StdioCollector {
            onStreamFinished: {
                // stopped for a newer search
                if (!text.trim())
                    return;
                root.loading = false;
                try {
                    const r = JSON.parse(text);
                    if (r.error) {
                        root.error = r.error;
                        return;
                    }
                    const known = new Set(root.items.map(i => i.id));
                    root.items = root.items.concat((r.items || []).filter(i => !known.has(i.id)));
                    root.lastPage = r.last || 1;
                    if (root.folderFilter && !root.folders.includes(root.folderFilter))
                        root.folderFilter = "";
                } catch (e) {
                    root.error = "site";
                }
            }
        }
    }
    // a Wallhaven picture's tags, asked for when it is picked
    property var tags: ({})                 // item id -> [words]
    function wantTags(item) {
        if (!item || !item.id.startsWith("wh-") || tags[item.id])
            return;
        tagger.running = false;
        tagger.command = ["python3", scriptPath, "tags", item.id];
        tagger.running = true;
    }
    Process {
        id: tagger
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.tags)
                        root.tags = Object.assign({}, root.tags, {
                            [r.id]: r.tags
                        });
                } catch (e) {}
            }
        }
    }
    function folderOf(item) {
        return downloadDir + (item.folder ? "/" + item.folder.split("/").pop() : "");
    }
    // the file it became, now or some other day; "" when it is not on the disk
    function fileOf(item) {
        const f = saved[item.id] || folderOf(item) + "/" + item.name;
        return Wallpapers.images.includes(f) ? f : saved[item.id] || "";
    }

    // downloads: item id -> 0..1 while it goes
    property var progress: ({})
    property string getError: ""            // why the last one did not download
    property var saved: ({})                 // item id -> the file it became
    // then: "apply" (put up), "select" (into the panel), "" (only saved)
    function download(item, then) {
        const own = fileOf(item);
        if (own) {
            if (then === "apply")
                apply(own);
            else if (then === "select") {
                tab = "mine";
                select(own);
            }
            return;
        }
        getError = "";
        if (progress[item.id] !== undefined)
            return;
        setProgress(item.id, 0);
        const p = getter.createObject(root, {
            "item": item,
            "then": then || "",
            "command": ["python3", "-u", scriptPath, "get", item.full, folderOf(item), item.name]
        });
        p.running = true;
    }
    function setProgress(id, v) {
        const m = Object.assign({}, progress);
        if (v === undefined)
            delete m[id];
        else
            m[id] = v;
        progress = m;
    }
    Component {
        id: getter
        Process {
            id: g
            property var item
            property string then
            stdout: SplitParser {
                onRead: line => {
                    if (line.startsWith("p ")) {
                        root.setProgress(g.item.id, Number(line.slice(2)));
                        return;
                    }
                    try {
                        const r = JSON.parse(line);
                        if (r.path) {
                            const m = Object.assign({}, root.saved);
                            m[g.item.id] = r.path;
                            root.saved = m;
                            Wallpapers.scan();
                            if (g.then === "apply")
                                root.apply(r.path);
                            else if (g.then === "select") {
                                root.tab = "mine";
                                root.select(r.path);
                            }
                        } else if (r.error)
                            root.getError = r.error;
                    } catch (e) {}
                }
            }
            onExited: {
                root.setProgress(g.item.id, undefined);
                Qt.callLater(g.destroy);
            }
        }
    }
}

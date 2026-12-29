pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// One search for the launcher, every Start look and Spotlight: apps, settings, files, actions
// (the niri keys with their titles and the key itself, Start's power buttons), the calculator,
// timers, an open vault's logins. A word is understood in the other layout ("ыеуфь" → steam),
// transliterated ("телеграм" → telegram, "nastrojki" → настройки) and with one typo; the row
// chosen for some words comes first for them next time (search-learn.json, local only).
//
// Rows: {kind: app|setting|file|action|calc|timer|timerItem|vault, id, title, sub, icon, key,
// run(), keep, s (0…1, the calculator and a spelled-out timer 2)} + app/doc/file/calc/spec/item/
// vault — and the launcher's own fields (builtin, r) so it shows them as they are.
Singleton {
    id: root

    // ---- words ----
    function norm(s) {
        return String(s || "").trim().toLowerCase().replace(/ё/g, "е");
    }
    readonly property var _ru2lat: ({
            "а": "a", "б": "b", "в": "v", "г": "g", "д": "d", "е": "e", "ж": "zh", "з": "z", "и": "i", "й": "j", "к": "k", "л": "l", "м": "m",
            "н": "n", "о": "o", "п": "p", "р": "r", "с": "s", "т": "t", "у": "u", "ф": "f", "х": "h", "ц": "c", "ч": "ch", "ш": "sh", "щ": "sch",
            "ъ": "", "ы": "y", "ь": "", "э": "e", "ю": "yu", "я": "ya"
        })
    readonly property var _lat2ru: [["sch", "щ"], ["sh", "ш"], ["ch", "ч"], ["zh", "ж"], ["kh", "х"], ["ts", "ц"], ["yu", "ю"], ["ya", "я"], ["yo", "е"], ["ck", "к"], ["ph", "ф"], ["a", "а"], ["b", "б"], ["c", "к"], ["d", "д"], ["e", "е"], ["f", "ф"], ["g", "г"], ["h", "х"], ["i", "и"], ["j", "й"], ["k", "к"], ["l", "л"], ["m", "м"], ["n", "н"], ["o", "о"], ["p", "п"], ["q", "к"], ["r", "р"], ["s", "с"], ["t", "т"], ["u", "у"], ["v", "в"], ["w", "в"], ["x", "кс"], ["y", "ы"], ["z", "з"]]
    function translit(q) {
        if (/[а-я]/.test(q))
            return q.split("").map(ch => _ru2lat[ch] !== undefined ? _ru2lat[ch] : ch).join("");
        let out = "";
        for (let i = 0; i < q.length;) {
            const p = _lat2ru.find(x => q.startsWith(x[0], i));
            out += p ? p[1] : q[i];
            i += p ? p[0].length : 1;
        }
        return out;
    }
    // the query as typed, in the other layout (only when every key maps), transliterated
    function variants(q) {
        const out = [q];
        const sw = SettingsSearch.swapLayout(q);
        if (sw.replace(/\s/g, "").length === q.replace(/\s/g, "").length && /^[a-zа-я0-9 ]+$/.test(sw))
            out.push(sw);
        const tr = translit(q);
        if (/^[a-zа-я0-9 .+-]+$/.test(q))
            out.push(tr);
        return out.filter((v, i) => v && out.indexOf(v) === i);
    }
    // how well v matches the text t (both lower case): 1 its start … 0.3 its letters in order
    function textScore(t, v) {
        if (!t || !v)
            return 0;
        if (t.startsWith(v))
            return 1 - Math.min(0.04, t.length / 1000);
        const i = t.indexOf(v);
        if (i > 0)
            return /[\s\-_.]/.test(t[i - 1]) ? 0.9 : 0.8;
        if (v.length >= 4)
            for (const w of t.split(/[\s\-_.]+/))
                if (SettingsSearch.withinOne(v, w) || w.length > v.length && SettingsSearch.withinOne(v, w.slice(0, v.length)))
                    return 0.6;
        let k = 0;
        for (const ch of t)
            if (ch === v[k])
                k++;
        return k === v.length ? 0.3 : 0;
    }
    function best(t, vs, extra) {
        let s = 0;
        for (let i = 0; i < vs.length; i++) {
            const k = i === 0 ? 1 : 0.95;
            s = Math.max(s, textScore(t, vs[i]) * k);
            if (extra && vs[i].length >= 2 && extra.includes(vs[i]))
                s = Math.max(s, 0.55 * k);
        }
        return s;
    }

    // ---- learning: the words typed → the row chosen ----
    property var learned: ({})         // words → {id: [times, last ms]}
    property var _last: ({
            "q": "",
            "at": 0,
            "ids": []
        })
    function bonuses(q) {
        const out = {}, now = Date.now();
        for (const k in learned) {
            if (k !== q && !(q.length >= 2 && k.startsWith(q)))
                continue;
            const w = k === q ? 1 : 0.5;
            for (const id in learned[k]) {
                const e = learned[k][id];
                out[id] = (out[id] || 0) + e[0] * w * Math.pow(0.9, (now - e[1]) / 604800000);
            }
        }
        for (const id in out)
            out[id] = Math.min(0.3, out[id] * 0.06);
        return out;
    }
    // a row was opened: remembered for the query it was found by (a minute ago at most)
    function chosen(id) {
        const l = _last;
        if (!l.q || Date.now() - l.at > 60000 || !l.ids.includes(id))
            return;
        const all = Object.assign({}, learned);
        const e = Object.assign({}, all[l.q] || {});
        e[id] = [((e[id] || [0])[0]) + 1, Date.now()];
        all[l.q] = e;
        const keys = Object.keys(all);
        if (keys.length > 400)
            for (const k of keys.sort((a, b) => Math.max(...Object.values(all[a]).map(x => x[1])) - Math.max(...Object.values(all[b]).map(x => x[1]))).slice(0, keys.length - 400))
                delete all[k];
        learned = all;
        saver.restart();
    }
    FileView {
        id: learnFile
        path: Quickshell.env("HOME") + "/.local/state/mephistoos/search-learn.json"
        printErrors: false
        onLoaded: {
            try {
                root.learned = JSON.parse(text()) || {};
            } catch (e) {
                root.learned = {};
            }
        }
    }
    Timer {
        id: saver
        interval: 1500
        onTriggered: learnFile.setText(JSON.stringify(root.learned))
    }

    // ---- actions: Start's power buttons and the niri keys that have a title ----
    function keyOf(call) {
        const b = Keybinds.binds.find(x => callOf(x.action) === call);
        return b ? Keybinds.pretty(b.key) : "";
    }
    function callOf(action) {
        const m = String(action).match(/(?:ipc call (?:angelos|mephistoos)|bin\/(?:angelos|mephisto)) (\S+)/);
        return m ? m[1].replace(/"$/, "") : "";
    }
    function runBind(action) {
        const a = Keybinds.args(action);
        later.run = a[0] === "spawn-sh" ? ["sh", "-c", a[1]] : a[0] === "spawn" ? a.slice(1) : ["umbriel", "msg"].concat(a);
        later.restart();
    }
    // after the search's own window is gone: a screenshot must not catch it
    Timer {
        id: later
        property var run: []
        interval: 180
        onTriggered: Quickshell.execDetached(run)
    }
    readonly property var actions: {
        const out = [];
        const calls = {
            "lock": "lock",
            "power": "session"
        };
        for (const id of ["lock", "sleep", "reboot", "logout", "power", "idle"]) {
            const b = StartItems.buttons[id];
            out.push({
                "id": "act:" + id,
                "title": b.row || b.label,
                "icon": b.icon,
                "key": calls[id] ? keyOf(calls[id]) : "",
                "run": b.run
            });
        }
        if (PhoneLink.wanted)
            out.push({
                "id": "act:phonelink",
                "title": I18n.t("Телефон — уведомления, сообщения, экран", "Phone: notifications, messages, screen"),
                "icon": "phone",
                "key": "",
                "run": () => PhoneLink.show()
            });
        out.push({
            "id": "act:tour",
            "title": I18n.t("Как тут всё устроено — тур", "How it all works: the tour"),
            "icon": "info",
            "key": "",
            "run": () => Tour.start()
        });
        const quickActs = [
            { id: "fx-night", title: I18n.t("Ночной свет (GPU) · night", "Night Light (GPU) · night"), icon: "moon", key: "Mod+Alt+F9", run: () => Niri.effectScreenSet("mephisto_night") },
            { id: "fx-cinema", title: I18n.t("Кино-фильтр экрана (GPU) · cinema", "Cinema screen filter (GPU) · cinema"), icon: "monitor", key: "Mod+Alt+F9", run: () => Niri.effectScreenSet("mephisto_cinema") },
            { id: "fx-crt", title: I18n.t("Ретро CRT фильтр (GPU) · crt", "Retro CRT filter (GPU) · crt"), icon: "monitor", key: "Mod+Alt+F9", run: () => Niri.effectScreenSet("mephisto_crt") },
            { id: "fx-screen-off", title: I18n.t("Выключить фильтр экрана · screen off", "Turn off screen filter · screen off"), icon: "monitor", key: "", run: () => Niri.effectScreenReset() },
            { id: "fx-glow", title: I18n.t("Свечение рамки (Glow) · border glow", "Window border Glow · border glow"), icon: "sparkle", key: "Mod+Alt+F8", run: () => Niri.effectBorderSet("mephisto_border") },
            { id: "fx-pulse", title: I18n.t("Спокойный пульс рамки · border pulse", "Window border Pulse · border pulse"), icon: "sparkle", key: "Mod+Alt+F8", run: () => Niri.effectBorderSet("mephisto_border_pulse") },
            { id: "fx-border-off", title: I18n.t("Обычная рамка окон · border off", "Default window border · border off"), icon: "window", key: "", run: () => Niri.effectBorderReset() },
            { id: "fx-blur-off", title: I18n.t("Размытие (Blur): Выкл · blur off", "Backdrop Blur: Off · blur off"), icon: "window", key: "", run: () => Niri.setBlurPreset("off") },
            { id: "fx-blur-std", title: I18n.t("Размытие (Blur): Стандарт · blur standard", "Backdrop Blur: Standard · blur standard"), icon: "window", key: "", run: () => Niri.setBlurPreset("standard") },
            { id: "fx-blur-max", title: I18n.t("Размытие (Blur): Сильное · blur strong", "Backdrop Blur: Strong · blur strong"), icon: "window", key: "", run: () => Niri.setBlurPreset("strong") },
            { id: "mode-work", title: I18n.t("Режим: Работа · mode work", "Mode: Work · mode work"), icon: "monitor", key: "", run: () => Modes.apply("work") },
            { id: "mode-code", title: I18n.t("Режим: Код (Фокус) · mode code", "Mode: Code (Focus) · mode code"), icon: "terminal", key: "", run: () => Modes.apply("code") },
            { id: "mode-night", title: I18n.t("Режим: Ночь · mode night", "Mode: Night · mode night"), icon: "moon", key: "", run: () => Modes.apply("night") },
            { id: "mode-cinema", title: I18n.t("Режим: Кино · mode cinema", "Mode: Cinema · mode cinema"), icon: "music", key: "", run: () => Modes.apply("cinema") },
            { id: "mode-stream", title: I18n.t("Режим: Стрим · mode stream", "Mode: Stream · mode stream"), icon: "monitor", key: "", run: () => Modes.apply("stream") },
            { id: "virt-on", title: I18n.t("Создать виртуальный монитор (VIRTUAL-1)", "Create virtual display (VIRTUAL-1)"), icon: "monitor", key: "", run: () => Niri.createVirtualOutput("VIRTUAL-1", "1920x1080@60") },
            { id: "virt-off", title: I18n.t("Удалить виртуальный монитор (VIRTUAL-1)", "Destroy virtual display (VIRTUAL-1)"), icon: "monitor", key: "", run: () => Niri.destroyVirtualOutput("VIRTUAL-1") },
            { id: "focus-25", title: I18n.t("Фокус-таймер 25/5 (Помодоро + DND) · pomodoro", "Focus Timer 25/5 (Pomodoro + DND) · pomodoro"), icon: "clock", key: "", run: () => Timers.startFocus(25, 5) },
            { id: "focus-50", title: I18n.t("Фокус-таймер 50/10 (Помодоро + DND) · pomodoro", "Focus Timer 50/10 (Pomodoro + DND) · pomodoro"), icon: "clock", key: "", run: () => Timers.startFocus(50, 10) },
            { id: "focus-stop", title: I18n.t("Остановить фокус-таймер · stop pomodoro", "Stop focus timer · stop pomodoro"), icon: "clock", key: "", run: () => Timers.stopFocus() },
            { id: "ambient-rain", title: I18n.t("Фокус-эмбиент: Дождь · ambient rain", "Focus Ambient: Rain · ambient rain"), icon: "music", key: "", run: () => Timers.setAmbient("rain") },
            { id: "ambient-fire", title: I18n.t("Фокус-эмбиент: Камин · ambient fire", "Focus Ambient: Fireplace · ambient fire"), icon: "music", key: "", run: () => Timers.setAmbient("fire") },
            { id: "ambient-brown", title: I18n.t("Фокус-эмбиент: Тёплый шум · ambient brown", "Focus Ambient: Brown noise · ambient brown"), icon: "music", key: "", run: () => Timers.setAmbient("brown") },
            { id: "keycast-toggle", title: I18n.t("Показ нажатых клавиш (KeyCast) · keycast", "Toggle on-screen keys (KeyCast) · keycast"), icon: "keyboard", key: "Mod+Shift+K", run: () => KeyCast.toggle() },
            { id: "keysheet-open", title: I18n.t("Шпаргалка горячих клавиш · cheatsheet", "Keyboard shortcuts cheatsheet · cheatsheet"), icon: "keyboard", key: "Mod+/", run: () => KeySheet.toggle() },
            { id: "layouts-hub", title: I18n.t("Наборы окон (сохранить / восстановить) · layouts", "Workspace Layouts (save / restore) · layouts"), icon: "window", key: "Mod+Ctrl+S", run: () => ProjectsHub.show() },
            { id: "backup-now", title: I18n.t("Создать бэкап настроек MephistoOS · backup", "Create MephistoOS config backup · backup"), icon: "save", key: "", run: () => Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/mephisto-backup.py", "create"]) },
            { id: "fx-reset", title: I18n.t("Сбросить все эффекты Umbriel · reset fx", "Reset all Umbriel effects · reset fx"), icon: "sparkle", key: "", run: () => Niri.resetRuntimeConfig() },
            { id: "toggle-wifi", title: I18n.t("Wi-Fi: переключить (вкл / выкл) · wifi", "Wi-Fi: toggle on / off · wifi"), icon: "wifi", key: "", run: () => Wifi.setEnabled(!Wifi.enabled) },
            { id: "toggle-bt", title: I18n.t("Bluetooth: переключить (вкл / выкл) · bluetooth bt", "Bluetooth: toggle on / off · bluetooth bt"), icon: "bluetooth", key: "", run: () => Bt.setEnabled(!Bt.enabled) },
            { id: "toggle-dnd", title: I18n.t("Тишина (Не беспокоить / DND) · dnd quiet", "Do Not Disturb (DND) toggle · dnd quiet"), icon: "bell", key: "", run: () => { Config.notifications.dnd = !Config.notifications.dnd; } },
            { id: "toggle-awake", title: I18n.t("Не спать (Кофеин) · awake caffeine", "Keep Awake (Caffeine) toggle · awake caffeine"), icon: "sun", key: "", run: () => Awake.set("toggle") },
            { id: "toggle-mic", title: I18n.t("Микрофон: выкл / вкл · mic mute", "Microphone: mute / unmute · mic mute"), icon: "mic", key: "", run: () => Audio.toggleMic() },
            { id: "shot-area", title: I18n.t("Скриншот области · screenshot", "Region screenshot · screenshot"), icon: "camera", key: "Print", run: () => Capture.screenshot() },
            { id: "rec-screen", title: I18n.t("Запись экрана (старт / стоп) · record video", "Screen recording (start / stop) · record video"), icon: "monitor", key: "", run: () => Capture.record() },
            { id: "color-pick", title: I18n.t("Пипетка цвета (HEX) · color picker", "Color Picker (HEX) · color picker"), icon: "sparkle", key: "", run: () => ColorPicker.pick() },
            { id: "idle-now", title: I18n.t("Запустить заставку (Idle) · screensaver idle", "Start screensaver (Idle) · screensaver idle"), icon: "moon", key: "", run: () => Idle.toggle() },
            { id: "lock-now", title: I18n.t("Заблокировать экран · lock", "Lock screen · lock"), icon: "lock", key: "Mod+L", run: () => Shell.lock() }
        ];
        for (const qa of quickActs)
            out.push({ "id": "act:" + qa.id, "title": qa.title, "icon": qa.icon, "key": qa.key, "run": qa.run });
        const skip = ["lock", "session", "alttab", "lens"];
        for (const b of Keybinds.binds) {
            if (!b.title || skip.includes(callOf(b.action)) || Keybinds.describe(b).appId)
                continue;
            let t = String(b.title).replace(/^MephistoOS:\s*/, "");
            t = t.charAt(0).toUpperCase() + t.slice(1);
            if (out.some(x => x.title === t))
                continue;
            const action = b.action;
            out.push({
                "id": "act:" + t,
                "title": t,
                "icon": Keybinds.describe(b).icon,
                "key": Keybinds.pretty(b.key),
                "run": () => root.runBind(action)
            });
        }
        return out.map(a => Object.assign(a, {
                "words": norm(a.title)
            }));
    }

    // ---- the search ----
    readonly property var apps: StartApps.apps
    function row(kind, id, title, sub, icon, s, run, more) {
        return Object.assign({
            "kind": kind,
            "builtin": kind === "app" ? undefined : kind,
            "id": id,
            "title": title,
            "sub": sub,
            "icon": icon,
            "s": s,
            "run": run,
            "r": {
                "title": title,
                "subtitle": sub,
                "icon": icon
            }
        }, more || {});
    }
    function _parseHexColor(raw) {
        const m = raw.match(/^#([0-9a-f]{3}|[0-9a-f]{6})$/i);
        if (!m)
            return null;
        let hex = m[1].toLowerCase();
        if (hex.length === 3)
            hex = hex[0] + hex[0] + hex[1] + hex[1] + hex[2] + hex[2];
        const r = parseInt(hex.slice(0, 2), 16);
        const g = parseInt(hex.slice(2, 4), 16);
        const b = parseInt(hex.slice(4, 6), 16);
        const rf = r / 255, gf = g / 255, bf = b / 255;
        const max = Math.max(rf, gf, bf), min = Math.min(rf, gf, bf);
        const l = (max + min) / 2;
        let h = 0, s = 0;
        if (max !== min) {
            const d = max - min;
            s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
            h = max === rf ? ((gf - bf) / d + (gf < bf ? 6 : 0)) : max === gf ? ((bf - rf) / d + 2) : ((rf - gf) / d + 4);
            h = Math.round(h * 60);
        }
        return ({
            "hex": "#" + hex.toUpperCase(),
            "rgb": "rgb(" + r + ", " + g + ", " + b + ")",
            "hsl": "hsl(" + h + ", " + Math.round(s * 100) + "%, " + Math.round(l * 100) + "%)"
        });
    }

    function _raycastCommands() {
        return [
            { "id": "rc:ocr", "words": "ocr текст с экрана распознать text screen", "title": I18n.t("OCR — распознать текст с экрана", "OCR — capture text from screen"), "sub": "Mod+Shift+O · rus+eng → буфер", "icon": "search", "run": () => Quickshell.execDetached([Quickshell.shellDir + "/scripts/mephisto-ocr.sh"]) },
            { "id": "rc:vox", "words": "voxtype диктовка голос voice dictate", "title": I18n.t("Голосовой ввод (Voxtype)", "Voice dictation (Voxtype)"), "sub": "Mod+Shift+V · авто-загрузка модели", "icon": "mic", "run": () => Quickshell.execDetached([Quickshell.shellDir + "/scripts/voxtype-smart.sh"]) },
            { "id": "rc:curtains", "words": "шторы занавески curtains blinds комната", "title": I18n.t("Переключить шторы в комнате", "Toggle room curtains"), "sub": I18n.t("Classic адаптивная комната", "Classic adaptive room"), "icon": "moon", "run": () => { Config.wallpaper.classicRoomBlinds = !Config.wallpaper.classicRoomBlinds; } },
            { "id": "rc:scratch", "words": "карман скретчпад scratchpad", "title": I18n.t("Показать / скрыть Карман окон", "Toggle Scratchpad"), "sub": "Super+~", "icon": "layers", "run": () => Niri.scratchpadToggle() },
            { "id": "rc:awake", "words": "не спать кофеин awake caffeine stay", "title": I18n.t("Не спать (Stay Awake)", "Toggle Stay Awake"), "sub": Awake.active ? I18n.t("сейчас включён", "currently on") : I18n.t("сейчас выключен", "currently off"), "icon": "bolt", "run": () => Awake.set("toggle") },
            { "id": "rc:dnd", "words": "тихий режим не беспокоить dnd quiet", "title": I18n.t("Не беспокоить (DND)", "Toggle Do Not Disturb"), "sub": Notifs.dnd ? I18n.t("сейчас включён", "currently on") : I18n.t("сейчас выключен", "currently off"), "icon": "bell", "run": () => { Notifs.dnd = !Notifs.dnd; } },
            { "id": "rc:skin:classic", "words": "тема скин classic классика skin theme", "title": I18n.t("Тема: Classic (32-bit Studio)", "Theme: Classic (32-bit Studio)"), "sub": I18n.t("мгновенное переключение", "instant switch"), "icon": "palette", "run": () => { Config.settingsUi.skin = "classic"; } },
            { "id": "rc:skin:serp", "words": "тема скин serp serpantinum стекло skin theme", "title": I18n.t("Тема: Serpantinum (Liquid Glass)", "Theme: Serpantinum (Liquid Glass)"), "sub": I18n.t("мгновенное переключение", "instant switch"), "icon": "palette", "run": () => { Config.settingsUi.skin = "serp"; } },
            { "id": "rc:skin:mephisto", "words": "тема скин mephisto мефисто skin theme", "title": I18n.t("Тема: Mephisto (Obsidian & Lava)", "Theme: Mephisto (Obsidian & Lava)"), "sub": I18n.t("мгновенное переключение", "instant switch"), "icon": "palette", "run": () => { Config.settingsUi.skin = "mephisto"; } },
            { "id": "rc:skin:relic", "words": "тема скин relic реликвия skin theme", "title": I18n.t("Тема: Relic (Cathedral Gold)", "Theme: Relic (Cathedral Gold)"), "sub": I18n.t("мгновенное переключение", "instant switch"), "icon": "palette", "run": () => { Config.settingsUi.skin = "relic"; } },
            { "id": "rc:restart", "words": "рестарт перезапустить оболочку restart shell", "title": I18n.t("Перезапустить оболочку MephistoOS", "Restart MephistoOS shell"), "sub": "mephisto restart", "icon": "refresh", "run": () => Quickshell.execDetached([Quickshell.shellDir + "/bin/mephisto", "restart"]) }
        ];
    }

    // opts: {settings: false} leaves settings out, {files: n} how many files (default 8, 0 none)
    function query(text, limit, opts) {
        Timers.items;
        Vault.tick;
        Clipboard.history;
        Snippets.revision;
        WorkspaceSnapshots.revision;
        const o = opts || {};
        const raw = String(text || "").trim();
        const q = norm(raw);
        if (!q)
            return [];
        const vs = variants(q);
        const bonus = bonuses(q);
        const usage = Config.launcher.usage || {};
        const rows = [];

        // 1. Snippets (";key", ";add key text", ";del key")
        if (raw.startsWith(";")) {
            const addM = raw.match(/^;add\s+(\S+)\s+(.+)$/i);
            if (addM) {
                const sk = addM[1], sv = addM[2];
                return [row("action", "snip:add", I18n.t("Сохранить сниппет ;", "Save snippet ;") + sk, sv.slice(0, 72), "note", 2.0, () => Snippets.add(sk, sv))];
            }
            const delM = raw.match(/^;del\s+(\S+)$/i);
            if (delM) {
                const sk = delM[1];
                return [row("action", "snip:del", I18n.t("Удалить сниппет ;", "Delete snippet ;") + sk, I18n.t("Enter — удалить", "Enter to delete"), "trash", 2.0, () => Snippets.remove(sk))];
            }
            const sq = norm(raw.slice(1));
            const snips = Snippets.entries();
            for (let i = 0; i < snips.length; i++) {
                const e = snips[i];
                if (sq && norm(e.key).indexOf(sq) < 0 && norm(e.text).indexOf(sq) < 0)
                    continue;
                rows.push(row("action", "snip:" + e.key, ";" + e.key + "  →  " + e.text.slice(0, 52), I18n.t("Сниппет · Enter — вставить (;add ключ текст)", "Snippet · Enter to paste (;add key text)"), "note", 2.0 - i * 0.01, () => Snippets.copyAndPaste(e.text)));
            }
            if (rows.length > 0)
                return rows;
        }

        // 2. Instant HEX color converter (#ff9900 -> RGB / HSL)
        const col = _parseHexColor(raw);
        if (col) {
            return [
                row("action", "col:rgb", col.rgb, col.hex + " · " + I18n.t("Enter — скопировать RGB", "Enter to copy RGB"), "palette", 2.0, () => Quickshell.execDetached(["wl-copy", col.rgb])),
                row("action", "col:hsl", col.hsl, col.hex + " · " + I18n.t("Enter — скопировать HSL", "Enter to copy HSL"), "palette", 1.95, () => Quickshell.execDetached(["wl-copy", col.hsl])),
                row("action", "col:hex", col.hex, I18n.t("Enter — скопировать HEX", "Enter to copy HEX"), "palette", 1.9, () => Quickshell.execDetached(["wl-copy", col.hex]))
            ];
        }

        // 3. Workspace Snapshots ("снимок <имя>", "восстановить <имя>", "снимки", "snap ...")
        const snapSaveM = raw.match(/^(?:снимок|снять|snap|save\s+snap)\s+(.+)$/i);
        if (snapSaveM) {
            const sname = snapSaveM[1].trim();
            const winCnt = Niri.windows ? Niri.windows.length : 0;
            rows.push(row("action", "snap:save:" + sname, I18n.t("Сохранить снимок «", "Save snapshot “") + sname + I18n.t("»", "”"), winCnt + I18n.t(" окон на столах · Enter — сохранить", " windows across workspaces · Enter to save"), "layers", 2.0, () => WorkspaceSnapshots.save(sname)));
        }
        if (/^(?:сним|восст|snap|restore)/.test(q)) {
            const sNames = WorkspaceSnapshots.names();
            for (let i = 0; i < sNames.length; i++) {
                const sn = sNames[i];
                const snap = WorkspaceSnapshots.get(sn);
                const cnt = snap && snap.windows ? snap.windows.length : 0;
                rows.push(row("action", "snap:load:" + sn, I18n.t("Восстановить снимок: ", "Restore snapshot: ") + sn, cnt + I18n.t(" окон · Enter — разложить по столам", " windows · Enter to restore"), "layers", 1.95 - i * 0.01, () => WorkspaceSnapshots.restore(sn)));
            }
            if (sNames.length === 0 && !snapSaveM)
                rows.push(row("action", "snap:quick", I18n.t("Сохранить текущий снимок «work»", "Save current layout as “work”"), I18n.t("Или напиши: снимок <имя>", "Or type: snap <name>"), "layers", 1.9, () => WorkspaceSnapshots.save("work")));
        }

        // 4. Built-in Raycast system commands (OCR, Voxtype, themes, curtains, scratchpad, DND, restart)
        if (q.length >= 2) {
            const rcs = _raycastCommands();
            for (let i = 0; i < rcs.length; i++) {
                const c = rcs[i];
                const sc = best(c.words, vs);
                if (sc >= 0.55)
                    rows.push(row("action", c.id, c.title, c.sub, c.icon, Math.min(1.5, sc * 1.15) + (bonus[c.id] || 0), () => {
                        root.chosen(c.id);
                        c.run();
                    }));
            }
        }
        // explicit clipboard search ("cb ...", "clip ...", "буфер ...")
        const cbMatch = raw.match(/^(?:cb|clip|буфер)(?:\s+(.*))?$/i);
        if (cbMatch) {
            const cq = norm(cbMatch[1] || "");
            let added = 0;
            for (const entry of (Clipboard.history || [])) {
                if (!entry || entry.kind !== "text")
                    continue;
                const txt = String(entry.text || "").replace(/\s+/g, " ").trim();
                if (!txt)
                    continue;
                if (cq && norm(txt).indexOf(cq) < 0)
                    continue;
                const e = entry;
                rows.push(row("clip", "cb:" + e.id, txt.slice(0, 72), I18n.t("Буфер обмена · Enter — вставить", "Clipboard · Enter to paste"), "copy", 2.0 - added * 0.01, () => Clipboard.pastes ? Clipboard.paste(e) : Clipboard.copy(e)));
                if (++added >= 12)
                    break;
            }
            if (rows.length > 0)
                return rows;
        }
        // the calculator first (2+2, 10 km in mi), a timer spelled out ("5m чай", "помодоро")
        const calc = Calc.evaluate(raw);
        if (calc)
            rows.push(row("calc", "", calc.title, calc.subtitle || I18n.t("Enter — скопировать", "Enter copies"), "calc", 2, () => Calc.copy(calc), {
                "calc": calc
            }));
        const tm = Timers.parse(raw);
        if (tm)
            rows.push(row("timer", "", tm.kind === "stopwatch" ? I18n.t("Запустить секундомер", "Start a stopwatch") : tm.kind === "pomodoro" ? I18n.t("Помодоро ", "Pomodoro ") + tm.work + "/" + tm.rest + I18n.t(" мин", " min") : I18n.t("Таймер на ", "Timer for ") + Timers.human(tm.ms), (tm.label ? tm.label + " · " : "") + I18n.t("Enter — запустить", "Enter to start"), "clock",
                // a bare "5m" below the apps (an app called «1С»), the words above all
                tm.kind !== "timer" || tm.said ? 2 : 0.99, () => Timers.add(tm), {
                "spec": tm
            }));
        if (/^(таймер|timer|секундомер|stopwatch|помодоро|pomodoro)/.test(q))
            for (const it of Timers.items)
                rows.push(row("timerItem", "", Timers.title(it), Timers.state(it) + " · " + ((it.kind === "stopwatch" ? it.start : it.end) ? I18n.t("Enter — пауза", "Enter: pause") : I18n.t("Enter — дальше", "Enter: resume")) + (it.kind === "stopwatch" ? I18n.t(", Shift+Enter — круг", ", Shift+Enter: lap") : "") + I18n.t(", Ctrl+Enter — убрать", ", Ctrl+Enter: remove"), it.kind === "pomodoro" && it.phase === "rest" ? "coffee" : (it.kind === "stopwatch" ? it.start : it.end) ? "play" : "pause", 1.9, () => Timers.toggle(it.id), {
                    "item": it,
                    "keep": true
                }));
        // apps: the name, then generic name / keywords / id; the often opened a bit higher
        for (const a of apps) {
            const sc = best(String(a.name || "").toLowerCase(), vs, ((a.genericName || "") + " " + String(a.keywords || "") + " " + (a.id || "")).toLowerCase());
            if (sc <= 0)
                continue;
            const id = "app:" + a.id;
            rows.push(row("app", id, a.name, a.genericName || a.comment || "", "", sc + Math.min(0.08, (usage[a.id] || 0) * 0.005) + (bonus[id] || 0), () => StartApps.launch(a), {
                "app": a
            }));
        }
        // actions, with their key: searching teaches it
        if (q.length >= 2)
            for (const a of actions) {
                const sc = best(a.words, vs);
                if (sc >= 0.6)
                    rows.push(row("action", a.id, a.title, (a.key ? a.key + " · " : "") + I18n.t("действие", "action"), a.icon, sc * 0.9 + (bonus[a.id] || 0), () => {
                        root.chosen(a.id);
                        a.run();
                    }, {
                        "key": a.key
                    }));
            }
        // settings (not for a sum: "2*3" would match "Size")
        if (o.settings !== false && Config.launcher.settings !== false && !calc) {
            // later: load() sets the indexer's state — inside the caller's binding a binding loop
            Qt.callLater(SettingsSearch.load);
            for (const d of SettingsSearch.search(raw, 8)) {
                const id = "set:" + d.page + "|" + d.title;
                rows.push(row("setting", id, d.title, I18n.t("Настройки", "Settings") + (d.crumb ? " › " + d.crumb : ""), d.icon || "gear", Math.min(0.95, d.score / 6.3) + (bonus[id] || 0), () => StartApps.openSetting(d), {
                    "doc": d
                }));
            }
        }
        // files by name or type: a few among the rest, all of them for ".jpeg"
        if (!calc && o.files !== 0)
            for (const f of FileSearch.rows(raw, /^(\.\S+\s*)+$/.test(q) ? 40 : (o.files || 8)))
                rows.push(row("file", "", f.name, FileSearch.where(f), FileSearch.pixelIcon(f), f.s, () => FileSearch.open(f), {
                    "file": f
                }));
        // clipboard text matches for queries >= 3 chars
        if (!calc && q.length >= 3 && (Clipboard.history || []).length > 0) {
            let cbAdded = 0;
            for (const entry of Clipboard.history) {
                if (!entry || entry.kind !== "text")
                    continue;
                const txt = String(entry.text || "").replace(/\s+/g, " ").trim();
                if (!txt || norm(txt).indexOf(q) < 0)
                    continue;
                const e = entry;
                rows.push(row("clip", "cb:" + e.id, txt.slice(0, 72), I18n.t("Буфер обмена · Enter — вставить", "Clipboard · Enter to paste"), "copy", 0.58 - cbAdded * 0.02, () => Clipboard.pastes ? Clipboard.paste(e) : Clipboard.copy(e)));
                if (++cbAdded >= 3)
                    break;
            }
        }
        // an open vault's logins, no "pw" needed (not on air: a masked name says nothing)
        if (q.length >= 2 && Vault.enabled && Config.vault.everywhere !== false && Vault.items.length && !Vault.discreet)
            for (const f of Vault.find(q, 3))
                rows.push(row("vault", "", f.it.name, f.it.user, "lock", Math.min(0.65, f.s * 0.0065), () => Vault.copy(f.it, "password"), {
                    "vault": {
                        "kind": "item",
                        "item": f.it
                    }
                }));
        rows.sort((x, y) => y.s - x.s || (x.app && y.app ? String(x.app.name).localeCompare(String(y.app.name)) : 0));
        const out = rows.slice(0, limit || 40);
        // for chosen(): plain fields, no change signal inside the caller's binding
        _last.q = q.slice(0, 40);
        _last.at = Date.now();
        _last.ids = out.map(r => r.id).filter(id => !!id);
        return out;
    }
}

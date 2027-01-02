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
    property int sysTick: 0
    property string _sysKey: ""
    property string _sysRowsJson: "[]"
    readonly property var _sysRows: JSON.parse(_sysRowsJson)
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
    Process {
        id: sysSearchProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                let arr = [];
                if (raw.startsWith("["))
                    arr = JSON.parse(raw);
                root._sysRowsJson = Array.isArray(arr) ? JSON.stringify(arr) : "[]";
                root.sysTick = root.sysTick + 1;
            }
        }
    }
    function _requestSys(mode, qstr) {
        const key = mode + ":" + qstr;
        if (_sysKey === key)
            return;
        _sysKey = key;
        _sysRowsJson = "[]";
        sysSearchProc.command = ["python3", Quickshell.shellDir + "/scripts/mephisto-sys-search.py", mode, qstr];
        sysSearchProc.running = true;
    }
    function _genUuid() {
        return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => {
            const r = Math.floor(Math.random() * 16);
            return (c === "x" ? r : ((r & 3) | 8)).toString(16);
        });
    }
    function _genPass(len) {
        const chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%&*-_";
        const n = Math.max(8, Math.min(64, len || 20));
        let out = "";
        for (let i = 0; i < n; i++)
            out += chars[Math.floor(Math.random() * chars.length)];
        return out;
    }
    function _copyText(str) {
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", String(str || "")]);
    }

    // ---- actions: Start's power buttons and the niri keys that have a title ----
    function keyOf(call) {
        const b = Keybinds.binds.find(x => callOf(x.action) === call);
        return b ? Keybinds.pretty(b.key) : "";
    }
    function callOf(action) {
        const m = String(action).match(/(?:ipc call mephistoos|bin\/mephisto) (\S+)/);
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
    // what people type for the power actions besides their titles (lower case, both languages
    // at once: the words are typed in either, whatever the shell speaks)
    readonly property var powerWords: ({
            "poweroff": "выключить выключение отключить отключение завершение работы shutdown shut down power off poweroff turn off",
            "reboot": "перезагрузить перезагрузка рестарт перезапуск restart reboot",
            "sleep": "сон спать усыпить спящий режим sleep suspend",
            "logout": "выйти выход из системы завершить сеанс log out logout sign out exit",
            "lock": "заблокировать блокировка экрана замок lock screen"
        })
    readonly property var actions: {
        const out = [];
        const calls = {
            "lock": "lock",
            "power": "session"
        };
        for (const id of ["lock", "sleep", "poweroff", "reboot", "logout", "power", "idle"]) {
            const b = StartItems.buttons[id];
            out.push({
                "id": "act:" + id,
                "title": b.row || b.label,
                "icon": b.icon,
                "key": calls[id] ? keyOf(calls[id]) : "",
                "also": powerWords[id] || "",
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
            "id": "act:games",
            "title": I18n.t("Игротека", "Game library"),
            "icon": "gamepad",
            "key": keyOf("games"),
            "also": "игры игра библиотека игр games library steam epic heroic",
            "run": () => GameLibrary.toggle()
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
            { id: "lock-now", title: I18n.t("Заблокировать экран · lock", "Lock screen · lock"), icon: "lock", key: "Mod+Alt+L", run: () => Shell.lock() }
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
            { "id": "rc:qr-clip", "words": "qr код буфер телефон ссылка generate", "title": I18n.t("QR-код из буфера обмена", "Generate QR code from clipboard"), "sub": I18n.t("Быстрая передача на телефон", "Instant phone handoff"), "icon": "share", "run": () => Shell.showQr("") },
            { "id": "rc:qr-scan", "words": "qr скан экран распознать scan camera", "title": I18n.t("Скан QR-кода с экрана", "Scan QR code from screen"), "sub": "slurp + zbarimg → буфер", "icon": "search", "run": () => Shell.scanQr() },
            { "id": "rc:notes", "words": "заметки блокнот todo чеклист notes scratchpad", "title": I18n.t("Быстрые заметки и Todo-шторка", "Quick Notes & Todo Drawer"), "sub": "~/.config/mephistoos/notes.md", "icon": "note", "run": () => Shell.toggleNotes() },
            { "id": "rc:tr-sel", "words": "перевод перевести translate en ru текст", "title": I18n.t("Перевести выделенный текст (EN↔RU)", "Translate selection / clipboard (EN↔RU)"), "sub": "Mod+Shift+Y → буфер + уведомление", "icon": "note", "run": () => Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/mephisto-translate.py"]) },
            { "id": "rc:tr-ocr", "words": "перевод экрана ocr translate screen", "title": I18n.t("OCR + перевод области экрана (EN↔RU)", "OCR + translate screen region (EN↔RU)"), "sub": "Mod+Alt+O → буфер + уведомление", "icon": "search", "run": () => Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/mephisto-translate.py", "--ocr"]) },
            { "id": "rc:health", "words": "здоровье диагностика память ram doctor processes", "title": I18n.t("Здоровье системы и процессы (RAM)", "System Health & Top RAM processes"), "sub": I18n.t("Открыть в Настройках", "Open in Settings"), "icon": "chip", "run": () => Shell.openSettings("system") },
            { "id": "rc:rules", "words": "правила окон window rules umbriel", "title": I18n.t("Правила окон Umbriel", "Umbriel Window Rules"), "sub": I18n.t("Открыть визуальный редактор", "Open visual editor"), "icon": "window", "run": () => Shell.openSettings("windows") },
            { "id": "rc:vox", "words": "voxtype диктовка голос voice dictate", "title": I18n.t("Голосовой ввод (Voxtype)", "Voice dictation (Voxtype)"), "sub": "Mod+Shift+V · авто-загрузка модели", "icon": "mic", "run": () => Quickshell.execDetached([Quickshell.shellDir + "/scripts/voxtype-smart.sh"]) },
            { "id": "rc:curtains", "words": "шторы занавески curtains blinds комната", "title": I18n.t("Переключить шторы в комнате", "Toggle room curtains"), "sub": I18n.t("Classic адаптивная комната", "Classic adaptive room"), "icon": "moon", "run": () => { Config.wallpaper.classicRoomBlinds = !Config.wallpaper.classicRoomBlinds; } },
            { "id": "rc:scratch", "words": "карман скретчпад scratchpad", "title": I18n.t("Показать / скрыть Карман окон", "Toggle Scratchpad"), "sub": "Super+~", "icon": "layers", "run": () => Niri.toggleScratchpad() },
            { "id": "rc:awake", "words": "не спать кофеин awake caffeine stay", "title": I18n.t("Не спать (Stay Awake)", "Toggle Stay Awake"), "sub": Awake.active ? I18n.t("сейчас включён", "currently on") : I18n.t("сейчас выключен", "currently off"), "icon": "bolt", "run": () => Awake.set("toggle") },
            { "id": "rc:dnd", "words": "тихий режим не беспокоить dnd quiet", "title": I18n.t("Не беспокоить (DND)", "Toggle Do Not Disturb"), "sub": Config.notifications.dnd ? I18n.t("сейчас включён", "currently on") : I18n.t("сейчас выключен", "currently off"), "icon": "bell", "run": () => { Config.notifications.dnd = !Config.notifications.dnd; } },
            { "id": "rc:skin:classic", "words": "тема скин classic классика skin theme", "title": I18n.t("Тема: Classic (32-bit Studio)", "Theme: Classic (32-bit Studio)"), "sub": I18n.t("мгновенное переключение", "instant switch"), "icon": "palette", "run": () => { Config.settingsUi.skin = "classic"; } },
            { "id": "rc:skin:serp", "words": "тема скин serp serpantinum стекло skin theme", "title": I18n.t("Тема: Serpantinum (Liquid Glass)", "Theme: Serpantinum (Liquid Glass)"), "sub": I18n.t("мгновенное переключение", "instant switch"), "icon": "palette", "run": () => { Config.settingsUi.skin = "serp"; } },
            { "id": "rc:skin:mosaic", "words": "тема скин mosaic мозаика windows plasma material плитки skin theme", "title": I18n.t("Тема: Mosaic (плитки и цвета обоев)", "Theme: Mosaic (tiles and wallpaper colours)"), "sub": I18n.t("мгновенное переключение", "instant switch"), "icon": "palette", "run": () => { Config.settingsUi.skin = "mosaic"; } },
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
        EmojiPicker.revision;
        GrepSearch.revision;
        WorkspaceSnapshots.revision;
        CalendarEvents.revision;
        root.sysTick;
        Wifi.vpns;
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

        // 1.1. Emoji, Symbols & Nerd-Font picker (":query")
        if (raw.startsWith(":")) {
            const eq = raw.slice(1).trim();
            const hits = EmojiPicker.search(eq, 32);
            for (let i = 0; i < hits.length; i++) {
                const em = hits[i];
                const label = I18n.t(em.ru, em.en);
                rows.push(row("action", "emoji:" + em.glyph, em.glyph + "   " + label, em.mru ? I18n.t("Недавнее · Enter — вставить", "Recent · Enter to paste") : I18n.t("Эмодзи / символ · Enter — вставить", "Emoji / symbol · Enter to paste"), "sparkle", 2.0 - i * 0.005, () => EmojiPicker.pick(em.glyph)));
            }
            if (rows.length > 0)
                return rows;
            return [row("action", "emoji:none", I18n.t("Ничего не найдено по :", "No emoji matching :") + eq, I18n.t("Попробуй :огонь, :fire, :nf, :стрелка", "Try :fire, :check, :nf, :arrow"), "sparkle", 1.9, () => {})];
        }

        // 1.2. Files-only mode + Quick File Actions ("f <query>")
        if (/^f(?:\s+|$)/i.test(raw) && raw.length >= 2 && raw[1] === " ") {
            const fq = raw.slice(2).trim();
            if (!fq)
                return [row("action", "files:hint", I18n.t("Поиск только по файлам (fd)", "Files-only search (fd)"), I18n.t("Введи имя или расширение: f .png, f config", "Type a name or extension: f .png, f config"), "folder", 2.0, () => {})];
            const found = FileSearch.rows(fq, 20);
            for (let i = 0; i < found.length; i++) {
                const f = found[i];
                rows.push(row("file", "file:" + f.path, f.name, FileSearch.where(f), FileSearch.pixelIcon(f), 2.0 - i * 0.01, () => FileSearch.open(f), {
                    "file": f
                }));
            }
            if (found.length > 0) {
                const top = found[0];
                const dirPath = top.dir ? top.path : top.path.replace(/\/[^/]+$/, "");
                rows.push(row("action", "fileact:copy", I18n.t("Скопировать путь: ", "Copy path: ") + top.name, top.path, "note", 1.4, () => Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "--", top.path])));
                rows.push(row("action", "fileact:term", I18n.t("Открыть терминал в папке: ", "Open terminal in folder: ") + top.name, dirPath, "terminal", 1.39, () => Shell.exec(Shell.terminalArgv(["sh", "-c", "cd \"$1\" && exec \"${SHELL:-sh}\"", "--", dirPath]))));
                rows.push(row("action", "fileact:edit", I18n.t("Открыть в редакторе: ", "Open in editor: ") + top.name, top.path, "window", 1.38, () => GrepSearch.openMatch({ "path": top.path, "line": 1 })));
                return rows;
            }
            return [row("action", "files:empty", FileSearch.busy ? I18n.t("Ищу файлы: ", "Searching files: ") + fq + "…" : I18n.t("Файлы не найдены: ", "No files found: ") + fq, I18n.t("Поиск через fd в домашней папке", "Searching via fd in home folder"), "folder", 1.9, () => {})];
        }

        // 1.3. Ripgrep content search inside files ("grep <query>")
        if (/^grep(?:\s+|$)/i.test(raw)) {
            const gq = raw.slice(4).trim();
            Qt.callLater(GrepSearch.ask, gq);   // later: inside the caller's binding a binding loop
            if (gq.length < 2)
                return [row("action", "grep:hint", I18n.t("Поиск текста внутри файлов (ripgrep)", "Search text inside files (ripgrep)"), I18n.t("Введи минимум 2 символа: grep Theme.serp", "Type at least 2 characters: grep Theme.serp"), "search", 2.0, () => {})];
            const matches = GrepSearch.results || [];
            for (let i = 0; i < matches.length; i++) {
                const m = matches[i];
                rows.push(row("action", "grep:" + m.path + ":" + m.line, m.rel + ":" + m.line, m.text, "search", 2.0 - i * 0.005, () => GrepSearch.openMatch(m)));
            }
            if (matches.length > 0) {
                const first = matches[0];
                rows.push(row("action", "grep:copy0", I18n.t("Скопировать ссылку: ", "Copy ref: ") + first.rel + ":" + first.line, first.text, "note", 1.4, () => GrepSearch.copyRef(first)));
                return rows;
            }
            return [row("action", "grep:status", GrepSearch.busy ? I18n.t("Ищу в файлах: ", "Searching in files: ") + gq + "…" : I18n.t("Совпадений не найдено: ", "No matches found: ") + gq, "ripgrep (rg)", "search", 1.9, () => {})];
        }

        // 1.5. Direct inline translator ("tr <text>" / "перевод <text>")
        const trM = raw.match(/^(?:tr|перевод|перевести)\s+(.+)$/i);
        if (trM) {
            const trPhrase = trM[1].trim();
            rows.push(row("action", "tr:inline", I18n.t("Перевести (EN↔RU): «", "Translate (EN↔RU): “") + trPhrase.slice(0, 48) + I18n.t("»", "”"), I18n.t("Enter — перевести и скопировать в буфер", "Enter to translate and copy to clipboard"), "note", 2.0, () => Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/mephisto-translate.py", "--text", trPhrase])));
        }

        // 1.7. Local Reminders ("напомни 18:30 Текст", "напомни 20m Текст", "напоминания", "remind ...")
        const remAddM = raw.match(/^(?:напомни|remind)\s+(?:через\s+|in\s+)?(.+)$/i);
        if (remAddM) {
            const spec = remAddM[1].trim();
            if (/^(\d+\s*(?:m|мин|h|ч)|\d{1,2}:\d{2})\s+.+$/i.test(spec))
                rows.push(row("action", "rem:add", I18n.t("Напомнить: ", "Remind: ") + spec.slice(0, 52), I18n.t("Enter — поставить напоминание", "Enter to schedule reminder"), "bell", 2.0, () => CalendarEvents.parseAndAdd(spec)));
        }
        if (/^(?:напом|remind|календар|cal)/.test(q)) {
            const ups = CalendarEvents.upcoming();
            for (let i = 0; i < ups.length; i++) {
                const u = ups[i];
                rows.push(row("action", "rem:" + u.id, CalendarEvents.formatAt(u.at) + "  ·  " + u.text.slice(0, 48), I18n.t("Напоминание · Enter — удалить", "Reminder · Enter to remove"), "bell", 1.9 - i * 0.01, () => CalendarEvents.remove(u.id)));
            }
        }

        // 1.8. QR generator / scanner ("qr", "qr <text>", "qr scan")
        if (/^qr(?:\s|$)/i.test(raw)) {
            const qrArg = raw.slice(2).trim();
            if (qrArg.toLowerCase() === "scan" || qrArg.toLowerCase() === "скан")
                return [row("action", "qr:scan", I18n.t("Сканировать QR-код с экрана", "Scan QR code from screen"), "slurp + grim + zbarimg → буфер", "search", 2.0, () => Shell.scanQr())];
            rows.push(row("action", "qr:gen", qrArg ? I18n.t("QR-код: ", "QR Code: ") + qrArg.slice(0, 48) : I18n.t("QR-код из буфера обмена", "QR Code from clipboard"), I18n.t("Enter — показать QR-карточку", "Enter to show QR popup"), "share", 2.0, () => Shell.showQr(qrArg)));
            rows.push(row("action", "qr:scan", I18n.t("Сканировать QR-код с экрана", "Scan QR code from screen"), "slurp + zbarimg → буфер", "search", 1.9, () => Shell.scanQr()));
            return rows;
        }

        // 1.9. VPN quick toggle ("vpn" / "vpn <name>")
        if (/^vpn(?:\s|$)/i.test(raw)) {
            const vq = norm(raw.slice(3));
            if (Wifi.vpns.length === 0) {
                Wifi.refreshVpns();
                rows.push(row("action", "vpn:none", I18n.t("VPN-профили не найдены в NetworkManager", "No NetworkManager VPN profiles found"), I18n.t("Настрой WireGuard/OpenVPN через nmcli", "Configure WireGuard/OpenVPN via nmcli"), "shield", 1.9, () => Wifi.refreshVpns()));
            } else {
                for (let i = 0; i < Wifi.vpns.length; i++) {
                    const v = Wifi.vpns[i];
                    if (vq && norm(v.name).indexOf(vq) < 0)
                        continue;
                    rows.push(row("action", "vpn:" + v.name, (v.active ? "● " : "○ ") + v.name + " (" + v.type + ")", v.active ? I18n.t("Активен · Enter — отключить", "Active · Enter to disconnect") : I18n.t("Отключён · Enter — подключить", "Inactive · Enter to connect"), "shield", 2.0 - i * 0.01, () => Wifi.toggleVpn(v.name)));
                }
            }
            if (rows.length > 0)
                return rows;
        }

        // 1.10. Dev & System power commands: kill, port/ports, svc, uuid, pass, ts/epoch, b64
        if (/^kill(?:\s|$)/i.test(raw)) {
            const pq = raw.slice(4).trim();
            _requestSys("procs", pq);
            if (_sysRows.length === 0)
                return [row("action", "kill:wait", I18n.t("Поиск процессов…", "Searching processes…"), pq || I18n.t("топ по RAM", "top by RAM"), "chip", 2.0, () => {})];
            for (let i = 0; i < _sysRows.length; i++) {
                const p = _sysRows[i];
                const pid = p.pid;
                rows.push(row("action", "kill:" + pid, p.name + "  (PID " + pid + ") · " + p.mem_mb + " MB · " + p.cpu + "% CPU", I18n.t("Enter — завершить процесс · ", "Enter to kill · ") + (p.cmd || ""), "close", 2.0 - i * 0.01, () => Quickshell.execDetached(["kill", "-TERM", String(pid)])));
            }
            return rows;
        }
        if (/^ports?(?:\s|$)/i.test(raw)) {
            const pq = raw.replace(/^ports?\s*/i, "").trim();
            _requestSys("ports", pq);
            if (_sysRows.length === 0)
                return [row("action", "port:wait", I18n.t("Проверка открытых портов…", "Scanning listening ports…"), pq || "TCP / UDP", "network", 2.0, () => {})];
            for (let i = 0; i < _sysRows.length; i++) {
                const p = _sysRows[i];
                const pid = p.pid;
                rows.push(row("action", "port:" + p.proto + ":" + p.port, ":" + p.port + "  (" + p.proto + ")  ·  " + p.name + (pid ? " [PID " + pid + "]" : ""), pid ? I18n.t("Enter — освободить порт (SIGTERM)", "Enter to free port (SIGTERM)") : p.local, "network", 2.0 - i * 0.01, () => {
                    if (pid > 0)
                        Quickshell.execDetached(["kill", "-TERM", String(pid)]);
                    else
                        _copyText(p.local);
                }));
            }
            return rows;
        }
        if (/^svc(?:\s|$)/i.test(raw)) {
            const sq = raw.slice(3).trim();
            _requestSys("services", sq);
            if (_sysRows.length === 0)
                return [row("action", "svc:wait", I18n.t("Поиск systemd-сервисов…", "Searching systemd services…"), sq || "user + system", "gear", 2.0, () => {})];
            for (let i = 0; i < _sysRows.length; i++) {
                const sv = _sysRows[i];
                const unit = sv.unit;
                const isUser = sv.scope === "user";
                rows.push(row("action", "svc:" + sv.scope + ":" + unit, (sv.active === "active" ? "● " : "○ ") + unit + "  [" + sv.scope + " · " + sv.sub + "]", I18n.t("Enter — перезапустить · ", "Enter to restart · ") + (sv.desc || ""), "refresh", 2.0 - i * 0.01, () => {
                    if (isUser)
                        Quickshell.execDetached(["systemctl", "--user", "restart", unit]);
                    else
                        Quickshell.execDetached(["pkexec", "systemctl", "restart", unit]);
                }));
            }
            return rows;
        }
        if (q === "uuid") {
            const u = _genUuid();
            return [row("action", "dev:uuid", u, I18n.t("UUID v4 · Enter — скопировать", "UUID v4 · Enter to copy"), "note", 2.0, () => _copyText(u))];
        }
        const passM = raw.match(/^pass(?:\s+(\d+))?$/i);
        if (passM) {
            const plen = passM[1] ? parseInt(passM[1]) : 20;
            const pw = _genPass(plen);
            return [row("action", "dev:pass", pw, I18n.t("Пароль (", "Password (") + pw.length + I18n.t(" симв.) · Enter — скопировать", " chars) · Enter to copy"), "lock", 2.0, () => _copyText(pw))];
        }
        const tsM = raw.match(/^(?:ts|epoch)(?:\s+(\d+))?$/i);
        if (tsM) {
            if (tsM[1]) {
                const num = parseInt(tsM[1]);
                const ms = num > 1e12 ? num : num * 1000;
                const formatted = Qt.formatDateTime(new Date(ms), "yyyy-MM-dd HH:mm:ss");
                return [row("action", "dev:ts:conv", formatted, "Unix " + num + " · " + I18n.t("Enter — скопировать", "Enter to copy"), "clock", 2.0, () => _copyText(formatted))];
            }
            const sec = String(Math.floor(Date.now() / 1000));
            return [row("action", "dev:ts:now", sec, I18n.t("Текущий Unix timestamp · Enter — скопировать", "Current Unix timestamp · Enter to copy"), "clock", 2.0, () => _copyText(sec))];
        }
        const b64M = raw.match(/^b64\s+(.+)$/i);
        if (b64M) {
            const payload = b64M[1].trim();
            const enc = Qt.btoa(payload);
            const res = [row("action", "dev:b64:enc", enc, I18n.t("Base64 encode · Enter — скопировать", "Base64 encode · Enter to copy"), "note", 2.0, () => _copyText(enc))];
            if (/^[A-Za-z0-9+/=_-]{4,}$/.test(payload)) {
                const normB64 = payload.replace(/-/g, "+").replace(/_/g, "/");
                const dec = Qt.atob(normB64);
                if (dec)
                    res.unshift(row("action", "dev:b64:dec", dec, I18n.t("Base64 decode · Enter — скопировать", "Base64 decode · Enter to copy"), "note", 2.05, () => _copyText(dec)));
            }
            return res;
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
                const sc = Math.max(best(a.words, vs), a.also ? best(a.also, vs) * 0.98 : 0);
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

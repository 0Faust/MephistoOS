pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// The setup wizard's course (SetupWizard.qml covers the screens with it): the questions in
// order, where one is, how it ends — done, closed (opened again) or `mephisto setup skip` —
// and when it opens by itself.
Scope {
    id: root

    property int step: 0
    property bool tipsAfter: true
    property bool offered: false
    property var assistant: null    // the questions on screen now (tests walk them)
    // GitHub's login lives here: it goes on while the steps change
    readonly property alias github: githubLogin
    SetupGitHub {
        id: githubLogin
    }
    // a touchpad here (the mouse step offers its scrolling direction then)
    property bool touchpad: false
    Process {
        id: touchpadProbe
        command: ["grep", "-qi", "touchpad", "/proc/bus/input/devices"]
        onExited: code => root.touchpad = code === 0
    }
    // Golden Gate switched on by "I come from a Mac": another answer takes it back
    property bool macByWizard: false
    // the screen the questions are on; the others say where they are
    property string hostName: ""
    readonly property var host: Shell.screenByName(hostName) || Shell.focusedScreen || Shell.screens[0] || null

    // The questions, in order: the language, the look (theme, light, motion), the screen and the
    // input, windows and widgets, the wallpaper (a picture, a live one, the Classic studio), the
    // laptop (on one), the packages the shell itself needs, who one is and the browser, the apps,
    // the modules and the keys to start with. `blocks`: the
    // groups of the settings tree (tree.json) a step shows as they are on their Settings page
    // — the page is found by the group, wherever the tree puts it. A step with `when: false`
    // is skipped. `attention`: where the pulsing outline points first — "answer" (until
    // something is picked, then Continue) or "next".
    readonly property var stepList: [
        {
            "id": "hello",
            "icon": "sparkle",
            "short": I18n.t("Приветствие", "Welcome"),
            "title": I18n.t("Добро пожаловать в MephistoOS", "Welcome to MephistoOS"),
            "text": I18n.t("Выбери язык. Шаги можно проходить по порядку или открывать слева, в любом порядке.", "Pick a language. Go through the steps in order, or open any of them on the left.")
        },
        {
            "id": "theme",
            "icon": "palette",
            "short": I18n.t("Стиль и тема", "Theme & style"),
            "title": I18n.t("Стиль, палитра и анимации", "Theme, palette & motion"),
            "text": I18n.t("Пять тем: нажми на любую, и мастер сразу в неё переоденется. Ниже день и ночь, цвет папок и анимации.", "Five themes: click one and the wizard puts it on at once. Below: day and night, the folders' colour and motion.")
        },
        {
            "id": "input",
            "icon": "keyboard",
            "short": I18n.t("Экран и ввод", "Display & input"),
            "title": I18n.t("Экран, клавиатура и мышь", "Display, keyboard & mouse"),
            "text": I18n.t("Поворот и частота экрана, тёплый свет по вечерам, раскладки клавиатуры, мышь и тачпад.", "The screen's rotation and refresh rate, warm light in the evening, keyboard layouts, mouse and touchpad."),
            "blocks": ["keyboard/keyboard-layouts"]
        },
        {
            "id": "workspace",
            "icon": "window",
            "short": I18n.t("Окна и виджеты", "Windows & widgets"),
            "title": I18n.t("Окна, виджеты и терминал", "Windows, widgets & terminal"),
            "text": I18n.t("Как ведут себя окна, что стоит на рабочем столе и чем встречает терминал.", "How windows behave, what stands on the desktop and what the terminal greets you with.")
        },
        {
            "id": "walls",
            "icon": "image",
            "short": I18n.t("Обои", "Wallpaper"),
            "title": I18n.t("Обои: картинка, живые или студия", "Wallpaper: a picture, a live one or the studio"),
            "text": I18n.t("Выбранное сразу встаёт на рабочий стол за мастером. Цвета оболочки берутся из обоев.", "What you pick goes onto the desktop behind the wizard at once. The shell takes its colours from the wallpaper.")
        },
        {
            "id": "laptop",
            "icon": "battery",
            "short": I18n.t("Ноутбук", "Laptop"),
            "title": I18n.t("Ноутбук и энергосбережение", "Laptop & power"),
            "text": I18n.t("Авто-экономия на батарее, порог заряда и автоматическое переключение sched_ext в powersave.", "Auto-eco on battery, charge threshold, and automatic sched_ext powersave switching."),
            "blocks": ["battery/eco", "battery/charge-limit"],
            "when": Laptop.isLaptop
        },
        {
            "id": "parts",
            "icon": "plug",
            "short": I18n.t("Для оболочки", "For the shell"),
            "title": I18n.t("Что нужно самой оболочке", "What the shell itself needs"),
            "text": I18n.t("Мастер проверил систему: ✓ уже стоит, отмеченное поставится на последнем шаге.", "The wizard has checked the system: ✓ is there already, what is ticked goes in at the last step.")
        },
        {
            "id": "preset",
            "icon": "layers",
            "short": I18n.t("Пресет и браузер", "Preset & browser"),
            "title": I18n.t("Пресет программ и браузер", "App preset & default browser"),
            "text": I18n.t("Скажи, чем занимаешься, и мастер отметит подходящие программы. Браузер будет открываться по Mod+X и по ссылкам.", "Say what you do and the wizard ticks the apps for it. The browser opens on Mod+X and on links.")
        },
        {
            "id": "apps",
            "icon": "package",
            "short": I18n.t("Программы", "Apps"),
            "title": I18n.t("Какие программы поставить", "Which apps to install"),
            "text": I18n.t("✓ уже стоит. Отмеченное поставится на последнем шаге, пароль спросят один раз.", "✓ is there already. What is ticked goes in at the last step, the password is asked once.")
        },
        {
            "id": "ready",
            "icon": "bolt",
            "short": I18n.t("Модули и старт", "Modules & launch"),
            "title": I18n.t("Модули MephistoOS и запуск", "MephistoOS modules & launch"),
            "text": I18n.t("Включи нужное, при желании привяжи GitHub, и можно начинать.", "Switch on what you need, link GitHub if you like, and off you go.")
        },
        {
            "id": "install",
            "icon": "package",
            "short": I18n.t("Установка", "Installing"),
            "title": setupInstall.done ? (setupInstall.failed.length || setupInstall.auth ? I18n.t("Установка завершена с ошибками", "Installation finished with issues") : I18n.t("Всё установлено", "Everything is installed")) : I18n.t("Установка…", "Installing…"),
            "text": setupInstall.done ? (setupInstall.auth ? I18n.t("Без пароля администратора программы не поставить. Попробуй ещё раз или пропусти — потом: Настройки → Обновления.", "The apps can't go in without the admin password. Try again or skip: later, Settings → Updates.") : setupInstall.failed.length ? I18n.t("Не все поставились — можно повторить, а можно идти дальше.", "Not all of them made it: try again, or go on.") : I18n.t("Всё на месте. Можно начинать.", "Everything is in place. Let's start.")) : I18n.t("Пароль спросят один раз. Рабочий стол откроется, когда всё встанет.", "The password is asked once. The desktop opens when everything is in."),
            "when": setupInstall.active
        }
    ]
    // ---- the apps (data/apps-catalog.json, scripts/apps-install.py) ----
    property var catalog: ({
            "apps": [],
            "groups": [],
            "personas": [],
            "browsers": []
        })
    property var appStatus: ({})        // id -> {installed, via}; empty until checked
    readonly property bool appsChecked: Object.keys(appStatus).length > 0
    // «Which browser?»: the catalog's browsers and the ones installed some other way
    // (scripts/apps-install.py browsers); current = the default browser now
    property var browserList: []
    property string browserNow: ""
    // the one Mod+X and links will open: the pick, else what is the default now, else Helium
    readonly property string browser: Config.setup.browser || browserNow || "helium"
    function isCatalogBrowser(id) {
        return (catalog.browsers || []).includes(id);
    }
    Process {
        id: browserProbe
        command: ["python3", Quickshell.shellDir + "/scripts/apps-install.py", "browsers"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    root.browserList = d.list || [];
                    root.browserNow = d.current || "";
                } catch (e) {}
                root.keepBrowser();
            }
        }
    }
    // a replacement: the new one is ticked, the one picked before (a catalog browser) is not
    function pickBrowser(id) {
        const old = browser;
        let list = (Config.setup.apps || []).filter(a => a !== old && a !== id);
        if (isCatalogBrowser(id))
            list.push(id);
        Config.setup.browser = id;
        Config.setup.apps = list;
    }
    // the main browser is always among the apps to install
    function keepBrowser() {
        if (isCatalogBrowser(browser) && !(Config.setup.apps || []).includes(browser))
            Config.setup.apps = (Config.setup.apps || []).concat([browser]);
    }
    FileView {
        path: Quickshell.shellDir + "/data/apps-catalog.json"
        printErrors: false
        onLoaded: {
            try {
                root.catalog = JSON.parse(text());
            } catch (e) {}
            root.seedApps();
        }
    }
    // ---- what the shell itself needs (data/shell-packages.json; its state comes with appStatus) ----
    property var partList: []
    readonly property var parts: partList.filter(p => p.when !== "laptop" || Laptop.isLaptop)
    property var partsPick: []          // the ticked ones: all but the optional, until changed
    function togglePart(id, on) {
        const now = partsPick.filter(p => p !== id);
        partsPick = on ? now.concat([id]) : now;
    }
    readonly property var partsToInstall: appsChecked ? parts.filter(p => partsPick.includes(p.id) && !(appStatus[p.id] || {}).installed && (appStatus[p.id] || {}).via).map(p => p.id) : []
    // needed or advised and not there: the first step says so
    readonly property int partsLacking: appsChecked ? parts.filter(p => p.need !== "maybe" && !(appStatus[p.id] || {}).installed).length : 0
    FileView {
        path: Quickshell.shellDir + "/data/shell-packages.json"
        printErrors: false
        onLoaded: {
            try {
                root.partList = JSON.parse(text()).parts;
                root.partsPick = root.partList.filter(p => p.need !== "maybe").map(p => p.id);
            } catch (e) {}
        }
    }
    // what the installer's menu picked (scripts/apps-install.py remembers it)
    property var installerPick: null
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/mephistoos/apps.json"
        printErrors: false
        onLoaded: {
            try {
                root.installerPick = JSON.parse(text()).apps || [];
            } catch (e) {}
            root.seedApps();
        }
    }
    // nothing picked yet: the installer's pick, else «Как у автора» (everything the author has)
    function seedApps() {
        if (Config.setup.persona || (Config.setup.apps || []).length || !catalog.groups.length)
            return;
        if (installerPick && installerPick.length) {
            Config.setup.apps = installerPick.slice();
            return;
        }
        pickPersona("author");
    }
    Process {
        id: appProbe
        command: ["python3", Quickshell.shellDir + "/scripts/apps-install.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.appStatus = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    function groupApps(gid) {
        const g = (catalog.groups || []).find(x => x.id === gid);
        return g ? g.apps : [];
    }
    // all of a group on or off
    function toggleGroup(gid, on) {
        const ids = groupApps(gid);
        const rest = (Config.setup.apps || []).filter(a => !ids.includes(a));
        Config.setup.apps = on ? rest.concat(ids) : rest;
        keepBrowser();
    }
    // a persona ticks its apps and keeps the browsers ticked so far (the main one always: the
    // «Which browser?» step); one with groups («Как у автора») ticks whole groups
    function pickPersona(id) {
        const p = catalog.personas.find(x => x.id === id);
        Config.setup.persona = id;
        if (!p)
            return;
        if (p.groups) {
            let ids = [];
            for (const g of p.groups)
                ids = ids.concat(groupApps(g));
            Config.setup.apps = ids;
        } else {
            const browsers = (Config.setup.apps || []).filter(a => isCatalogBrowser(a));
            Config.setup.apps = browsers.concat(p.apps.filter(a => !isCatalogBrowser(a)));
        }
        keepBrowser();
    }
    // the main browser stays ticked: «Which browser?» changes it
    function toggleApp(id, on) {
        if (!on && id === browser)
            return;
        const now = (Config.setup.apps || []).filter(a => a !== id);
        Config.setup.apps = on ? now.concat([id]) : now;
    }
    // ---- the install, inside the wizard: the admin password once (pkexec → the shell's polkit
    // dialog), progress per app, the desktop held until it is over (scripts/apps-install.py --events)
    QtObject {
        id: setupInstall
        property bool active: false     // the «install» step is in the list
        property bool running: false
        property bool done: false
        property var items: []          // [{id, ru, en, icon, installed, via, state: wait|run|done|fail}]
        property string current: ""
        property string status: ""      // what it does right now (the last line of the output)
        property int n: 0
        property int of: 0
        property var failed: []
        property string auth: ""        // why it never started (the password was not given…)
        property bool authWait: false   // pkexec is up: the password is being asked right now
        property var log: []
        property real sub: 0            // how far the app now going is (pacman's "(3/12) installing …")
    }
    readonly property alias installState: setupInstall
    function onInstallEvent(e) {
        setupInstall.authWait = e.ev === "auth";
        if (e.ev === "plan") {
            setupInstall.items = e.items.map(x => Object.assign({}, x, {
                    "state": x.installed ? "done" : "wait"
                }));
        } else if (e.ev === "auth") {
            setupInstall.status = I18n.t("введи пароль администратора", "enter the admin password");
        } else if (e.ev === "step") {
            setupInstall.status = e.text;
        } else if (e.ev === "item") {
            setupInstall.items = setupInstall.items.map(x => x.id !== e.id ? x : Object.assign({}, x, {
                    "state": e.state === "start" ? "run" : e.state
                }));
            setupInstall.n = e.n;
            setupInstall.of = e.of;
            setupInstall.current = e.state === "start" ? e.id : "";
            setupInstall.sub = 0;
        } else if (e.ev === "done") {
            setupInstall.failed = (e.failed || []).concat(e.skipped || []);
            setupInstall.auth = e.auth || "";
            setupInstall.done = true;
            setupInstall.running = false;
            setupInstall.current = "";
            appProbe.running = true;
        }
    }
    Process {
        id: installProc
        // the log in the wizard's language, whatever the system's is
        environment: ({"MEPHISTO_LANG": I18n.english ? "en" : "ru"})
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("EV ")) {
                    try {
                        root.onInstallEvent(JSON.parse(line.slice(3)));
                    } catch (e) {}
                    return;
                }
                // eslint-disable-next-line no-control-regex
                const clean = line.replace(/\x1b\[[0-9;]*[A-Za-z]/g, "").replace(/\r/g, "").trim();
                if (!clean)
                    return;
                // pacman prints its question and answers it itself, then downloads without a word
                if (/\[[^\]\s]\/[^\]\s]\]$/.test(clean)) {
                    setupInstall.status = I18n.t("качаю пакеты, большие идут несколько минут", "downloading packages, the big ones take minutes");
                    return;
                }
                setupInstall.log = setupInstall.log.concat([clean]).slice(-120);
                if (setupInstall.running && !clean.startsWith("»"))
                    setupInstall.status = clean;
                const part = Shell.stepOf(clean, setupInstall.sub);
                if (part >= 0)
                    setupInstall.sub = part;
            }
        }
        onExited: (code, status) => {
            setupInstall.authWait = false;
            if (!setupInstall.done) {
                setupInstall.done = true;
                setupInstall.running = false;
                setupInstall.failed = setupInstall.items.filter(x => x.state !== "done").map(x => x.id);
            }
        }
    }
    function startInstall(ids) {
        setupInstall.active = true;
        setupInstall.running = true;
        setupInstall.done = false;
        setupInstall.failed = [];
        setupInstall.auth = "";
        setupInstall.n = 0;
        setupInstall.sub = 0;
        setupInstall.of = ids.length;
        setupInstall.status = I18n.t("начинаю…", "starting…");
        setupInstall.items = ids.map(i => {
            const a = (catalog.apps || []).concat(partList).find(x => x.id === i) || {};
            return {
                "id": i,
                "ru": a.ru || i,
                "en": a.en || i,
                "icon": a.icon || "package",
                "installed": false,
                "via": "",
                "state": "wait"
            };
        });
        // the shell's own password dialog, if it lost the session's slot to nobody (an agent that
        // was there at login and quit since): asked for again before pkexec looks for one (#62)
        if (!Shell.polkitRegistered && Shell.polkitReregister)
            Shell.polkitReregister();
        installProc.command = ["python3", Quickshell.shellDir + "/scripts/apps-install.py", "install", "--events", "--no-wait", "--browser", browser].concat(ids);
        installProc.running = true;
    }
    // the UI self-test (tests/ui/Driver.qml): the install step fed with events, no process
    function simulateInstall(evs) {
        setupInstall.active = true;
        setupInstall.running = true;
        setupInstall.done = false;
        for (const e of evs)
            onInstallEvent(e);
        step = steps.findIndex(s => s.id === "install");
    }
    // «Ещё раз»: only what didn't make it
    function retryInstall() {
        const again = setupInstall.auth ? toInstall : setupInstall.failed.filter(i => (appStatus[i] || {}).via !== "");
        startInstall(again.length ? again : toInstall);
    }
    // ---- «What else MephistoOS can do» (scripts/features.py): game mode, the mouse in games, voice
    // input (installed with the apps: catalog id "voxtype"), and the keys of the rest ----
    property var features: ({})
    Process {
        id: featureProbe
        command: ["python3", Quickshell.shellDir + "/scripts/features.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.features = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    function refreshFeatures() {
        featureProbe.running = true;
    }
    function setFeature(what, on) {
        if (Shell.dev || Quickshell.env("MEPHISTO_TEST") === "1")
            return;
        Quickshell.execDetached(["sh", "-c", 'python3 "$1" set "$2" "$3" >/dev/null; exit 0', "sh", Quickshell.shellDir + "/scripts/features.py", what, on ? "on" : "off"]);
        featureTimer.restart();
    }
    Timer {
        id: featureTimer
        interval: 1500
        onTriggered: root.refreshFeatures()
    }
    // the mouse in games: the rate (0 = as it is) and which mouse; its service runs when it is on
    function setMouseRate(rate) {
        Config.gaming.mouseRate = rate;
        if (rate > 0 && !((features.mouse || {}).enabled))
            setFeature("mouse", true);
    }
    // voice input is a download (1.6 GB): it goes with the apps
    readonly property bool voiceWanted: (Config.setup.apps || []).includes("voxtype")
    function setVoice(on) {
        toggleApp("voxtype", on);
        if (!on && (features.voice || {}).installed)
            setFeature("voice", false);
        else if (on && (features.voice || {}).installed)
            setFeature("voice", true);
    }

    // what is left to install: ticked and not there yet (wait until appProbe finishes)
    readonly property var appsToInstall: appsChecked ? (Config.setup.apps || []).filter(a => !(appStatus[a] || {}).installed && (appStatus[a] || {}).via) : []
    // … the shell's own first: they are small, and it is the shell that waits for them
    readonly property var toInstall: partsToInstall.concat(appsToInstall)
    function installApps() {
        const ids = toInstall;
        if (Shell.dev || Quickshell.env("MEPHISTO_TEST") === "1")
            return;
        // the pick is remembered either way (install remembers all it is given, skips what is
        // there): updates bring what the author adds to its groups
        // the browser: made the default once it is there (now, when it is installed already)
        const pick = ["--browser", browser].concat(Config.setup.apps || []);
        if (ids.length === 0) {
            Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/apps-install.py", "pick"].concat(pick));
            return false;
        }
        // remembered as picked (updates bring what the author adds to these groups) …
        Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/apps-install.py", "pick"].concat(Config.setup.apps || []));
        // … and installed right here, the wizard's last step
        startInstall(ids);
        return true;
    }

    readonly property var steps: stepList.filter(s => s.when === undefined || s.when)
    readonly property int last: steps.length - 1
    readonly property var cur: steps[Math.min(step, last)] || steps[0]
    onLastChanged: step = Math.min(step, last)

    function go(i) {
        step = Math.max(0, Math.min(last, i));
    }
    function next() {
        // the install runs: nothing goes on until it is over
        if (setupInstall.running)
            return;
        if (cur && cur.id === "ready" && !setupInstall.active && installApps()) {
            step = steps.findIndex(s => s.id === "install");
            return;
        }
        if (step < last)
            step++;
        else
            finish();
    }
    function back() {
        if (setupInstall.running || (cur && cur.id === "install"))
            return;
        if (step > 0)
            step--;
    }
    function close() {
        if (githubLogin.state === "waiting")
            githubLogin.cancel();
        Shell.setupOpen = false;
        Shell.setupFirstRun = false;
        step = 0;
    }
    // the first run's «Skip setup»: a plain desktop as it comes — nothing installed, no
    // telemetry; the wizard stays in Settings → Account (16.10: the first run could only be left
    // from a text console)
    function skipAll() {
        if (setupInstall.running)
            return;
        Config.setup.complete = true;
        if (!Config.setup.telemetry && Telemetry.hasEndpoint)
            Telemetry.setConsent("no");
        setupInstall.active = false;
        close();
    }
    function finish() {
        if (setupInstall.running)
            return;
        Config.setup.complete = true;
        // the telemetry step passed with neither card picked: that is a no
        if (!Config.setup.telemetry && Telemetry.hasEndpoint)
            Telemetry.setConsent("no");
        // the tips start where the questions were answered, once the wizard's screens are gone;
        // the search for wallpapers after them
        endedOn = host ? host.name : "";
        tipsOn = tipsAfter ? endedOn || "-" : "";
        wallsWaiting = wallsAfter;
        wallsAfter = false;
        if (!setupInstall.active)
            installApps();
        setupInstall.active = false;
        close();
        if (tipsOn || wallsWaiting)
            tipsTimer.start();
    }
    // `mephisto setup skip`: done for now; Settings → Account has it again
    function later() {
        Config.setup.complete = true;
        close();
    }

    // not a fixed wait: the wizard's windows (Shell.setupCovers) are gone first, then one more
    // turn of the event loop; 3 s at the most
    property string tipsOn: ""
    // «Найти ещё в сети» of the wallpaper step: the picker can't open over the wizard
    property bool wallsAfter: false
    property bool wallsWaiting: false
    property string endedOn: ""
    function showWalls() {
        if (!wallsWaiting || Shell.setupLocked)
            return;
        wallsWaiting = false;
        WallPicker.tab = "find";
        WallPicker.show(endedOn);
    }
    Connections {
        target: Tour
        function onRunningChanged() {
            if (!Tour.running)
                root.showWalls();
        }
    }
    Timer {
        id: tipsTimer
        interval: 50
        repeat: true
        property int waited: 0
        onRunningChanged: if (running)
            waited = 0
        onTriggered: {
            waited += interval;
            if (Shell.setupCovers > 0 && waited < 3000)
                return;
            stop();
            if (!root.tipsOn) {
                Qt.callLater(root.showWalls);
                return;
            }
            const where = root.tipsOn === "-" ? "" : root.tipsOn;
            root.tipsOn = "";
            Qt.callLater(() => Tour.start(where));
        }
    }
    Connections {
        target: Shell
        function onSetupStepRequested(step) {
            root.go(step);
        }
        function onSetupSkipRequested() {
            root.marker = 1;
            if (Shell.setupOpen || !Config.setup.complete)
                root.later();
        }
        function onSetupOpenChanged() {
            root.opened();
        }
    }

    // what the system has, looked up each time the wizard opens. This file is loaded by the opening
    // itself (DesktopFeatures), after its signal: so once more when it is there
    Component.onCompleted: opened()
    function opened() {
        if (Shell.setupOpen) {
            githubLogin.refresh();
            touchpadProbe.running = true;
            appProbe.running = true;
            browserProbe.running = true;
            featureProbe.running = true;
        }
        pickHost();
    }
    // … and let go of with the closing: not before the tips and the search have had their turn
    Binding {
        target: Shell
        property: "setupAfter"
        value: root.tipsOn !== "" || root.wallsWaiting
    }

    // the questions on the screen in use when they open
    function pickHost() {
        if (Shell.setupLocked && hostName === "")
            hostName = Shell.focusedScreen ? Shell.focusedScreen.name : "";
        else if (!Shell.setupLocked)
            hostName = "";
    }

    // ~/.config/mephistoos/setup-skipped, left by `mephisto setup skip` (scripts/setup-cli.py):
    // the way out that works even when this shell never answered
    property int marker: 0          // 0: not known yet, 1: there, 2: not
    FileView {
        path: Config.dir + "/setup-skipped"
        printErrors: false
        onLoaded: root.marker = 1
        onLoadFailed: root.marker = 2
    }

    // the first run: once the settings are read, the skip marker looked for and the loading
    // screen gone (dev runs sit next to a live session: never by themselves)
    Timer {
        interval: 1200
        running: Config.ready && !Config.setup.complete && !root.offered && !Shell.dev && root.marker !== 0 && !Shell.bootOpen && !Shell.bootCover
        onTriggered: {
            root.offered = true;
            if (root.marker === 1) {
                Config.setup.complete = true;
                return;
            }
            Shell.setupFirstRun = true;
            Shell.setupOpen = true;
        }
    }
}

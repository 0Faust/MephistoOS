pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Umbriel key bindings for Settings → Shortcuts: read and edited through
// scripts/keybinds.py — ~/.config/mephistoos/umbriel-desktop.toml, validated and backed up
// by adapter/toml_txn.py.
Singleton {
    id: root

    property string profile: ""             // umbriel
    property string theme: ""               // its name in words
    property string file: ""
    property var binds: []
    property var sections: []
    property bool loaded: false
    property string log: ""
    property bool failed: false
    readonly property bool busy: writer.running
    readonly property string ipc: 'qs -p "$MEPHISTO_SHELL" ipc call mephistoos '

    function refresh() {
        if (!reader.running)
            reader.running = true;
    }
    function apply(ops) {
        if (writer.running)
            return;
        if (Shell.dev && Quickshell.env("HOME") === "/home/" + (Quickshell.env("USER") || "")) {
            log = I18n.t("В dev-режиме конфиг Umbriel не изменяется", "Dev mode does not modify the Umbriel config");
            failed = true;
            return;
        }
        writer.command = ["python3", Quickshell.shellDir + "/scripts/keybinds.py", JSON.stringify(ops)];
        writer.running = true;
    }

    // ---- key names ----
    readonly property var modNames: ({
            "mod": "Mod",
            "super": "Mod",
            "win": "Mod",
            "ctrl": "Ctrl",
            "control": "Ctrl",
            "shift": "Shift",
            "alt": "Alt"
        })
    function normKey(key) {
        const parts = String(key || "").split("+");
        const mods = parts.slice(0, -1).map(p => (modNames[p.toLowerCase()] || p).toLowerCase()).sort();
        return mods.concat([(parts[parts.length - 1] || "").toLowerCase()]).join("+");
    }
    function bindFor(key, exceptId) {
        const k = normKey(key);
        // another bind already owns this combination
        return binds.find(b => b.id !== exceptId && b.after !== false && normKey(b.key) === k) || null;
    }
    // evdev key codes (Wayland scan code − 8) → xkb key names, US layout, so
    // the combination is the same whatever layout is active while recording
    readonly property var scanNames: ({
            "1": "Escape", "2": "1", "3": "2", "4": "3", "5": "4", "6": "5", "7": "6", "8": "7", "9": "8", "10": "9", "11": "0",
            "12": "Minus", "13": "Equal", "14": "BackSpace", "15": "Tab",
            "16": "Q", "17": "W", "18": "E", "19": "R", "20": "T", "21": "Y", "22": "U", "23": "I", "24": "O", "25": "P",
            "26": "BracketLeft", "27": "BracketRight", "28": "Return",
            "30": "A", "31": "S", "32": "D", "33": "F", "34": "G", "35": "H", "36": "J", "37": "K", "38": "L",
            "39": "Semicolon", "40": "Apostrophe", "41": "Grave", "43": "Backslash",
            "44": "Z", "45": "X", "46": "C", "47": "V", "48": "B", "49": "N", "50": "M", "51": "Comma", "52": "Period", "53": "Slash",
            "55": "KP_Multiply", "57": "Space", "58": "Caps_Lock",
            "59": "F1", "60": "F2", "61": "F3", "62": "F4", "63": "F5", "64": "F6", "65": "F7", "66": "F8", "67": "F9", "68": "F10",
            "69": "Num_Lock", "70": "Scroll_Lock", "71": "KP_7", "72": "KP_8", "73": "KP_9", "74": "KP_Subtract", "75": "KP_4", "76": "KP_5",
            "77": "KP_6", "78": "KP_Add", "79": "KP_1", "80": "KP_2", "81": "KP_3", "82": "KP_0", "83": "KP_Decimal",
            "87": "F11", "88": "F12", "96": "KP_Enter", "98": "KP_Divide", "99": "Print", "102": "Home", "103": "Up", "104": "Page_Up",
            "105": "Left", "106": "Right", "107": "End", "108": "Down", "109": "Page_Down", "110": "Insert", "111": "Delete",
            "113": "XF86AudioMute", "114": "XF86AudioLowerVolume", "115": "XF86AudioRaiseVolume", "119": "Pause", "127": "Menu",
            "163": "XF86AudioNext", "164": "XF86AudioPlay", "165": "XF86AudioPrev", "166": "XF86AudioStop",
            "183": "F13", "184": "F14", "185": "F15", "186": "F16", "187": "F17", "188": "F18", "189": "F19", "190": "F20",
            "224": "XF86MonBrightnessDown", "225": "XF86MonBrightnessUp"
        })
    // modifier-only presses are not a key
    function isModifier(e) {
        return [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_AltGr, Qt.Key_Hyper_L, Qt.Key_Hyper_R].includes(e.key);
    }
    function keyName(e) {
        const n = scanNames[String(e.nativeScanCode - 8)];
        if (n)
            return n;
        if (e.key >= Qt.Key_A && e.key <= Qt.Key_Z)
            return String.fromCharCode(e.key);
        if (e.key >= Qt.Key_0 && e.key <= Qt.Key_9)
            return String.fromCharCode(e.key);
        if (e.key >= Qt.Key_F1 && e.key <= Qt.Key_F24)
            return "F" + (e.key - Qt.Key_F1 + 1);
        return "";
    }
    function mods(e) {
        const m = e.modifiers;
        return {
            "mod": !!(m & Qt.MetaModifier),
            "ctrl": !!(m & Qt.ControlModifier),
            "shift": !!(m & Qt.ShiftModifier),
            "alt": !!(m & Qt.AltModifier)
        };
    }
    function compose(m, key) {
        if (!key)
            return "";
        return (m.mod ? "Mod+" : "") + (m.ctrl ? "Ctrl+" : "") + (m.alt ? "Alt+" : "") + (m.shift ? "Shift+" : "") + key;
    }
    // "Mod+Shift+T" as chips-friendly text
    readonly property var keyGlyphs: ({
            "left": "←",
            "right": "→",
            "up": "↑",
            "down": "↓",
            "slash": "/",
            "grave": "`",
            "equal": "=",
            "minus": "−",
            "comma": ",",
            "period": ".",
            "bracketleft": "[",
            "bracketright": "]",
            "return": "Enter",
            "kp_enter": "Num Enter",
            "print": "Print Screen"
        })
    function pretty(key) {
        // "submap[resize],h": the mode is named by its section, the key is what is pressed
        return String(key || "").replace(/^submap\[[^\]]*\],/, "").split("+").map(p => {
            const l = p.toLowerCase();
            if (keyGlyphs[l])
                return keyGlyphs[l];
            return l === "mod" || l === "super" || l === "win" ? "Win" : l === "ctrl" || l === "control" ? "Ctrl" : l === "shift" ? "Shift" : l === "alt" ? "Alt" : p.replace(/^XF86Audio/, "♪ ").replace(/^XF86MonBrightness/, "☀ ").replace(/^WheelScroll/, I18n.t("Колесо ", "Wheel ")).replace("ESCAPE", "Esc").replace("Escape", "Esc");
        }).join(" + ");
    }

    // ---- what an action does, in words ----
    readonly property var umbrielNames: ({
            "window-close": I18n.t("Закрыть окно", "Close window"),
            "window-toggle-fullscreen": I18n.t("Окно во весь экран", "Fullscreen window"),
            "window-toggle-maximize": I18n.t("Развернуть колонку", "Maximize column"),
            "window-toggle-maximize-to-edges": I18n.t("Развернуть окно до краёв", "Maximize window to edges"),
            "window-toggle-floating": I18n.t("Плавающее / в сетке", "Toggle floating"),
            "window-toggle-windowed-fullscreen": I18n.t("Окно в окне на весь экран", "Windowed fullscreen"),
            "window-toggle-pinned": I18n.t("Закрепить окно", "Toggle pinned"),
            "window-center": I18n.t("Окно в центр", "Center window"),
            "window-focus-left": I18n.t("Фокус: окно слева", "Focus window left"),
            "window-focus-right": I18n.t("Фокус: окно справа", "Focus window right"),
            "window-focus-up": I18n.t("Фокус: окно выше", "Focus window up"),
            "window-focus-down": I18n.t("Фокус: окно ниже", "Focus window down"),
            "window-focus-next": I18n.t("Фокус: следующее окно", "Focus next window"),
            "window-focus-previous": I18n.t("Фокус: предыдущее окно", "Focus previous window"),
            "window-focus-last": I18n.t("Фокус: прошлое окно", "Focus last window"),
            "window-focus-switch-floating": I18n.t("Фокус: плавающие ↔ сетка", "Focus floating ↔ tiling"),
            "window-move-left": I18n.t("Окно влево", "Move window left"),
            "window-move-right": I18n.t("Окно вправо", "Move window right"),
            "window-move-up": I18n.t("Окно выше", "Move window up"),
            "window-move-down": I18n.t("Окно ниже", "Move window down"),
            "window-move-to-workspace": I18n.t("Окно на стол", "Window to workspace"),
            "window-swap-left": I18n.t("Поменять окно местами влево", "Swap window left"),
            "window-swap-right": I18n.t("Поменять окно местами вправо", "Swap window right"),
            "window-swap-up": I18n.t("Поменять окно местами выше", "Swap window up"),
            "window-swap-down": I18n.t("Поменять окно местами ниже", "Swap window down"),
            "window-swap-next": I18n.t("Поменять окно со следующим", "Swap with next window"),
            "window-swap-previous": I18n.t("Поменять окно с предыдущим", "Swap with previous window"),
            "window-consume-left": I18n.t("Забрать окно в колонку слева", "Consume window left"),
            "window-consume-or-expel-left": I18n.t("Окно в колонку слева / из неё", "Consume/expel window left"),
            "window-consume-or-expel-right": I18n.t("Окно в колонку справа / из неё", "Consume/expel window right"),
            "window-cycle-primary-extent": I18n.t("Следующая ширина колонки", "Next column width"),
            "window-cycle-primary-extent-back": I18n.t("Предыдущая ширина колонки", "Previous column width"),
            "window-cycle-secondary-extent": I18n.t("Следующая высота окна", "Next window height"),
            "window-cycle-secondary-extent-back": I18n.t("Предыдущая высота окна", "Previous window height"),
            "window-modify-primary-extent": I18n.t("Изменить ширину окна", "Resize window width"),
            "window-modify-secondary-extent": I18n.t("Изменить высоту окна", "Resize window height"),
            "window-toggle-scratchpad": I18n.t("Окно в scratchpad", "Send window to scratchpad"),
            "column-center": I18n.t("Центрировать колонку", "Center column"),
            "column-focus-first": I18n.t("Фокус: первая колонка", "Focus first column"),
            "column-focus-last": I18n.t("Фокус: последняя колонка", "Focus last column"),
            "column-move-left": I18n.t("Колонку влево", "Move column left"),
            "column-move-right": I18n.t("Колонку вправо", "Move column right"),
            "column-move-to-first": I18n.t("Колонку в начало", "Move column to first"),
            "column-move-to-last": I18n.t("Колонку в конец", "Move column to last"),
            "column-move-to-workspace": I18n.t("Колонку на стол", "Column to workspace"),
            "column-move-to-output-left": I18n.t("Колонку на монитор слева", "Column to monitor left"),
            "column-move-to-output-right": I18n.t("Колонку на монитор справа", "Column to monitor right"),
            "column-move-to-output-up": I18n.t("Колонку на монитор выше", "Column to monitor up"),
            "column-move-to-output-down": I18n.t("Колонку на монитор ниже", "Column to monitor down"),
            "column-toggle-tabbed": I18n.t("Вкладки колонки", "Toggle tabbed column"),
            "column-toggle-tab-bar": I18n.t("Показать / скрыть вкладки колонки", "Toggle column tab bar"),
            "output-focus-left": I18n.t("Фокус: монитор слева", "Focus monitor left"),
            "output-focus-right": I18n.t("Фокус: монитор справа", "Focus monitor right"),
            "output-focus-up": I18n.t("Фокус: монитор выше", "Focus monitor up"),
            "output-focus-down": I18n.t("Фокус: монитор ниже", "Focus monitor down"),
            "output-toggle": I18n.t("Включить / выключить монитор", "Toggle output"),
            "workspace-switch": I18n.t("Рабочий стол", "Workspace"),
            "workspace-focus-last": I18n.t("Прошлый рабочий стол", "Previous workspace"),
            "workspace-next": I18n.t("Следующий рабочий стол", "Next workspace"),
            "workspace-previous": I18n.t("Предыдущий рабочий стол", "Previous workspace"),
            "workspace-set-layout": I18n.t("Сменить раскладку окон", "Next window layout"),
            "workspace-toggle-show-desktop": I18n.t("Показать рабочий стол", "Show desktop"),
            "layout-toggle-split": I18n.t("Разделить / объединить окно", "Toggle split"),
            "overview-toggle": I18n.t("Обзор", "Overview"),
            "scratchpad-toggle": I18n.t("Показать/скрыть scratchpad", "Toggle scratchpad"),
            "shortcuts-inhibit-toggle": I18n.t("Вернуть хоткеи у игры/окна", "Toggle shortcut inhibit"),
            "session-quit": I18n.t("Выйти из сессии", "Quit session"),
            "scratchpad-window-cycle": I18n.t("Следующее окно scratchpad", "Next scratchpad window"),
            "effect-border-cycle": I18n.t("Сменить эффект рамок", "Next border effect"),
            "effect-screen-cycle": I18n.t("Сменить эффект экрана", "Next screen effect"),
            "zoom-in": I18n.t("Приблизить", "Zoom in"),
            "zoom-out": I18n.t("Отдалить", "Zoom out"),
            "zoom-reset": I18n.t("Сбросить масштаб", "Reset zoom"),
            "submap": I18n.t("Режим клавиш", "Key submap"),
            "spawn": I18n.t("Запустить команду", "Run command")
        })
    // MephistoOS actions that can be put on a key (label, ipc call, icon)
    readonly property var mephistoActions: [
        {
            "id": "tabs",
            "label": I18n.t("Окно во вкладку к соседнему и обратно", "Window into its neighbour's tabs and back"),
            "call": "tabs",
            "icon": "layers"
        },
        {
            "id": "aihub",
            "label": I18n.t("Центр ИИ", "AI centre"),
            "call": "aihub",
            "icon": "sparkle"
        },
        {
            "id": "themestudio",
            "label": I18n.t("Студия тем", "Theme studio"),
            "call": "themestudio",
            "icon": "palette"
        },
        {
            "id": "gamepanel",
            "label": I18n.t("Игровая панель", "Game panel"),
            "call": "gamepanel",
            "icon": "gamepad"
        },
        {
            "id": "modes",
            "label": I18n.t("Режимы системы", "System modes"),
            "call": "modes",
            "icon": "settings"
        },
        {
            "id": "project",
            "label": I18n.t("Второй экран (проекция)", "Second screen (projection)"),
            "call": "laptop project",
            "icon": "monitor"
        },
        {
            "id": "privacyShow",
            "label": I18n.t("Показать окно на стриме", "Show the window on stream"),
            "call": "privacy show",
            "icon": "video"
        },
        {
            "id": "privacyApp",
            "label": I18n.t("Скрывать программу на стриме", "Hide the app on stream"),
            "call": "privacy app",
            "icon": "video"
        },
        {
            "id": "launcher",
            "label": I18n.t("Программы (лаунчер)", "Apps (launcher)"),
            "call": "launcher",
            "icon": "search"
        },
        {
            "id": "startMenu",
            "label": I18n.t("Меню «Пуск»", "Start menu"),
            "call": "startMenu \"\"",
            "icon": "pill"
        },
        {
            "id": "mission",
            "label": I18n.t("Обзор окон (Mission Control)", "Mission Control"),
            "call": "mission",
            "icon": "window"
        },
        {
            "id": "switchWindowNext",
            "label": I18n.t("Следующее окно (Alt+Tab)", "Next window (Alt+Tab)"),
            "call": "switchWindow next",
            "icon": "window"
        },
        {
            "id": "switchWindowPrev",
            "label": I18n.t("Предыдущее окно", "Previous window"),
            "call": "switchWindow prev",
            "icon": "window"
        },
        {
            "id": "settings",
            "label": I18n.t("Настройки MephistoOS", "MephistoOS settings"),
            "call": "settings appearance",
            "icon": "gear"
        },
        {
            "id": "shortcuts",
            "label": I18n.t("Настройки: горячие клавиши", "Settings: shortcuts"),
            "call": "settings shortcuts",
            "icon": "keyboard"
        },
        {
            "id": "keysheet",
            "label": I18n.t("Шпаргалка клавиш", "Shortcut sheet"),
            "call": "keysheet",
            "icon": "keyboard"
        },
        {
            "id": "clipboard",
            "label": I18n.t("Буфер обмена", "Clipboard"),
            "call": "clipboard",
            "icon": "document"
        },
        {
            "id": "lock",
            "label": I18n.t("Заблокировать", "Lock"),
            "call": "lock",
            "icon": "lock"
        },
        {
            "id": "session",
            "label": I18n.t("Меню выключения", "Power menu"),
            "call": "session",
            "icon": "power"
        },
        {
            "id": "idle",
            "label": I18n.t("Заставка", "Idle screen"),
            "call": "idle",
            "icon": "moon"
        },
        {
            "id": "wallpaper",
            "label": I18n.t("Случайные обои", "Random wallpaper"),
            "call": "wallpaper random",
            "icon": "image"
        },
        {
            "id": "wallpicker",
            "label": I18n.t("Выбор обоев", "Wallpaper picker"),
            "call": "wallpicker",
            "icon": "image"
        },
        {
            "id": "skinpicker",
            "label": I18n.t("Смена скина", "Skin picker"),
            "call": "skinpicker",
            "icon": "palette"
        },
        {
            "id": "theme",
            "label": I18n.t("Светлая / тёмная тема", "Light / dark theme"),
            "call": "theme toggle",
            "icon": "sun"
        },
        {
            "id": "lyrics",
            "label": I18n.t("Лирика вкл/выкл", "Lyrics on/off"),
            "call": "showLyrics",
            "icon": "mic"
        },
        {
            "id": "sidebar",
            "label": I18n.t("Сайдбар", "Sidebar"),
            "call": "sidebar",
            "icon": "layers"
        },
        {
            "id": "island",
            "label": I18n.t("Остров вкл/выкл", "Island on/off"),
            "call": "islandToggle",
            "icon": "layers"
        },
        {
            "id": "showDesktop",
            "label": I18n.t("Показать рабочий стол", "Show desktop"),
            "call": "showDesktop",
            "icon": "screen"
        },
        {
            "id": "keycast",
            "label": I18n.t("Показ нажатых клавиш", "Show pressed keys"),
            "call": "keycast",
            "icon": "keyboard"
        },
        {
            "id": "pickColor",
            "label": I18n.t("Пипетка (цвет с экрана)", "Eyedropper (pick a colour)"),
            "call": "pickColor",
            "icon": "palette"
        },
        {
            "id": "clip",
            "label": I18n.t("Клип последних секунд", "Clip the last seconds"),
            "call": "clip",
            "icon": "video"
        },
        {
            "id": "capture",
            "label": I18n.t("Скриншот", "Screenshot"),
            "call": "capture",
            "icon": "camera"
        },
        {
            "id": "shotScreen",
            "label": I18n.t("Скриншот экрана", "Screenshot screen"),
            "call": "shotScreen",
            "icon": "camera"
        },
        {
            "id": "shotWindow",
            "label": I18n.t("Скриншот окна", "Screenshot window"),
            "call": "shotWindow",
            "icon": "camera"
        },
        {
            "id": "lensIn",
            "label": I18n.t("Лупа: приблизить", "Lens: zoom in"),
            "call": "lens in",
            "icon": "search"
        },
        {
            "id": "lensOut",
            "label": I18n.t("Лупа: отдалить", "Lens: zoom out"),
            "call": "lens out",
            "icon": "search"
        },
        {
            "id": "lensClose",
            "label": I18n.t("Лупа: закрыть", "Lens: close"),
            "call": "lens close",
            "icon": "search"
        },
        {
            "id": "mediaToggle",
            "label": I18n.t("Музыка: пауза / играть", "Media: play / pause"),
            "call": "media toggle",
            "icon": "play"
        },
        {
            "id": "mediaNext",
            "label": I18n.t("Музыка: следующий трек", "Media: next track"),
            "call": "media next",
            "icon": "next"
        },
        {
            "id": "mediaPrev",
            "label": I18n.t("Музыка: предыдущий трек", "Media: previous track"),
            "call": "media previous",
            "icon": "prev"
        },
        {
            "id": "volumeUp",
            "label": I18n.t("Громче", "Volume up"),
            "call": "volumeUp",
            "icon": "speaker"
        },
        {
            "id": "volumeDown",
            "label": I18n.t("Тише", "Volume down"),
            "call": "volumeDown",
            "icon": "speaker"
        },
        {
            "id": "mute",
            "label": I18n.t("Звук вкл/выкл", "Mute"),
            "call": "mute",
            "icon": "speakerMute"
        },
        {
            "id": "micMute",
            "label": I18n.t("Микрофон вкл/выкл", "Mute microphone"),
            "call": "micMute",
            "icon": "micMute"
        },
        {
            "id": "taskmgr",
            "label": I18n.t("Диспетчер задач", "Task Manager"),
            "call": "taskManager",
            "icon": "chip"
        }
    ]
    // Umbriel actions offered when adding a shortcut
    readonly property var umbrielActions: ["window-close", "window-toggle-fullscreen", "window-toggle-maximize", "window-toggle-maximize-to-edges", "window-toggle-floating", "window-center", "window-focus-switch-floating", "overview-toggle", "column-center", "column-toggle-tabbed", "window-cycle-primary-extent", "window-cycle-primary-extent-back", "window-cycle-secondary-extent", "workspace-focus-last", "workspace-set-layout", "scratchpad-toggle", "window-toggle-scratchpad", "shortcuts-inhibit-toggle", "window-consume-or-expel-left", "window-consume-or-expel-right", "zoom-in", "zoom-out", "zoom-reset", "session-quit"]
    readonly property var catalog: mephistoActions.map(a => ({
                "label": "MephistoOS · " + a.label,
                "action": "spawn " + ipc + a.call,
                "icon": a.icon
            })).concat(umbrielActions.map(n => ({
                "label": "Umbriel · " + (umbrielNames[n] || n),
                "action": n,
                "icon": "window"
            })))

    function appFor(argv) {
        const exe = String(argv[0] || "").split("/").pop();
        if (exe === "gtk-launch" && argv[1])
            return StartApps.apps.find(a => a.id === argv[1] || a.id === argv[1].replace(/\.desktop$/, "")) || null;
        // the app that *is* this program, not one that merely runs in it ("kitty -e climp")
        const same = StartApps.apps.filter(a => a.command && a.command.length && String(a.command[0]).split("/").pop() === exe);
        return same.find(a => String(a.id).toLowerCase().split(".").pop() === exe.toLowerCase()) || same.find(a => a.command.filter(x => !/^%/.test(x)).length === 1) || StartApps.apps.find(a => String(a.id).toLowerCase() === exe.toLowerCase()) || null;
    }
    function args(action) {
        const out = [];
        const re = /"((?:[^"\\]|\\.)*)"|(\S+)/g;
        let m;
        while ((m = re.exec(action)))
            out.push(m[1] !== undefined ? m[1].replace(/\\(.)/g, "$1") : m[2]);
        return out;
    }
    // the calls and scripts a key can run that are not in the list above: their names
    readonly property var callNames: ({
            "notes": I18n.t("Заметки", "Notes"),
            "projects": I18n.t("Проекты и рабочие столы", "Projects & workspaces"),
            "settings wallpaper": I18n.t("Настройки обоев", "Wallpaper settings"),
            "themestudio": I18n.t("Студия тем", "Theme studio"),
            "brightness up": I18n.t("Яркость выше", "Brightness up"),
            "brightness down": I18n.t("Яркость ниже", "Brightness down"),
            "media pause": I18n.t("Музыка: пауза", "Media: pause")
        })
    readonly property var scriptNames: [[/get default-web-browser/, I18n.t("Браузер по умолчанию", "Default browser")], [/^xdg-open\s+"?\$HOME"?$/, I18n.t("Домашняя папка", "Home folder")], [/voxtype-smart\.sh/, I18n.t("Диктовка голосом", "Voice typing")], [/mephisto-ocr\.sh/, I18n.t("Скопировать текст с экрана", "Copy text from the screen")], [/mephisto-translate\.py"?\s+--ocr/, I18n.t("Перевести текст с экрана", "Translate text on the screen")], [/mephisto-translate\.py/, I18n.t("Перевести выделенное", "Translate the selection")], [/mephisto-qr\.py"?\s+scan/, I18n.t("Считать QR-код с экрана", "Read a QR code on the screen")], [/mephisto-record-region\.sh/, I18n.t("Записать область экрана", "Record a region")], [/mephisto"?\s+privacy\s+toggle/, I18n.t("Режим приватности", "Privacy mode")], [/mephisto"?\s+restart/, I18n.t("Перезапустить оболочку", "Restart the shell")]]
    // the headings the stock profile writes (in English) over its groups of keys
    readonly property var sectionNames: [[/^Alt\+Tab/, I18n.t("Переключение окон и обзор", "Alt+Tab & overview")], [/^Applications/, I18n.t("Программы", "Applications")], [/Shell Overlays/i, I18n.t("Окна оболочки", "Shell windows")], [/^Screenshots/, I18n.t("Снимки экрана", "Screenshots")], [/^Session/, I18n.t("Сеанс", "Session")], [/^Window Focus/, I18n.t("Фокус и перемещение окон", "Window focus & movement")], [/^Monitors/, I18n.t("Мониторы", "Monitors")], [/^Layout, Sizing/, I18n.t("Раскладка и размеры окон", "Layout & sizing")], [/^Resize Submap/, I18n.t("Режим размера (Win + Alt + M)", "Resize mode (Win + Alt + M)")], [/^Workspaces/, I18n.t("Рабочие столы", "Workspaces")], [/^Media/, I18n.t("Музыка, звук и яркость", "Media, volume & brightness")], [/GPU Effect/, I18n.t("Эффекты экрана", "Screen effects")], [/мои хоткеи|my hotkeys/i, I18n.t("Мои сочетания", "My shortcuts")]]
    function sectionName(s) {
        const raw = String(s || "");
        const known = sectionNames.find(x => x[0].test(raw));
        return known ? known[1] : raw.replace(/\s*\(.*\)\s*$/, "").replace(/^MephistoOS:\s*/, "MephistoOS · ");
    }
    // what follows an action's name, as a person would say it
    function argText(name, rest) {
        if (/-extent$/.test(name) && rest.length === 1 && isFinite(Number(rest[0])))
            return " " + (Number(rest[0]) < 0 ? "−" : "+") + Math.round(Math.abs(Number(rest[0])) * 100) + " %";
        if (name === "submap")
            return rest[0] === "reset" ? I18n.t(": выйти", ": leave") : rest[0] === "resize" ? I18n.t(": размер окна", ": window size") : ": " + rest.join(" ");
        if (/^effect-/.test(name) || name === "session-quit" || name === "workspace-set-layout")
            return "";
        if (/scratchpad/.test(name) && rest[0] === "main")
            return "";
        const shown = rest.filter(x => !x.startsWith("--"));
        return shown.length ? " " + shown.join(" ") : "";
    }
    // {label, detail, icon, appId}
    function describe(b) {
        const a = args(b.action);
        const name = a[0] || "";
        if (name === "spawn-sh" || name === "spawn") {
            const cmd = name === "spawn-sh" ? a[1] || "" : a.slice(1).join(" ");
            const m = cmd.match(/(?:^|\s)ipc\s+call\s+mephistoos\s+(\S+)(.*)$/);
            if (m) {
                const call = (m[1] + m[2]).trim();
                const known = mephistoActions.find(x => x.call === call || x.call === call + ' ""' || (!x.call.includes(" ") && x.call === m[1]));
                return {
                    "label": known ? known.label : (b.title || callNames[call] || call).replace(/^MephistoOS:\s*/, ""),
                    "detail": "MephistoOS · " + call,
                    "icon": known ? known.icon : "heart",
                    "appId": ""
                };
            }
            const script = scriptNames.find(x => x[0].test(cmd));
            if (script)
                return {
                    "label": b.title || script[1],
                    "detail": cmd,
                    "icon": "heart",
                    "appId": ""
                };
            const app = name === "spawn" ? appFor(a.slice(1)) : null;
            return {
                "label": app ? app.name : b.title || cmd,
                "detail": cmd,
                "icon": "terminal",
                "appId": app ? app.id : (name === "spawn" ? String(a[1] || "").split("/").pop() : "")
            };
        }
        const base = umbrielNames[name];
        return {
            "label": base ? base + argText(name, a.slice(1)) : b.title || b.action,
            "detail": b.action,
            "icon": "window",
            "appId": ""
        };
    }

    Process {
        id: reader
        running: true
        command: ["python3", Quickshell.shellDir + "/scripts/keybinds.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text);
                    if (v.error) {
                        root.log = v.error;
                        root.failed = true;
                        return;
                    }
                    root.binds = v.binds || [];
                    root.sections = v.sections || [];
                    root.profile = v.profile || "";
                    root.theme = v.theme || "";
                    root.file = v.file || "";
                    root.loaded = true;
                } catch (e) {
                    root.log = String(e);
                }
            }
        }
    }
    Process {
        id: writer
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.failed = !!r.error;
                    root.log = r.error ? r.error : r.ok || "";
                } catch (e) {
                    root.failed = true;
                    root.log = text.trim();
                }
            }
        }
        onExited: reader.running = true
    }
}

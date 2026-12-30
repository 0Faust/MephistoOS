pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Zero-overhead Emoji, Symbols, and Nerd-Font icon picker for Launcher (`:query`).
// Supports Russian + English keywords and MRU history in ~/.config/mephistoos/emoji-mru.json.
// 0% idle CPU: purely on-demand when user types `:` in Launcher or Start.
Singleton {
    id: root

    property int revision: 0
    property string _mruJson: "[]"
    readonly property string mruPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/mephistoos/emoji-mru.json"

    // [glyph, nameRu, nameEn, keywords]
    readonly property var catalog: [
        // Reactions & Faces
        ["🔥", "Огонь", "Fire", "fire hot lit flame огонь пламя топ круто"],
        ["✨", "Искры", "Sparkles", "sparkles magic star shine искры магия блеск"],
        ["⚡", "Молния", "Zap", "zap bolt lightning fast energy молния быстро энергия"],
        ["🚀", "Ракета", "Rocket", "rocket launch ship deploy ракета запуск релиз"],
        ["🎯", "Цель", "Target", "target bullseye goal aim цель точность"],
        ["💀", "Череп", "Skull", "skull dead rip череп смех"],
        ["😈", "Демон", "Devil", "devil imp mephisto demon демон мефисто рога"],
        ["😎", "Крутой", "Cool", "cool sunglasses awesome крутой очки"],
        ["🤔", "Думаю", "Thinking", "thinking hmm wonder думаю вопрос"],
        ["😂", "Смех", "Joy", "joy laugh lol haha смех ржу"],
        ["😅", "Неловко", "Sweat Smile", "sweat smile relief неловко фух"],
        ["😭", "Плач", "Cry", "cry sad tears плач грусть"],
        ["🤯", "Взрыв мозга", "Mind Blown", "mind blown shock взрыв мозга шок"],
        ["👀", "Глаза", "Eyes", "eyes look watch see глаза смотрю"],
        ["👍", "Ок / Класс", "Thumbs Up", "thumbs up ok yes good like ок класс лайк да"],
        ["👎", "Дизлайк", "Thumbs Down", "thumbs down no bad дизлайк нет"],
        ["🤝", "Договорились", "Handshake", "handshake deal agree рукопожатие сделка"],
        ["🙏", "Спасибо", "Thanks", "pray thanks please спасибо пожалуйста"],
        ["🎉", "Праздник", "Party", "party tada celebrate праздник ура релиз"],
        ["🏆", "Кубок", "Trophy", "trophy win award кубок победа"],
        // Dev, Tech & Status
        ["✅", "Готово", "Check", "check done ok yes pass готово ок галочка"],
        ["❌", "Ошибка", "Cross", "cross error fail no cancel ошибка крест нет"],
        ["⚠️", "Внимание", "Warning", "warn warning alert caution внимание осторожно"],
        ["💡", "Идея", "Idea", "idea bulb tip hint идея лампочка совет"],
        ["🐛", "Баг", "Bug", "bug issue fix debug баг ошибка дебаг"],
        ["🔧", "Настройка", "Wrench", "wrench fix tool config настройка инструмент фикс"],
        ["⚙️", "Шестерёнка", "Gear", "gear settings config system шестеренка настройки система"],
        ["🔒", "Замок", "Lock", "lock secure private auth замок безопасность пароль"],
        ["🔑", "Ключ", "Key", "key token secret ssh ключ токен"],
        ["📦", "Пакет", "Package", "package box build release пакет сборка коробка"],
        ["📁", "Папка", "Folder", "folder dir directory files папка каталог файлы"],
        ["📄", "Файл", "File", "file doc page document файл документ"],
        ["📝", "Заметка", "Memo", "memo note edit write заметка запись текст"],
        ["🔍", "Поиск", "Search", "search find grep magnifier поиск лупа"],
        ["🖥️", "Монитор", "Desktop", "desktop monitor screen pc экран монитор комп"],
        ["💻", "Ноутбук", "Laptop", "laptop code dev ноутбук код"],
        ["⌨️", "Клавиатура", "Keyboard", "keyboard keys typing клавиатура клавиши"],
        ["🖱️", "Мышь", "Mouse", "mouse click cursor мышь курсор"],
        ["🎧", "Наушники", "Headphones", "headphones audio music sound наушники звук музыка"],
        ["🎙️", "Микрофон", "Mic", "mic voice voxtype record микрофон голос запись"],
        ["🌐", "Сеть / Веб", "Globe", "globe web internet network сеть интернет веб"],
        ["📡", "Сигнал", "Satellite", "signal wifi radio network сигнал связь"],
        ["🔋", "Батарея", "Battery", "battery power charge батарея заряд питание"],
        ["🧠", "Мозг / AI", "Brain", "brain ai smart think мозг ии нейросеть"],
        ["🤖", "Бот / Агент", "Robot", "robot bot ai agent робот бот агент"],
        ["⏱️", "Таймер", "Timer", "timer clock stopwatch time таймер часы время"],
        ["📅", "Календарь", "Calendar", "calendar date schedule event календарь дата"],
        ["🔔", "Уведомление", "Bell", "bell notify alert remind звонок уведомление"],
        ["📌", "Закрепить", "Pin", "pin sticky important закрепить важно"],
        ["🗑️", "Корзина", "Trash", "trash delete remove корзина удалить"],
        ["📋", "Буфер", "Clipboard", "clipboard copy paste буфер копировать"],
        ["🔗", "Ссылка", "Link", "link url chain ссылка"],
        ["🎨", "Палитра", "Palette", "palette theme design art color палитра тема дизайн цвет"],
        ["🌙", "Луна / Ночь", "Moon", "moon night dark sleep луна ночь тьма"],
        ["☀️", "Солнце / День", "Sun", "sun day light bright солнце день свет"],
        ["🌧️", "Дождь", "Rain", "rain weather cloud дождь погода"],
        ["❄️", "Снег", "Snow", "snow cold winter frost снег зима холод"],
        ["🐱", "Кот", "Cat", "cat kitty neko studio кот котик"],
        ["☕", "Кофе", "Coffee", "coffee cafe break awake кофе перерыв"],
        ["🎵", "Музыка", "Music", "music note song track музыка трек нота"],
        ["🎮", "Игры", "Gamepad", "game gaming gamepad play игры геймпад"],
        // Typography & Arrows
        ["→", "Стрелка вправо", "Right Arrow", "arrow right next стрелка право"],
        ["←", "Стрелка влево", "Left Arrow", "arrow left back стрелка лево"],
        ["↑", "Стрелка вверх", "Up Arrow", "arrow up стрелка вверх"],
        ["↓", "Стрелка вниз", "Down Arrow", "arrow down стрелка вниз"],
        ["↔", "Стрелка туда-обратно", "Left-Right Arrow", "arrow both swap translate стрелка обмен"],
        ["—", "Длинное тире", "Em Dash", "dash emdash тире"],
        ["«»", "Кавычки-ёлочки", "Guillemets", "quotes brackets кавычки елочки"],
        ["•", "Маркер списка", "Bullet", "bullet dot list точка маркер"],
        ["·", "Средняя точка", "Middle Dot", "dot sep separator точка разделитель"],
        ["✓", "Чёткая галочка", "Check Mark", "check tick ok галочка"],
        ["✗", "Чёткий крестик", "Ballot X", "cross x cancel крестик"],
        ["★", "Звезда", "Star", "star favorite звезда избранное"],
        ["⌘", "Command", "Command", "cmd super meta клавиша"],
        ["©", "Копирайт", "Copyright", "copyright копирайт"],
        ["™", "Торговая марка", "Trademark", "tm trademark"],
        ["€", "Евро", "Euro", "euro currency eur евро"],
        ["₽", "Рубль", "Ruble", "ruble currency rub рубль"],
        // Nerd-Font Dev Icons
        ["\uf120", "NF: Терминал", "NF: Terminal", "nf nerd terminal bash shell консоль терминал"],
        ["\uf121", "NF: Код", "NF: Code", "nf nerd code dev код"],
        ["\ue702", "NF: Git", "NF: Git", "nf nerd git branch гит"],
        ["\uf09b", "NF: GitHub", "NF: GitHub", "nf nerd github гитхаб"],
        ["\uf303", "NF: Arch Linux", "NF: Arch Linux", "nf nerd arch linux cachyos арч линукс"],
        ["\ue73c", "NF: Python", "NF: Python", "nf nerd python py питон"],
        ["\ue7a8", "NF: Rust", "NF: Rust", "nf nerd rust cargo раст"],
        ["\ue61e", "NF: C++ / Qt", "NF: C++ / Qt", "nf nerd cpp qt qml"],
        ["\uf07b", "NF: Папка", "NF: Folder", "nf nerd folder dir папка"],
        ["\uf013", "NF: Настройки", "NF: Gear", "nf nerd settings gear настройки"],
        ["\uf0f3", "NF: Звонок", "NF: Bell", "nf nerd bell notif уведомление"],
        ["\uf1eb", "NF: Wi-Fi", "NF: Wi-Fi", "nf nerd wifi net вайфай сеть"],
        ["\uf294", "NF: Bluetooth", "NF: Bluetooth", "nf nerd bluetooth bt блютуз"],
        ["\uf028", "NF: Звук", "NF: Volume", "nf nerd volume audio звук"],
        ["\uf2db", "NF: CPU / Чип", "NF: Chip", "nf nerd cpu chip процессор"],
        ["\uf0e7", "NF: Молния", "NF: Bolt", "nf nerd bolt power энергия"]
    ]

    FileView {
        id: mruFile
        path: root.mruPath
        printErrors: false
        onLoaded: {
            const t = (text() || "").trim();
            root._mruJson = t.startsWith("[") ? t : "[]";
            root.revision++;
        }
    }

    function _mruList() {
        if (!_mruJson || !_mruJson.startsWith("["))
            return [];
        const parsed = JSON.parse(_mruJson);
        return Array.isArray(parsed) ? parsed : [];
    }

    function _recordMru(glyph) {
        const list = _mruList().filter(g => g !== glyph);
        list.unshift(glyph);
        if (list.length > 24)
            list.length = 24;
        const serialized = JSON.stringify(list);
        _mruJson = serialized;
        revision++;
        Quickshell.execDetached(["python3", "-c",
            "import os, pathlib, sys; p = pathlib.Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); tmp = p.with_suffix('.tmp'); tmp.write_text(sys.argv[2], encoding='utf-8'); os.replace(tmp, p)",
            mruPath, serialized]);
    }

    function search(queryText, limit) {
        const q = String(queryText || "").trim().toLowerCase().replace(/ё/g, "е");
        const maxN = limit || 30;
        const mru = _mruList();
        const out = [];

        if (!q) {
            // Show MRU first, then top catalog items
            for (let i = 0; i < mru.length && out.length < maxN; i++) {
                const found = catalog.find(e => e[0] === mru[i]);
                if (found)
                    out.push({ "glyph": found[0], "ru": found[1], "en": found[2], "mru": true });
            }
            for (let i = 0; i < catalog.length && out.length < maxN; i++) {
                const e = catalog[i];
                if (mru.indexOf(e[0]) >= 0)
                    continue;
                out.push({ "glyph": e[0], "ru": e[1], "en": e[2], "mru": false });
            }
            return out;
        }

        for (let i = 0; i < catalog.length; i++) {
            const e = catalog[i];
            const hay = (e[1] + " " + e[2] + " " + e[3]).toLowerCase().replace(/ё/g, "е");
            if (hay.indexOf(q) >= 0) {
                out.push({ "glyph": e[0], "ru": e[1], "en": e[2], "mru": mru.indexOf(e[0]) >= 0 });
                if (out.length >= maxN)
                    break;
            }
        }
        return out;
    }

    function pick(glyph) {
        if (!glyph)
            return;
        _recordMru(glyph);
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy && sleep 0.10 && command -v wtype >/dev/null 2>&1 && wtype -- \"$1\" || true", "--", glyph]);
    }
}

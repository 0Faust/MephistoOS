// The settings once in ShortcutsPage.qml (converted 23.10.2026 into the catalog, modules/settings/kit);
// from now on this file is where these settings live.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets
import qs.modules.settings.kit

// Settings → Shortcuts: the Umbriel key bindings (umbriel-desktop.toml, services/Keybinds),
// changeable in place, plus new shortcuts for apps, MephistoOS / Umbriel actions or any command.
CatPage {
    id: page
    heading: I18n.t("Горячие клавиши", "Shortcuts")
    subtitle: (Keybinds.profile ? I18n.t("Профиль: Umbriel — ", "Profile: Umbriel — ") + String(Keybinds.file).split("/").pop() + I18n.t(". Изменения сохраняются в конфиг Umbriel с бэкапом. ", ". Changes are saved to the Umbriel config with a backup. ") : "")
        + I18n.t("Нажми на сочетание, чтобы поменять его. Ниже — все клавиши, включая те, что заняты самой MephistoOS (Alt+Tab, миссия, лупа).", "Click a shortcut to change it. Below are all keys, including the ones MephistoOS itself takes (Alt+Tab, Mission, the lens).")
    property string filter: ""
    property int editing: -1               // bind id whose combination is being recorded
    property string globalShortcutsRaw: ""
    property string globalShortcutsStatus: ""
    property string gsSelectedApp: "discord"
    property bool gsCustomApp: false
    property string gsSelectedAction: "push_to_talk"
    property bool gsCustomAction: false
    readonly property var gsAppPresets: [
        { id: "discord", label: "Discord", actions: [
            { id: "push_to_talk", label: I18n.t("Рация (Push-to-Talk)", "Push-to-Talk") },
            { id: "toggle_mute", label: I18n.t("Вкл/выкл микрофон", "Toggle mic mute") },
            { id: "toggle_deafen", label: I18n.t("Вкл/выкл звук", "Toggle deafen") }
        ] },
        { id: "vesktop", label: "Vesktop", actions: [
            { id: "push_to_talk", label: I18n.t("Рация (Push-to-Talk)", "Push-to-Talk") },
            { id: "toggle_mute", label: I18n.t("Вкл/выкл микрофон", "Toggle mic mute") },
            { id: "toggle_deafen", label: I18n.t("Вкл/выкл звук", "Toggle deafen") }
        ] },
        { id: "com.obsproject.Studio", label: "OBS Studio", actions: [
            { id: "toggle_recording", label: I18n.t("Старт / стоп записи", "Start / stop recording") },
            { id: "toggle_streaming", label: I18n.t("Старт / стоп стрима", "Start / stop stream") },
            { id: "save_replay", label: I18n.t("Сохранить повтор", "Save replay buffer") },
            { id: "pause_recording", label: I18n.t("Пауза записи", "Pause recording") }
        ] },
        { id: "info.mumble.Mumble", label: "Mumble", actions: [
            { id: "push_to_talk", label: I18n.t("Рация (Push-to-Talk)", "Push-to-Talk") },
            { id: "toggle_mute", label: I18n.t("Вкл/выкл микрофон", "Toggle mic mute") }
        ] }
    ]
    readonly property var gsActiveActions: {
        for (const app of gsAppPresets) {
            if (app.id === gsSelectedApp)
                return app.actions;
        }
        return [
            { id: "push_to_talk", label: I18n.t("Рация (Push-to-Talk)", "Push-to-Talk") },
            { id: "toggle_mute", label: I18n.t("Вкл/выкл микрофон", "Toggle mic mute") },
            { id: "toggle_recording", label: I18n.t("Старт / стоп записи", "Start / stop recording") }
        ];
    }
    property int drawn: 12
    onFilterChanged: drawn = 12
    readonly property var shown: {
        const f = filter.trim().toLowerCase();
        return Keybinds.binds.filter(b => {
            if (!f)
                return true;
            const d = Keybinds.describe(b);
            return (b.key + " " + Keybinds.pretty(b.key) + " " + d.label + " " + d.detail + " " + b.title + " " + b.section).toLowerCase().includes(f);
        });
    }
    Component.onCompleted: {
        Keybinds.refresh();
        page.refreshGlobalShortcuts();
    }
    function refreshGlobalShortcuts() {
        if (!gsListProc.running)
            gsListProc.running = true;
    }
    function applyGlobalShortcut(app, id, chord) {
        const a = String(app || "").trim();
        const i = String(id || "").trim();
        const c = String(chord || "").trim();
        if (!a || !i || !c) {
            globalShortcutsStatus = I18n.t("Укажи приложение, действие и сочетание клавиш", "Specify app, action ID, and key combo");
            return;
        }
        globalShortcutsStatus = I18n.t("Открываю подтверждение Umbriel…", "Opening Umbriel approval…");
        Quickshell.execDetached(["umbriel", "global-shortcuts-edit", a, i, c]);
    }
    function revokeGlobalShortcuts(target) {
        globalShortcutsStatus = "";
        gsRevokeProc.command = ["umbriel", "global-shortcuts-revoke", target];
        gsRevokeProc.running = true;
    }
    Process {
        id: gsListProc
        command: ["umbriel", "global-shortcuts"]
        stdout: StdioCollector {
            onStreamFinished: page.globalShortcutsRaw = text.trim()
        }
    }
    Process {
        id: gsRevokeProc
        onExited: page.refreshGlobalShortcuts()
    }
    // modifier buttons + "press a key" field; emits the combination
    component Recorder: Flow {
        width: parent ? parent.width : implicitWidth
        id: rec
        property var mods: ({
                "mod": true,
                "ctrl": false,
                "alt": false,
                "shift": false
            })
        property string key: ""
        property int exceptId: -1
        readonly property string combo: Keybinds.compose(mods, key)
        readonly property var clash: combo ? Keybinds.bindFor(combo, exceptId) : null
        function load(k) {
            const parts = String(k || "").split("+");
            const m = {
                "mod": false,
                "ctrl": false,
                "alt": false,
                "shift": false
            };
            for (const p of parts.slice(0, -1)) {
                const n = (Keybinds.modNames[p.toLowerCase()] || p).toLowerCase();
                if (m[n] !== undefined)
                    m[n] = true;
            }
            mods = m;
            key = parts[parts.length - 1] || "";
        }
        spacing: Theme.u * 2
        Repeater {
            model: [["mod", "Win"], ["ctrl", "Ctrl"], ["alt", "Alt"], ["shift", "Shift"]]
            PxButton {
                required property var modelData
                compact: true
                text: modelData[1]
                checked: !!rec.mods[modelData[0]]
                onClicked: {
                    const m = Object.assign({}, rec.mods);
                    m[modelData[0]] = !m[modelData[0]];
                    rec.mods = m;
                }
            }
        }
        PxText {
            text: "+"
            height: catcher.height
            verticalAlignment: Text.AlignVCenter
        }
        // focus it and press the key; modifiers held at the same time are taken too
        Item {
            id: catcher
            width: Theme.u * 60
            height: Theme.u * 13
            focus: false
            activeFocusOnTab: true
            PxBox {
                anchors.fill: parent
                sunken: true
                color: Theme.toneFor("sunken", parent)
                edgeColor: catcher.activeFocus ? Theme.accent : Theme.toneFor("edge", parent)
            }
            PxText {
                anchors.centerIn: parent
                width: parent.width - Theme.u * 4
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: catcher.activeFocus ? I18n.t("нажми клавишу…", "press a key…") : rec.key ? Keybinds.pretty(rec.key) : I18n.t("клавиша", "key")
                dim: !rec.key || catcher.activeFocus
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: catcher.forceActiveFocus()
            }
            Keys.onPressed: e => {
                e.accepted = true;
                if (e.key === Qt.Key_Escape && !(e.modifiers & ~Qt.KeypadModifier)) {
                    catcher.focus = false;
                    return;
                }
                if (Keybinds.isModifier(e))
                    return;
                const name = Keybinds.keyName(e);
                if (!name)
                    return;
                const m = Keybinds.mods(e);
                if (m.mod || m.ctrl || m.alt || m.shift)
                    rec.mods = m;
                rec.key = name;
                catcher.focus = false;
            }
        }
        PxField {
            width: Theme.u * 44
            placeholder: I18n.t("или имя", "or a name")
            onEdited: rec.key = text.trim()
        }
    }
    // services/KeySheet: every shortcut on one sheet, held Win or Win+/
    CatGroup {
        name: "keysheet"
        title: I18n.t("Шпаргалка", "Shortcut sheet")
        icon: "keyboard"
        CatToggle {
            label: I18n.t("Шпаргалка при удержании Win", "Shortcut sheet while Win is held")
            hint: I18n.t("Зажми Win и подожди — все сочетания Umbriel, отпустишь — исчезнут. Win+/ открывает шпаргалку с поиском.", "Hold Win for a moment: every Umbriel shortcut, gone when you let go. Win+/ opens it with a search.")
            checked: Config.bar.keySheetHold
            onToggled: c => Config.bar.keySheetHold = c
        }
        CatSlider {
            present: Config.bar.keySheetHold
            label: I18n.t("Удерживать до шпаргалки", "Hold before the sheet")
            from: 400
            to: 2000
            stepSize: 100
            value: Config.bar.keySheetHoldMs
            suffix: I18n.t(" мс", " ms")
            onReleased: v => Config.bar.keySheetHoldMs = v
        }
        CatButton {
            label: I18n.t("Win+/ — шпаргалка с поиском", "Win+/ — the sheet with a search")
            text: I18n.t("Показать", "Show")
            icon: "keyboard"
            onClicked: KeySheet.toggle()
        }
    }
    CatGroup {
        name: "new-shortcut"
        title: I18n.t("Новое сочетание", "New shortcut")
        icon: "plus"
        property string kind: "app"
        property string appId: ""
        property int actionIndex: 0
        id: addGroup
        CatChoice {
            label: I18n.t("Что запускать", "What it does")
            model: [
                {
                    "label": I18n.t("Приложение", "App"),
                    "value": "app"
                },
                {
                    "label": I18n.t("Действие системы", "System action"),
                    "value": "action"
                },
                {
                    "label": I18n.t("Команда", "Command"),
                    "value": "command"
                }
            ]
            currentValue: addGroup.kind
            onActivated: v => addGroup.kind = v
        }
        CatChoice {
            present: addGroup.kind === "app"
            label: I18n.t("Хоткей для приложения", "Shortcut for an app")
            hint: I18n.t("как из меню «Пуск»", "As from the Start menu")
            combo: true
            model: StartApps.apps.map(a => ({
                        "label": a.name,
                        "value": a.id
                    }))
            currentValue: addGroup.appId
            placeholder: I18n.t("выбери приложение", "pick an app")
            onActivated: v => addGroup.appId = v
        }
        CatChoice {
            present: addGroup.kind === "action"
            label: I18n.t("Системный вызов", "System call")
            hint: I18n.t("действия MephistoOS (лаунчер, «Пуск», буфер, блокировка…) и Umbriel", "MephistoOS's actions (launcher, Start, clipboard, lock…) and Umbriel")
            combo: true
            model: Keybinds.catalog.map((c, i) => ({
                        "label": c.label,
                        "value": i
                    }))
            currentValue: addGroup.actionIndex
            onActivated: v => addGroup.actionIndex = v
        }
        CatField {
            present: addGroup.kind === "command"
            label: I18n.t("Команда", "Command")
            hint: I18n.t("команда, как в терминале", "A command, as in a terminal")
            id: cmdField
            placeholder: "notify-send hi"
        }
        CatCustom {
            label: I18n.t("Сочетание", "Combination")
            hint: addRec.clash ? I18n.t("⚠ уже занято: ", "⚠ already used: ") + Keybinds.describe(addRec.clash).label : I18n.t("кнопками выбери модификаторы, потом нажми клавишу в поле", "Pick modifiers with the buttons, then press the key in the box")
            CatBox {
                Recorder {
                    id: addRec
                }
            }
        }
        CatCustom {
            wide: true
            CatBox {
                Row {
                    spacing: Theme.u * 3
                    PxButton {
                        text: I18n.t("Добавить", "Add")
                        icon: "plus"
                        accent: true
                        enabled: !Keybinds.busy && addRec.combo !== "" && !addRec.clash && (addGroup.kind === "app" ? addGroup.appId !== "" : addGroup.kind === "command" ? cmdField.text.trim() !== "" : true)
                        onClicked: {
                            let action = "", title = "";
                            if (addGroup.kind === "app") {
                                const app = StartApps.apps.find(a => a.id === addGroup.appId);
                                action = "spawn gtk-launch " + addGroup.appId;
                                title = app ? app.name : addGroup.appId;
                            } else if (addGroup.kind === "action") {
                                const c = Keybinds.catalog[addGroup.actionIndex];
                                action = c.action;
                                title = c.label;
                            } else {
                                action = "spawn " + cmdField.text.trim();
                                title = cmdField.text.trim();
                            }
                            Keybinds.apply([
                                {
                                    "op": "add",
                                    "key": addRec.combo,
                                    "action": action,
                                    "title": title
                                }
                            ]);
                        }
                    }
                    PxText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.u * 220
                        wrapMode: Text.Wrap
                        text: Keybinds.log
                        kind: "tiny"
                        color: Keybinds.failed ? Theme.danger : Theme.toneFor("textDim", parent)
                    }
                }
            }
        }
    }
        CatGroup {
            name: "global-shortcuts"
            wide: true
            title: I18n.t("Глобальные хоткеи приложений (Wayland)", "App Global Shortcuts (Wayland)")
            icon: "keyboard"
            CatCustom {
                label: I18n.t("Назначить клавишу для приложения в фоне", "Assign a background hotkey for an app")
                hint: I18n.t("Работает даже в играх и при свёрнутом окне: выбери программу, действие и нажми нужное сочетание.", "Works even in games or when minimized: pick an app, an action, and record the key combo.")
                CatBox {
                    Column {
                        width: parent.width
                        spacing: Theme.u * 3
                        PxText {
                            text: I18n.t("1. Приложение", "1. Application")
                            kind: "tiny"
                            dim: true
                        }
                        Flow {
                            width: parent.width
                            spacing: Theme.u * 2
                            Repeater {
                                model: page.gsAppPresets.length
                                PxButton {
                                    required property int index
                                    compact: true
                                    text: page.gsAppPresets[index].label
                                    checked: !page.gsCustomApp && page.gsSelectedApp === page.gsAppPresets[index].id
                                    onClicked: {
                                        const item = page.gsAppPresets[index];
                                        page.gsCustomApp = false;
                                        page.gsSelectedApp = item.id;
                                        page.gsCustomAction = false;
                                        page.gsSelectedAction = item.actions[0].id;
                                    }
                                }
                            }
                            PxButton {
                                compact: true
                                text: I18n.t("Другое…", "Other…")
                                checked: page.gsCustomApp
                                onClicked: page.gsCustomApp = true
                            }
                        }
                        PxField {
                            id: gsApp
                            visible: page.gsCustomApp
                            width: Math.min(parent.width, Theme.u * 90)
                            placeholder: I18n.t("ID приложения (например: teamspeak)", "App ID (e.g. teamspeak)")
                        }
                        PxText {
                            text: I18n.t("2. Действие", "2. Action")
                            kind: "tiny"
                            dim: true
                        }
                        Flow {
                            width: parent.width
                            spacing: Theme.u * 2
                            Repeater {
                                model: page.gsActiveActions.length
                                PxButton {
                                    required property int index
                                    compact: true
                                    text: page.gsActiveActions[index].label
                                    checked: !page.gsCustomAction && page.gsSelectedAction === page.gsActiveActions[index].id
                                    onClicked: {
                                        page.gsCustomAction = false;
                                        page.gsSelectedAction = page.gsActiveActions[index].id;
                                    }
                                }
                            }
                            PxButton {
                                compact: true
                                text: I18n.t("Своё…", "Custom…")
                                checked: page.gsCustomAction
                                onClicked: page.gsCustomAction = true
                            }
                        }
                        PxField {
                            id: gsId
                            visible: page.gsCustomAction
                            width: Math.min(parent.width, Theme.u * 90)
                            placeholder: I18n.t("ID действия (например: toggle_mic)", "Action ID (e.g. toggle_mic)")
                        }
                        PxText {
                            text: I18n.t("3. Сочетание клавиш", "3. Key combination")
                            kind: "tiny"
                            dim: true
                        }
                        Recorder {
                            id: gsRec
                        }
                        Flow {
                            width: parent.width
                            spacing: Theme.u * 2
                            PxButton {
                                compact: true
                                text: I18n.t("Назначить", "Assign")
                                enabled: (page.gsCustomApp ? gsApp.text.trim() !== "" : page.gsSelectedApp !== "")
                                    && (page.gsCustomAction ? gsId.text.trim() !== "" : page.gsSelectedAction !== "")
                                    && gsRec.combo !== ""
                                onClicked: page.applyGlobalShortcut(
                                    page.gsCustomApp ? gsApp.text : page.gsSelectedApp,
                                    page.gsCustomAction ? gsId.text : page.gsSelectedAction,
                                    gsRec.combo
                                )
                            }
                            PxButton {
                                compact: true
                                text: I18n.t("Редактор Umbriel…", "Umbriel Editor…")
                                onClicked: Niri.configureGlobalShortcuts()
                            }
                            PxButton {
                                compact: true
                                text: I18n.t("Обновить", "Refresh")
                                onClicked: page.refreshGlobalShortcuts()
                            }
                            PxButton {
                                compact: true
                                danger: true
                                text: I18n.t("Отозвать все", "Revoke all")
                                onClicked: page.revokeGlobalShortcuts("all")
                            }
                            PxButton {
                                compact: true
                                text: I18n.t("Сбросить Input Capture", "Revoke Input Capture")
                                onClicked: {
                                    Niri.revokeInputCapture("all");
                                    page.globalShortcutsStatus = I18n.t("Разрешения Input Capture отозваны", "Input Capture permissions revoked");
                                }
                            }
                        }
                        PxText {
                            visible: page.globalShortcutsStatus !== ""
                            text: page.globalShortcutsStatus
                            kind: "tiny"
                            color: Theme.accent
                        }
                        PxText {
                            width: parent.width
                            text: page.globalShortcutsRaw !== "" ? page.globalShortcutsRaw : I18n.t("Пока нет одобренных глобальных хоткеев приложений.", "No approved app global shortcuts yet.")
                            kind: "tiny"
                            dim: true
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }
    CatGroup {
        name: "all-shortcuts"
        title: I18n.t("Все сочетания", "All shortcuts") + " (" + Keybinds.binds.length + ")"
        icon: "keyboard"
        CatCustom {
            wide: true
            CatBox {
                PxField {
                    width: parent.width
                    icon: "search"
                    placeholder: I18n.t("Фильтр: клавиша, действие, приложение…", "Filter: key, action, app…")
                    onEdited: page.filter = text
                }
            }
        }
        CatNote {
            present: !Keybinds.loaded
            text: Keybinds.failed ? Keybinds.log : "…"
        }
        CatCustom {
            wide: true
            CatBox {
                // 150 rows at once held the window for a fifth of a second: a screenful first, the rest
                // a few per frame
                Timer {
                    interval: 16
                    repeat: true
                    running: page.drawn < page.shown.length
                    onTriggered: page.drawn += 4
                }
                Repeater {
                    model: ScriptModel {
                        values: page.shown.slice(0, page.drawn)
                    }
                    Column {
                        id: entry
                        required property var modelData
                        required property int index
                        readonly property var info: Keybinds.describe(modelData)
                        readonly property bool newSection: index === 0 || !page.shown[index - 1] || page.shown[index - 1].section !== modelData.section
                        width: parent.width
                        spacing: Theme.u

                        PxText {
                            visible: entry.newSection && entry.modelData.section !== ""
                            text: "✧ " + Keybinds.sectionName(entry.modelData.section)
                            kind: "tiny"
                            dim: true
                            topPadding: Theme.u * 3
                        }
                        Item {
                            width: parent.width
                            height: Math.max(Theme.u * 15, rowInfo.implicitHeight + Theme.u * 2)

                            // the combination: click to record a new one
                            PxButton {
                                id: keyChip
                                visible: page.editing !== entry.modelData.id
                                width: Theme.u * 72
                                anchors.verticalCenter: parent.verticalCenter
                                compact: true
                                enabled: entry.modelData.editable && !Keybinds.busy
                                text: Keybinds.pretty(entry.modelData.key)
                                onClicked: page.editing = entry.modelData.id
                            }
                            // only the row being edited gets a recorder
                            Loader {
                                active: page.editing === entry.modelData.id
                                visible: active
                                anchors.verticalCenter: parent.verticalCenter
                                sourceComponent: Row {
                                    spacing: Theme.u * 2
                                    Recorder {
                                        id: editRec
                                        exceptId: entry.modelData.id
                                        Component.onCompleted: load(entry.modelData.key)
                                    }
                                    PxButton {
                                        compact: true
                                        icon: "check"
                                        accent: true
                                        enabled: editRec.combo !== "" && !editRec.clash
                                        onClicked: {
                                            Keybinds.apply([
                                                {
                                                    "op": "set",
                                                    "id": entry.modelData.id,
                                                    "key": editRec.combo
                                                }
                                            ]);
                                            page.editing = -1;
                                        }
                                    }
                                    PxButton {
                                        compact: true
                                        icon: "close"
                                        onClicked: page.editing = -1
                                    }
                                    PxText {
                                        visible: !!editRec.clash
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: editRec.clash ? I18n.t("⚠ занято: ", "⚠ used by: ") + Keybinds.describe(editRec.clash).label : ""
                                        color: Theme.danger
                                        kind: "tiny"
                                    }
                                }
                            }
                            Row {
                                id: rowInfo
                                visible: page.editing !== entry.modelData.id
                                anchors.left: keyChip.right
                                anchors.leftMargin: Theme.u * 5
                                anchors.right: del.left
                                anchors.rightMargin: Theme.u * 3
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.u * 3
                                Item {
                                    width: Theme.u * 9
                                    height: Theme.u * 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    AppIcon {
                                        visible: entry.info.appId !== ""
                                        anchors.centerIn: parent
                                        appId: entry.info.appId
                                        size: Theme.u * 9
                                    }
                                    PxIcon {
                                        visible: entry.info.appId === ""
                                        anchors.centerIn: parent
                                        name: entry.info.icon
                                    }
                                }
                                Column {
                                    width: rowInfo.width - Theme.u * 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    PxText {
                                        width: parent.width
                                        text: entry.info.label
                                        elide: Text.ElideRight
                                    }
                                    PxText {
                                        width: parent.width
                                        visible: entry.info.detail !== entry.info.label || !!entry.modelData.file
                                        // binds written by MephistoOS itself change on their own pages, named in the section
                                        text: entry.info.detail + (entry.modelData.editable ? "" : entry.modelData.file ? I18n.t("  · пишет MephistoOS (", "  · written by MephistoOS (") + entry.modelData.file + ")" : I18n.t("  · правится только в файле", "  · edit it in the file"))
                                        kind: "tiny"
                                        dim: true
                                        elide: Text.ElideMiddle
                                    }
                                }
                            }
                            PxButton {
                                id: del
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                compact: true
                                flat: true
                                danger: true
                                icon: "trash"
                                visible: entry.modelData.editable && page.editing !== entry.modelData.id
                                enabled: !Keybinds.busy
                                onClicked: Keybinds.apply([
                                    {
                                        "op": "delete",
                                        "id": entry.modelData.id
                                    }
                                ])
                            }
                        }
                    }
                }
            }
        }
    }
}

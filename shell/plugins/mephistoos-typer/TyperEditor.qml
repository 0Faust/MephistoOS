pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets
import "."
import "TyperDoc.js" as Doc

// Full MephistoOS Typer editor: tabs, folder tree & Markdown outline, live Markdown
// preview, formatting toolbar, find & replace, focus mode, RU/EN spellcheck, and
// desktop sticky-paper integration.
FloatingWindow {
    id: root

    property string savedToast: ""
    property bool monoFont: false
    property bool spellOn: true
    property bool sidebarOpen: true
    property string sidebarMode: "files"      // "files" | "outline"
    property bool previewMode: false
    property bool focusMode: false
    property bool findOpen: false
    property bool replaceOpen: false
    property string _folderJson: "[]"
    property int findIndex: -1
    property string _pendingSavePath: ""
    property string _pendingSaveText: ""
    property string _pendingReadPath: ""

    readonly property var _folderItems: JSON.parse(root._folderJson)

    readonly property var tabList: TyperNotes.tabs()
    readonly property var curTab: TyperNotes.activeTab()
    readonly property var headings: Doc.extractHeadings(editor.text)
    readonly property var findHits: root.findOpen && findField.text ? Doc.findAll(editor.text, findField.text) : []
    readonly property string fsHelper: Qt.resolvedUrl("typer_fs.py").toString().replace(/^file:\/\//, "")

    title: Shell.appTitle + " · Typer"
    visible: true
    color: "transparent"
    implicitWidth: 960
    implicitHeight: 660
    minimumSize: Qt.size(560, 420)

    onClosed: TyperNotes.closeEditor()
    onVisibleChanged: if (!visible)
        TyperNotes.closeEditor()
    Component.onCompleted: {
        refreshFolder();
        Qt.callLater(() => editor.input.forceActiveFocus());
    }

    function showToast(msg) {
        root.savedToast = msg;
        toastTimer.restart();
    }

    function refreshFolder() {
        listProc.command = ["python3", root.fsHelper, "list", TyperNotes.folder];
        listProc.running = true;
    }

    function openFile(path) {
        if (!path || readProc.running)
            return;
        root._pendingReadPath = path;
        readProc.command = ["python3", root.fsHelper, "read", path];
        readProc.running = true;
    }

    function pickFolder() {
        if (folderPickProc.running)
            return;
        folderPickProc.command = ["python3", Quickshell.shellDir + "/scripts/pick-file.py", "--dir", I18n.t("Typer — открыть папку", "Typer — open folder")];
        folderPickProc.running = true;
    }

    function pickFile() {
        if (filePickProc.running)
            return;
        filePickProc.command = ["python3", Quickshell.shellDir + "/scripts/pick-file.py", I18n.t("Typer — открыть файл", "Typer — open file"), I18n.t("Текст и Markdown", "Text & Markdown"), "*.md", "*.txt", "*.markdown", "*.org", "*.rst"];
        filePickProc.running = true;
    }

    function saveCurrent() {
        const t = root.curTab;
        if (!t)
            return;
        let path = t.path;
        let name = t.title;
        if (!path) {
            const clean = String(titleField.text || "note").trim().replace(/[^\wа-яА-ЯёЁ .-]+/g, "_") || "note";
            name = (clean.endsWith(".md") || clean.endsWith(".txt")) ? clean : (clean + ".md");
            path = TyperNotes.folder + "/" + name;
        }
        root._pendingSavePath = path;
        root._pendingSaveText = editor.text;
        Quickshell.execDetached([
            "python3", "-c",
            "import os, sys; p, d = sys.argv[1], sys.argv[2]; os.makedirs(os.path.dirname(p), exist_ok=True); t = p + '.tmp'; open(t, 'w', encoding='utf-8').write(d); os.replace(t, p)",
            path, root._pendingSaveText
        ]);
        TyperNotes.updateTab(t.id, { path: path, title: name, text: editor.text, dirty: false });
        showToast(I18n.t("Сохранено: ", "Saved: ") + name);
        Qt.callLater(refreshFolder);
    }

    function pinAsPaper() {
        const inp = editor.input;
        const selected = inp.selectionEnd > inp.selectionStart ? editor.text.slice(inp.selectionStart, inp.selectionEnd).trim() : "";
        const txt = selected || editor.text.trim();
        if (!txt)
            return;
        const uid = TyperNotes.pin(txt, Niri.focusedOutput);
        if (uid)
            showToast(I18n.t("Прикреплено на рабочий стол", "Pinned to desktop"));
    }

    function applyWrap(before, after, placeholder) {
        if (!root.curTab)
            return;
        const inp = editor.input;
        const res = Doc.wrapSelection(editor.text, inp.selectionStart, inp.selectionEnd, before, after, placeholder);
        TyperNotes.updateTab(root.curTab.id, { text: res.text, dirty: true });
        Qt.callLater(() => {
            inp.forceActiveFocus();
            inp.select(res.selStart, res.selEnd);
        });
    }

    function applyLinePrefix(prefix) {
        if (!root.curTab)
            return;
        const inp = editor.input;
        const res = Doc.prefixLine(editor.text, inp.cursorPosition, prefix);
        TyperNotes.updateTab(root.curTab.id, { text: res.text, dirty: true });
        Qt.callLater(() => {
            inp.forceActiveFocus();
            inp.cursorPosition = res.cursor;
        });
    }

    function jumpFind(delta) {
        const hits = root.findHits;
        if (!hits.length)
            return;
        const next = (root.findIndex + delta + hits.length) % hits.length;
        root.findIndex = next;
        const at = hits[next];
        editor.input.forceActiveFocus();
        editor.input.select(at, at + findField.text.length);
    }

    function doReplaceAll() {
        if (!findField.text || !root.curTab)
            return;
        const res = Doc.replaceAll(editor.text, findField.text, replaceField.text);
        if (res.count > 0) {
            TyperNotes.updateTab(root.curTab.id, { text: res.text, dirty: true });
            showToast(I18n.t("Заменено: ", "Replaced: ") + res.count);
        }
    }

    Timer {
        id: toastTimer
        interval: 2400
        onTriggered: root.savedToast = ""
    }

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (Array.isArray(data.items))
                        root._folderJson = JSON.stringify(data.items);
                } catch (e) {}
            }
        }
    }

    Process {
        id: readProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (data.error) {
                        root.showToast(data.error);
                    } else if (data.path) {
                        TyperNotes.openDocument(data.path, data.name, data.text || "");
                        root.previewMode = false;
                        Qt.callLater(() => editor.input.forceActiveFocus());
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: folderPickProc
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p) {
                    TyperNotes.setFolder(p);
                    root.sidebarOpen = true;
                    root.sidebarMode = "files";
                    root.refreshFolder();
                }
            }
        }
    }

    Process {
        id: filePickProc
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p)
                    root.openFile(p);
            }
        }
    }

    PxWindow {
        id: frame
        anchors.fill: parent
        title: I18n.exe("typer") + (root.curTab ? " — " + root.curTab.title + (root.curTab.dirty ? " •" : "") : "")
        icon: "note"
        closable: true
        onCloseClicked: TyperNotes.closeEditor()
        onTitlePressed: root.startSystemMove()

        Column {
            anchors.fill: parent
            spacing: Theme.u * 2

            // ---- Tabs row (hidden in Focus mode) ----
            Row {
                id: tabBar
                visible: !root.focusMode
                width: parent.width
                spacing: Theme.u * 2

                Flow {
                    id: tabRow
                    width: Math.max(Theme.u * 60, parent.width - tabActions.implicitWidth - Theme.u * 2)
                    spacing: Theme.u
                    Repeater {
                        model: root.tabList.length
                        Row {
                            id: tabChip
                            required property int index
                            readonly property var entry: root.tabList[index]
                            readonly property bool active: root.curTab && entry && root.curTab.id === entry.id
                            spacing: 0
                            PxButton {
                                compact: true
                                checked: tabChip.active
                                text: tabChip.entry ? (tabChip.entry.title + (tabChip.entry.dirty ? " •" : "")) : ""
                                onClicked: if (tabChip.entry)
                                    TyperNotes.selectTab(tabChip.entry.id)
                            }
                            PxButton {
                                compact: true
                                text: "×"
                                onClicked: if (tabChip.entry)
                                    TyperNotes.closeTab(tabChip.entry.id)
                            }
                        }
                    }
                }

                Row {
                    id: tabActions
                    spacing: Theme.u
                    PxButton {
                        compact: true
                        text: "+"
                        onClicked: TyperNotes.newTab()
                    }
                    PxButton {
                        compact: true
                        text: I18n.t("Файл", "Open")
                        onClicked: root.pickFile()
                    }
                    PxButton {
                        compact: true
                        text: I18n.t("Папка", "Folder")
                        onClicked: root.pickFolder()
                    }
                }
            }

            // ---- Formatting & mode toolbar (hidden in Focus mode) ----
            Flow {
                id: formatBar
                visible: !root.focusMode
                width: parent.width
                spacing: Theme.u * 2

                PxField {
                    id: titleField
                    width: Theme.u * 78
                    text: root.curTab ? root.curTab.title : "note.md"
                    placeholder: "note.md"
                    onEdited: if (root.curTab)
                        TyperNotes.updateTab(root.curTab.id, { title: text })
                }
                PxButton { compact: true; checked: root.sidebarOpen; text: I18n.t("Дерево", "Tree"); onClicked: root.sidebarOpen = !root.sidebarOpen }
                PxButton { compact: true; text: "B"; onClicked: root.applyWrap("**", "**", "bold") }
                PxButton { compact: true; text: "I"; onClicked: root.applyWrap("*", "*", "italic") }
                PxButton { compact: true; text: "S"; onClicked: root.applyWrap("~~", "~~", "strike") }
                PxButton { compact: true; text: "</>"; onClicked: root.applyWrap("`", "`", "code") }
                PxButton { compact: true; text: "H"; onClicked: root.applyLinePrefix("## ") }
                PxButton { compact: true; text: "•"; onClicked: root.applyLinePrefix("- ") }
                PxButton { compact: true; text: ">"; onClicked: root.applyLinePrefix("> ") }
                PxButton { compact: true; text: "Link"; onClicked: root.applyWrap("[", "](https://)", "link") }
                PxButton { compact: true; checked: root.previewMode; text: I18n.t("Просмотр", "Preview"); onClicked: root.previewMode = !root.previewMode }
                PxButton { compact: true; checked: root.findOpen; text: I18n.t("Поиск", "Find"); onClicked: { root.findOpen = !root.findOpen; if (root.findOpen) Qt.callLater(() => findField.focusField()); } }
                PxButton { compact: true; checked: root.spellOn; text: I18n.t("Орф.", "Spell"); onClicked: root.spellOn = !root.spellOn }
                PxButton { compact: true; text: root.monoFont ? "Mono" : "Sans"; onClicked: root.monoFont = !root.monoFont }
                PxButton { compact: true; text: I18n.t("Только текст", "Focus"); onClicked: root.focusMode = true }
                PxButton {
                    visible: TyperNotes.archive.length > 0
                    compact: true
                    text: I18n.t("Вернуть", "Restore")
                    enabled: TyperNotes.fading.length === 0
                    onClicked: TyperNotes.restore()
                }
                PxButton {
                    compact: true
                    icon: "note"
                    text: I18n.t("На стол", "Pin")
                    enabled: editor.text.trim().length > 0 && editor.text.trim().length <= 8000
                    onClicked: root.pinAsPaper()
                }
                PxButton {
                    compact: true
                    accent: true
                    text: I18n.t("Сохранить", "Save")
                    onClicked: root.saveCurrent()
                }
            }

            // ---- Find & Replace bar ----
            Row {
                id: findBar
                visible: root.findOpen && !root.focusMode
                width: parent.width
                spacing: Theme.u * 2

                PxField {
                    id: findField
                    width: Theme.u * 90
                    placeholder: I18n.t("Найти в тексте…", "Find in document…")
                    onAccepted: root.jumpFind(1)
                }
                PxButton { compact: true; text: "↑"; enabled: root.findHits.length > 0; onClicked: root.jumpFind(-1) }
                PxButton { compact: true; text: "↓"; enabled: root.findHits.length > 0; onClicked: root.jumpFind(1) }
                PxText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.findHits.length ? ((root.findIndex >= 0 ? root.findIndex + 1 : 1) + "/" + root.findHits.length) : "0"
                    kind: "tiny"
                    dim: true
                }
                PxField {
                    id: replaceField
                    visible: root.replaceOpen
                    width: Theme.u * 80
                    placeholder: I18n.t("Заменить на…", "Replace with…")
                }
                PxButton {
                    compact: true
                    text: root.replaceOpen ? I18n.t("Заменить все", "Replace all") : I18n.t("Замена…", "Replace…")
                    onClicked: {
                        if (!root.replaceOpen)
                            root.replaceOpen = true;
                        else
                            root.doReplaceAll();
                    }
                }
                PxButton { compact: true; text: "×"; onClicked: { root.findOpen = false; root.replaceOpen = false; } }
            }

            // ---- Main split: Sidebar (Files / Outline) + Editor / Markdown Preview ----
            Row {
                id: mainRow
                width: parent.width
                height: Math.max(Theme.u * 60, parent.height
                    - (tabBar.visible ? tabBar.height + Theme.u * 2 : 0)
                    - (formatBar.visible ? formatBar.height + Theme.u * 2 : 0)
                    - (findBar.visible ? findBar.height + Theme.u * 2 : 0)
                    - statusRow.height - Theme.u * 2)
                spacing: Theme.u * 3

                // Left Sidebar
                PxBox {
                    id: sidebar
                    visible: root.sidebarOpen && !root.focusMode
                    width: Theme.u * 92
                    height: parent.height
                    sunken: true
                    color: Theme.sunken

                    Column {
                        spacing: Theme.u * 2
                        anchors {
                            fill: parent
                            margins: Theme.u * 2
                        }

                        Row {
                            id: sideTabs
                            width: parent.width
                            spacing: Theme.u
                            PxButton {
                                compact: true
                                checked: root.sidebarMode === "files"
                                text: I18n.t("Файлы", "Files")
                                onClicked: root.sidebarMode = "files"
                            }
                            PxButton {
                                compact: true
                                checked: root.sidebarMode === "outline"
                                text: I18n.t("Оглавление", "Outline")
                                onClicked: root.sidebarMode = "outline"
                            }
                            PxButton {
                                visible: root.sidebarMode === "files"
                                compact: true
                                text: "↻"
                                onClicked: root.refreshFolder()
                            }
                        }

                        PxScroll {
                            width: parent.width
                            height: Math.max(Theme.u * 20, parent.height - sideTabs.height - Theme.u * 2)

                            Column {
                                id: sideCol
                                width: parent.width
                                spacing: Theme.u

                                Repeater {
                                    model: root.sidebarMode === "files" ? root._folderItems.length : 0
                                    PxButton {
                                        id: fileBtn
                                        required property int index
                                        readonly property var entry: root._folderItems[index]
                                        width: sideCol.width
                                        compact: true
                                        flat: true
                                        checked: root.curTab && entry && root.curTab.path === entry.path
                                        text: entry ? entry.name : ""
                                        onClicked: if (fileBtn.entry)
                                            root.openFile(fileBtn.entry.path)
                                    }
                                }

                                PxText {
                                    visible: root.sidebarMode === "files" && root._folderItems.length === 0
                                    width: sideCol.width
                                    text: I18n.t("Папка пуста (~/Documents/Typer)", "Folder is empty (~/Documents/Typer)")
                                    kind: "tiny"
                                    dim: true
                                    wrapMode: Text.Wrap
                                }

                                Repeater {
                                    model: root.sidebarMode === "outline" ? root.headings.length : 0
                                    PxButton {
                                        id: headBtn
                                        required property int index
                                        readonly property var entry: root.headings[index]
                                        width: sideCol.width
                                        compact: true
                                        flat: true
                                        text: entry ? ("  ".repeat(Math.max(0, entry.level - 1)) + entry.title) : ""
                                        onClicked: if (headBtn.entry) {
                                            root.previewMode = false;
                                            editor.input.forceActiveFocus();
                                            editor.input.cursorPosition = headBtn.entry.offset;
                                        }
                                    }
                                }

                                PxText {
                                    visible: root.sidebarMode === "outline" && root.headings.length === 0
                                    width: sideCol.width
                                    text: I18n.t("Заголовки (# …) появятся здесь", "Markdown headings (# …) appear here")
                                    kind: "tiny"
                                    dim: true
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                // Right Area: Raw Editor OR Rendered Markdown Preview
                Item {
                    width: Math.max(Theme.u * 80, parent.width - (sidebar.visible ? sidebar.width + Theme.u * 3 : 0))
                    height: parent.height

                    PxTextArea {
                        id: editor
                        visible: !root.previewMode
                        anchors.fill: parent
                        text: root.curTab ? root.curTab.text : ""
                        placeholder: I18n.t("Пиши заметки или Markdown… (Ctrl+S сохранить · Ctrl+N новая вкладка · Ctrl+Shift+M просмотр · F11 только текст)", "Write notes or Markdown… (Ctrl+S save · Ctrl+N new tab · Ctrl+Shift+M preview · F11 focus)")
                        spell: root.spellOn
                        monospace: root.monoFont
                        onEdited: if (root.curTab)
                            TyperNotes.updateTab(root.curTab.id, { text: text, dirty: true })
                        keyFilter: function(event) {
                            const ctrl = !!(event.modifiers & Qt.ControlModifier);
                            const shift = !!(event.modifiers & Qt.ShiftModifier);
                            if (ctrl && event.key === Qt.Key_S) {
                                root.saveCurrent();
                                return true;
                            }
                            if (ctrl && event.key === Qt.Key_N) {
                                TyperNotes.newTab();
                                return true;
                            }
                            if (ctrl && event.key === Qt.Key_W) {
                                if (root.curTab)
                                    TyperNotes.closeTab(root.curTab.id);
                                return true;
                            }
                            if (ctrl && event.key === Qt.Key_O) {
                                if (shift)
                                    root.pickFolder();
                                else
                                    root.pickFile();
                                return true;
                            }
                            if (ctrl && event.key === Qt.Key_B) {
                                root.sidebarOpen = !root.sidebarOpen;
                                return true;
                            }
                            if (ctrl && event.key === Qt.Key_F) {
                                root.findOpen = true;
                                root.replaceOpen = false;
                                Qt.callLater(() => findField.focusField());
                                return true;
                            }
                            if (ctrl && event.key === Qt.Key_H) {
                                root.findOpen = true;
                                root.replaceOpen = true;
                                Qt.callLater(() => findField.focusField());
                                return true;
                            }
                            if (ctrl && shift && event.key === Qt.Key_M) {
                                root.previewMode = !root.previewMode;
                                return true;
                            }
                            if (ctrl && shift && event.key === Qt.Key_P) {
                                root.pinAsPaper();
                                return true;
                            }
                            if (ctrl && event.key === Qt.Key_Tab) {
                                TyperNotes.cycleTab(shift ? -1 : 1);
                                return true;
                            }
                            if (event.key === Qt.Key_F11) {
                                root.focusMode = !root.focusMode;
                                return true;
                            }
                            if (event.key === Qt.Key_Escape) {
                                if (root.focusMode) {
                                    root.focusMode = false;
                                    return true;
                                }
                                if (root.findOpen) {
                                    root.findOpen = false;
                                    return true;
                                }
                                TyperNotes.closeEditor();
                                return true;
                            }
                            return false;
                        }
                    }

                    // Markdown Preview
                    PxBox {
                        visible: root.previewMode
                        anchors.fill: parent
                        sunken: true
                        color: Theme.sunken

                        PxScroll {
                            anchors {
                                fill: parent
                                margins: Theme.u * 4
                            }

                            Text {
                                id: mdText
                                width: parent.width
                                text: editor.text
                                textFormat: Text.MarkdownText
                                wrapMode: Text.Wrap
                                color: Theme.text
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.sizeBody
                            }
                        }
                    }
                }
            }

            // ---- Status bar ----
            Row {
                id: statusRow
                width: parent.width
                spacing: Theme.u * 4

                readonly property int chars: editor.text.length
                readonly property int words: editor.text.trim() ? editor.text.trim().split(/\s+/).length : 0

                PxButton {
                    visible: root.focusMode
                    compact: true
                    text: I18n.t("Выйти из фокуса (Esc)", "Exit focus (Esc)")
                    onClicked: root.focusMode = false
                }
                PxText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.t("Слов: ", "Words: ") + statusRow.words + "  ·  " + I18n.t("Символов: ", "Chars: ") + statusRow.chars
                    kind: "tiny"
                    dim: true
                }
                PxText {
                    visible: root.curTab && !!root.curTab.path
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.curTab ? root.curTab.path : ""
                    kind: "tiny"
                    dim: true
                }
                PxText {
                    visible: root.savedToast !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.savedToast
                    kind: "tiny"
                    color: Theme.ok
                }
                PxText {
                    visible: TyperNotes.error !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: TyperNotes.error
                    kind: "tiny"
                    color: Theme.danger
                }
            }
        }
    }

    RightClickGuard {}
}

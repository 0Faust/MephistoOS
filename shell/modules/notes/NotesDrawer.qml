pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Lazy right-edge Quick Notes & Todo drawer (~/.config/mephistoos/notes.md).
// Loaded via LazyLoader only while open -> 0 MB idle overhead.
PanelWindow {
    id: root

    readonly property string notesPath: Config.dir + "/notes.md"
    property string content: ""
    property int tab: 0 // 0 = Todo, 1 = Markdown
    readonly property var todos: _parseTodos(content)

    visible: Shell.notesOpen
    // kept a while after it closes: read again what may have changed in the file since
    onVisibleChanged: if (visible) {
        if (!saveTimer.running)
            notesFile.reload();
        if (tab === 0)
            todoInput.input.forceActiveFocus();
    }
    screen: Shell.focusedScreen
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "mephistoos-notes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Shell.notesOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    RightClickGuard {}

    FileView {
        id: notesFile
        path: root.notesPath
        printErrors: false
        onLoaded: root.content = text() || ""
    }

    Timer {
        id: saveTimer
        interval: 450
        onTriggered: notesFile.setText(root.content)
    }

    function _parseTodos(md) {
        const lines = String(md || "").split("\n");
        const out = [];
        for (let i = 0; i < lines.length; i++) {
            const m = lines[i].match(/^\s*-\s+\[([ xX])\]\s+(.+)$/);
            if (m)
                out.push({ "line": i, "done": m[1].toLowerCase() === "x", "text": m[2] });
        }
        return out;
    }

    function _saveContent(nextText) {
        root.content = nextText;
        saveTimer.restart();
    }

    function addTodo(text) {
        const clean = String(text || "").trim();
        if (!clean)
            return;
        const prefix = root.content && !root.content.endsWith("\n") ? root.content + "\n" : root.content;
        _saveContent(prefix + "- [ ] " + clean + "\n");
    }

    function toggleTodo(lineIdx) {
        const lines = String(root.content || "").split("\n");
        if (lineIdx < 0 || lineIdx >= lines.length)
            return;
        if (/^\s*-\s+\[ \]/.test(lines[lineIdx]))
            lines[lineIdx] = lines[lineIdx].replace(/-\s+\[ \]/, "- [x]");
        else
            lines[lineIdx] = lines[lineIdx].replace(/-\s+\[[xX]\]/, "- [ ]");
        _saveContent(lines.join("\n"));
    }

    function removeTodo(lineIdx) {
        const lines = String(root.content || "").split("\n");
        if (lineIdx < 0 || lineIdx >= lines.length)
            return;
        lines.splice(lineIdx, 1);
        _saveContent(lines.join("\n"));
    }

    function clearDoneTodos() {
        const lines = String(root.content || "").split("\n").filter(l => !/^\s*-\s+\[[xX]\]\s+/.test(l));
        _saveContent(lines.join("\n"));
    }

    // takes input: modal backdrop dismisses notes drawer on click outside
    MouseArea {
        anchors.fill: parent
        onClicked: Shell.notesOpen = false
    }

    PxWindow {
        id: drawer
        width: Math.min(460, Math.max(380, Math.round(root.width * 0.28)))
        title: I18n.t("Заметки и задачи", "Quick Notes & Todo")
        icon: "note"
        onCloseClicked: Shell.notesOpen = false
        anchors {
            top: parent.top
            bottom: parent.bottom
            right: parent.right
            topMargin: 52
            bottomMargin: 52
            rightMargin: 16
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            RowLayout {
                spacing: 8
                Layout.fillWidth: true
                PxButton {
                    compact: true
                    accent: root.tab === 0
                    text: I18n.t("Задачи", "Todo") + " (" + root.todos.filter(t => !t.done).length + ")"
                    onClicked: root.tab = 0
                }
                PxButton {
                    compact: true
                    accent: root.tab === 1
                    text: I18n.t("Заметки (.md)", "Notes (.md)")
                    onClicked: root.tab = 1
                }
                Item {
                    Layout.fillWidth: true
                }
                PxButton {
                    visible: root.tab === 0 && root.todos.some(t => t.done)
                    compact: true
                    text: I18n.t("Очистить", "Clear done")
                    onClicked: root.clearDoneTodos()
                }
            }

            // Tab 0: Interactive Todo checklist
            ColumnLayout {
                visible: root.tab === 0
                spacing: 10
                Layout.fillWidth: true
                Layout.fillHeight: true

                RowLayout {
                    spacing: 8
                    Layout.fillWidth: true
                    PxField {
                        id: todoInput
                        placeholder: I18n.t("Новая задача… (Enter)", "New task… (Enter)")
                        Layout.fillWidth: true
                        onAccepted: {
                            root.addTodo(todoInput.text);
                            todoInput.text = "";
                        }
                    }
                    PxButton {
                        accent: true
                        text: I18n.t("Добавить", "Add")
                        onClicked: {
                            root.addTodo(todoInput.text);
                            todoInput.text = "";
                        }
                    }
                }

                PxBox {
                    sunken: true
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    PxText {
                        visible: root.todos.length === 0
                        anchors.centerIn: parent
                        dim: true
                        text: I18n.t("Пока нет задач — добавь выше", "No tasks yet — add one above")
                    }

                    PxScroll {
                        id: todoScroll
                        anchors.fill: parent
                        anchors.margins: 8
                        contentHeight: todoCol.implicitHeight
                        Column {
                            id: todoCol
                            width: todoScroll.flick.width
                            spacing: 8
                            Repeater {
                                model: root.todos.length
                                RowLayout {
                                    id: tRow
                                    required property int index
                                    readonly property var item: root.todos[index]
                                    width: todoCol.width
                                    spacing: 8
                                    PxCheck {
                                        checked: !!(tRow.item && tRow.item.done)
                                        Layout.alignment: Qt.AlignVCenter
                                        onToggled: if (tRow.item)
                                            root.toggleTodo(tRow.item.line)
                                    }
                                    PxText {
                                        wrapMode: Text.Wrap
                                        dim: !!(tRow.item && tRow.item.done)
                                        font.strikeout: !!(tRow.item && tRow.item.done)
                                        text: tRow.item ? tRow.item.text : ""
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    PxButton {
                                        compact: true
                                        text: "×"
                                        onClicked: if (tRow.item)
                                            root.removeTodo(tRow.item.line)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Tab 1: Full Markdown Scratchpad
            PxBox {
                visible: root.tab === 1
                sunken: true
                Layout.fillWidth: true
                Layout.fillHeight: true

                PxScroll {
                    id: noteFlick
                    anchors.fill: parent
                    anchors.margins: 10
                    contentHeight: Math.max(height, noteEdit.implicitHeight + 24)

                    TextEdit {
                        id: noteEdit
                        width: noteFlick.flick.width
                        height: Math.max(noteFlick.height, implicitHeight)
                        text: root.content
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.selectText
                        wrapMode: TextEdit.Wrap
                        onTextEdited: root._saveContent(text)
                        font {
                            family: Theme.fontBody
                            pixelSize: Theme.sizeBody
                        }
                    }
                }
            }

            RowLayout {
                spacing: 8
                Layout.fillWidth: true
                PxText {
                    elide: Text.ElideMiddle
                    kind: "tiny"
                    dim: true
                    text: "~/.config/mephistoos/notes.md"
                    Layout.fillWidth: true
                }
                PxButton {
                    compact: true
                    text: I18n.t("Копировать", "Copy")
                    onClicked: Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", root.content])
                }
                PxButton {
                    compact: true
                    text: I18n.t("Закрыть", "Close")
                    onClicked: Shell.notesOpen = false
                }
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: Shell.notesOpen
        onActivated: Shell.notesOpen = false
    }
}

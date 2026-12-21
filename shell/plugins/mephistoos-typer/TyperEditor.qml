pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import "."

// Built-in MephistoOS Typer editor window: replaces the missing external `mephistoos-typer`
// binary with a native FloatingWindow styled in the active MephistoOS skin.
FloatingWindow {
    id: root

    property string savedToast: ""
    property bool monoFont: false

    title: Shell.appTitle + " · Typer"
    visible: true
    color: "transparent"
    implicitWidth: 760
    implicitHeight: 560
    minimumSize: Qt.size(480, 360)

    onClosed: TyperNotes.closeEditor()
    onVisibleChanged: if (!visible)
        TyperNotes.closeEditor()
    Component.onCompleted: Qt.callLater(() => editor.input.forceActiveFocus())

    function saveToDisk() {
        const raw = String(titleField.text || "note").trim().replace(/[^\wа-яА-ЯёЁ .-]+/g, "_") || "note";
        const name = raw.endsWith(".md") || raw.endsWith(".txt") ? raw : raw + ".md";
        const dir = Config.home + "/Documents/Typer";
        const path = dir + "/" + name;
        const body = editor.text;
        Quickshell.execDetached([
            "python3", "-c",
            "import os, sys; p, d = sys.argv[1], sys.argv[2]; os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'w', encoding='utf-8').write(d)",
            path, body
        ]);
        root.savedToast = I18n.t("Сохранено: ~/Documents/Typer/", "Saved: ~/Documents/Typer/") + name;
        toastTimer.restart();
    }

    function pinAsPaper() {
        const txt = editor.text.trim();
        if (!txt)
            return;
        const uid = TyperNotes.pin(txt, Niri.focusedOutput);
        if (uid) {
            root.savedToast = I18n.t("Прикреплено на рабочий стол", "Pinned to desktop");
            toastTimer.restart();
        }
    }

    Timer {
        id: toastTimer
        interval: 2200
        onTriggered: root.savedToast = ""
    }

    PxWindow {
        id: frame
        anchors.fill: parent
        title: I18n.exe("typer")
        icon: "note"
        closable: true
        onCloseClicked: TyperNotes.closeEditor()
        onTitlePressed: root.startSystemMove()

        Column {
            anchors.fill: parent
            spacing: Theme.u * 3

            // Toolbar: document title + actions
            Row {
                id: toolbar
                width: parent.width
                spacing: Theme.u * 2

                PxField {
                    id: titleField
                    width: Math.max(Theme.u * 70, parent.width - actionsRow.implicitWidth - Theme.u * 2)
                    text: TyperNotes.docTitle
                    placeholder: I18n.t("Название заметки (note.md)…", "Note title (note.md)…")
                    onEdited: TyperNotes.setDocTitle(text)
                }

                Row {
                    id: actionsRow
                    spacing: Theme.u * 2
                    PxButton {
                        compact: true
                        text: root.monoFont ? "Mono" : "Sans"
                        onClicked: root.monoFont = !root.monoFont
                    }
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
                        text: I18n.t("Сохранить .md", "Save .md")
                        onClicked: root.saveToDisk()
                    }
                }
            }

            // Main editor area
            PxTextArea {
                id: editor
                width: parent.width
                height: Math.max(Theme.u * 60, parent.height - toolbar.height - statusRow.height - Theme.u * 6)
                text: TyperNotes.docText
                placeholder: I18n.t("Пиши заметки или Markdown… (Ctrl+S сохранить · Ctrl+Shift+P на стол · Esc закрыть)", "Write notes or Markdown… (Ctrl+S save · Ctrl+Shift+P pin · Esc close)")
                spell: false
                monospace: root.monoFont
                onEdited: TyperNotes.setDocText(text)
                keyFilter: function(event) {
                    if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_S) {
                        root.saveToDisk();
                        return true;
                    }
                    if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_P) {
                        root.pinAsPaper();
                        return true;
                    }
                    if (event.key === Qt.Key_Escape) {
                        TyperNotes.closeEditor();
                        return true;
                    }
                    return false;
                }
            }

            // Status bar
            Row {
                id: statusRow
                width: parent.width
                spacing: Theme.u * 4

                readonly property int chars: editor.text.length
                readonly property int words: editor.text.trim() ? editor.text.trim().split(/\s+/).length : 0

                PxText {
                    text: I18n.t("Слов: ", "Words: ") + statusRow.words + "  ·  " + I18n.t("Символов: ", "Chars: ") + statusRow.chars
                    kind: "tiny"
                    dim: true
                }
                PxText {
                    visible: root.savedToast !== ""
                    text: root.savedToast
                    kind: "tiny"
                    color: Theme.ok
                }
                PxText {
                    visible: TyperNotes.error !== ""
                    text: TyperNotes.error
                    kind: "tiny"
                    color: Theme.danger
                }
            }
        }
    }

    RightClickGuard {}
}

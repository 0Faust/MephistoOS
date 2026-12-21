import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "."

Scope {
    id: root
    property var plugin
    function initialize() {
        if (plugin) {
            TyperNotes.context = plugin;
            Qt.callLater(() => TyperNotes.finishPending());
        }
    }
    onPluginChanged: initialize()
    Component.onCompleted: initialize()

    LazyLoader {
        active: TyperNotes.editorOpen
        source: Qt.resolvedUrl("TyperEditor.qml")
    }

    IpcHandler {
        target: "typer-notes"
        function open(): string { TyperNotes.openEditor(); return "ok"; }
        function compose(): string { return PopupManager.showPanel("typer-note", Niri.focusedOutput) ? "ok" : "not available"; }
        function pin(text: string): string { return TyperNotes.pin(text, Niri.focusedOutput) || TyperNotes.error || "empty"; }
        function restore(): string { return TyperNotes.restore() || "empty"; }
        function state(): string {
            return JSON.stringify({papers: TyperNotes.papers.map(w => ({uid:w.uid,x:w.x,y:w.y,screen:w.screen})),
                draftLength: TyperNotes.draft.length, archived: TyperNotes.archive.length, fading: TyperNotes.fading,
                editorOpen: TyperNotes.editorOpen});
        }
    }
}

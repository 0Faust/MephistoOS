import QtQuick
import Quickshell

QtObject {
    property var plugin
    property string pluginId
    readonly property string prefix: "typer"
    readonly property bool global: false
    signal changed
    function query(text, prefixed) {
        if (!prefixed) return [];
        return [
            { id: "open", title: "Открыть MephistoOS Typer", subtitle: "Тексты и Markdown", icon: "note", score: 100 },
            { id: "note", title: "Быстрая заметка", subtitle: "Записать мысль и сохранить позже", icon: "note", score: 90 }
        ];
    }
    function activate(id) {
        Quickshell.execDetached(id === "note" ? ["qs", "-p", Quickshell.env("MEPHISTO_SHELL") || Quickshell.shellDir, "ipc", "call", "typer-notes", "compose"] : ["mephistoos-typer"]);
    }
}

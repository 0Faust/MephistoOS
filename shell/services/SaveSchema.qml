import QtQuick
import Quickshell.Io

// What the shell remembers that is not a setting: ~/.config/mephistoos/save.json
// (services/Save). Values go through JSON: null where there is nothing, never undefined.
JsonAdapter {
    property int version: 1

    // the bar's «Забег» (services/Waiting): the best score per command {"cargo build": n} and
    // how many waits the cat ran to the end
    property JsonObject runner: JsonObject {
        property var best: ({})
        property int runs: 0
    }
}

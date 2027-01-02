pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// ~/.config/mephistoos/save.json (SaveSchema): read at the start, written in place a moment
// after a change; cut short by a crash, the last good copy comes back first (config/JsonRescue).
Singleton {
    id: root

    readonly property string file: Config.dir + "/save.json"
    readonly property alias runner: save.runner
    property bool ready: false

    FileView {
        id: fileView
        path: root.file
        blockLoading: true
        blockWrites: true
        // in place, not atomic: an atomic write waits for fdatasync on the main thread
        atomicWrites: false
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeSoon.restart()
        onLoaded: {
            if (!rescue.valid(fileView.text())) {
                // the shell is running: someone is in the middle of writing it
                if (root.ready)
                    return;
                if (rescue.outcome === "") {
                    rescue.rescue();
                    return;
                }
            } else if (!root.ready) {
                rescue.keepNow();
            }
            root.ready = true;
        }
        onLoadFailed: root.ready = true
        SaveSchema {
            id: save
        }
    }
    Timer {
        id: writeSoon
        interval: 300
        onTriggered: {
            if (!root.ready)
                return;
            fileView.writeAdapter();
            rescue.keepLater();
        }
    }
    // the shell going away (shell.qml's teardown): a write still waiting is done now
    function persist() {
        if (!writeSoon.running)
            return;
        writeSoon.stop();
        writeSoon.triggered();
    }
    JsonRescue {
        id: rescue
        path: root.file
        onRescued: fileView.reload()
    }
}

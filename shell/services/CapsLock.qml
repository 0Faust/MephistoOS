pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Caps Lock, for the bar's mark next to the layout (bar/parts/KbLayout). The state is the
// keyboards' LED (scripts/caps-watch.py): a Caps Lock remapped to Escape / Ctrl / the layout
// switch never lights it and is never shown. Settings → Звук → Индикаторы на экране.
Singleton {
    id: root

    property bool on: false
    readonly property bool wanted: Config.ready && Config.osd.caps

    function _apply(line) {
        if (line === "on" || line === "off")
            root.on = line === "on";
    }
    onWantedChanged: {
        if (!wanted)
            on = false;
        else
            _apply(Daemon.last("caps"));
    }
    Connections {
        target: Daemon
        enabled: root.wanted
        function onEvent(src, line) {
            if (src === "caps")
                root._apply(line);
        }
    }
    Component.onCompleted: if (wanted)
        _apply(Daemon.last("caps"))
}

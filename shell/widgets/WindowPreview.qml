pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Only request this toplevel. An unavailable frame leaves the app icon visible.
Image {
    id: root
    required property var windowInfo
    property bool opened: true
    readonly property string captureId: opened && visible && !Niri.previewPrivate(windowInfo) ? windowInfo.raw_id : ""
    property string requestedId: ""
    property string frame: ""
    source: captureId && requestedId === captureId ? frame : ""
    cache: false
    fillMode: Image.PreserveAspectFit

    onCaptureIdChanged: {
        frame = "";
        requestedId = "";
    }
    function refresh() {
        if (!captureId || capture.running)
            return;
        requestedId = captureId;
        capture.command = ["python3", Quickshell.shellDir + "/scripts/window-preview.py", captureId];
        capture.running = true;
    }
    Process {
        id: capture
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.requestedId && root.requestedId === root.captureId)
                    root.frame = text.trim();
            }
        }
    }
    Timer {
        running: !!root.captureId
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}

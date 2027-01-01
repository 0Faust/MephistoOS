pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Double-buffered window preview: loads each refreshed snapshot into a hidden back buffer
// and swaps only when Image.Ready, eliminating 1-second flicker/flash completely.
Item {
    id: root

    required property var windowInfo
    property bool opened: true
    property int refreshMs: 1800
    property real detail: 0.25      // of the window's own size, as large as it is shown
    readonly property string captureId: opened && visible && windowInfo && !Niri.previewPrivate(windowInfo) ? (windowInfo.raw_id || "") : ""
    readonly property int status: hasFrame ? Image.Ready : Image.Null

    property string requestedId: ""
    property bool frontIsA: true
    property bool hasFrame: false
    property string srcA: ""
    property string srcB: ""

    onCaptureIdChanged: {
        requestedId = "";
        hasFrame = false;
        srcA = "";
        srcB = "";
    }

    function refresh() {
        if (!captureId || capture.running)
            return;
        requestedId = captureId;
        capture.command = ["python3", Quickshell.shellDir + "/scripts/window-preview.py", captureId, String(detail)];
        capture.running = true;
    }

    Image {
        id: bufA
        anchors.fill: parent
        source: root.srcA
        sourceSize: Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))
        asynchronous: true
        cache: false
        smooth: true
        fillMode: Image.PreserveAspectFit
        visible: root.hasFrame && root.frontIsA
        onStatusChanged: {
            if (status === Image.Ready && root.srcA !== "") {
                root.frontIsA = true;
                root.hasFrame = true;
            }
        }
    }

    Image {
        id: bufB
        anchors.fill: parent
        source: root.srcB
        sourceSize: Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))
        asynchronous: true
        cache: false
        smooth: true
        fillMode: Image.PreserveAspectFit
        visible: root.hasFrame && !root.frontIsA
        onStatusChanged: {
            if (status === Image.Ready && root.srcB !== "") {
                root.frontIsA = false;
                root.hasFrame = true;
            }
        }
    }

    Process {
        id: capture
        stdout: StdioCollector {
            onStreamFinished: {
                const next = text.trim();
                if (!next || !root.requestedId || root.requestedId !== root.captureId)
                    return;
                // Load into the hidden back buffer so the visible front buffer never blinks
                if (root.frontIsA) {
                    root.srcB = "";
                    root.srcB = next;
                } else {
                    root.srcA = "";
                    root.srcA = next;
                }
            }
        }
    }

    Timer {
        running: !!root.captureId && root.refreshMs > 0
        interval: root.refreshMs
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}

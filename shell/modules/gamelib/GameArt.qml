import QtQuick
import qs.config
import qs.services

// A game's picture that turns into the next one's softly. kind: cover | hero (the cover when
// there is no wide one)
Item {
    id: root

    property var game: null
    property string kind: "hero"
    property real fx: 0.72                   // which part stays in sight when it is cut: 0 left … 1 right
    property real fy: 0.3
    property size detail: Qt.size(width, 0)
    property int ms: 320
    readonly property string source: GameLibrary.picture(game, kind) || (kind === "hero" ? GameLibrary.picture(game, "cover") : "")
    property bool second: false
    clip: true

    onGameChanged: later.restart()
    Timer {
        id: later
        // not for every game that is run past
        interval: 250
        onTriggered: {
            GameLibrary.want(root.game, root.kind);
            if (root.kind === "hero" && !GameLibrary.picture(root.game, "hero"))
                GameLibrary.want(root.game, "cover");
        }
    }
    onSourceChanged: turn()
    Component.onCompleted: {
        turn();
        later.restart();
    }
    function turn() {
        const next = second ? a : b, now = second ? b : a;
        if (now.path === source)
            return;
        const was = second;
        next.path = source;
        if (second === was && next.status !== Image.Loading)
            swap();
    }
    function swap() {
        second = !second;
    }

    component Pic: Image {
        id: pic
        property bool on: false
        property string path: ""             // (a url read back is not the same string)
        source: path
        readonly property real k: implicitWidth > 0 ? Math.max(root.width / implicitWidth, root.height / implicitHeight) : 1
        width: implicitWidth * k
        height: implicitHeight * k
        x: (root.width - width) * root.fx
        y: (root.height - height) * root.fy
        asynchronous: true
        cache: false
        sourceSize.width: root.detail.width
        sourceSize.height: root.detail.height
        opacity: on ? 1 : 0
        onStatusChanged: if (!on && path !== "" && path === root.source && (status === Image.Ready || status === Image.Error))
            root.swap()
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.ms(root.ms)
            }
        }
        // the old one is let go of once it can't be seen
        onOpacityChanged: if (opacity === 0)
            Qt.callLater(forget)
        function forget() {
            if (!on && path !== root.source)
                path = "";
        }
    }
    Pic {
        id: a
        on: !root.second
    }
    Pic {
        id: b
        on: root.second
    }
}

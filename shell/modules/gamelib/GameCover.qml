import QtQuick
import qs.config
import qs.services
import qs.widgets

// One game's cover (or, for a tile, its wide picture), cut to fill; with no picture, its icon and
// name on the theme's colour
Rectangle {
    id: root

    property var game: null
    property string kind: "cover"
    property real fx: 0.5
    property real fy: 0.3
    readonly property string source: GameLibrary.picture(game, kind) || (kind === "hero" ? GameLibrary.picture(game, "cover") : "")
    readonly property bool bare: source === "" || pic.status === Image.Error
    property bool named: true                // with no picture: its name too (a tile says it anyway)
    color: Theme.faceAlt
    clip: true

    onGameChanged: want()
    Component.onCompleted: want()
    function want() {
        GameLibrary.want(game, kind);
    }
    Image {
        id: pic
        readonly property real k: implicitWidth > 0 ? Math.max(root.width / implicitWidth, root.height / implicitHeight) : 1
        width: implicitWidth * k
        height: implicitHeight * k
        x: (root.width - width) * root.fx
        y: (root.height - height) * root.fy
        source: root.source
        asynchronous: true
        sourceSize.height: Math.ceil(root.height * GameLibrary.zoom * (root.kind === "hero" ? 1.3 : 1))
        mipmap: false
    }
    Column {
        visible: root.bare && !!root.game
        anchors.centerIn: parent
        width: parent.width - 20
        spacing: 14
        AppIcon {
            visible: !!root.game && !!root.game.icon
            anchors.horizontalCenter: parent.horizontalCenter
            size: Math.min(96, root.width * 0.5)
            iconName: root.game && root.game.icon || ""
        }
        GameText {
            visible: root.named
            width: parent.width
            role: root.width > 200 && Theme.smooth ? "head" : "body"
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 5
            elide: Text.ElideRight
            text: root.game ? root.game.name : ""
        }
    }
}

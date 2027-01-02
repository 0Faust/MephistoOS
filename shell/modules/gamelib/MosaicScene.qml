pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.config
import qs.services
import "../../services/GameList.js" as GameList

// Mosaic: a wall of tiles. The last game's is the biggest and carries the facts and the buttons,
// one tile tells about the last two weeks, what can be installed stands below as covers
Item {
    id: root

    readonly property var items: GameLibrary.items
    readonly property int ready: GameLibrary.ready
    readonly property var wall: GameList.wall(ready, items.length - ready, GameLibrary.query === "" && GameLibrary.twoWeeks > 0)
    readonly property int cursor: GameLibrary.cursor
    readonly property real topEdge: 92
    readonly property real seen: height - topEdge - 74
    property real scroll: 0

    function step(way) {
        return GameList.beside(wall.rects, cursor, way);
    }
    onCursorChanged: follow()
    onWallChanged: follow()
    function follow() {
        const r = wall.rects[cursor];
        if (!r)
            return;
        // the heading of the lower group comes along with its first row
        const from = r.y - (cursor >= ready && r.y < wall.head + GameList.HEAD + 1 ? GameList.HEAD : 0) - 12, to = r.y + r.h + 12;
        glide(from < scroll ? from : to > scroll + seen ? to - seen : scroll);
    }
    function glide(y) {
        scroll = Math.max(0, Math.min(Math.max(0, wall.height + 12 - seen), y));
    }

    // the wallpaper, blurred
    Item {
        anchors.fill: parent
        readonly property string wall: Wallpapers.lockWall(GameLibrary.screenName, 1)
        Image {
            id: paper
            anchors.fill: parent
            source: parent.wall ? "file://" + Wallpapers.display(parent.wall) : ""
            sourceSize: Qt.size(480, 270)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: paper
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 64
            saturation: 0.15
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.desk, Theme.dark ? 0.62 : 0.82)
        }
    }
    WheelHandler {
        onWheel: e => root.glide(root.scroll - e.angleDelta.y * 1.2)
    }
    Item {
        id: port
        x: Math.round((parent.width - root.wall.width) / 2) - 12
        y: root.topEdge - 12
        width: root.wall.width + 24
        height: root.seen + 24
        clip: true

        Item {
            x: 12
            y: 12 - shownScroll
            property real shownScroll: root.scroll
            id: board
            Behavior on shownScroll {
                NumberAnimation {
                    duration: Motion.ms(260)
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                model: root.items.length
                Loader {
                    id: cell
                    required property int index
                    readonly property var r: root.wall.rects[index] || ({ "x": 0, "y": 0, "w": 1, "h": 1 })
                    x: r.x
                    y: r.y
                    width: r.w
                    height: r.h
                    active: r.y + r.h > board.shownScroll - 300 && r.y < board.shownScroll + port.height + 300
                    sourceComponent: Tile {
                        index: cell.index
                    }
                }
            }
            // the frame of the picked one
            Rectangle {
                readonly property var r: root.wall.rects[root.cursor] || ({ "x": 0, "y": 0, "w": 0, "h": 0 })
                visible: r.w > 0
                x: r.x - 7
                y: r.y - 7
                width: r.w + 14
                height: r.h + 14
                radius: 14
                color: "transparent"
                border.width: 4
                border.color: Theme.accent
                Behavior on x {
                    NumberAnimation {
                        duration: Motion.ms(140)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on y {
                    NumberAnimation {
                        duration: Motion.ms(140)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: Motion.ms(140)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: Motion.ms(140)
                        easing.type: Easing.OutCubic
                    }
                }
            }
            Rectangle {
                id: weeks
                readonly property var r: root.wall.stats
                visible: !!r
                x: r ? r.x : 0
                y: r ? r.y : 0
                width: r ? r.w : 0
                height: r ? r.h : 0
                radius: 8
                color: Qt.alpha(Theme.face, 0.78)
                border.width: 1
                border.color: Qt.alpha(Theme.text, 0.12)
                GameText {
                    x: 18
                    y: 16
                    dim: true
                    text: I18n.t("За две недели", "In two weeks")
                }
                Column {
                    x: 18
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 18
                    width: parent.width - 36
                    GameTitle {
                        readonly property int m: GameLibrary.twoWeeks
                        room: parent.width
                        text: Math.floor(m / 60) + I18n.t(" ч ", " h ") + m % 60 + I18n.t(" мин", " min")
                    }
                    GameText {
                        width: parent.width
                        dim: true
                        elide: Text.ElideRight
                        text: GameLibrary.twoWeeksGame ? I18n.t("больше всего в ", "mostly in ") + GameLibrary.twoWeeksGame.name : ""
                    }
                }
            }
            Item {
                visible: root.items.length > root.ready
                y: root.wall.head
                width: root.wall.width
                height: GameList.HEAD - 10
                GameText {
                    id: free
                    anchors.bottom: parent.bottom
                    role: "head"
                    text: I18n.t("Можно установить", "Can be installed")
                }
                GameText {
                    anchors.left: free.right
                    anchors.leftMargin: 16
                    anchors.baseline: free.baseline
                    dim: true
                    text: (root.items.length - root.ready) + I18n.t(" из ", " from ") + GameLibrary.freeFrom
                }
                // a cover has no room for words
                GameText {
                    anchors.right: parent.right
                    anchors.baseline: free.baseline
                    visible: root.cursor >= root.ready && !!GameLibrary.current
                    width: Math.min(implicitWidth, parent.width - 640)
                    elide: Text.ElideRight
                    text: GameLibrary.current ? [GameLibrary.current.name].concat(GameLibrary.facts(GameLibrary.current).map(f => f[0])).join("  ·  ") : ""
                }
            }
        }
    }
    GameHints {
        id: hints
        x: port.x + 12
        width: root.wall.width
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        ink: Theme.text
        dimInk: Theme.text
        onAct: w => GameLibrary.pressed(w)
    }

    component Tile: ClippingRectangle {
        id: tile
        property int index
        readonly property var g: root.items[index] || null
        readonly property bool big: index === 0 && !!g && g.installed
        readonly property bool cover: !g || !g.installed
        radius: 8
        color: "transparent"
        GameCover {
            anchors.fill: parent
            game: tile.g
            kind: tile.cover ? "cover" : "hero"
            named: tile.cover
            fx: tile.cover ? 0.5 : tile.big ? 0.72 : 0.6
        }
        Rectangle {
            visible: !tile.cover
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0.35
                    color: "#000d0919"
                }
                GradientStop {
                    position: 1
                    color: "#e00d0919"
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: m => {
                const again = GameLibrary.cursor === tile.index;
                GameLibrary.cursor = tile.index;
                if (m.button === Qt.RightButton)
                    GameLibrary.layer = "menu";
                else if (again)
                    GameLibrary.play(tile.g);
            }
        }
        Loader {
            active: !tile.cover
            x: 18
            width: parent.width - 36
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            sourceComponent: Column {
                spacing: tile.big ? 12 : 2
                GameTitle {
                    visible: tile.big
                    room: parent.width
                    color: "#ffffff"
                    text: tile.big ? tile.g.name : ""
                }
                GameText {
                    visible: !tile.big
                    width: parent.width
                    role: "head"
                    color: "#ffffff"
                    elide: Text.ElideRight
                    text: tile.g ? tile.g.name : ""
                }
                GameText {
                    visible: !tile.big
                    width: parent.width
                    color: "#e2dcea"
                    elide: Text.ElideRight
                    text: GameLibrary.facts(tile.g).slice(0, 2).map(f => f[0]).join("  ·  ")
                }
                GameFacts {
                    visible: tile.big
                    game: tile.big ? tile.g : null
                    ink: "#ffffff"
                    dimInk: "#e2dcea"
                }
                GameButtons {
                    visible: tile.big && root.cursor === 0
                    game: tile.g
                    onArt: true
                }
            }
        }
    }
}

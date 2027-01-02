import QtQuick
import qs.config
import qs.services
import "../../services/GameList.js" as GameList

// A scene where the games stand in one line and `pos` travels along it. Whatever its length, only
// `slots` of them are made: each slot takes the game `held()` gives it as the line goes by
Item {
    id: root

    property int slots: 13
    property int ms: 420
    property real pos: 0
    readonly property int count: GameLibrary.items.length
    readonly property int base: Math.round(pos) - Math.floor(slots / 2)
    readonly property real away: Math.abs(GameLibrary.cursor - pos)     // from the picked one: 0 = there

    function step(way) {
        return GameList.along(GameLibrary.cursor, way, GameLibrary.ready, count);
    }
    function at(slot) {
        return GameList.held(slot, base, slots);
    }
    readonly property int cursor: GameLibrary.cursor
    onCursorChanged: go()
    onCountChanged: go()
    Component.onCompleted: pos = cursor
    function go() {
        travel.stop();
        // a long way starts near its end
        const far = Math.floor(slots / 2);
        if (Math.abs(cursor - pos) > far)
            pos = cursor + (pos > cursor ? far : -far);
        travel.to = cursor;
        travel.restart();
    }
    NumberAnimation {
        id: travel
        target: root
        property: "pos"
        duration: Motion.ms(root.ms)
        easing.type: Easing.OutCubic
    }
    // one notch, one game
    property real _wheel: 0
    WheelHandler {
        onWheel: e => {
            root._wheel += e.angleDelta.y || e.angleDelta.x;
            while (Math.abs(root._wheel) >= 120) {
                const way = root._wheel > 0 ? -1 : 1;
                root._wheel += way * 120;
                GameLibrary.cursor = Math.max(0, Math.min(root.count - 1, GameLibrary.cursor + way));
            }
        }
    }
    function pick(i, button) {
        if (i < 0 || i >= count)
            return;
        const again = GameLibrary.cursor === i;
        GameLibrary.cursor = i;
        if (button === Qt.RightButton)
            GameLibrary.layer = "menu";
        else if (again)
            GameLibrary.play(GameLibrary.current);
    }
}

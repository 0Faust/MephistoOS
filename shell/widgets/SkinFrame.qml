import QtQuick
import qs.config

// A window of the theme's own: its cloth (lacquer, damask, stone) under its frame. `edge` is how
// far the frame reaches in.
Item {
    id: root

    property bool active: true
    property string plate: "window"             // "window" | "menu"
    property color ground: Theme.relic ? Theme.desk : Theme.mephisto ? Theme.face : Theme.panel
    property real grain: 1
    readonly property int k: Theme.plateScale
    readonly property int edge: (plate === "menu" ? 4 : Theme.relic || Theme.mephisto ? 6 : 4) * k

    Rectangle {
        anchors.fill: parent
        anchors.margins: root.k
        color: root.ground
    }
    Image {
        x: root.edge
        y: root.edge
        width: Math.ceil((parent.width - root.edge * 2) / root.k)
        height: Math.ceil((parent.height - root.edge * 2) / root.k)
        scale: root.k
        transformOrigin: Item.TopLeft
        source: !root.visible || width <= 0 || height <= 0 || root.grain <= 0 ? "" : Qt.resolvedUrl(Theme.relic ? "../assets/relic/damask-tile.png" : Theme.mephisto ? (Theme.night ? "../assets/mephisto/window_bg.png" : "../assets/mephisto/window_bg_day.png") : "../assets/classic/surface_grain.png")
        fillMode: Image.Tile
        opacity: (Theme.relic ? 0.6 : Theme.mephisto ? 0.75 : 0.7) * root.grain
        smooth: false
        asynchronous: true
    }
    SkinPlate {
        anchors.fill: parent
        plate: root.plate === "window" && !root.active && Theme.mephisto ? "windowOff" : root.plate
    }
}

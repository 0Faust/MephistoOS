import QtQuick
import qs.config

// Battery / level meter (value 0..1): 5 wallpaper-adaptive pixel Lunar Phases (default) or classic hearts.
Row {
    id: root

    property real value: 0
    property int count: 10
    property int pixel: Theme.u
    property color fill: Theme.accent
    property string icon: "heart"
    readonly property bool lunar: icon === "heart" && (Config.power.batteryStyle || "lunar") === "lunar"

    spacing: lunar ? Math.max(2, pixel + 1) : pixel

    Repeater {
        model: root.count
        Item {
            id: cell
            required property int index
            readonly property real part: Math.max(0, Math.min(1, root.value * root.count - index))
            readonly property string moonPhase: part >= 0.85 ? "full" : part >= 0.55 ? "gibbous" : part >= 0.30 ? "half" : part >= 0.05 ? "crescent" : "eclipse"
            readonly property int moonPx: Math.max(20, root.pixel * 10)
            width: root.lunar ? moonPx : empty.width
            height: root.lunar ? moonPx : empty.height

            Image {
                id: moonImg
                visible: root.lunar && root.fill !== Theme.danger
                width: cell.moonPx
                height: cell.moonPx
                source: root.lunar ? Qt.resolvedUrl("../assets/lunar/moon_" + cell.moonPhase + ".png") : ""
                sourceSize: Qt.size(26, 26)
                smooth: false
                mipmap: false
            }
            ShaderEffect {
                property Image source: moonImg
                property color dark: Theme.mix(Theme.danger, Theme.edge, 0.72)
                property color light: Theme.mix(Theme.danger, "#ffffff", 0.45)
                property real levels: 5
                visible: root.lunar && root.fill === Theme.danger && moonImg.status === Image.Ready
                anchors.fill: parent
                fragmentShader: Qt.resolvedUrl("../shaders/tint.frag.qsb")
            }

            PxIcon {
                id: empty
                visible: !root.lunar
                name: root.icon
                pixel: root.pixel
                hollow: true
            }
            Item {
                visible: !root.lunar
                width: Math.round(parent.width * (cell.part >= 1 ? 1 : cell.part > 0 ? 0.5 : 0))
                height: parent.height
                clip: cell.part > 0 && cell.part < 1
                PxIcon {
                    name: root.icon
                    pixel: root.pixel
                    fill: root.fill
                }
            }
        }
    }
}

import QtQuick
import qs.config
import qs.services

// The clock's weather icon: full-colour 16-bit pixel art in Classic
// (assets/weather, 32px native -> exact integer multiples 32/64),
// the theme's tinted PxIcon bitmap in the other skins.
Item {
    id: root

    property int code: -1
    property bool day: true
    property int pixel: Theme.u
    // integer multiples of the 32px native art: 32 (S/M), 64 (L at u=2)
    property int artPx: 32 * Theme.u
    property color ink: Theme.dark ? Theme.text : Theme.edge
    property color fill: Theme.accent
    property color fill2: Theme.accent2
    property color fill3: Theme.accent3
    property color light: "#ffffff"
    property color body: Theme.dark ? Theme.faceAlt : Theme.sunken

    readonly property string name: Forecast.icon(code, day)
    readonly property bool classic: !Theme.relic && !Theme.mephisto && !Theme.hell && !Serp.on && !Theme.mosaic
    readonly property bool hasArt: ["sun", "moon", "cloudSun", "cloud", "fog", "rain", "snow", "storm"].indexOf(name) >= 0

    readonly property bool art: classic && hasArt
    implicitWidth: art ? artPx : pxIcon.implicitWidth
    implicitHeight: art ? artPx : pxIcon.implicitHeight

    Image {
        visible: root.art
        width: root.artPx
        height: root.artPx
        source: visible ? Qt.resolvedUrl("../assets/weather/" + root.name + ".png") : ""
        sourceSize: Qt.size(root.artPx, root.artPx)
        smooth: false
        mipmap: false
        cache: true
        retainWhileLoading: true
    }

    PxIcon {
        id: pxIcon
        visible: !root.art
        name: root.name
        pixel: root.pixel
        ink: root.ink
        fill: root.fill
        fill2: root.fill2
        fill3: root.fill3
        light: root.light
        body: root.body
    }
}

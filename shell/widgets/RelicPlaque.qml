import QtQuick

// The Relic's Halo, closed: a gilded reliquary with an enamel floor (art/halo).
// Decoration only: no timers, no input.
BorderImage {
    id: root

    property real ps: 1         // one pixel of the art
    readonly property int capW: 40
    readonly property int artH: 34

    width: Math.max(capW * 2 + 2, Math.round((parent ? parent.width : 0) / ps))
    height: artH
    scale: ps
    transformOrigin: Item.TopLeft
    source: visible ? Qt.resolvedUrl("../assets/relic/halo_plaque.png") : ""
    border {
        left: root.capW
        right: root.capW
        top: 16
        bottom: 16
    }
    horizontalTileMode: BorderImage.Repeat
    verticalTileMode: BorderImage.Stretch
    smooth: false
}

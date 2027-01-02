import QtQuick
import qs.config
import qs.services

// The library's text in the theme's own faces, in the stage's pixels (1920×1080).
// role: body | value | head | title
Text {
    property string role: "body"
    property bool dim: false
    readonly property bool gothic: Theme.relic || Theme.mephisto
    readonly property var sizes: gothic ? ({ "body": 22, "value": 22, "head": 42, "title": 84 })
        : Theme.smooth ? ({ "body": 17, "value": 21, "head": 24, "title": 46 })
        : ({ "body": 26, "value": 26, "head": 36, "title": 54 })
    readonly property bool letters: role === "head" || role === "title"

    font.family: !gothic ? (letters ? Theme.fontTitle : Theme.fontBody) : letters && Theme.hellCovers(text) ? Theme.fontHell : Theme.fontHellText
    font.pixelSize: sizes[role]
    font.weight: !Theme.smooth ? Font.Normal : role === "title" ? (Theme.serp ? Font.ExtraBold : Font.DemiBold) : role === "body" ? Font.Normal : Font.DemiBold
    font.letterSpacing: Theme.smooth && role === "title" ? -1 : 0
    font.hintingPreference: Font.PreferFullHinting
    renderType: GameLibrary.zoom === 1 ? Text.NativeRendering : Text.QtRendering
    color: dim ? Theme.textDim : Theme.text
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}

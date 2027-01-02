import QtQuick
import qs.config
import qs.services

// What is known about a game: a value and what it is, side by side
Row {
    id: root

    property var game: GameLibrary.current
    property color ink: Theme.text
    property color dimInk: Theme.textDim
    spacing: 30
    Repeater {
        model: GameLibrary.facts(root.game)
        Column {
            required property var modelData
            GameText {
                role: "value"
                color: root.ink
                font.bold: !Theme.smooth && !Theme.relic && !Theme.mephisto
                text: modelData[0]
            }
            GameText {
                color: root.dimInk
                text: modelData[1]
            }
        }
    }
}

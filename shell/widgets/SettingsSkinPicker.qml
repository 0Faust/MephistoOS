pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services

// The themes in Appearance: a large shot of the one under the pointer (at rest, the one in use)
// with its name and words, and a row of all five below.
Column {
    id: root

    readonly property var skins: ["classic", "relic", "mephisto", "serp", "mosaic"]
    readonly property string current: Config.settingsUi.skin || "classic"
    property string hovered: ""
    readonly property string shown: hovered || (skins.includes(current) ? current : "classic")
    readonly property bool narrow: width < Theme.u * 210

    width: parent.width
    spacing: Theme.u * 6

    function pick(skin) {
        Config.settingsUi.skin = skin;
        Config.settingsUi.skinChosen = true;
    }

    Item {
        width: parent.width
        // the words below the picture (narrow) keep room for two lines: nothing jumps on hover
        height: root.narrow ? shot.height + Theme.u * 42 : shot.height

        SkinShot {
            id: shot
            width: root.narrow ? parent.width : Math.min(Theme.u * 220, Math.round(parent.width * 0.64))
            height: Math.round(width * 9 / 16)
            skin: root.shown
        }
        Column {
            id: words
            x: root.narrow ? 0 : shot.width + Theme.u * 8
            y: root.narrow ? shot.height + Theme.u * 5 : Math.round((shot.height - height) / 2)
            width: parent.width - x
            spacing: Theme.u * 5
            PxText {
                width: parent.width
                text: sample.shortNames[root.shown]
                kind: "big"
                elide: Text.ElideRight
            }
            PxText {
                width: parent.width
                text: sample.names[root.shown][1]
                dim: true
                wrapMode: Text.Wrap
                maximumLineCount: root.narrow ? 2 : 6
                elide: Text.ElideRight
            }
            PxText {
                visible: !root.narrow
                width: parent.width
                kind: "tiny"
                text: root.shown === root.current ? I18n.t("Включена сейчас", "In use now") : I18n.t("Нажми, чтобы включить", "Click to switch to it")
                color: root.shown === root.current ? Theme.accent : Theme.textDim
                wrapMode: Text.Wrap
            }
        }
    }
    // (only for the names)
    SettingsSkinCard {
        id: sample
        visible: false
        enabled: false
    }
    Row {
        id: strip
        spacing: Theme.u * 3
        Repeater {
            model: root.skins
            SettingsSkinCard {
                required property string modelData
                objectName: "settings-skin-" + modelData
                small: true
                skin: modelData
                width: Math.floor((root.width - strip.spacing * (root.skins.length - 1)) / root.skins.length)
                onHoveredChanged: {
                    if (hovered)
                        root.hovered = modelData;
                    else if (root.hovered === modelData)
                        root.hovered = "";
                }
                onPicked: root.pick(skin)
            }
        }
    }
}

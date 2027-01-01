pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services

Column {
    id: root

    width: parent.width
    spacing: Theme.u * 4

    function pick(skin) {
        Config.settingsUi.skin = skin;
        Config.settingsUi.skinChosen = true;
    }

    Flow {
        id: skins
        width: parent.width
        spacing: root.spacing
        readonly property int fit: Math.max(2, Math.floor((width + spacing) / (Theme.u * 92 + spacing)))
        readonly property int columns: fit === 4 ? 3 : fit   // five cards: 3 + 2, not 4 + 1
        Repeater {
            model: ["classic", "relic", "mephisto", "serp", "mosaic"]
            SettingsSkinCard {
                required property string modelData
                objectName: "settings-skin-" + modelData
                skin: modelData
                width: Math.min(Theme.u * 130, Math.floor((skins.width - skins.spacing * (skins.columns - 1)) / skins.columns))
                onPicked: root.pick(skin)
            }
        }
    }
}

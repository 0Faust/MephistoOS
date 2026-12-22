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
        readonly property int columns: Math.max(2, Math.floor((width + spacing) / (Theme.u * 92 + spacing)))
        Repeater {
            model: ["classic", "nocturne", "relic", "mephisto", "serp"]
            SettingsSkinCard {
                required property string modelData
                objectName: "settings-skin-" + modelData
                skin: modelData
                width: Math.min(Theme.u * 100, Math.floor((skins.width - skins.spacing * (skins.columns - 1)) / skins.columns))
                onPicked: root.pick(skin)
            }
        }
    }
}

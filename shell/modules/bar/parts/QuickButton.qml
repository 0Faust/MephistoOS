import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

PxButton {
    id: root

    property bool above: true
    readonly property string barTip: I18n.t("Быстрые настройки (громкость, питание, эффекты)", "Quick Settings (volume, power, GPU effects)")

    compact: true
    flat: Theme.hell || Theme.relic || Theme.mephisto || Theme.zine
    quietChecked: true
    icon: "sparkle"
    checked: pop.visible
    Accessible.name: I18n.t("Быстрые настройки", "Quick Settings")
    onClicked: pop.toggle()

    LazyPopup {
        id: pop
        panelId: I18n.exe(I18n.t("быстро", "quick"))
        anchorItem: root
        warm: root.hovered
        popup: quickComp
    }
    Component {
        id: quickComp
        QuickPanel {
            anchorItem: root
            above: root.above
        }
    }
}

import QtQuick
import qs.services
import qs.modules.serp

// serp-skin settings: Виджеты — MephistoOS's widgets wear the skin's look; adding / removing them is MephistoOS's
SPage {
    title: "Виджеты"
    subtitle: "Что живёт на рабочем столе"

    SetRow {
        rowKey: "more"
        icon: "layers"
        title: "Виджеты рабочего стола"
        desc: "Твои виджеты MephistoOS сами надевают облик Serpantinum; добавить или убрать — в настройках MephistoOS"
        PillButton {
            icon: "external-link"
            label: "Открыть"
            onClicked: {
                Serp.settingsOpen = false;
                Shell.openSettings("widgets", "");
            }
        }
    }
}

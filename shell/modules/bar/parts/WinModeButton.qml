import QtQuick
import qs.config
import qs.services
import qs.widgets

// Umbriel workspace layout switcher on the taskbar: cycles scrolling → dwindle → master → stacking.
// Left click: next layout; right click: Settings → Windows.
PxButton {
    id: btn

    readonly property var modes: ["scrolling", "dwindle", "master", "stacking"]
    readonly property string current: {
        const ws = Niri.state && Niri.state.active_workspace ? Niri.state.active_workspace : null;
        const m = ws && ws.layout ? String(ws.layout) : "scrolling";
        return modes.includes(m) ? m : "scrolling";
    }
    readonly property var labels: ({
            "scrolling": I18n.t("Лента (scrolling)", "Scrolling"),
            "dwindle": I18n.t("Сетка (dwindle)", "Dwindle"),
            "master": I18n.t("Мастер (master)", "Master"),
            "stacking": I18n.t("Стопка (stacking)", "Stacking")
        })
    readonly property var shortLabels: ({
            "scrolling": "SCR",
            "dwindle": "DWN",
            "master": "MST",
            "stacking": "STK"
        })
    readonly property var icons: ({
            "scrolling": "strip",
            "dwindle": "grid",
            "master": "window",
            "stacking": "layers"
        })

    Accessible.name: I18n.t("Раскладка окон", "Window layout")
    Accessible.description: labels[current] || current

    compact: true
    flat: true
    icon: icons[current] || "strip"
    iconSource: Theme.mephisto && !barInk ? Qt.resolvedUrl("../../../assets/mephisto/tray/layout_scroll.png") : ""
    readonly property string tileName: ({
            "scrolling": I18n.t("Лента", "Scrolling"),
            "dwindle": I18n.t("Сетка", "Dwindle"),
            "master": I18n.t("Мастер", "Master"),
            "stacking": I18n.t("Стопка", "Stacking")
        })[current] || ""
    text: contentLift > 0 ? "" : shortLabels[current] || "SCR"
    onClicked: {
        const idx = modes.indexOf(current);
        const next = modes[(idx + 1) % modes.length];
        Niri.setWorkspaceLayout(next);
    }
    onRightClicked: Shell.openSettings("windows")
}

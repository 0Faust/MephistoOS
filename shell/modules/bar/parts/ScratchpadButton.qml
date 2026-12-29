pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Umbriel Scratchpad button on the taskbar:
// Left click: opens the Scratchpad menu with shortcut hints;
// Right click: toggles the focused window in/out of the main scratchpad;
// Middle click: toggles the main scratchpad visibility.
PxButton {
    id: root

    property bool above: true
    readonly property bool barOpen: scratchMenu.visible

    compact: true
    flat: true
    icon: "layers"
    iconSource: Theme.mephisto ? Qt.resolvedUrl("../../../assets/mephisto/tray/layout_scroll.png") : ""
    checked: scratchMenu.visible
    Accessible.name: I18n.t("Карман окон (Scratchpad)", "Scratchpad")
    Accessible.description: I18n.t("Меню скрытых окон · Super+~", "Scratchpad menu · Super+~")
    onClicked: {
        if (scratchMenu.visible) {
            scratchMenu.close();
            return;
        }
        const p = root.mapToItem(null, 0, 0);
        const side = BarLayout.side;
        scratchMenu.anchor.rect.width = side ? 1 : root.width;
        scratchMenu.anchor.rect.height = side ? root.height : 1;
        scratchMenu.popup([
            {
                "label": I18n.t("Показать / скрыть карман", "Toggle scratchpad"),
                "icon": "layers",
                "hint": "Super+~",
                "run": () => Niri.toggleScratchpad("main")
            },
            {
                "label": I18n.t("Спрятать текущее окно", "Stash focused window"),
                "icon": "window",
                "hint": "Super+Shift+~",
                "run": () => Niri.toggleWindowScratchpad("main")
            },
            {
                "label": I18n.t("Следующее окно в кармане", "Next scratchpad window"),
                "icon": "arrowRight",
                "hint": "Super+Ctrl+~",
                "run": () => Niri.cycleScratchpad(false, "main")
            },
            {
                "label": I18n.t("Предыдущее окно в кармане", "Previous scratchpad window"),
                "icon": "arrowLeft",
                "run": () => Niri.cycleScratchpad(true, "main")
            },
            {
                "separator": true
            },
            {
                "label": I18n.t("Терминальный карман", "Terminal scratchpad"),
                "icon": "terminal",
                "hint": "Super+Alt+~",
                "run": () => Niri.toggleScratchpad("terminal")
            }
        ], I18n.t("Карман окон", "Scratchpad"), side === "left" ? p.x + root.width + Theme.u * 2 : side === "right" ? p.x - Theme.u * 2 : p.x, side ? p.y : above ? p.y : p.y + root.height);
    }
    onRightClicked: Niri.toggleWindowScratchpad("main")
    onMiddleClicked: Niri.toggleScratchpad("main")

    PxMenu {
        id: scratchMenu
        property string side: BarLayout.side
        parentWindow: root.QsWindow.window
        panelId: "scratchpad-menu"
        anchor.edges: side === "left" ? Edges.Top | Edges.Right : side === "right" ? Edges.Top | Edges.Left : root.above ? Edges.Top | Edges.Left : Edges.Bottom | Edges.Left
        anchor.gravity: side === "left" ? Edges.Bottom | Edges.Right : side === "right" ? Edges.Bottom | Edges.Left : root.above ? Edges.Top | Edges.Right : Edges.Bottom | Edges.Right
    }
}

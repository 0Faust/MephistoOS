pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

PxButton {
    id: root

    // screen readers (widgets/A11y.js): what this icon is
    Accessible.name: I18n.t("Значки в трее", "Tray icons")

    property bool above: true
    // a taskbar on the left or the right edge (BarItem): the popup opens sideways, the arrow too
    property bool vertical: false
    // Settings → Bar → Icons → Tray density: columns, cell, icon and gap in art pixels
    readonly property var densities: ({
            "compact": [6, 13, 9, 2],
            "normal": [5, 17, 11, 3],
            "airy": [4, 20, 12, 5],
            "spacious": [3, 24, 14, 7]
        })
    readonly property var density: densities[Config.bar.trayDensity] || densities.normal
    readonly property int cellSize: Theme.u * density[1]
    readonly property int iconSize: Theme.u * density[2]
    readonly property int cellGap: Theme.u * density[3]
    readonly property int columns: density[0]
    // the ones pinned to the bar (BarLayout "tray:<id>") stand there, not here
    readonly property var loose: SystemTray.items.values.filter(t => !BarLayout.pinned(t))
    readonly property int rows: Math.ceil(loose.length / columns)
    readonly property real gridHeight: Math.max(0, rows * (cellSize + cellGap) - cellGap)
    readonly property bool mephistoIcon: Theme.mephisto && !barInk && !vertical
    compact: true
    flat: Theme.hell || Theme.relic || Theme.mephisto || Theme.zine
    quietChecked: true
    icon: vertical ? ((BarLayout.side === "left") !== pop.visible ? "arrowRight" : "arrowLeft") : pop.visible === root.above ? "arrowDown" : "arrowUp"
    iconSource: mephistoIcon ? Qt.resolvedUrl("../../../assets/mephisto/tray/" + (pop.visible === root.above ? "tray_down.png" : "tray_up.png")) : ""
    checked: pop.visible
    onClicked: pop.toggle()

    // built when the pointer comes to the button, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: "tray"
        anchorItem: root
        warm: root.hovered
        BarPopup {
            id: popup
            panelId: "tray"
            anchorItem: root
            above: root.above
            title: I18n.t("Системный трей", "System tray")
            icon: "layers"
            contentWidth: Math.max(Theme.u * 80, root.columns * (root.cellSize + root.cellGap) - root.cellGap + Theme.u * 19)
            contentHeight: Math.min(Theme.u * 130, Math.max(Theme.u * 26, root.gridHeight + Theme.u * 4))
            PxBox {
                anchors.fill: parent
                flat: true
                outline: true
                edgeColor: Theme.edge
                color: Theme.mix(Theme.sunken, "#000000", 0.36)
                Rectangle {
                    color: Qt.rgba(0, 0, 0, 0)
                    border.width: 1
                    border.color: Qt.alpha(Theme.text, 0.20)
                    anchors {
                        fill: parent
                        margins: 1
                    }
                }
                Flickable {
                    id: viewport
                    contentWidth: width
                    clip: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    contentHeight: root.gridHeight + Theme.u * 2
                    anchors {
                        fill: parent
                        margins: Theme.u * 2
                    }
                    Grid {
                        id: grid
                        width: parent.width
                        columns: root.columns
                        spacing: root.cellGap
                        Repeater {
                            model: root.loose.length
                            PxButton {
                                id: cell
                                required property int index
                                readonly property QtObject entry: root.loose[index]
                                width: root.cellSize
                                height: width
                                flat: true
                                TintedImage {
                                    anchors.centerIn: parent
                                    size: root.iconSize
                                    // a name the icon theme lacks: ours, not the checkerboard
                                    source: StdIcon.safe(cell.entry ? cell.entry.icon : "", "application-x-executable")
                                    fallback: StdIcon.safe("", "application-x-executable")
                                    mode: cell.hovered ? "off" : Config.bar.trayTint
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: m => {
                                        if (!cell.entry)
                                            return;
                                        if (m.button === Qt.MiddleButton)
                                            cell.entry.secondaryActivate();
                                        else if (m.button === Qt.RightButton || cell.entry.onlyMenu) {
                                            menu.handle = cell.entry.hasMenu ? cell.entry.menu : null;
                                            menu.tray = cell.entry;
                                            menu.toggle();
                                        } else {
                                            cell.entry.activate();
                                            PopupManager.close(popup);
                                        }
                                    }
                                    onWheel: w => {
                                        if (cell.entry)
                                            cell.entry.scroll(w.angleDelta.y, false);
                                    }
                                }
                            }
                        }
                    }
                }
            }
            PxText {
                anchors.centerIn: parent
                visible: root.loose.length === 0
                text: I18n.t("Трей пуст", "No tray apps")
                dim: true
            }
        }
    }
    // Anchor menus to the bar button, which stays alive when overflow closes.
    TrayMenu {
        id: menu
        anchorItem: root
        above: root.above
    }
}

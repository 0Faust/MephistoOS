import QtQuick
import qs.config
import qs.services
import qs.widgets

// The «Ещё» popup: the widgets folded behind the bar's more key (BarLayout.foldedIds) sit in
// one row inside a normal panel. They stay real widgets with their own panels, while the bar
// keeps its width and the right side does not move.
LazyPopup {
    id: root

    property Item anchor: null
    property bool aboveBar: true
    property Item bar: null

    panelId: "more"
    anchorItem: anchor
    warm: !!anchor && anchor.hovered
    BarPopup {
        keepOpen: true
        panelId: "more"
        anchorItem: root.anchor
        above: root.aboveBar
        title: I18n.t("Ещё", "More")
        icon: "layers"
        contentWidth: Theme.u * 190
        contentHeight: flow.implicitHeight + Theme.u * 2
        Flow {
            id: flow
            width: parent.width
            spacing: Theme.u * 3
            Repeater {
                model: BarLayout.foldedIds
                BarItem {
                    required property string modelData
                    wid: modelData
                    bar: root.bar
                }
            }
        }
    }
}

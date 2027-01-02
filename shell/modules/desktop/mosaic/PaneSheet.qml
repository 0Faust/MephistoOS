import QtQuick
import qs.config
import qs.services

// The panes of one widget. Sizes go by the big cell (DesktopWidgets.span): S, M and L of different
// widgets stand flush. `src` is the widget (widget.uid, face).
Item {
    property var src
    property int cols: 2
    property int rows: 2
    implicitWidth: DesktopWidgets.span(cols)
    implicitHeight: DesktopWidgets.span(rows)
    readonly property var host: src && !src.face && src.widget ? DesktopWidgets.hosts[src.widget.uid] || null : null
    readonly property bool bare: !!host && host.overFace
}

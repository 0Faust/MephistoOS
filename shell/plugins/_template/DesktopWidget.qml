import QtQuick
import qs.config
import qs.services
import qs.widgets

// Desktop widget content — one file, every look (docs/PLUGINS.md → «Theme API»):
//   pixel  MephistoOS wraps it in a draggable window "__ID__.exe" (manifest "desktopTitle")
//   mac    Golden Gate: the host draws a Liquid Glass card, no title (Skin.macWidgets)
// Colours, fonts and sizes come from the Theme API (services/Skin): never hard-coded. The
// shared controls (PxText, PxButton …) change by themselves. Size: implicitWidth/implicitHeight.
// Optional: `property bool wantVisible` hides the frame when false.
Item {
    id: root

    property var plugin
    property string screenName
    property var widget          // {uid, x, y, settings} of this instance

    readonly property int clicks: plugin ? plugin.get("clicks", 0) : 0
    readonly property string countText: I18n.t("кликов: ", "clicks: ") + clicks

    implicitWidth: Math.max(col.implicitWidth, Skin.px(150))
    implicitHeight: col.implicitHeight

    Column {
        id: col
        anchors.centerIn: parent
        spacing: Skin.spacing

        // small caption: the Mac look labels its cards like macOS widgets, the pixel look doesn't
        PxText {
            visible: Skin.macWidgets
            text: "__NAME__"
            kind: "tiny"
            color: Skin.textDim
        }
        // the look's own text (PxText picks the font and size of the look)
        PxText {
            text: root.countText
            kind: Skin.macWidgets ? "big" : "body"
            color: Skin.text
        }
        PxButton {
            text: "+1"
            accent: true
            compact: true
            onClicked: if (root.plugin)
                root.plugin.set("clicks", root.clicks + 1)
        }
    }
}

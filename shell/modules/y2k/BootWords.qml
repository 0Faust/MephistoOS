import QtQuick
import qs.config
import qs.services

// The words of a boot screen (every theme's: BootScreen), on its clock `p`: a greeting for the
// hour with the user's name, and the nearest reminder if it is today. Settings → Loading screen →
// «Greet me» off: the system's name alone.
Column {
    id: root

    property real p: 0
    property real from: 0.3               // when they come and go, 0..1 of the show
    property real until: 0.84
    property real size: 40
    property string titleFont: Theme.fontTitle
    property string bodyFont: Theme.fontBody
    property color ink: Theme.text
    property color dim: Theme.textDim
    property bool crisp: !Theme.smooth    // the pixel themes: no smoothing

    readonly property var next: {
        if (!Config.boot.greeting)
            return null;
        const e = CalendarEvents.upcoming()[0];
        return e && new Date(e.at).toDateString() === new Date().toDateString() ? e : null;
    }
    function ease(a, b) {
        const t = Math.max(0, Math.min(1, (p - a) / (b - a)));
        return t * t * (3 - 2 * t);
    }

    spacing: size * 0.35
    opacity: ease(from, from + 0.14) * (1 - ease(until, until + 0.08))

    Text {
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: Config.boot.greeting ? StartPrefs.greeting(new Date()) + ", " + StartPrefs.callName : "MephistoOS"
        color: root.ink
        renderType: root.crisp ? Text.NativeRendering : Text.QtRendering
        font {
            family: root.titleFont
            pixelSize: Theme.fontPx(Math.round(root.size), root.titleFont)
            hintingPreference: root.crisp ? Font.PreferFullHinting : Font.PreferDefaultHinting
        }
    }
    Text {
        visible: !!root.next
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        maximumLineCount: 1
        textFormat: Text.PlainText
        text: root.next ? I18n.time(new Date(root.next.at), false) + "  ·  " + root.next.text : ""
        color: root.dim
        renderType: root.crisp ? Text.NativeRendering : Text.QtRendering
        font {
            family: root.bodyFont
            pixelSize: Theme.fontPx(Math.round(root.size * 0.5), root.bodyFont)
        }
    }
}

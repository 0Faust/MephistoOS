import QtQuick
import qs.config
import "Icons.js" as Icons
import "IconSets.js" as IconSets
import "MosaicIcons.js" as MosaicIcons
import "PaintedIcons.js" as Painted

// Pixel-art icon rendered from an ASCII bitmap (see Icons.js).
Image {
    id: root
    // inside the P5 settings window: its colours (Theme.tone)
    readonly property bool p5: settingsSkin === "p5"
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)

    readonly property bool onBar: Theme.iconArt !== "" && Theme.onBar(root.parent)
    property string name: "heart"
    property var bitmap: null   // optional custom rows, overrides `name`
    property int pixel: Theme.u
    // a fractional art pixel when the size has to match something exactly (MephistoLogo's
    // pixel wordmarks next to text); 0 = `pixel`
    property real exactPixel: 0
    readonly property real _px: exactPixel > 0 ? exactPixel : pixel
    property bool hollow: false
    property color ink: Theme.dark ? Theme.toneOf(root.settingsSkin, "text") : Theme.toneOf(root.settingsSkin, "edge")
    property color fill: Theme.accent
    property color fill2: Theme.accent2
    property color fill3: Theme.accent3
    property color light: "#ffffff"
    property color body: Theme.dark ? Theme.toneOf(root.settingsSkin, "faceAlt") : Theme.toneOf(root.settingsSkin, "sunken")
    property color bad: Theme.danger
    // more colours for detailed art: {"char": "#rrggbb"}, also overriding the ones above
    property var palette: ({})

    // the icon style (Settings → Appearance → Icons, D3): MephistoOS's own, pixelarticons or
    // HackerNoon's. Theirs are drawn on a 24-unit grid, a whole number of screen pixels per
    // cell, in the box of ours — at most a third larger; smaller than that, or a name the set
    // lacks, and it is ours (a custom `bitmap` too)
    property string iconStyle: Theme.iconStyle
    readonly property string _style: iconStyle
    readonly property var _alt: {
        if ((bitmap && bitmap.length) || _style === "mephisto")
            return null;
        const rows = IconSets.get(_style, name);
        if (!rows)
            return null;
        const own = Icons.get(name);
        const box = own.reduce((m, r) => Math.max(m, r.length), own.length) * _px;
        const cells = Math.max(rows.length, rows[0].length);
        const k = Math.max(1, Math.round(box / cells));
        return cells * k <= box * 1.35 ? {
            "rows": rows,
            "px": k
        } : null;
    }

    readonly property var _svg: line ? Icons.size(_alt ? _alt.rows : name) : Icons.svg(_alt ? _alt.rows : bitmap && bitmap.length ? bitmap : name, Object.assign({
        "#": Theme.hex(ink),
        "o": Theme.hex(fill),
        "x": Theme.hex(fill2),
        "y": Theme.hex(fill3),
        "w": Theme.hex(light),
        "f": Theme.hex(body),
        "r": Theme.hex(bad)
    }, palette || {}), hollow)

    // Classic, Relic and Mephisto: the theme's own painted icon (art/icons), whole art pixels and
    // never over the pixel one's box: rows, keys and fields are laid out around that. Art of a caller's own (a bitmap, colours, an
    // outline) and boxes too small to paint in stay pixel ones
    readonly property var painted: {
        if (!Theme.iconArt || onBar || p5 || hollow || (bitmap && bitmap.length) || Object.keys(palette || {}).length || !Painted.names[name])
            return null;
        const own = Icons.size(name);
        const cells = Math.max(own.width, own.height);
        const box = (cells <= 5 || Painted.arrows[name] ? 8 : 9.5) * _px;
        let best = null;
        for (const n of [16, 24, 32, 48])
            for (let k = 1; k <= 4; k++)
                // the larger one; the same size drawn larger rather than scaled up
                if (n * k <= box && (!best || n * k >= best.n * best.k))
                    best = {
                        "n": n,
                        "k": k
                    };
        return best;
    }

    // Mosaic and Serpantinum: the line icon of the same meaning, a square as large as the pixel one
    readonly property bool line: Theme.smooth && !(bitmap && bitmap.length) && MosaicIcons.has(name)
    property int lineBox: 0     // one size for a row of them (the bar's keys); 0 = the pixel icon's own
    property int lineMax: 0     // …or no larger than this
    readonly property int lineSize: line && lineBox > 0 ? lineBox : line && lineMax > 0 ? Math.max(10, Math.min(lineMax, Math.round(Math.max(_svg.width, _svg.height) * _px))) : line ? Math.max(10, Math.round(Math.max(_svg.width, _svg.height) * _px)) : 0
    // an outline's colour (made for the pixel frames) would vanish on a flat ground
    readonly property color lineInk: Qt.colorEqual(ink, Theme.edge) ? Theme.text : ink

    source: painted ? Qt.resolvedUrl("../assets/icons/" + Theme.iconArt + "/" + painted.n + "/" + name + ".png") : line ? MosaicIcons.url(name, Theme.hex(lineInk), MosaicIcons.stroke(lineSize)) : _svg.url
    width: painted ? implicitWidth * painted.k : line ? lineSize : Math.round(_svg.width * (_alt ? _alt.px : _px))
    height: painted ? implicitHeight * painted.k : line ? lineSize : Math.round(_svg.height * (_alt ? _alt.px : _px))
    sourceSize: painted ? undefined : line ? Qt.size(width * 2, height * 2) : Qt.size(width, height)
    // a dim ink means a dim icon
    opacity: painted && Qt.colorEqual(ink, Theme.textDim) ? 0.6 : 1
    smooth: line
    mipmap: line
    cache: true
    // an icon whose source changes (the cat's frames) lost a frame while the next one loaded,
    // seen as a blink whenever a popup opened or closed (#82)
    retainWhileLoading: true
}

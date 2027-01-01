pragma Singleton

import QtQuick
import Quickshell
import qs.config

// The Theme API: one place that says which look is on and gives its tokens — for plugins,
// Plugin Studio's generated code and the shell's own plugin hosts. MephistoOS has two looks:
//   "classic"  the original MephistoOS (Win98 / NEEDY GIRL OVERDOSE): square bevelled boxes,
//              the pixel fonts, sizes on the art-pixel grid (Theme.u), window titles "name.exe"
//   "relic"    the Relic palette: crimson, gilding and parchment over the classic pixel layout
// and hell over either while the demon rules ("hell": Theme.hell, the circle's palette).
// Bind to these, never copy their values: the look, light/dark, the accent, the font scale and
// Reduce transparency change while the shell runs.
//
// The shared controls change by themselves: PxButton, PxToggle, PxSlider, PxField, PxText,
// PxCombo, PxSegmented … read `settingsSkin` from their parents (Theme.settingsSkinFor), and
// every plugin host (the panel, the menu bar, BarPopup, the desktop, the sidebar, Settings) sets
// it from here. A card for a widget or a popup: SkinCard (widgets/SkinCard.qml).
Singleton {
    id: root

    // Plugin Studio's check loads a draft in every approved look: "" (the real one) | "classic" | "relic" | "mephisto" | "serp" | "mosaic"
    property string force: ""
    readonly property string skinName: ["classic", "relic", "mephisto", "serp", "mosaic"].includes(force) ? force : (["relic", "mephisto", "serp", "mosaic"].includes(Config.settingsUi.skin) ? Config.settingsUi.skin : "classic")

    // ---- which look ----
    readonly property bool hell: Theme.hell
    // legacy flags kept for plugins written for the removed Golden Gate look
    readonly property bool mac: false
    readonly property bool mephisto: skinName === "mephisto"
    readonly property bool serp: skinName === "serp"
    readonly property bool mosaic: skinName === "mosaic"
    readonly property bool pixel: !mac && !serp && !mosaic
    readonly property string name: hell ? "hell" : skinName
    readonly property bool macWidgets: false
    // what the shared controls read (Theme.settingsSkinFor): hosts put it on plugin content
    // mephisto shares the classic pixel-control palette contract (`settingsSkin: "classic"`)
    // while Theme.mephisto / Skin.mephisto apply its forged-iron chrome.
    readonly property string settingsSkin: skinName === "mephisto" ? "classic" : skinName
    readonly property bool dark: Theme.dark
    readonly property bool reduceTransparency: !Config.appearance.blur
    readonly property bool glass: false

    // ---- colours (premade for the look in use; hell's own while the demon rules) ----
    readonly property color accent: hell ? Theme.hellAccent : Theme.accent
    readonly property color accentText: hell ? Theme.hellBody : Theme.selectText
    readonly property color text: hell ? Theme.hellText : Theme.text
    readonly property color textDim: hell ? Theme.hellTextDim : Theme.textDim
    readonly property color textFaint: hell ? Qt.alpha(Theme.hellTextDim, 0.7) : Theme.mix(Theme.textDim, Theme.face, 0.35)
    // a card's / popup's body
    readonly property color surface: hell ? Theme.hellFace : Theme.face
    // a group inside a card (a row of settings, a tile)
    readonly property color surfaceAlt: hell ? Theme.hellFaceAlt : Theme.faceAlt
    // wells: fields, tracks, sunken boxes
    readonly property color sunken: hell ? Theme.hellSunken : Theme.sunken
    readonly property color separator: hell ? Theme.hellEdge : Theme.edge
    readonly property color hover: hell ? Theme.mix(Theme.hellFace, Theme.hellAccent, 0.2) : Theme.mix(Theme.face, Theme.accent, 0.2)
    readonly property color danger: Theme.danger
    readonly property color ok: Theme.ok
    readonly property color warn: Theme.accent3
    readonly property color shadow: Qt.alpha(Theme.edge, 0.6)
    function mix(a, b, t) {
        return Theme.mix(a, b, t);
    }
    // ink of a bar widget on the bar of `screenName`
    function ink(screenName) {
        return hell ? Theme.hellText : Theme.text;
    }

    // ---- type ----
    readonly property string font: Theme.fontBody
    readonly property string titleFont: Theme.fontTitle
    readonly property string mono: Theme.fontMono
    // sizes by role: "small" | "body" | "title" | "big" | "huge"
    function fontSize(role) {
        return ({
                "small": Theme.sizeTiny,
                "body": Theme.sizeBody,
                "title": Theme.sizeTitle,
                "big": Theme.sizeBig,
                "huge": Theme.sizeHuge
            })[role] || Theme.sizeBody;
    }
    readonly property int smallSize: fontSize("small")
    readonly property int textSize: fontSize("body")
    readonly property int titleSize: fontSize("title")
    readonly property int bigSize: fontSize("big")
    readonly property int renderType: Text.NativeRendering

    // ---- metrics ----
    // a length in points put on the art-pixel grid — 2 points are one art pixel (Theme.u)
    function px(n) {
        return n > 0 ? Math.max(Theme.u, Math.round(n / 2) * Theme.u) : 0;
    }
    readonly property int spacing: Theme.u * 3
    readonly property int padding: Theme.pad
    readonly property int radius: 0             // controls, rows
    readonly property int cardRadius: 0         // cards, popups
    readonly property int controlHeight: Theme.u * 15
    readonly property int iconSize: Theme.u * 8

    // ---- words ----
    // a window's / widget's title: "stats" → "stats.exe" (the ending picked in Settings)
    function title(name) {
        return I18n.exe(name);
    }
    // a duration through Settings → Motion (0 with motion off)
    function ms(v) {
        return Motion.ms(v);
    }
}

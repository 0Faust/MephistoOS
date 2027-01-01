import QtQuick
import qs.config
import qs.services
import "A11y.js" as A11y

Item {
    id: root

    property string text: ""
    property string icon: ""
    property url iconSource: ""
    property int iconSourceSize: 26
    property bool checked: false
    property bool checkable: false
    property bool accent: false
    property bool danger: false
    property bool flat: false
    property bool compact: false
    property bool hell: false              // hell's palette (Theme.realm): obsidian, blood, bone text
    // the hell bar (BarItem sets it): no face of its own — a flat plate only while the pointer
    // is on it (Theme.hellBarHover) or it is open / on (hellBarActive), as tall as the bar's
    // cell; the icon is its outline in the icon colour, the accent only for a state (open, on,
    // the strike of "off")
    property bool barInk: false
    // no face of its own at all (its host draws one)
    property bool bare: false
    property bool flatChrome: false
    property bool quietChecked: false
    // the face while pressed or on (classic skin): unset = the accent-tinted one; the Start
    // button sets a darker face so its accent-coloured logo still reads when it is pushed in
    property color downColor: "transparent"
    // the accent it uses (default the theme's; the Halo passes the playing song's)
    property color tint: Theme.accent
    readonly property string settingsSkin: root.flatChrome ? "classic" : root.hell ? "classic" : Theme.settingsSkinFor(root.parent)
    // the P5 settings window: a slanted paper plate on a black shadow — black when on, the
    // accent under the pointer (P5Slant)
    readonly property bool p5: settingsSkin === "p5" && !root.barInk && !root.hell
    readonly property bool relic: Theme.relic && !root.hell && !p5 && !root.barInk
    readonly property bool mephisto: Theme.mephisto && !root.hell && !p5 && !root.barInk
    readonly property bool serpBtn: Theme.smooth && !root.hell && !p5 && !root.barInk && !root.bare && !root.flatChrome
    readonly property bool mosaicBtn: root.serpBtn && Theme.mosaic
    readonly property bool pixelClassic: settingsSkin === "classic" || settingsSkin === "relic"
    readonly property bool cozy: !root.mephisto && !root.relic && !root.serpBtn && !root.hell && !root.p5 && !Theme.zine && !root.flatChrome && !root.barInk && !root.bare && root.pixelClassic
    readonly property bool cozyLit: root.cozy && (root.accent || (!root.quietChecked && !root.flat && root.checked))
    readonly property bool cozyFramedActive: root.cozy && root.checked && (root.quietChecked || root.flat)
    property int iconPixel: Theme.u
    property bool barGrid: false            // a key in the bar's row (BarItem): Mosaic draws its icon at the row's one size
    property bool leadingContent: false     // the icon and the words at the left edge (a list of pages)
    property real contentLift: 0            // the icon this much over the middle (a name under it)
    property bool middleButton: false      // also report middle clicks (task buttons close windows with them)
    property string kind: "body"
    property alias hovered: mouse.containsMouse
    property alias pressed: mouse.pressed
    readonly property bool down: mouse.pressed || checked
    property int clickModifiers: 0
    signal clicked
    signal rightClicked
    signal middleClicked

    // screen readers: the words, else the settings row's label, else the icon's name
    Accessible.role: checkable ? Accessible.CheckBox : Accessible.Button
    Accessible.name: A11y.name(text, root, icon)
    Accessible.checkable: checkable
    Accessible.checked: checked
    Accessible.focusable: true
    activeFocusOnTab: flatChrome
    Accessible.onPressAction: activate()
    Keys.enabled: activeFocusOnTab
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
            if (!e.isAutoRepeat)
                activate();
            e.accepted = true;
        }
    }
    function activate(modifiers) {
        clickModifiers = modifiers || 0;
        if (!enabled)
            return;
        if (checkable)
            checked = !checked;
        clicked();
    }

    // left + right padding; -1 = by `compact` (the bar's dense right side sets it)
    property real hpad: -1
    readonly property real pads: hpad >= 0 ? hpad : compact ? (root.mephisto ? Theme.u * 9 : Theme.u * 6) : Theme.pad * 2 + (root.mephisto ? Theme.u * 4 : Theme.u * 2)
    // at most this wide (0: as wide as the words): past it the words elide
    property real maxWidth: 0
    implicitWidth: row.implicitWidth + pads
    implicitHeight: root.serpBtn ? (compact ? 30 : 36) : Math.max(row.implicitHeight + Theme.u * (compact ? 5 : 8), Theme.u * (compact ? 11 : 15))
    opacity: enabled ? 1 : 0.45
    Rectangle {
        anchors.fill: parent
        z: 1
        visible: root.activeFocusOnTab && root.activeFocus
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
    }

    Rectangle {
        anchors.fill: parent
        visible: root.barInk && (mouse.containsMouse || root.checked)
        color: root.checked ? Theme.hellBarActive : Theme.hellBarHover
    }
    Rectangle {
        anchors.fill: parent
        visible: root.flatChrome && !root.bare
        color: root.checked ? Theme.mix(Theme.face, root.tint, 0.26) : root.pressed || root.hovered ? Theme.mix(Theme.face, Theme.text, root.pressed ? 0.18 : 0.10) : "transparent"
    }
    // the theme's painted key (SkinPlate): at rest, under the pointer, pressed, on, the accent's
    readonly property bool plated: Theme.plates !== "" && !root.hell && !p5 && !root.flatChrome && !root.barInk && !root.bare && root.pixelClassic
    Loader {
        anchors.fill: parent
        active: root.plated
        sourceComponent: Item {
            visible: !root.flat || mouse.containsMouse || root.checked
            Rectangle {
                visible: Theme.plates === "classic" || root.danger
                color: root.danger ? Theme.mix(Theme.face, Theme.danger, mouse.containsMouse ? 0.7 : 0.34)
                    : root.accent ? root.tint
                    : root.down && root.downColor.a > 0 ? root.downColor
                    : root.checked ? Theme.mix(Theme.faceAlt, root.tint, 0.34)
                    : mouse.containsMouse ? Theme.mix(Theme.faceAlt, root.tint, 0.16) : Theme.faceAlt
                anchors {
                    fill: parent
                    margins: Theme.plateScale
                }
            }
            SkinPlate {
                anchors.fill: parent
                opacity: root.danger && Theme.plates !== "classic" ? 0.72 : 1
                plate: mouse.pressed ? "keyDown" : root.accent ? "keyLit" : root.checked ? "keyOn" : mouse.containsMouse ? "keyHover" : "key"
            }
        }
    }
    // Serpantinum Liquid Glass rounded button pill
    readonly property string serpIconName: ({
        "image": "image",
        "picture": "image",
        "search": "search",
        "monitor": "monitor",
        "gear": "settings",
        "settings": "settings",
        "close": "x",
        "x": "x",
        "check": "check",
        "star": "star",
        "music": "music",
        "folder": "folder",
        "plus": "plus",
        "minus": "minus",
        "layers": "layers",
        "power": "power",
        "lock": "lock",
        "refresh": "refresh-cw",
        "refresh-cw": "refresh-cw",
        "rotate": "refresh-cw",
        "copy": "copy",
        "trash": "trash-2",
        "trash-2": "trash-2",
        "eye": "eye",
        "sparkle": "sparkles",
        "sparkles": "sparkles",
        "sparkleStar": "sparkles",
        "package": "layers",
        "maximize": "maximize-2",
        "maximize-2": "maximize-2",
        "minimize": "minus",
        "play": "play",
        "pause": "pause",
        "next": "skip-forward",
        "prev": "skip-back",
        "skip-forward": "skip-forward",
        "skip-back": "skip-back",
        "info": "info",
        "bell": "bell",
        "logout": "log-out",
        "moon": "moon",
        "sun": "sun",
        "clock": "clock",
        "coffee": "timer",
        "camera": "camera",
        "drop": "palette",
        "palette": "palette",
        "note": "file-text",
        "document": "file-text",
        "skull": "zap",
        "bolt": "zap",
        "terminal": "terminal",
        "wifi": "wifi",
        "bluetooth": "bluetooth",
        "volume": "volume-2",
        "speaker": "volume-2",
        "volume-2": "volume-2",
        "arrowLeft": "chevron-left",
        "arrowRight": "chevron-right",
        "window": "app-window",
        "app-window": "app-window",
        "grid": "layout-grid",
        "layout-grid": "layout-grid"
    })[root.icon] || ""

    GlassPlate {
        visible: root.serpBtn && (!root.flat || mouse.containsMouse || root.checked)
        radius: root.mosaicBtn ? 6 : root.compact ? 8 : 10
        lit: !root.danger && (root.accent || root.checked) && Qt.colorEqual(root.tint, Theme.accent)
        fill: root.danger && root.mosaicBtn && !Theme.dark ? Qt.darker(Theme.danger, mouse.pressed ? 1.3 : mouse.containsMouse ? 1.15 : 1)
            : root.danger ? Qt.alpha(Theme.danger, mouse.pressed ? 0.85 : mouse.containsMouse ? 0.78 : 0.65)
            : root.accent && root.mosaicBtn && !root.enabled ? Qt.alpha(Theme.text, 0.14)
            : root.accent ? (mouse.pressed ? Qt.darker(root.tint, 1.12) : mouse.containsMouse ? Qt.lighter(root.tint, 1.08) : root.tint)
            : root.checked ? Qt.alpha(root.tint, (mouse.pressed ? 0.30 : mouse.containsMouse ? 0.26 : 0.20) + (root.mosaicBtn ? 0 : 0.14))
            : mouse.pressed ? Qt.alpha(Theme.text, 0.16)
            : mouse.containsMouse ? Qt.alpha(Theme.text, 0.11)
            : root.mosaicBtn ? Theme.mix(Theme.faceAlt, Theme.text, 0.05) : Qt.alpha(Theme.text, Theme.dark ? 0.07 : 0.05)
        rim: root.mosaicBtn ? "transparent"
            : root.danger ? Theme.danger
            : root.accent ? root.tint
            : root.checked ? Qt.alpha(root.tint, 0.65)
            : mouse.containsMouse ? Qt.alpha(root.tint, 0.40)
            : Qt.alpha(Theme.text, 0.12)
        anchors.fill: parent
    }
    // the pixel looks' plate (not made for the others)
    Loader {
        anchors.fill: parent
        active: !root.plated && !root.serpBtn && !root.mephisto && !root.flatChrome && !root.barInk && !root.bare && root.pixelClassic
        sourceComponent: PxBox {
                anchors.fill: parent
                visible: !root.plated && !root.serpBtn && !root.mephisto && !root.flatChrome && !root.barInk && !root.bare && root.pixelClassic && (!root.flat || mouse.containsMouse || root.checked)
                cornerStep: root.cozy ? Theme.u : 0
                sunken: root.cozy ? mouse.pressed : root.down
                flat: root.cozy
                prominent: root.accent || (!root.quietChecked && root.checked) || mouse.containsMouse
                hell: root.hell
                edgeColor: root.hell ? Theme.hellEdge : root.cozy ? (root.cozyLit && Theme.dark ? "#14101e" : (root.cozyLit || mouse.containsMouse ? Theme.mix(Theme.edge, root.tint, 0.55) : Theme.edge)) : root.mephisto && (root.accent || mouse.containsMouse || root.checked) ? Theme.accent : root.relic && (root.accent || mouse.containsMouse || root.checked) ? Theme.relicGold : Theme.edge
                hiColor: root.hell ? Theme.hellHi : root.mephisto ? (root.accent || root.checked ? "#f59e36" : mouse.containsMouse ? "#d45324" : "#5c403c") : root.relic && (root.accent || root.checked) ? (Theme.relicDark ? "#b8842e" : Theme.hi) : root.relic && mouse.containsMouse ? Theme.relicGold : (mouse.containsMouse || root.checked) ? Theme.mix(Theme.hi, root.tint, 0.28) : Theme.hi
                loColor: root.hell ? Theme.hellLo : root.relic && (root.accent || root.checked) ? (Theme.relicDark ? "#3b0912" : Theme.lo) : Theme.lo
                // the light theme: a raised button stands on a one-pixel ink shadow, a pressed one sits on the paper
                shadow: Theme.zine && !root.hell && !root.flat && !root.compact && !root.down
                shadowSize: Theme.u
                color: root.down && root.downColor.a > 0 && !root.hell && !root.accent && !root.danger ? root.downColor : root.cozy ? (root.danger && mouse.containsMouse ? Theme.danger : root.cozyLit ? root.tint : root.cozyFramedActive ? Theme.mix(Theme.faceAlt, root.tint, 0.18) : mouse.containsMouse ? Theme.mix(Theme.faceAlt, root.tint, 0.22) : Theme.mix(Theme.faceAlt, Theme.hi, 0.22)) : root.hell ? (root.accent ? (mouse.containsMouse ? Qt.lighter(Theme.hellBlood, 1.15) : Theme.hellBlood) : root.checked ? Theme.mix(Theme.hellFace, Theme.hellBlood, 0.45) : mouse.containsMouse ? Theme.mix(Theme.hellFace, Theme.hellEmber, 0.2) : Theme.hellFace) : root.mephisto ? (root.danger && mouse.containsMouse ? Theme.danger : root.accent ? (mouse.containsMouse ? "#752519" : "#5c1d15") : root.checked ? "#3b1713" : mouse.containsMouse ? "#2b1b1c" : "#1e1517") : root.accent ? (root.relic ? Theme.relicCrimson : mouse.containsMouse ? Qt.lighter(root.tint, 1.08) : root.tint) : root.danger && mouse.containsMouse ? Theme.danger : root.relic ? (root.checked ? (Theme.relicDark ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.45) : Theme.mix(Theme.face, Theme.relicCrimson, 0.16)) : mouse.containsMouse ? Theme.mix(Theme.faceAlt, Theme.relicGold, Theme.relicDark ? 0.12 : 0.10) : Theme.face) : root.checked ? Theme.mix(Theme.face, root.tint, Theme.dark ? 0.4 : 0.3) : mouse.containsMouse ? Theme.mix(Theme.face, root.tint, 0.12) : Theme.face
                Behavior on color {
                    ColorAnimation {
                        duration: Motion.ms(110)
                    }
                }
                // Cozy active/checked subtle vertical single-hue sheen (clean, no clashing two-color gradient)
                Rectangle {
                    visible: root.cozyLit && !root.danger
                    anchors {
                        fill: parent
                        margins: 1
                    }
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.mix(root.tint, "#ffffff", 0.14) }
                        GradientStop { position: 1.0; color: Theme.mix(root.tint, "#000000", 0.14) }
                    }
                    Rectangle {
                        visible: Theme.dark && !mouse.pressed
                        height: 2
                        color: Theme.mix(root.tint, "#000000", 0.34)
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                    }
                }
                // Cozy crisp 4-sided inner bevel rim on idle/hover/framed-active buttons (clearly visible on dark slate!)
                Rectangle {
                    visible: root.cozy && !root.cozyLit && !mouse.pressed
                    color: Qt.rgba(0, 0, 0, 0)
                    border.width: 1
                    border.color: root.cozyFramedActive ? Qt.alpha(root.tint, 0.72) : mouse.containsMouse ? Qt.alpha(Theme.mix(Theme.text, root.tint, 0.5), 0.52) : Qt.alpha(Theme.text, 0.22)
                    anchors {
                        fill: parent
                        margins: 1
                    }
                }
                // Cozy crisp 1px inner top highlight
                Rectangle {
                    visible: root.cozy && !mouse.pressed
                    height: 1
                    color: "#ffffff"
                    opacity: root.cozyLit ? 0.45 : (mouse.containsMouse || root.cozyFramedActive ? 0.34 : 0.20)
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        leftMargin: Theme.u
                        rightMargin: Theme.u
                        topMargin: 1
                    }
                }
                // Cozy active/open flat button bottom accent LED pip (matches active cartridge task slot)
                Rectangle {
                    visible: root.cozyFramedActive && !mouse.pressed
                    width: Math.max(Theme.u * 4, Math.min(parent.width - Theme.u * 4, Theme.u * 7))
                    height: 2
                    color: root.tint
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.bottom
                        bottomMargin: 1
                    }
                }
            }
    }

    Loader {
        anchors.fill: parent
        active: root.p5
        sourceComponent: P5Slant {
                visible: root.p5 && (!root.flat || mouse.containsMouse || root.checked)
                anchors.fill: parent
                raised: !root.down && !root.flat
                color: root.danger ? Theme.danger : root.checked ? Theme.p5Black : mouse.containsMouse || root.accent ? Theme.accent : Theme.p5Paper2
            }
    }

    Row {
        id: row
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.leadingContent ? Math.round((width - root.width) / 2) + Theme.u * 5 : (root.cozy || root.plated ? mouse.pressed : root.down) && !root.flatChrome && !root.barInk && !root.mosaicBtn ? Theme.u : 0
        anchors.verticalCenterOffset: root.contentLift > 0 ? -root.contentLift : (root.cozy || root.plated ? mouse.pressed : root.down) && !root.flatChrome && !root.barInk && !root.mosaicBtn ? Theme.u : 0
        spacing: Theme.u * 3

        Loader {
            id: serpGlyph
            readonly property bool wanted: root.serpBtn && !root.mosaicBtn && root.serpIconName !== "" && root.iconSource.toString() === ""
            visible: wanted
            active: wanted
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: MacIcon {
                name: root.serpIconName || "sparkles"
                size: root.compact ? 14 : 16
                color: root.accent ? Theme.selectText : root.danger ? "#ffffff" : root.checked ? root.tint : Theme.text
            }
        }
        Loader {
            id: glyph
            readonly property bool wanted: root.icon !== "" && root.iconSource.toString() === "" && !serpGlyph.wanted
            visible: wanted
            active: wanted
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: PxIcon {
                name: root.icon || "heart"
                pixel: root.iconPixel
                // Mosaic: one size beside words and in the bar's row, and never larger than that
                lineBox: root.mosaicBtn && !root.barInk && (root.barGrid || root.text !== "") && root.iconPixel <= Theme.u ? Theme.u * (root.barGrid ? 9 : 8) : 0
                lineMax: root.mosaicBtn && root.iconPixel <= Theme.u ? Theme.u * 9 : 0
                ink: root.barInk ? (root.checked ? Theme.hellAccent : Theme.hellBarIcon)
                    : root.hell ? Theme.hellText
                    : root.p5 ? (root.checked || root.danger ? Theme.p5Paper : Theme.p5Black)
                    : root.mosaicBtn ? (root.accent && !root.enabled ? Theme.text : root.accent ? Theme.selectText : root.danger ? "#ffffff" : root.checked ? root.tint : Theme.text)
                    : !root.pixelClassic ? (root.accent || root.checked ? Theme.selectText : Theme.text)
                    : root.mephisto && (root.accent || root.checked) ? "#fff2e2"
                    : root.cozyLit ? Theme.selectText
                    : root.accent ? Theme.selectText
                    : Theme.dark ? Theme.text : Theme.edge
                bad: root.barInk ? Theme.hellAccent : Theme.danger
                // the hell bar: the outline only, fills dropped (one weight for every icon)
                palette: root.barInk ? ({
                        "o": "none",
                        "x": "none",
                        "y": "none",
                        "w": "none",
                        "f": "none"
                    }) : ({})
            }
        }
        Image {
            id: customGlyph
            visible: root.iconSource.toString() !== ""
            readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
            width: Math.round(root.iconSourceSize * ps)
            height: width
            source: visible ? root.iconSource : ""
            sourceSize: Qt.size(root.iconSourceSize, root.iconSourceSize)
            smooth: false
            mipmap: false
            anchors.verticalCenter: parent.verticalCenter
        }
        PxText {
            visible: root.text !== ""
            width: root.maxWidth > 0 ? Math.max(0, Math.min(implicitWidth, root.maxWidth - root.pads - (glyph.visible ? glyph.width + row.spacing : serpGlyph.visible ? serpGlyph.width + row.spacing : customGlyph.visible ? customGlyph.width + row.spacing : 0))) : implicitWidth
            elide: Text.ElideRight
            text: root.text
            kind: root.kind
            anchors.verticalCenter: parent.verticalCenter
            color: root.serpBtn ? (root.accent && root.mosaicBtn && !root.enabled ? Theme.text : root.accent ? Theme.selectText : root.danger ? "#ffffff" : Theme.text) : root.barInk ? (root.checked ? Theme.hellAccent : Theme.hellText) : root.hell ? Theme.hellText : root.p5 ? (root.checked || root.danger ? Theme.p5Paper : Theme.p5Black) : !root.pixelClassic ? (root.danger ? "#ffffff" : root.accent || root.checked ? Theme.selectText : Theme.text) : root.mephisto && (root.accent || root.checked) ? "#fff2e2" : root.plated && root.checked && !root.accent ? "#fff6e0" : root.cozyLit ? Theme.selectText : root.accent ? Theme.selectText : root.danger && mouse.containsMouse ? "#ffffff" : Theme.text
            font.bold: root.checked || root.accent || root.p5
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        visible: root.flatChrome && root.activeFocus
        color: "transparent"
        border.color: root.tint
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        acceptedButtons: Qt.LeftButton | Qt.RightButton | (root.middleButton ? Qt.MiddleButton : 0)
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.RightButton) {
                root.rightClicked();
                return;
            }
            if (e.button === Qt.MiddleButton) {
                root.middleClicked();
                return;
            }
            root.activate(e.modifiers);
        }
    }
}

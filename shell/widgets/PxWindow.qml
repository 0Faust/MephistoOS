import QtQuick
import qs.config

// NGO-style window: bevelled frame, gradient title bar, pixel buttons.
// `hell` (Theme.realm, desktop widgets): the circle's dark frame, a blackletter title, and
// on its edges what the circle did to them (HellEdge: burnt, rimed, rusted…), still — now
// and then one slow thing happens there (HellAmbient).
Item {
    id: root
    Accessible.role: Accessible.Pane
    Accessible.name: title

    property bool hell: false
    property string skin: ""
    readonly property bool relic: Theme.relic && !hell
    readonly property bool mephisto: Theme.mephisto && !hell
    readonly property string settingsSkin: "classic"
    // the window by day: the title a solid plate, a rule of the outline's colour under it
    readonly property bool zine: Theme.zine && !hell
    property bool flamesLive: true         // (kept for plugins: hell's rim is still now, HellAmbient moves it)
    property bool trim: true               // hell's rim (a copy drawn over its twin leaves it to it)
    // a desktop widget in the Relic skin: wider padding and the blackletter title (the frame comes
    // from relicPlate's host, so Settings and the shell's other windows keep their own chrome)
    property bool relicPlate: false
    readonly property bool gilded: root.relic && root.relicPlate

    property string title: ""
    property string icon: "heart"
    property bool closable: true
    property bool minimizable: false
    property bool maximizable: false
    property bool translucent: true
    property bool compact: false
    readonly property bool serpWin: Theme.smooth && !root.hell
    property bool cozy: !root.hell && !root.relic && !root.mephisto && !root.zine && !Theme.smooth && Theme.dark
    property bool popupChrome: false
    property int cornerStep: 0
    property bool decor: true
    property bool titleRow: true           // false: the bar is bare, the host draws its own (the Halo)
    property bool active: true
    property bool shadow: Config.appearance.shadows
    property url relicFrameSource: ""
    property color bodyColor: translucent ? Theme.panel : Theme.face
    property int bodyPadding: Theme.pad
    readonly property int titleHeight: hell ? Theme.hellPx(Theme.fs) + Theme.u * 3 : root.mephisto ? (compact ? Math.max(22, Theme.sizeBody + Theme.u * 4) : Math.max(28, Theme.sizeTitle + Theme.u * 5)) : compact ? Theme.sizeBody + Theme.u * 5 : Theme.sizeTitle + Theme.u * 5
    // the theme's painted chrome (SkinFrame, SkinPlate); a see-through window (a widget's) has none
    readonly property bool plated: Theme.plates !== "" && !root.hell && root.bodyColor.a > 0
    readonly property int edge: plated ? skinFrame.edge : root.cozy || root.serpWin ? 4 : frame.inset + Theme.u
    readonly property int chrome: root.plated ? edge : frame.inset + Theme.u
    property alias titleBar: bar
    property alias titleMouse: titleMouse
    property alias bodyItem: body          // where the content goes (a host may put it there itself)
    default property alias content: body.data

    signal closeClicked
    signal minimizeClicked
    signal maximizeClicked
    signal titlePressed(var mouse)


    PxBox {
        id: frame
        visible: !widgetFrame9Slice.visible && !root.plated && !root.mephisto && !root.serpWin
        anchors.fill: parent
        cornerStep: root.cornerStep
        // the height follows the inset (titles, margins): by the width alone, or it is a loop
        largeRelicFrame: width >= Theme.u * 60
        prominent: root.active && (!root.compact || root.relic)
        outline: true
        hell: root.hell
        color: root.hell && root.bodyColor.a > 0 ? Theme.hellPanel : root.relic ? Theme.desk : root.cozy && root.bodyColor.a > 0 ? Qt.alpha(Theme.face, Math.max(0.92, root.bodyColor.a)) : root.bodyColor
        edgeColor: root.hell ? Theme.hellEdge : Theme.edge
        hiColor: root.hell ? Theme.hellHi : Theme.hi
        loColor: root.hell ? Theme.hellLo : Theme.lo
        shadow: root.shadow
        shadowColor: root.hell ? Qt.alpha(Theme.shadow, Theme.shadowAlpha) : Theme.popShadow
    }
    // Serpantinum Specular Liquid Glass window frame (Notifications, Alt+Tab, AI Hub, Clipboard, etc.)
    Rectangle {
        id: serpFrame
        visible: root.serpWin && root.bodyColor.a > 0
        radius: Theme.mosaic ? Theme.radius : root.compact ? 16 : 20
        color: Theme.mosaic ? root.bodyColor : Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.92)
        border.width: 1
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, root.active ? 0.16 : 0.10)
        anchors.fill: parent
        Rectangle {
            visible: !Theme.mosaic
            height: 1
            radius: 1
            color: Qt.rgba(1, 1, 1, root.active ? 0.15 : 0.08)
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: serpFrame.radius
                rightMargin: serpFrame.radius
                topMargin: 1
            }
        }
    }
    // Cozy stepped-corner Classic desktop widgets & popups: fallback inner rim when 9-slice is off
    PxBox {
        visible: root.cozy && !root.plated && root.cornerStep > 0 && frame.visible && root.width > Theme.u * 12
        cornerStep: Math.max(Theme.u, root.cornerStep - Math.max(1, Theme.u / 2))
        outline: true
        flat: true
        color: Qt.rgba(0, 0, 0, 0)
        edgeColor: Qt.alpha(Theme.hi, root.active ? 0.36 : 0.18)
        anchors {
            fill: parent
            margins: Theme.u
        }
    }
    SkinFrame {
        id: skinFrame
        visible: root.plated && !widgetFrame9Slice.visible
        anchors.fill: parent
        active: root.active
        plate: root.compact && !root.titleRow ? "menu" : "window"
        ground: root.relic ? Theme.desk : root.bodyColor
    }
    // Relic / Sanctum 2.0: optional custom 9-slice frame when explicitly provided
    BorderImage {
        id: widgetFrame9Slice
        visible: root.relic && root.compact && root.relicFrameSource.toString() !== ""
        anchors.fill: parent
        source: visible ? root.relicFrameSource : ""
        border { left: Math.round(Theme.u * 16); right: Math.round(Theme.u * 16); top: Math.round(Theme.u * 16); bottom: Math.round(Theme.u * 16) }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        asynchronous: true
    }

    Rectangle {
        id: bar
        x: root.plated && !widgetFrame9Slice.visible ? root.edge : (root.cozy || root.serpWin) ? 4 : frame.inset + Theme.u * (root.gilded ? 4 : 1) + (widgetFrame9Slice.visible ? Theme.u * (root.gilded ? 4 : 3) : 0)
        y: root.plated && !widgetFrame9Slice.visible ? root.edge : (root.cozy || root.serpWin) ? 4 : frame.inset + Theme.u * (root.gilded ? 4 : 1) + (widgetFrame9Slice.visible ? Theme.u * (root.gilded ? 3 : 2) : 0)
        width: root.width - 2 * x
        height: root.titleHeight
        readonly property bool painted: root.plated && root.titleRow && !widgetFrame9Slice.visible
        color: (widgetFrame9Slice.visible || root.serpWin || root.plated) ? Qt.rgba(0, 0, 0, 0) : root.hell ? (root.active ? Theme.mix(Theme.hellFaceAlt, Theme.hellRim, 0.25) : Theme.hellFace) : root.mephisto ? (root.active ? "#25191b" : "#1c1416") : root.relic ? (root.active ? (Theme.relicDark ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.22) : Theme.title1) : Theme.face) : root.cozy ? Theme.mix(Theme.faceAlt, Theme.accent, root.active ? 0.20 : 0.07) : root.active ? (root.zine ? Theme.title1 : Theme.menuHeader) : Theme.faceAlt
        // the title strip: walnut, velvet or iron, its rule at the foot
        SkinPlate {
            visible: bar.painted
            anchors.fill: parent
            plate: root.active ? "title" : "titleOff"
        }
        // Dedicated gradient backdrops (avoids Qt6 Rectangle.gradient: null stale-gradient bug when switching skins)
        Rectangle {
            visible: !bar.painted && root.relic && root.active && !widgetFrame9Slice.visible && Theme.relicDark
            anchors.fill: parent
            gradient: relicGrad
        }
        Rectangle {
            visible: root.relic && root.active && !widgetFrame9Slice.visible && !Theme.relicDark
            anchors.fill: parent
            gradient: relicLightGrad
        }
        Rectangle {
            visible: !bar.painted && !root.relic && !root.mephisto && !root.hell && !root.zine && !root.cozy && !root.serpWin && root.active && !widgetFrame9Slice.visible
            anchors.fill: parent
            gradient: classicGrad
        }
        Rectangle {
            visible: root.serpWin && root.titleRow
            height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: 14
                rightMargin: 14
            }
        }
        // Classic 16-bit ordered Bayer 2x2 dithered titlebar (seamless 0% -> 100% dark fade, zero seams)
        Image {
            id: classicTitleDither
            visible: !bar.painted && root.cozy && root.titleRow && !widgetFrame9Slice.visible
            x: Math.max(0, Math.round(parent.width * 0.35))
            width: Math.min(128, Math.max(0, parent.width - x))
            source: visible ? Qt.resolvedUrl("../assets/classic/titlebar_dither.png") : ""
            sourceSize: Qt.size(64, 16)
            fillMode: Image.TileVertically
            smooth: false
            mipmap: false
            anchors {
                top: parent.top
                bottom: parent.bottom
            }
        }
        Rectangle {
            visible: !bar.painted && root.cozy && root.titleRow && !widgetFrame9Slice.visible
            x: classicTitleDither.x + classicTitleDither.width
            width: Math.max(0, parent.width - x)
            color: Qt.rgba(4 / 255, 3 / 255, 10 / 255, 72 / 255)
            anchors {
                top: parent.top
                bottom: parent.bottom
            }
        }
        // Classic 16-bit left accent pip on active cozy titlebars
        Rectangle {
            visible: !bar.painted && root.cozy && root.titleRow && !widgetFrame9Slice.visible
            width: Math.max(2, Theme.u)
            color: root.active ? Theme.accent : Qt.alpha(Theme.textDim, 0.35)
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
        }
        // Crisp 1u top accent highlight on active Classic windows (wallpaper-adaptive)
        Rectangle {
            visible: !bar.painted && !root.relic && !root.mephisto && !root.hell && !root.zine && !root.serpWin && root.active && root.titleRow && !widgetFrame9Slice.visible
            height: Math.max(1, Theme.u / 2)
            color: root.cozy ? Theme.mix(Theme.hi, Theme.accent, 0.45) : Theme.accent
            opacity: root.cozy ? 0.9 : 0.85
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
        }
        // Cozy widget titlebar recessed bottom seam
        Rectangle {
            visible: !bar.painted && root.cozy && root.titleRow && !widgetFrame9Slice.visible
            height: Math.max(1, Theme.u / 2)
            color: Theme.edge
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
        }
        // Forged iron top highlight & bottom seam on Mephisto title plate
        Rectangle {
            visible: !bar.painted && root.mephisto && root.titleRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: root.active ? "#5c403c" : "#3a2928"
        }
        Rectangle {
            visible: !bar.painted && root.mephisto && root.titleRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: root.active ? Qt.alpha(Theme.accent, 0.65) : "#090607"
        }
        Gradient {
            id: classicGrad
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.classicTitle1 }
            GradientStop { position: 1; color: Theme.classicTitle2 }
        }
        Gradient {
            id: relicGrad
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#420c18" }
            GradientStop { position: 1; color: "#1c090e" }
        }
        Gradient {
            id: relicLightGrad
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#d5cbb8" }
            GradientStop { position: 1; color: "#e4ddd0" }
        }

        MouseArea {
            id: titleMouse
            anchors.fill: parent
            onPressed: m => root.titlePressed(m)
            onDoubleClicked: if (root.maximizable)
                root.maximizeClicked()
        }

        Row {
            visible: root.titleRow
            anchors.left: parent.left
            anchors.leftMargin: root.serpWin ? 14 : Theme.u * 3
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.serpWin ? 8 : Theme.u * 3

            MacIcon {
                visible: root.serpWin && !Theme.mosaic
                name: root.icon === "gear" ? "settings" : root.icon
                size: root.compact ? 14 : 16
                color: Theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }
            PxIcon {
                visible: (!root.cozy && !root.serpWin) || root.plated || Theme.mosaic
                name: root.icon
                pixel: root.compact && !root.plated ? Math.max(1, Theme.u - 1) : Theme.u
                exactPixel: root.plated && root.compact ? Theme.u * 0.85 : 0
                lineBox: Theme.u * (root.compact ? 7 : 8)
                anchors.verticalCenter: parent.verticalCenter
                ink: Theme.mosaic ? Theme.accent : root.hell ? Theme.hellEdge : root.relic ? (Theme.relicDark ? "#090407" : Theme.edge) : Theme.edge
                fill: root.hell ? Theme.hellTextDim : root.relic ? Theme.relicGold : "#ffffff"
                light: root.hell ? Theme.hellText : root.relic ? (Theme.relicDark ? "#faecc8" : Theme.hi) : Theme.accent3
                fill2: root.hell ? Theme.hellRim : root.relic ? Theme.relicCrimson : "#ffffff"
                body: root.hell ? Theme.hellFace : root.relic ? Theme.faceAlt : "#ffffff"
                bad: root.hell ? Theme.hellAccent : Theme.danger
            }
            PxText {
                text: root.title
                kind: root.compact ? "body" : "title"
                readonly property bool relicTitle: root.gilded && Theme.hellCovers(root.title)
                readonly property bool gothic: (root.hell || relicTitle) && Theme.latin(root.title)
                font.family: gothic ? Theme.fontHell : root.compact ? Theme.fontBody : Theme.fontTitle
                font.pixelSize: gothic ? Theme.hellPx(Theme.fs) : root.compact ? Theme.sizeBody : Theme.sizeTitle
                antialiasing: relicTitle ? false : !(fractional && !script)
                renderType: relicTitle ? Text.NativeRendering : script || zoomed ? Text.QtRendering : Text.NativeRendering
                color: root.hell ? Theme.hellText : bar.painted ? (root.active ? "#fff0d2" : Theme.textDim) : root.gilded ? Theme.relicInk : root.zine && root.active ? Theme.titleText : Theme.text
                style: bar.painted ? Text.Raised : root.gilded && Theme.relicDark ? Text.Outline : Text.Normal
                styleColor: bar.painted ? "#c0100810" : root.gilded && Theme.relicDark ? "#090407" : Qt.alpha(Theme.edge, 0.45)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, bar.width - buttons.width - Theme.u * 30)
                elide: Text.ElideRight
            }
        }

        Row {
            id: buttons
            anchors.right: parent.right
            anchors.rightMargin: root.serpWin ? 12 : Theme.u * 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.serpWin ? 6 : Theme.u * 2

            Row {
                visible: root.decor && !root.compact && !root.plated && !root.mephisto && !root.serpWin
                spacing: Theme.u
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: Theme.u * 3
                PxIcon {
                    name: "sparkle"
                    fill: root.relic ? Theme.relicGold : "#ffffff"
                    light: root.relic ? "#faecc8" : Theme.accent3
                    ink: root.relic ? "#090407" : Theme.edge
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // the theme's painted keys
            Row {
                visible: root.plated && root.titleRow
                spacing: 2 * Theme.plateScale
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: root.plated ? ["min", "max", "close"] : []
                    SkinPlate {
                        id: key
                        required property string modelData
                        visible: modelData === "min" ? root.minimizable : modelData === "max" ? root.maximizable : root.closable
                        plate: modelData + (keyMouse.containsMouse ? "Hover" : "")
                        width: naturalWidth - (root.compact ? 4 * Theme.plateScale : 0)
                        height: width
                        opacity: keyMouse.pressed ? 0.75 : 1
                        MouseArea {
                            id: keyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: key.modelData === "close" ? root.closeClicked() : key.modelData === "min" ? root.minimizeClicked() : root.maximizeClicked()
                        }
                    }
                }
            }

            // Cozy classic 16-bit titlebar buttons: show only buttons that are actually enabled
            Row {
                visible: root.cozy && !root.plated && root.titleRow
                spacing: Math.max(2, Theme.u)
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: root.popupChrome ? (root.closable ? ["close"] : []) : ["min", "max", "close"]
                    Item {
                        id: pip
                        required property string modelData
                        readonly property bool isMin: modelData === "min" && root.minimizable
                        readonly property bool isMax: modelData === "max" && root.maximizable
                        readonly property bool isClose: modelData === "close" && root.closable
                        readonly property bool activeBtn: isMin || isMax || isClose
                        visible: activeBtn
                        width: 16
                        height: 16
                        Rectangle {
                            visible: !(pip.isClose && pipMouse.containsMouse)
                            color: pip.isClose ? Theme.mix(Theme.faceAlt, Theme.danger, 0.26) : (pipMouse.containsMouse ? Theme.mix(Theme.faceAlt, Theme.accent, 0.28) : Theme.faceAlt)
                            anchors {
                                fill: parent
                                margins: 1
                            }
                        }
                        Image {
                            anchors.fill: parent
                            source: Qt.resolvedUrl("../assets/classic/btn_" + (pip.isClose && pipMouse.containsMouse ? "close_hover" : pip.modelData) + ".png")
                            sourceSize: Qt.size(16, 16)
                            smooth: false
                            mipmap: false
                        }
                        MouseArea {
                            id: pipMouse
                            enabled: pip.activeBtn
                            anchors.fill: parent
                            hoverEnabled: pip.activeBtn
                            cursorShape: pip.activeBtn ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (pip.isClose)
                                    root.closeClicked();
                                else if (pip.isMax)
                                    root.maximizeClicked();
                                else if (pip.isMin)
                                    root.minimizeClicked();
                            }
                        }
                    }
                }
            }

            // Serpantinum Liquid Glass circular window controls
            Row {
                visible: root.serpWin && root.titleRow
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: root.serpWin ? 3 : 0
                    Item {
                        id: sb
                        required property int index
                        readonly property string btnId: index === 0 ? "min" : index === 1 ? "max" : "close"
                        readonly property string btnIcon: index === 0 ? "minus" : index === 1 ? "maximize" : "x"
                        readonly property bool btnShow: index === 0 ? root.minimizable : index === 1 ? root.maximizable : root.closable
                        visible: btnShow
                        width: root.compact ? 20 : 24
                        height: width
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.mosaic ? 6 : width / 2
                            color: Theme.mosaic && !sbMouse.containsMouse ? "transparent" : sbMouse.containsMouse
                                ? (sb.btnId === "close" ? Qt.alpha(Theme.danger, 0.85) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14))
                                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06)
                            border {
                                width: Theme.mosaic ? 0 : 1
                                color: sbMouse.containsMouse && sb.btnId === "close"
                                    ? Qt.alpha(Theme.danger, 0.95)
                                    : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, sbMouse.containsMouse ? 0.22 : 0.10)
                            }
                        }
                        MacIcon {
                            anchors.centerIn: parent
                            name: sb.btnIcon
                            size: root.compact ? 11 : 13
                            color: sbMouse.containsMouse && sb.btnId === "close" ? "#ffffff" : Theme.text
                        }
                        MouseArea {
                            id: sbMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (sb.btnId === "close")
                                    root.closeClicked();
                                else if (sb.btnId === "min")
                                    root.minimizeClicked();
                                else
                                    root.maximizeClicked();
                            }
                        }
                    }
                }
            }

            Repeater {
                model: (root.cozy || root.serpWin || root.plated) ? [] : [
                    {
                        id: "min",
                        icon: "minimize",
                        show: root.minimizable
                    },
                    {
                        id: "max",
                        icon: "maximize",
                        show: root.maximizable
                    },
                    {
                        id: "close",
                        icon: "close",
                        show: root.closable
                    }
                ]
                delegate: Item {
                    id: tb
                    required property var modelData
                    visible: modelData.show
                    width: root.mephisto ? (root.compact ? 18 : 24) : (root.titleHeight - Theme.u * 4)
                    height: width
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

                    PxBox {
                        visible: !root.mephisto
                        anchors.fill: parent
                        sunken: tbMouse.pressed
                        hell: root.hell
                        edgeColor: root.hell ? Theme.hellEdge : root.relic && (tb.modelData.id === "close" || tbMouse.containsMouse) ? Theme.relicGold : Theme.edge
                        color: root.relic && tb.modelData.id === "close" ? (tbMouse.containsMouse ? Qt.lighter(Theme.relicCrimson, 1.15) : Theme.relicCrimson) : tbMouse.containsMouse && tb.modelData.id === "close" ? (root.hell ? Theme.hellBlood : Theme.danger) : root.hell ? Theme.hellFace : Theme.face
                    }
                    PxIcon {
                        visible: !root.mephisto
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: tbMouse.pressed ? Theme.u : 0
                        name: tb.modelData.icon
                        pixel: Math.max(1, Math.floor(Theme.u * (root.compact ? 0.5 : 1)))
                        ink: (root.relic && tb.modelData.id === "close") || (tbMouse.containsMouse && tb.modelData.id === "close") ? "#ffffff" : root.hell ? Theme.hellText : (Theme.dark ? Theme.text : Theme.edge)
                    }
                    Image {
                        visible: root.mephisto
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: tbMouse.pressed ? 1 : 0
                        anchors.verticalCenterOffset: tbMouse.pressed ? 1 : 0
                        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
                        readonly property int baseSz: root.compact ? 18 : 24
                        width: Theme.snapPx(baseSz * ps, Screen.devicePixelRatio)
                        height: Theme.snapPx(baseSz * ps, Screen.devicePixelRatio)
                        source: visible ? Qt.resolvedUrl("../assets/mephisto/" + (tb.modelData.id === "close" ? "btn_close.png" : tb.modelData.id === "max" ? "btn_max.png" : "btn_min.png")) : ""
                        sourceSize: Qt.size(24, 24)
                        smooth: false
                        mipmap: false
                        fillMode: Image.PreserveAspectFit
                    }
                    MouseArea {
                        id: tbMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (tb.modelData.id === "close")
                                root.closeClicked();
                            else if (tb.modelData.id === "min")
                                root.minimizeClicked();
                            else
                                root.maximizeClicked();
                        }
                    }
                }
            }
        }
    }

    // Classic (non-cozy): delicate 1u hairline separating title bar from body
    Rectangle {
        visible: !root.plated && !root.relic && !root.mephisto && !root.hell && !root.zine && !root.cozy && !root.serpWin && root.titleRow && root.width >= Theme.u * 40
        x: bar.x
        y: bar.y + bar.height
        width: bar.width
        height: Theme.u
        color: root.active ? Qt.alpha(Theme.accent, 0.40) : Qt.alpha(Theme.text, 0.08)
    }

    // Clean single gilded hairline below the title
    Rectangle {
        visible: root.relic && !root.plated && root.titleRow && root.width >= Theme.u * 48
        x: bar.x
        y: bar.y + bar.height
        width: bar.width
        height: Theme.u
        color: Theme.relicGold
    }

    Rectangle {
        visible: root.zine
        x: frame.inset
        y: bar.y + bar.height + Theme.u
        width: root.width - 2 * x
        height: Theme.u
        color: Theme.edge
    }

    // Relic: subtle gothic damask texture inside compact widget windows
    Image {
        visible: root.relic && !root.plated && root.compact && root.width >= Theme.u * 40 && root.height >= Theme.u * 30
        x: frame.inset + Theme.u
        y: bar.y + bar.height
        width: Math.max(0, root.width - (frame.inset + Theme.u) * 2)
        height: Math.max(0, root.height - y - frame.inset - Theme.u)
        source: visible ? Qt.resolvedUrl("../assets/relic/sanctum_damask_64x64.png") : ""
        sourceSize: Qt.size(64, 64)
        fillMode: Image.Tile
        opacity: Theme.relicDark ? 0.38 : 0.08
        smooth: false
        asynchronous: true
    }

    Item {
        id: body
        anchors {
            top: bar.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: root.bodyPadding + (widgetFrame9Slice.visible ? Theme.u * 2 : 0)
            leftMargin: (root.plated && !widgetFrame9Slice.visible ? root.edge : root.cozy ? 4 : frame.inset) + root.bodyPadding + (widgetFrame9Slice.visible ? Theme.u * 4 : 0)
            rightMargin: (root.plated && !widgetFrame9Slice.visible ? root.edge : root.cozy ? 4 : frame.inset) + root.bodyPadding + (widgetFrame9Slice.visible ? Theme.u * 4 : 0)
            bottomMargin: (root.plated && !widgetFrame9Slice.visible ? root.edge : root.cozy ? 4 : frame.inset) + root.bodyPadding + (widgetFrame9Slice.visible ? Theme.u * 5 : 0)
        }
    }

    // ---- hell's rim: over the frame and the title, no input ----
    HellEdge {
        visible: root.hell && root.trim
        anchors.fill: parent
        z: 3
        seed: (root.title.length * 7 + root.title.charCodeAt(0)) || 1
    }
}

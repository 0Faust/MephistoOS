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
    // the settings skins (Config.settingsUi.skin): "" / classic, windose (a candy NGO window:
    // pink rim, ink outline, white buttons) or stream (a broadcast panel with a LIVE pill)
    property string skin: Config.settingsUi.skin === "windose" ? "windose" : ""
    readonly property bool windose: skin === "windose" && !hell
    readonly property bool streamSkin: skin === "stream" && !hell
    readonly property bool relic: Theme.relic && !hell && !windose && !streamSkin
    readonly property string settingsSkin: windose ? "windose" : streamSkin ? "stream" : "classic"
    // the window by day: the title a solid plate, a rule of the outline's colour under it
    readonly property bool zine: Theme.zine && !hell && !windose && !streamSkin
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
    property int cornerStep: 0
    property bool decor: true
    property bool titleRow: true           // false: the bar is bare, the host draws its own (the Halo)
    property bool active: true
    property bool shadow: Config.appearance.shadows
    property url relicFrameSource: ""
    property color bodyColor: translucent ? Theme.panel : Theme.face
    property int bodyPadding: Theme.pad
    readonly property int titleHeight: hell ? Theme.hellPx(Theme.fs) + Theme.u * 3 : compact ? Theme.sizeBody + Theme.u * 5 : Theme.sizeTitle + Theme.u * 5
    readonly property int chrome: frame.inset + Theme.u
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
        visible: !widgetFrame9Slice.visible
        anchors.fill: parent
        cornerStep: root.cornerStep
        prominent: root.active && (!root.compact || root.relic)
        outline: true
        hell: root.hell
        color: root.windose ? Theme.windosePaper : root.streamSkin ? Theme.streamBg : root.hell && root.bodyColor.a > 0 ? Theme.hellPanel : root.relic ? Theme.desk : root.bodyColor
        edgeColor: root.windose ? Theme.windoseLine : root.hell ? Theme.hellEdge : Theme.edge
        hiColor: root.windose ? Theme.mix(Theme.windosePaper, Theme.text, 0.15) : root.hell ? Theme.hellHi : Theme.hi
        loColor: root.windose ? Theme.windoseLine : root.hell ? Theme.hellLo : Theme.lo
        shadow: root.shadow
        shadowColor: root.hell ? Qt.alpha(Theme.shadow, Theme.shadowAlpha) : Theme.popShadow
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
        x: frame.inset + Theme.u * (root.gilded ? 4 : 1) + (widgetFrame9Slice.visible ? Theme.u * (root.gilded ? 4 : 3) : 0)
        y: frame.inset + Theme.u * (root.gilded ? 4 : 1) + (widgetFrame9Slice.visible ? Theme.u * (root.gilded ? 3 : 2) : 0)
        width: root.width - 2 * x
        height: root.titleHeight
        color: widgetFrame9Slice.visible ? "transparent" : root.windose ? Theme.windoseRose : root.streamSkin ? Theme.streamPanel : root.hell ? (root.active ? Theme.mix(Theme.hellFaceAlt, Theme.hellRim, 0.25) : Theme.hellFace) : root.relic ? (root.active ? (Theme.relicDark ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.22) : Theme.title1) : Theme.face) : root.active ? (root.zine ? Theme.title1 : Theme.menuHeader) : Theme.faceAlt
        // Windose: the candy gradient; Relic: crimson-to-obsidian (dark) or calm vellum-stone (light)
        gradient: root.windose ? candy : (root.relic && root.active && !widgetFrame9Slice.visible) ? (Theme.relicDark ? relicGrad : relicLightGrad) : null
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
        Gradient {
            id: candy
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: Theme.windoseRose
            }
            GradientStop {
                position: 1
                color: Theme.windoseLavender
            }
        }

        MouseArea {
            id: titleMouse
            anchors.fill: parent
            onPressed: m => root.titlePressed(m)
        }

        Row {
            visible: root.titleRow
            anchors.left: parent.left
            anchors.leftMargin: Theme.u * 3
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.u * 3

            PxIcon {
                name: root.icon
                anchors.verticalCenter: parent.verticalCenter
                ink: root.hell ? Theme.hellEdge : root.windose ? Theme.windoseInk : root.relic ? (Theme.relicDark ? "#090407" : Theme.edge) : Theme.edge
                fill: root.hell ? Theme.hellTextDim : root.windose ? Theme.windoseSticker : root.relic ? Theme.relicGold : "#ffffff"
                light: root.hell ? Theme.hellText : root.windose ? Theme.windoseLavender : root.relic ? (Theme.relicDark ? "#faecc8" : Theme.hi) : Theme.accent3
                fill2: root.hell ? Theme.hellRim : root.windose ? Theme.windoseRose : root.relic ? Theme.relicCrimson : "#ffffff"
                body: root.hell ? Theme.hellFace : root.windose ? Theme.windoseSticker : root.relic ? Theme.faceAlt : "#ffffff"
                bad: root.hell ? Theme.hellAccent : Theme.danger
            }
            // stream: the red LIVE pill before the title
            Rectangle {
                visible: root.streamSkin
                anchors.verticalCenter: parent.verticalCenter
                width: liveLabel.implicitWidth + Theme.u * 6
                height: liveLabel.implicitHeight + Theme.u
                radius: height / 2
                color: Theme.streamLive
                PxText {
                    id: liveLabel
                    anchors.centerIn: parent
                    text: "● LIVE"
                    kind: "tiny"
                    font.bold: true
                    color: Theme.selectText
                }
            }
            PxText {
                text: root.title
                kind: root.compact ? "body" : "title"
                readonly property bool relicTitle: root.gilded && Theme.hellCovers(root.title)
                readonly property bool gothic: (root.hell || relicTitle) && Theme.latin(root.title)
                font.family: gothic ? Theme.fontHell : root.compact ? Theme.fontBody : Theme.fontTitle
                font.pixelSize: gothic ? Theme.hellPx(Theme.fs) : root.compact ? Theme.sizeBody : Theme.sizeTitle
                font.bold: root.windose
                antialiasing: relicTitle ? false : !(fractional && !script && !mac)
                renderType: relicTitle ? Text.NativeRendering : script || mac || zoomed ? Text.QtRendering : Text.NativeRendering
                color: root.windose ? Theme.text : root.streamSkin ? Theme.streamText : root.hell ? Theme.hellText : root.gilded ? Theme.relicInk : root.zine && root.active ? Theme.titleText : Theme.text
                style: root.gilded && Theme.relicDark ? Text.Outline : Text.Normal
                styleColor: root.gilded && Theme.relicDark ? "#090407" : Qt.alpha(Theme.edge, 0.45)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, bar.width - buttons.width - Theme.u * 30)
                elide: Text.ElideRight
            }
        }

        Row {
            id: buttons
            anchors.right: parent.right
            anchors.rightMargin: Theme.u * 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.u * 2

            Row {
                visible: root.decor && !root.compact
                spacing: Theme.u
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: Theme.u * 3
                PxIcon {
                    name: "heartSmall"
                    fill: root.relic ? Theme.relicCrimson : "#ffffff"
                    ink: root.relic ? "#090407" : Qt.alpha(Theme.edge, 0.7)
                    anchors.verticalCenter: parent.verticalCenter
                }
                PxIcon {
                    name: "sparkle"
                    fill: root.relic ? Theme.relicGold : "#ffffff"
                    light: root.relic ? "#faecc8" : Theme.accent3
                    ink: root.relic ? "#090407" : Theme.edge
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Repeater {
                model: [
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
                    width: root.titleHeight - Theme.u * 4
                    height: width
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

                    PxBox {
                        anchors.fill: parent
                        sunken: tbMouse.pressed
                        hell: root.hell
                        edgeColor: root.windose ? Theme.windoseLine : root.hell ? Theme.hellEdge : root.relic && (tb.modelData.id === "close" || tbMouse.containsMouse) ? Theme.relicGold : Theme.edge
                        color: root.relic && tb.modelData.id === "close" ? (tbMouse.containsMouse ? Qt.lighter(Theme.relicCrimson, 1.15) : Theme.relicCrimson) : tbMouse.containsMouse && tb.modelData.id === "close" ? (root.hell ? Theme.hellBlood : Theme.danger) : root.windose ? Theme.windoseSticker : root.streamSkin ? Theme.streamBg : root.hell ? Theme.hellFace : Theme.face
                    }
                    PxIcon {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: tbMouse.pressed ? Theme.u : 0
                        name: tb.modelData.icon
                        pixel: Math.max(1, Math.floor(Theme.u * (root.compact ? 0.5 : 1)))
                        ink: (root.relic && tb.modelData.id === "close") || (tbMouse.containsMouse && tb.modelData.id === "close") ? "#ffffff" : root.windose ? Theme.windoseInk : root.streamSkin ? Theme.streamText : root.hell ? Theme.hellText : (Theme.dark ? Theme.text : Theme.edge)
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

    // Clean single gilded hairline below the title
    Rectangle {
        visible: root.relic && root.titleRow && root.width >= Theme.u * 48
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
        visible: root.relic && root.compact && root.width >= Theme.u * 40 && root.height >= Theme.u * 30
        x: frame.inset + Theme.u
        y: bar.y + bar.height
        width: Math.max(0, root.width - (frame.inset + Theme.u) * 2)
        height: Math.max(0, root.height - y - frame.inset - Theme.u)
        source: visible ? Qt.resolvedUrl("../assets/relic/sanctum_damask_64x64.png") : ""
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
            leftMargin: frame.inset + root.bodyPadding + (widgetFrame9Slice.visible ? Theme.u * 4 : 0)
            rightMargin: frame.inset + root.bodyPadding + (widgetFrame9Slice.visible ? Theme.u * 4 : 0)
            bottomMargin: frame.inset + root.bodyPadding + (widgetFrame9Slice.visible ? Theme.u * 5 : 0)
        }
    }

    WindoseDecor {
        visible: root.windose && !root.compact && root.width >= Theme.u * 180 && root.height >= Theme.u * 110
        x: bar.x + Theme.u
        y: bar.y + bar.height + Theme.u
        width: bar.width - Theme.u * 2
        height: root.height - y - frame.inset - Theme.u
        z: 2
    }

    // ---- hell's rim: over the frame and the title, no input ----
    HellEdge {
        visible: root.hell && root.trim
        anchors.fill: parent
        z: 3
        seed: (root.title.length * 7 + root.title.charCodeAt(0)) || 1
    }
}

import QtQuick
import qs.config
import qs.services
import "../config/Glass.js" as Glass
import "../config/Mosaic.js" as Mosaic

// A card to pick the settings skin (Config.settingsUi.skin): a tiny drawing of the
// window in that skin and its name. In the first-run wizard, on the settings home (until
// one is picked) and in Appearance.
Item {
    id: root

    property string skin: "classic"
    readonly property bool checked: (Config.settingsUi.skin || "classic") === skin
    signal picked
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: (names[skin] || [skin])[0]
    Accessible.checked: checked
    Accessible.onPressAction: if (enabled)
        picked()
    Keys.onSpacePressed: picked()
    Keys.onReturnPressed: picked()
    Keys.onEnterPressed: picked()

    readonly property var names: ({
            "classic": [I18n.t("Классика MephistoOS", "MephistoOS Classic"), I18n.t("32-bit Hi-Bit студия и живая комната", "32-bit Hi-Bit studio & adaptive room")],
            "relic": [I18n.t("Реликвия", "Relic · Cathedral"), I18n.t("кармин, позолота и готический собор", "crimson, antique gold & gothic cathedral")],
            "mephisto": [I18n.t("Мефисто", "Mephisto · Obsidian"), I18n.t("обсидиан, ковка, лава и санктум", "obsidian, forged iron, lava & sanctum")],
            "serp": [I18n.t("Serpantinum", "Serpantinum · Glass"), I18n.t("цветное стекло, острова и мягкий свет", "coloured glass, islands and soft light")],
            "mosaic": [I18n.t("Мозаика", "Mosaic"), I18n.t("плитки, тонкие линии и цвет обоев", "tiles, thin lines & the wallpaper's colour")]
        })
    implicitWidth: Theme.u * 92
    implicitHeight: pic.height + caption.implicitHeight + hint.implicitHeight + Theme.u * 12

    PxBox {
        visible: !Theme.smooth
        anchors.fill: parent
        prominent: root.checked || mouse.containsMouse
        color: root.checked ? Theme.mix(Theme.face, Theme.accent, 0.25) : mouse.containsMouse ? Theme.mix(Theme.face, Theme.accent, 0.1) : Theme.face
        edgeColor: Theme.edge
        hiColor: Theme.hi
        loColor: Theme.lo
        sunken: root.checked
    }
    Rectangle {
        visible: Theme.smooth
        anchors.fill: parent
        radius: 14
        color: root.checked
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            : mouse.containsMouse
                ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.03)
        border {
            width: root.checked ? 1.5 : 1
            color: root.checked
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.72)
                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, mouse.containsMouse ? 0.20 : 0.10)
        }
        Rectangle {
            height: 1
            radius: 1
            color: Qt.rgba(1, 1, 1, root.checked ? 0.22 : 0.10)
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: 12
                rightMargin: 12
                topMargin: 1
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: root.activeFocus
        radius: Theme.smooth ? 14 : 0
        color: "transparent"
        border {
            width: 2
            color: Theme.accent
        }
    }

    // the little window
    Item {
        id: pic
        x: Theme.u * 4
        y: Theme.u * 4
        width: parent.width - Theme.u * 8
        height: Math.round(width * 0.62)
        clip: true
        // serp: the islands, a window and the dock, in its own glass
        Rectangle {
            id: serpPic
            visible: root.skin === "serp"
            anchors.fill: parent
            radius: 8
            readonly property var pal: visible ? Glass.palette(Theme.hex(Qt.color(Theme.schemeFlavor.accent)), true) : null
            color: pal ? pal.desk : "transparent"
            Repeater {
                // x, y, width, height (parts of the card), lit, colour
                model: serpPic.pal ? [[0.04, 0.07, 0.36, 0.13, false], [0.72, 0.07, 0.24, 0.13, false], [0.2, 0.28, 0.6, 0.42, false], [0.32, 0.8, 0.36, 0.15, false], [0.06, 0.105, 0.1, 0.06, true], [0.25, 0.37, 0.28, 0.1, true], [0.25, 0.54, 0.5, 0.06, false]] : []
                GlassPlate {
                    required property var modelData
                    x: modelData[0] * serpPic.width
                    y: modelData[1] * serpPic.height
                    width: modelData[2] * serpPic.width
                    height: modelData[3] * serpPic.height
                    radius: Math.min(8, height / 2)
                    lit: modelData[4]
                    aurora: 1
                    toneA: serpPic.pal.accent
                    toneB: serpPic.pal.accent2
                    fill: modelData[4] ? serpPic.pal.accent : serpPic.pal.faceAlt
                    rim: Qt.alpha(serpPic.pal.text, 0.16)
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: serpPic.height * 0.875 - height / 2
                spacing: 4
                Repeater {
                    model: serpPic.pal ? [serpPic.pal.accent, serpPic.pal.accent2, serpPic.pal.accent3, serpPic.pal.accent4] : []
                    Rectangle {
                        required property color modelData
                        width: serpPic.height * 0.085
                        height: width
                        radius: 3
                        color: modelData
                    }
                }
            }
        }
        // mosaic: the bar, the Start's tiles and a window, in the theme's own colours
        Rectangle {
            id: mosaicPic
            visible: root.skin === "mosaic"
            anchors.fill: parent
            radius: 8
            readonly property var pal: visible ? Mosaic.palette(String(Theme.schemeFlavor.accent), true) : null
            readonly property real cell: height * 0.17
            color: pal ? pal.sunken : "transparent"
            Repeater {
                // column, row, columns, rows, role
                model: mosaicPic.pal ? [[0, 0, 2, 2, "accent"], [2, 0, 2, 1, "soft"], [2, 1, 1, 1, "faceAlt"], [3, 1, 1, 1, "faceAlt"], [0, 2, 1, 1, "faceAlt"], [1, 2, 3, 1, "soft"]] : []
                Rectangle {
                    required property var modelData
                    x: mosaicPic.cell * 0.5 + modelData[0] * (mosaicPic.cell + 3)
                    y: mosaicPic.cell * 0.6 + modelData[1] * (mosaicPic.cell + 3)
                    width: modelData[2] * (mosaicPic.cell + 3) - 3
                    height: modelData[3] * (mosaicPic.cell + 3) - 3
                    radius: 3
                    color: mosaicPic.pal[modelData[4]]
                }
            }
            Rectangle {
                x: mosaicPic.cell * 5.2
                y: mosaicPic.cell * 0.6
                width: Math.max(0, parent.width - x - mosaicPic.cell * 0.5)
                height: mosaicPic.cell * 3 + 6
                radius: 4
                color: mosaicPic.pal ? mosaicPic.pal.face : "transparent"
                border {
                    width: 1
                    color: mosaicPic.pal ? mosaicPic.pal.edge : "transparent"
                }
            }
            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: mosaicPic.cell * 0.9
                bottomLeftRadius: 8
                bottomRightRadius: 8
                color: mosaicPic.pal ? mosaicPic.pal.face : "transparent"
                Rectangle {
                    x: mosaicPic.cell * 0.5
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.height * 0.5
                    height: width
                    radius: 2
                    color: mosaicPic.pal ? mosaicPic.pal.accent : "transparent"
                }
            }
        }
        // classic, relic, mephisto: a corner of their desk, drawn with their own plates at 1:1
        Loader {
            anchors.fill: parent
            active: ["classic", "relic", "mephisto"].includes(root.skin)
            sourceComponent: Item {
                id: desk
                readonly property string skin: root.skin
                readonly property string cloth: ({
                        "classic": "classic/surface_grain.png",
                        "relic": "relic/damask-tile.png",
                        "mephisto": "mephisto/window_bg.png"
                    })[skin]
                Rectangle {
                    anchors.fill: parent
                    color: ({
                            "classic": "#3a2c47",
                            "relic": "#22080d",
                            "mephisto": "#1b1416"
                        })[desk.skin]
                }
                component Cloth: Rectangle {
                    color: ({
                            "classic": "#241f30",
                            "relic": "#14070a",
                            "mephisto": "#120d0f"
                        })[desk.skin]
                    Image {
                        anchors.fill: parent
                        source: Qt.resolvedUrl("../assets/" + desk.cloth)
                        fillMode: Image.Tile
                        opacity: 0.7
                        smooth: false
                        asynchronous: true
                    }
                }
                component Plate: SkinPlate {
                    skin: desk.skin
                    k: 1
                }
                component Glyph: Image {
                    property string name: "start"
                    source: Qt.resolvedUrl("../assets/icons/" + desk.skin + "/" + width + "/" + name + ".png")
                    width: 16
                    height: width
                    smooth: false
                    asynchronous: true
                }
                // the window
                Item {
                    id: pane
                    x: 12
                    y: 10
                    width: desk.width - 24
                    height: desk.height - 52
                    Cloth {
                        anchors.fill: parent
                        anchors.margins: 2
                    }
                    Plate {
                        plate: "title"
                        x: 5
                        y: 5
                        width: parent.width - 10
                        height: 24
                    }
                    Glyph {
                        x: 11
                        y: 8
                        name: "sparkle"
                    }
                    Plate {
                        plate: "close"
                        x: parent.width - 29
                        y: 5
                        width: 22
                        height: 22
                    }
                    Row {
                        x: 14
                        y: 38
                        spacing: 6
                        Repeater {
                            model: ["keyOn", "key", "key"]
                            Plate {
                                required property string modelData
                                required property int index
                                plate: modelData
                                width: Math.floor((pane.width - 40) / 3)
                                height: Math.max(18, pane.height - 50)
                                Glyph {
                                    anchors.centerIn: parent
                                    name: ["palette", "moon", "speaker"][parent.index]
                                }
                            }
                        }
                    }
                    Plate {
                        plate: "window"
                        anchors.fill: parent
                    }
                }
                // the taskbar
                Plate {
                    plate: "bar"
                    y: desk.height - height
                    width: desk.width
                    height: 36
                    Plate {
                        plate: "start"
                        x: 6
                        y: 6
                        width: 34
                        height: 27
                        Glyph {
                            anchors.centerIn: parent
                            width: 24
                        }
                    }
                    Plate {
                        id: vial
                        plate: "vial"
                        x: parent.width - width - 10
                        y: 11
                        width: 48
                        height: 18
                        Item {
                            x: 9
                            y: 4
                            width: 18
                            height: 10
                            clip: true
                            z: -1
                            Plate {
                                plate: "vialFill"
                                width: 30
                                height: 10
                            }
                        }
                    }
                }
            }
        }
    }
    PxText {
        id: caption
        anchors.top: pic.bottom
        anchors.topMargin: Theme.u * 2
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - Theme.u * 6
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: (root.names[root.skin] || [root.skin])[0]
        font.bold: true
    }
    PxText {
        id: hint
        anchors.top: caption.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - Theme.u * 6
        horizontalAlignment: Text.AlignHCenter
        text: (root.names[root.skin] || ["", ""])[1]
        kind: "tiny"
        dim: true
        wrapMode: Text.Wrap
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.picked();
        }
    }
}

import QtQuick
import qs.config
import qs.services

// Relic's reference-facing, *functional* skin selector. Its tiles change the
// same Config settings as the normal six-card picker; the original picker
// remains available below, including Windose and Stream.
Item {
    id: root
    width: parent ? parent.width : Theme.u * 280
    readonly property int s: Theme.u
    readonly property int gap: s * 4
    readonly property int cols: width >= s * 160 ? 4 : 2
    readonly property int tileW: Math.floor((width - gap * (cols - 1)) / cols)
    readonly property int tileH: s * 44
    implicitHeight: titleRow.implicitHeight + s * 5 + tiles.height + s * 5 + preview.height + s * 5 + actions.height
    height: implicitHeight

    Row {
        id: titleRow
        spacing: root.s * 3
        RelicCross {
            anchors.verticalCenter: parent.verticalCenter
            pixel: Math.max(1, Math.floor(root.s * 0.65))
        }
        PxText {
            id: title
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.t("Выбор скина", "Choose a skin")
            kind: "title"
            font.bold: true
            color: Theme.text
        }
    }
    Rectangle {
        x: 0
        y: titleRow.implicitHeight + s * 2
        width: parent.width
        height: s
        color: Theme.relicGold
    }
    Flow {
        id: tiles
        y: titleRow.implicitHeight + s * 5
        width: parent.width
        spacing: root.gap
        height: Math.ceil(5 / root.cols) * root.tileH + (Math.ceil(5 / root.cols) - 1) * spacing
        Repeater {
            model: [
                { id: "classic", name: "Classic", icon: "window" },
                { id: "serp", name: "Serpantinum", icon: "layers" },
                { id: "mephisto", name: "Mephisto", icon: "bolt" },
                { id: "relic", name: "Relic", icon: "sparkle" },
                { id: "mosaic", name: "Mosaic", icon: "grid" }
            ]
            Item {
                id: tile
                required property var modelData
                readonly property bool selected: Config.settingsUi.skin === modelData.id
                width: root.tileW
                height: root.tileH
                PxBox {
                    anchors.fill: parent
                    color: tile.selected ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.28) : Theme.faceAlt
                    edgeColor: tile.selected ? Theme.relicGold : Theme.edge
                    shadow: tile.selected
                    shadowSize: root.s
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: root.s * 2
                    visible: tile.selected
                    color: "transparent"
                    border.width: root.s
                    border.color: Theme.relicGold
                }
                Image {
                    visible: tile.modelData.id === "relic"
                    source: Qt.resolvedUrl("../assets/relic/relic-cathedral.svg")
                    x: root.s * 4
                    y: root.s * 4
                    width: parent.width - root.s * 8
                    height: parent.height - root.s * 16
                    fillMode: Image.PreserveAspectCrop
                    smooth: false
                    asynchronous: true
                }
                PxIcon {
                    visible: tile.modelData.id !== "relic"
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.s * 7
                    name: tile.modelData.icon
                    pixel: Math.max(1, root.s * 2)
                    ink: Theme.relicGold
                    fill: Theme.text
                    light: Theme.relicCrimson
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: root.s * 3
                    width: parent.width - root.s * 6
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: tile.modelData.name
                    font.bold: tile.selected
                    color: Theme.text
                }
                Rectangle {
                    visible: tile.selected
                    anchors.right: parent.right
                    anchors.rightMargin: root.s * 3
                    anchors.top: parent.top
                    anchors.topMargin: root.s * 3
                    width: root.s * 8
                    height: root.s * 8
                    color: Theme.relicCrimson
                    border.width: root.s
                    border.color: Theme.relicGold
                    PxText {
                        anchors.centerIn: parent
                        text: "✓"
                        kind: "tiny"
                        font.bold: true
                        color: Theme.selectText
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: tile.modelData.name
                    Accessible.onPressAction: Config.settingsUi.skin = tile.modelData.id
                    onClicked: Config.settingsUi.skin = tile.modelData.id
                }
            }
        }
    }

    PxBox {
        id: preview
        y: tiles.y + tiles.height + root.s * 5
        width: parent.width
        height: Math.max(root.s * (root.cols === 4 ? 69 : 94), previewRow.implicitHeight + root.s * 10)
        clip: true
        color: Theme.faceAlt
        Row {
            id: previewRow
            anchors.fill: parent
            anchors.margins: root.s * 5
            spacing: root.s * 6
            Image {
                width: Math.min(parent.height, Math.max(root.s * 33, (preview.width - root.s * 16) * 0.26))
                height: parent.height
                source: Qt.resolvedUrl("../assets/relic/relic-cathedral.svg")
                smooth: false
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Column {
                width: root.cols === 4 ? Math.max(root.s * 48, (preview.width - root.s * 26) * 0.43) : Math.max(root.s * 50, preview.width - x - root.s * 13)
                spacing: root.s * 2
                PxText {
                    text: "Relic (Sanctum)"
                    kind: "title"
                    font.bold: true
                    color: Theme.text
                }
                PxText {
                    text: I18n.t("Завет и Пепел", "Covenant and Ash")
                    color: Theme.relicGold
                    kind: "body"
                }
                PxText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: I18n.t("Сакрально-инфернальная готика в пиксельной эстетике. Кованый металл, позолоченные реликвии и тёмный кармин.", "Sacred-infernal gothic pixel art: forged iron, gilded relics and deep carmine.")
                    color: Theme.textDim
                    kind: "tiny"
                }
            }
            Column {
                visible: root.cols === 4
                spacing: root.s * 4
                width: Math.max(0, preview.width - x - root.s * 11)
                Repeater {
                    model: [
                        I18n.t("Тёмная тема (Инферно)", "Dark theme (Inferno)"),
                        I18n.t("Кованая бронза и позолота", "Forged bronze & gilding"),
                        I18n.t("Пиксельные иконки Relic", "Relic pixel icons"),
                        I18n.t("Пиксельные окна", "Pixel windows")
                    ]
                    Row {
                        required property string modelData
                        spacing: root.s * 2
                        Rectangle {
                            width: root.s * 7
                            height: width
                            color: Theme.sunken
                            border.color: Theme.relicGold
                            border.width: root.s
                            PxText { anchors.centerIn: parent; text: "✓"; color: Theme.text; kind: "tiny" }
                        }
                        PxText {
                            text: modelData
                            kind: "tiny"
                            color: Theme.text
                            width: Math.max(0, preview.width * 0.21)
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }
    Flow {
        id: actions
        y: preview.y + preview.height + root.s * 5
        width: parent.width
        spacing: root.gap
        PxButton {
            text: I18n.t("Тёмная (Инферно)", "Dark (Inferno)")
            icon: "moon"
            accent: true
            onClicked: Config.appearance.mode = "dark"
        }
        PxButton {
            text: I18n.t("Обои собора", "Cathedral wallpaper")
            icon: "image"
            onClicked: {
                Shell.settingsPage = "wallpaper";
                Shell.settingsSub = "";
            }
        }
    }
}

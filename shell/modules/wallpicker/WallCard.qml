pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.config
import qs.services
import qs.widgets

// One picture in the wallpaper picker (WallPickerWindow: «Недавние» and the folder's): a pointer
// on it shows it on the screen for a moment, a click picks it (the panel on the right: its
// effect, where it goes), a double click puts it up at once. A recent one may be a scene the
// networks made: it stands as its picture, with its effect's mark.
Item {
    id: card

    required property string modelData
    readonly property string picture: SceneMaker.pictureOf(modelData)
    readonly property string effect: SceneMaker.effectOf(modelData)
    readonly property var made: SceneMaker.variantsOf(picture)
    readonly property bool picked: WallPicker.selected !== "" && WallPicker.selected === picture
    readonly property bool up: SceneMaker.pictureOf(WallPicker.current) === picture || Wallpapers.sameSet(WallPicker.current, picture)
    readonly property bool fav: WallPicker.isFav(picture)
    readonly property var palette: Wallpapers.paletteOf(picture)
    readonly property string swatch: palette && palette.length ? palette[0] : ""
    readonly property int u: Theme.u
    height: Math.round(width * 9 / 16)

    readonly property bool serpCard: Theme.serp && !Theme.hell
    readonly property bool cozyCard: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.serp && Theme.dark

    PxBox {
        anchors.fill: parent
        anchors.margins: card.u
        sunken: !card.cozyCard && !card.serpCard
        flat: card.cozyCard || card.serpCard
        outline: !card.cozyCard && !card.serpCard
        color: card.serpCard ? Qt.rgba(0, 0, 0, 0) : Theme.sunken
        edgeColor: card.picked || mouse.containsMouse ? (Theme.relic ? Theme.relicGold : Theme.accent) : (Theme.relic ? Theme.relicBronze : Theme.edge)
        Rectangle {
            visible: card.serpCard
            radius: 10
            color: Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.72)
            border.width: card.picked ? 2 : 1
            border.color: card.picked ? Theme.accent : mouse.containsMouse ? Qt.alpha(Theme.accent, 0.55) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
            anchors.fill: parent
        }
        BorderImage {
            visible: card.cozyCard
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
            asynchronous: true
            border {
                left: 6
                right: 6
                top: 6
                bottom: 6
            }
        }
        Rectangle {
            id: serpThumbMask
            anchors.fill: parent
            anchors.margins: 1
            radius: 10
            visible: false
            layer.enabled: card.serpCard
        }
        Image {
            id: thumbImg
            anchors.fill: parent
            anchors.margins: card.cozyCard ? 2 : 1
            readonly property string full: Wallpapers.display(Wallpapers.pick(card.picture, WallPicker.screenName))
            // its small copy made once (Wallpapers.thumbFor), not the picture decoded at every opening
            readonly property string shown: Wallpapers.thumbFor(full)
            source: shown ? "file://" + shown : ""
            // a fixed small decode: a card born with no width yet asked for the whole picture
            sourceSize: Qt.size(320, 180)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            layer.enabled: card.serpCard
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: serpThumbMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 0.5
            }
            // too big for Qt: a fitted copy (Wallpapers.fit), as the settings' grid did
            onStatusChanged: if (status === Image.Error && shown === full)
                Wallpapers.fit(Wallpapers.pick(card.picture, WallPicker.screenName))
        }
        // Serpantinum crisp rounded selection ring over masked thumbnail
        Rectangle {
            visible: card.serpCard
            anchors.fill: parent
            radius: 10
            color: Qt.rgba(0, 0, 0, 0)
            border.width: card.picked ? 2 : 1
            border.color: card.picked ? Theme.accent : mouse.containsMouse ? Qt.alpha(Theme.accent, 0.55) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
        }
        Rectangle {
            visible: !card.serpCard
            anchors.fill: parent
            color: "transparent"
            border.width: card.picked ? card.u * 2 : mouse.containsMouse ? card.u : (Theme.mephisto ? 1 : 0)
            border.color: Theme.mephisto ? (card.picked ? "#ff9838" : mouse.containsMouse ? "#b86430" : "#4a383b") : (Theme.relic ? Theme.relicGold : Theme.accent)
        }
        PxIcon {
            visible: card.up && !card.serpCard
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: card.u * 2
            name: "star"
        }
        Rectangle {
            visible: card.up && card.serpCard
            width: 22
            height: 22
            radius: 11
            color: Qt.rgba(0, 0, 0, 0.65)
            border.width: 1
            border.color: Qt.alpha(Theme.accent, 0.65)
            anchors {
                right: parent.right
                top: parent.top
                margins: 6
            }
            MacIcon {
                anchors.centerIn: parent
                name: "star"
                size: 12
                color: Theme.accent
            }
        }
        // its effects in words (the pixel font has no ✂ ◈): a hand-made scene, the ones the networks
        // made (the recent card: the one it was put up with)
        PxBox {
            id: markBox
            readonly property var words: ({
                    "depth": I18n.t("вырез", "cut"),
                    "parallax": I18n.t("слои", "layers"),
                    "spatial": "3D"
                })
            readonly property string marks: Wallpapers.sceneOf(card.picture) ? I18n.t("сцена", "scene") : card.modelData !== card.picture ? words[card.effect] || "" : ["depth", "parallax", "spatial"].filter(m => !!card.made[m]).map(m => words[m]).join(" · ")
            visible: marks !== ""
            anchors.left: parent.left
            anchors.bottom: captionBar.visible ? captionBar.top : parent.bottom
            anchors.margins: card.u * 2
            width: Math.min(markText.implicitWidth + card.u * 3, parent.width - card.u * 4)
            height: markText.implicitHeight + card.u
            color: Qt.alpha(Theme.face, 0.85)
            PxText {
                id: markText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - card.u * 2)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                kind: "tiny"
                text: markBox.marks
            }
        }
        // sleek bottom filename + dominant swatch bar on hover or when selected
        Rectangle {
            id: captionBar
            visible: card.picked || mouse.containsMouse
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 1
            height: card.u * 9
            color: Qt.alpha(Theme.desk, 0.84)
            Row {
                anchors.fill: parent
                anchors.leftMargin: card.u * 2
                anchors.rightMargin: card.u * 2
                spacing: card.u * 2
                Rectangle {
                    visible: card.swatch !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: card.u * 4
                    height: card.u * 4
                    color: card.swatch || "transparent"
                    border.width: 1
                    border.color: Theme.edge
                }
                PxText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - (card.swatch !== "" ? card.u * 6 : 0)
                    elide: Text.ElideRight
                    kind: "tiny"
                    color: card.picked ? (Theme.relic ? Theme.relicGoldBright : Theme.accent) : Theme.text
                    text: Wallpapers.wallName(card.picture)
                }
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (containsMouse)
            WallPicker.hoverLook(card.modelData)
        onClicked: WallPicker.select(card.modelData)
        // the first click picked it (with the effect it is up with): that goes up
        onDoubleClicked: WallPicker.applySelected()
    }
    // favorite star (top-left, sits above the card MouseArea)
    Rectangle {
        visible: card.fav || mouse.containsMouse || favMouse.containsMouse
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: card.u * 3
        width: card.u * 10
        height: card.u * 10
        color: Qt.alpha(Theme.face, 0.85)
        border.width: 1
        border.color: card.fav ? (Theme.relic ? Theme.relicGold : Theme.accent) : Theme.edge
        scale: favMouse.pressed ? 0.85 : favMouse.containsMouse ? 1.12 : 1.0
        Behavior on scale {
            NumberAnimation {
                duration: Motion.calm ? 0 : 120
                easing.type: Easing.OutBack
            }
        }
        PxText {
            anchors.centerIn: parent
            kind: "tiny"
            color: card.fav ? (Theme.relic ? Theme.relicGold : Theme.accent) : Theme.textDim
            text: card.fav ? "★" : "☆"
        }
        MouseArea {
            id: favMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: WallPicker.toggleFav(card.picture)
        }
    }
}

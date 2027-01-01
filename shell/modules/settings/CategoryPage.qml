pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// A category's own page (root.nav.settingsPage "cat:<id>"): each of its pages as a card — its
// tile, its name, what is on it — that opens it, two in a row on a wide page. ↓ from the search and
// the arrows reach them through the left column (Win11View.navKey: → opens the first).
PxPage {
    id: root

    property string categoryId: ""
    readonly property var category: SettingsTree.categories.find(c => c.id === categoryId) || null
    pageId: "cat:" + categoryId
    heading: category ? category.label : ""

    // the pages as cards, two in a row once there is room
    Flow {
        id: cards
        width: parent.width
        spacing: Theme.gap * 2
        readonly property int cols: root.cardColumns
        Repeater {
            model: root.category ? root.category.pages : []
            Rectangle {
                id: card
                required property string modelData
                readonly property var entry: SettingsTree.page(modelData)
                readonly property bool cozyCard: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && !Theme.smooth && Theme.dark
                width: Math.floor((cards.width - cards.spacing * (cards.cols - 1)) / cards.cols)
                height: Math.max(cozyCard ? 74 : Theme.fit(28), texts.implicitHeight + Theme.u * 10)
                color: cozyCard ? Qt.rgba(0, 0, 0, 0) : cardMouse.containsMouse ? Theme.mix(Theme.faceAlt, Theme.accent, 0.12) : Theme.mix(Theme.face, Theme.faceAlt, 0.55)
                radius: 0
                border.width: cozyCard ? 0 : Math.max(1, Theme.u / 2)
                border.color: Qt.alpha(Theme.lo, Theme.dark ? 0.9 : 0.5)

                // Classic 16-bit Hybrid Aseprite 9-slice card frame
                Rectangle {
                    visible: card.cozyCard
                    color: cardMouse.containsMouse ? Theme.mix(Theme.faceAlt, Theme.accent, 0.14) : Theme.mix(Theme.face, Theme.faceAlt, 0.45)
                    anchors {
                        fill: parent
                        margins: 1
                    }
                }
                BorderImage {
                    visible: card.cozyCard
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/classic/card_frame.png") : ""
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
                    Rectangle {
                        visible: cardMouse.containsMouse
                        height: 1
                        color: Theme.accent
                        opacity: 0.85
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: 2
                            rightMargin: 2
                            topMargin: 1
                        }
                    }
                }

                SettingsTile {
                    id: tile
                    x: Theme.u * 5
                    anchors.verticalCenter: parent.verticalCenter
                    size: card.cozyCard ? 56 : Theme.u * 11
                    pageId: card.modelData
                    icon: card.entry ? card.entry.icon : "gear"
                    active: cardMouse.containsMouse
                    tint: root.category ? root.category.tint : Theme.accent
                }
                Column {
                    id: texts
                    anchors.left: tile.right
                    anchors.leftMargin: Theme.u * 5
                    anchors.right: chevron.left
                    anchors.rightMargin: Theme.u * 4
                    anchors.verticalCenter: parent.verticalCenter
                    PxText {
                        id: cardLabel
                        width: Math.min(implicitWidth, parent.width - (cardStar.visible ? cardStar.width + Theme.u * 3 : 0))
                        text: card.entry ? card.entry.label : card.modelData
                        elide: Text.ElideRight
                        // something new on the page (services/SettingsNews)
                        NewStar {
                            id: cardStar
                            visible: SettingsNews.pageNew(card.modelData)
                            x: cardLabel.width + Theme.u * 2
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    PxText {
                        visible: text !== ""
                        width: parent.width
                        text: card.entry ? card.entry.hint : ""
                        kind: "tiny"
                        dim: true
                        wrapMode: Text.Wrap
                    }
                }
                PxText {
                    id: chevron
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.u * 5
                    anchors.verticalCenter: parent.verticalCenter
                    text: "›"
                    kind: "title"
                    dim: true
                }
                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (root.view.clickedNew(mouse, card.modelData))
                            return;
                        root.nav.settingsPage = card.modelData;
                        root.nav.settingsSub = "";
                    }
                }
            }
        }
    }
}

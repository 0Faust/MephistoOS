pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The notifications under the calendar (CalendarPanel): every one is the same card — the app, the
// time, one small cross — whether it stands for a group or alone. `panel`: the popup, which
// filters and groups. Mosaic keeps its own list (MosaicNotifs).
Column {
    id: root

    required property var panel
    readonly property int lead: Theme.u * 8        // the app's icon
    // one shape for both views: [{key, appName, icon, latestTime, items}]
    readonly property var cards: panel.groupByApp ? panel.filteredGroups : panel.filteredHistory.map(h => ({
                "key": "",
                "appName": h.appName || I18n.t("Система", "System"),
                "icon": h.icon || "",
                "latestTime": h.time,
                "items": [h]
            }))
    spacing: Theme.u * 4

    // a small cross without a plate of its own
    component Cross: Item {
        id: cross
        property string tip: ""
        signal clicked
        width: Theme.u * 9
        height: Theme.u * 9
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Accessible.onPressAction: clicked()
        Rectangle {
            anchors.fill: parent
            visible: crossMouse.containsMouse
            radius: Theme.smooth ? width / 2 : 0
            color: Qt.alpha(Theme.danger, 0.28)
        }
        PxIcon {
            anchors.centerIn: parent
            bitmap: ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"]
            ink: crossMouse.containsMouse ? Theme.text : Theme.textDim
        }
        MouseArea {
            id: crossMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: cross.clicked()
        }
    }

    Item {
        width: parent.width
        height: Math.max(head.implicitHeight, keys.height)
        PxText {
            id: head
            anchors {
                left: parent.left
                right: keys.left
                rightMargin: Theme.u * 4
                verticalCenter: parent.verticalCenter
            }
            kind: "title"
            color: Theme.relic ? Theme.relicGold : Theme.text
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Theme.sizeBody
            elide: Text.ElideRight
            text: I18n.t("Уведомления", "Notifications")
        }
        Row {
            id: keys
            spacing: Theme.u * 2
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            PxButton {
                compact: true
                checked: root.panel.groupByApp
                icon: "layers"
                Accessible.name: I18n.t("Собирать по программам", "Group by app")
                onClicked: root.panel.groupByApp = !root.panel.groupByApp
            }
            PxButton {
                compact: true
                icon: "trash"
                enabled: Notifs.history.length > 0
                Accessible.name: I18n.t("Очистить всё", "Clear all")
                onClicked: {
                    root.panel.expandedApps = ({});
                    root.panel.notifQuery = "";
                    Notifs.clearHistory();
                }
            }
        }
    }

    // the name on the left, its switch at the right edge, as in the battery's window
    Item {
        width: parent.width
        height: Math.max(quietLabel.implicitHeight, dnd.height)
        PxText {
            id: quietLabel
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.t("Тихий режим", "Do not disturb")
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: dnd.flip()
        }
        PxToggle {
            id: dnd
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            Accessible.name: quietLabel.text
            checked: Config.notifications.dnd
            onToggled: c => Config.notifications.dnd = c
        }
    }

    PxField {
        visible: Notifs.history.length > 0
        width: parent.width
        placeholder: I18n.t("Поиск по уведомлениям…", "Filter notifications…")
        text: root.panel.notifQuery
        onTextChanged: root.panel.notifQuery = text
    }

    PxScroll {
        width: parent.width
        height: Math.max(0, root.height - y)
        contentHeight: list.implicitHeight
        compactScrollbar: true

        Column {
            id: list
            width: parent.width
            spacing: Theme.u * 3

            Column {
                visible: root.cards.length === 0
                width: parent.width
                topPadding: Theme.u * 12
                spacing: Theme.u * 4
                PxIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "bell"
                    pixel: Theme.u * 2
                    opacity: 0.7
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    dim: true
                    text: Notifs.history.length === 0 ? I18n.t("никто не пишет…", "No activity…") : I18n.t("ничего не найдено", "No matches")
                }
            }

            Repeater {
                model: root.cards
                PxBox {
                    id: card
                    required property var modelData
                    readonly property var items: modelData.items || []
                    readonly property bool multi: items.length > 1
                    readonly property bool expanded: multi && !!root.panel.expandedApps[modelData.key]
                    width: list.width
                    height: inner.implicitHeight + Theme.u * 10
                    sunken: Theme.plates !== ""
                    flat: Theme.plates === ""
                    color: Theme.well

                    Column {
                        id: inner
                        anchors {
                            left: parent.left
                            right: parent.right
                            leftMargin: Theme.u * 2
                            rightMargin: Theme.u * 2
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: Theme.u * 3

                        Item {
                            width: parent.width
                            height: Theme.u * 9
                            MouseArea {
                                anchors.fill: parent
                                enabled: card.multi
                                cursorShape: card.multi ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.panel.toggleAppGroup(card.modelData.key)
                            }
                            AppIcon {
                                id: appIcon
                                anchors.verticalCenter: parent.verticalCenter
                                iconName: card.modelData.icon || ""
                                size: root.lead
                            }
                            PxText {
                                id: appName
                                anchors.verticalCenter: parent.verticalCenter
                                x: root.lead + Theme.u * 3
                                width: Math.min(implicitWidth, when.x - x - (count.visible ? count.width + Theme.u * 3 : 0) - Theme.u * 3)
                                elide: Text.ElideRight
                                kind: "tiny"
                                color: Theme.relic ? Theme.relicGold : Theme.textDim
                                text: card.modelData.appName
                            }
                            Rectangle {
                                id: count
                                visible: card.multi
                                anchors.verticalCenter: parent.verticalCenter
                                x: appName.x + appName.width + Theme.u * 3
                                width: countText.implicitWidth + Theme.u * 4
                                height: countText.implicitHeight + Theme.u
                                radius: Theme.smooth ? height / 2 : 0
                                color: Theme.relic ? Theme.relicCrimson : Theme.accent
                                PxText {
                                    id: countText
                                    anchors.centerIn: parent
                                    kind: "tiny"
                                    color: Theme.relic ? Theme.selectText : Theme.desk
                                    text: String(card.items.length)
                                }
                            }
                            PxText {
                                id: when
                                anchors {
                                    right: shut.left
                                    rightMargin: Theme.u * 2
                                    verticalCenter: parent.verticalCenter
                                }
                                kind: "tiny"
                                dim: true
                                text: Qt.formatTime(new Date(card.modelData.latestTime), "HH:mm")
                            }
                            Cross {
                                id: shut
                                anchors {
                                    right: parent.right
                                    rightMargin: -Theme.u
                                    verticalCenter: parent.verticalCenter
                                }
                                tip: I18n.t("Убрать", "Dismiss")
                                onClicked: card.modelData.key ? Notifs.removeAppHistory(card.modelData.key) : Notifs.removeHistory(card.items[0].hid)
                            }
                        }

                        Repeater {
                            model: card.expanded ? card.items : card.items.slice(0, 1)
                            Item {
                                id: entry
                                required property var modelData
                                required property int index
                                width: inner.width
                                height: words.implicitHeight + (index ? Theme.u * 4 : 0)
                                // a hairline between the messages of an open group
                                Rectangle {
                                    visible: entry.index > 0
                                    width: parent.width
                                    height: 1
                                    color: Qt.alpha(Theme.text, 0.14)
                                }
                                Rectangle {
                                    visible: entryMouse.containsMouse
                                    anchors {
                                        fill: words
                                        margins: -Theme.u * 1.5
                                    }
                                    radius: Theme.smooth ? 8 : 0
                                    color: Qt.alpha(Theme.relic ? Theme.relicCrimson : Theme.accent, 0.16)
                                }
                                MouseArea {
                                    id: entryMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ev => {
                                        if (ev.button === Qt.MiddleButton) {
                                            Notifs.removeHistory(entry.modelData.hid);
                                        } else {
                                            Notifs.openEntry(entry.modelData);
                                            root.panel.visible = false;
                                        }
                                    }
                                }
                                Column {
                                    id: words
                                    y: entry.index ? Theme.u * 4 : 0
                                    width: parent.width
                                    spacing: Theme.u * 2
                                    Item {
                                        width: parent.width
                                        height: title.implicitHeight
                                        PxText {
                                            id: title
                                            width: parent.width - (own.visible ? own.width + Theme.u * 3 : 0)
                                            text: entry.modelData.summary
                                            elide: Text.ElideRight
                                        }
                                        // the newest one's time is in the card's head
                                        PxText {
                                            id: own
                                            visible: entry.index > 0
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            kind: "tiny"
                                            dim: true
                                            text: Qt.formatTime(new Date(entry.modelData.time), "HH:mm")
                                        }
                                    }
                                    PxText {
                                        visible: text !== ""
                                        width: parent.width
                                        text: Notifs.safeMarkup(entry.modelData.body)
                                        textFormat: Text.StyledText
                                        linkColor: Theme.accent2
                                        onLinkActivated: l => Notifs.openLink(l)
                                        wrapMode: Text.Wrap
                                        lineHeight: Theme.plates ? 1.5 : 1.15
                                        maximumLineCount: card.multi && !card.expanded ? 2 : 4
                                        elide: Text.ElideRight
                                        dim: true
                                    }
                                }
                            }
                        }

                        PxText {
                            visible: card.multi
                            kind: "tiny"
                            color: Theme.relic ? Theme.relicGold : Theme.accent
                            text: card.expanded ? I18n.t("Свернуть", "Collapse") : I18n.t("Ещё " + (card.items.length - 1) + " · развернуть", (card.items.length - 1) + " more · expand")
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -Theme.u * 2
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.panel.toggleAppGroup(card.modelData.key)
                            }
                        }
                    }
                }
            }
        }
    }
}

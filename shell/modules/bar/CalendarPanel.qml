pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Month grid + notification history.
BarPopup {
    id: root

    title: Theme.relic ? I18n.t("Календарь", "Calendar") : I18n.exe(I18n.t("календарь", "calendar"))
    panelId: "calendar"                  // `mephisto panel calendar`, a gesture (services/Gestures)
    icon: "calendar"
    contentWidth: Theme.u * 170
    contentHeight: Theme.u * (Theme.mosaic ? 255 : 270)

    property date month: new Date()
    property date today: new Date()
    property bool groupByApp: true
    property string notifQuery: ""
    property var expandedApps: ({})
    function toggleAppGroup(key) {
        const m = Object.assign({}, expandedApps);
        m[key] = !m[key];
        expandedApps = m;
    }
    function matchesNotif(h) {
        const q = String(root.notifQuery || "").trim().toLowerCase();
        if (!q)
            return true;
        return String(h.app || "").toLowerCase().indexOf(q) >= 0
            || String(h.summary || "").toLowerCase().indexOf(q) >= 0
            || String(h.body || "").toLowerCase().indexOf(q) >= 0;
    }
    readonly property var filteredHistory: Notifs.history.filter(h => root.matchesNotif(h))
    readonly property var filteredGroups: {
        const q = String(root.notifQuery || "").trim().toLowerCase();
        if (!q)
            return Notifs.groupedHistory;
        const out = [];
        for (const g of Notifs.groupedHistory) {
            const matched = (g.items || []).filter(h => root.matchesNotif(h));
            if (matched.length > 0)
                out.push(Object.assign({}, g, { "items": matched }));
        }
        return out;
    }
    readonly property bool isCurrentMonth: month.getMonth() === today.getMonth() && month.getFullYear() === today.getFullYear()
    onVisibleChanged: if (visible) {
        today = new Date();
        month = today;
        Notifs.markRead();
    }

    readonly property var days: {
        const first = new Date(month.getFullYear(), month.getMonth(), 1);
        const offset = (first.getDay() + 6) % 7;
        const count = new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate();
        const out = [];
        for (let i = 0; i < offset; i++)
            out.push(0);
        for (let d = 1; d <= count; d++)
            out.push(d);
        return out;
    }

    Column {
        anchors.fill: parent
        spacing: Theme.u * 4

        Row {
            width: parent.width
            PxButton {
                id: prevMonth
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                icon: "arrowLeft"
                Accessible.name: I18n.t("Предыдущий месяц", "Previous month")
                onClicked: root.month = new Date(root.month.getFullYear(), root.month.getMonth() - 1, 1)
            }
            PxText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - prevMonth.width - nextMonth.width - (todayBtn.visible ? todayBtn.width + Theme.u * 2 : 0))
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                kind: "title"
                color: Theme.relic ? Theme.relicGold : Theme.text
                text: {
                    const m = I18n.locale.standaloneMonthName(root.month.getMonth());
                    return (m ? m.charAt(0).toUpperCase() + m.slice(1) : "") + " " + root.month.getFullYear();
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.isCurrentMonth
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.month = root.today
                }
            }
            PxButton {
                id: todayBtn
                visible: !root.isCurrentMonth
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                text: I18n.t("Сегодня", "Today")
                onClicked: root.month = root.today
            }
            Item {
                visible: todayBtn.visible
                width: Theme.u * 2
                height: 1
            }
            PxButton {
                id: nextMonth
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                icon: "arrowRight"
                Accessible.name: I18n.t("Следующий месяц", "Next month")
                onClicked: root.month = new Date(root.month.getFullYear(), root.month.getMonth() + 1, 1)
            }
        }

        PxBox {
            width: parent.width
            height: grid.implicitHeight + Theme.u * 6
            flat: true
            edgeColor: Theme.relic ? Theme.relicBronze : Theme.edge
            color: Theme.relic ? Theme.desk : Theme.well
            Rectangle {
                visible: !Theme.relic && !Theme.mosaic
                color: Qt.rgba(0, 0, 0, 0)
                border.width: 1
                border.color: Qt.alpha(Theme.text, 0.20)
                anchors {
                    fill: parent
                    margins: 1
                }
            }
            Grid {
                id: grid
                height: implicitHeight
                columns: 7
                readonly property int cell: Math.floor(width / 7)
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: Theme.u * 3
                }
                Repeater {
                    model: [I18n.t("пн", "Mon"), I18n.t("вт", "Tue"), I18n.t("ср", "Wed"), I18n.t("чт", "Thu"), I18n.t("пт", "Fri"), I18n.t("сб", "Sat"), I18n.t("вс", "Sun")]
                    PxText {
                        required property string modelData
                        required property int index
                        width: grid.cell
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        dim: !(Theme.relic && index >= 5)
                        color: Theme.relic && index >= 5 ? Theme.relicCrimson : Theme.textDim
                    }
                }
                Repeater {
                    model: root.days
                    Item {
                        id: day
                        required property int modelData
                        readonly property var now: new Date()
                        readonly property bool today: modelData === now.getDate() && root.month.getMonth() === now.getMonth() && root.month.getFullYear() === now.getFullYear()
                        width: grid.cell
                        height: Theme.u * 11
                        Rectangle {
                            visible: Theme.relic && day.today
                            anchors.centerIn: parent
                            width: Theme.u * 11
                            height: Theme.u * 9
                            color: Theme.relicCrimson
                            border.width: Theme.u
                            border.color: Theme.relicGold
                        }
                        Rectangle {
                            visible: !Theme.relic && day.today
                            anchors.centerIn: parent
                            width: Theme.u * 11
                            height: Theme.u * 9
                            radius: Theme.smooth ? height / 2 : 0
                            color: Theme.accent
                            border.width: Theme.mosaic ? 0 : 1
                            border.color: Theme.edge
                            Rectangle {
                                visible: !Theme.mosaic
                                x: 1
                                y: 1
                                width: parent.width - 2
                                height: 1
                                color: "#ffffff"
                                opacity: 0.30
                            }
                        }
                        PxText {
                            anchors.centerIn: parent
                            visible: day.modelData > 0
                            text: day.modelData
                            color: day.today ? (Theme.relic ? "#f4e6cf" : Theme.selectText) : Theme.text
                            font.bold: day.today
                        }
                    }
                }
            }
        }

        Item {
            visible: Theme.relic
            width: parent.width
            height: Theme.u
            Rectangle { anchors.fill: parent; color: Theme.relicGold }
            Rectangle {
                anchors.centerIn: parent
                width: Theme.u * 5
                height: Theme.u
                color: Theme.relicCrimson
            }
        }

        Loader {
            width: parent.width
            height: parent.height - y
            active: Theme.mosaic
            visible: active
            sourceComponent: MosaicNotifs {
                panel: root
            }
        }
        Loader {
            width: parent.width
            height: parent.height - y
            active: !Theme.mosaic
            visible: active
            sourceComponent: NotifJournal {
                panel: root
            }
        }
    }
}

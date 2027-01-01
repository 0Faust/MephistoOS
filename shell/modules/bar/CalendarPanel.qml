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
    panelId: "calendar"                  // `angelos panel calendar`, a gesture (services/Gestures)
    icon: "calendar"
    contentWidth: Theme.u * 170
    contentHeight: Theme.u * 255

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
    readonly property bool cozyCards: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark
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
            outline: !root.cozyCards
            edgeColor: Theme.relic ? Theme.relicBronze : Theme.edge
            color: Theme.relic ? Theme.desk : Theme.well
            BorderImage {
                visible: root.cozyCards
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
                visible: !Theme.relic && !root.cozyCards && !Theme.mosaic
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
                            radius: Theme.mosaic ? height / 2 : 0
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

        Row {
            width: parent.width
            spacing: Theme.u * 2
            PxText {
                anchors.verticalCenter: parent.verticalCenter
                kind: "title"
                color: Theme.relic ? Theme.relicGold : Theme.text
                text: I18n.t("Уведомления", "Notifications")
                fontSizeMode: Theme.mephisto ? Text.HorizontalFit : Text.FixedSize
                minimumPixelSize: Theme.sizeBody
                elide: Text.ElideRight
                width: Math.max(0, parent.width - grpToggle.width - dnd.width - clear.width - Theme.u * 6)
            }
            PxButton {
                id: grpToggle
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                kind: "tiny"
                checked: root.groupByApp
                icon: "layers"
                onClicked: root.groupByApp = !root.groupByApp
            }
            PxToggle {
                id: dnd
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.t("тихо", "Quiet")
                checked: Config.notifications.dnd
                onToggled: c => Config.notifications.dnd = c
            }
            PxButton {
                id: clear
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                icon: "trash"
                onClicked: {
                    root.expandedApps = ({});
                    root.notifQuery = "";
                    Notifs.clearHistory();
                }
            }
        }

        // Compact live search filter when there are notifications
        PxField {
            id: notifSearch
            visible: Notifs.history.length > 0
            width: parent.width
            placeholder: I18n.t("Поиск по уведомлениям…", "Filter notifications…")
            text: root.notifQuery
            onTextChanged: root.notifQuery = text
        }

        PxBox {
            width: parent.width
            height: parent.height - y
            flat: true
            outline: !Theme.relic && !root.cozyCards
            edgeColor: Theme.edge
            color: Theme.relic ? Qt.alpha(Theme.sunken, 0.72) : Theme.well

            BorderImage {
                visible: root.cozyCards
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
                visible: !Theme.relic && !root.cozyCards && !Theme.mosaic
                color: Qt.rgba(0, 0, 0, 0)
                border.width: 1
                border.color: Qt.alpha(Theme.text, 0.20)
                anchors {
                    fill: parent
                    margins: 1
                }
            }
            Rectangle {
                visible: Theme.relic
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0)
                border.width: Theme.u
                border.color: Theme.relicBronze
            }

            PxScroll {
                anchors.fill: parent
                anchors.margins: Theme.u * 2
                contentHeight: list.implicitHeight

                Column {
                    id: list
                    width: parent.width
                    spacing: Theme.u * 2
                    Column {
                        visible: root.filteredHistory.length === 0
                        width: parent.width
                        topPadding: Theme.u * 6
                        bottomPadding: Theme.u * 6
                        spacing: Theme.u * 3
                        Image {
                            visible: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Theme.u * 24
                            height: Theme.u * 24
                            source: visible ? Qt.resolvedUrl("../../assets/classic/notif_bell.png") : ""
                            sourceSize: Qt.size(48, 48)
                            smooth: false
                            mipmap: false
                            opacity: 0.85
                        }
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Notifs.history.length === 0 ? I18n.t("никто не пишет…", "No activity…") : I18n.t("ничего не найдено", "No matches")
                            dim: true
                        }
                    }
                    Repeater {
                        model: root.groupByApp ? root.filteredGroups : []
                        Item {
                            id: grp
                            required property var modelData
                            readonly property var items: modelData.items || []
                            readonly property bool multi: items.length > 1
                            readonly property bool expanded: !!root.expandedApps[modelData.key]
                            readonly property var shownItems: !multi ? items : expanded ? items : items.slice(0, 1)
                            width: list.width
                            height: grpCol.implicitHeight + (multi ? Theme.u * 4 : 0)

                            Rectangle {
                                visible: grp.multi
                                anchors.fill: parent
                                radius: Theme.radius
                                color: Theme.relic ? Qt.alpha(Theme.face, 0.55) : Qt.alpha(Theme.face, 0.45)
                                border.width: Theme.mosaic ? 0 : Theme.u
                                border.color: Theme.relic ? Qt.alpha(Theme.relicBronze, 0.65) : Theme.edge
                            }

                            Column {
                                id: grpCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: grp.multi ? Theme.u * 2 : 0
                                spacing: Theme.u * 2

                                // Group header when 2+ notifications from the same app
                                Item {
                                    visible: grp.multi
                                    width: parent.width
                                    height: Math.max(Theme.u * 11, ghRow.implicitHeight)
                                    Rectangle {
                                        anchors.fill: parent
                                        color: ghMa.containsMouse ? (Theme.relic ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.18) : Theme.mix(Theme.face, Theme.accent, 0.14)) : "transparent"
                                    }
                                    MouseArea {
                                        id: ghMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleAppGroup(grp.modelData.key)
                                    }
                                    Row {
                                        id: ghRow
                                        anchors.left: parent.left
                                        anchors.right: ghActions.left
                                        anchors.rightMargin: Theme.u * 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: Theme.u * 2
                                        AppIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconName: grp.modelData.icon || ""
                                            size: Theme.u * 8
                                        }
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.min(implicitWidth, Math.max(0, ghRow.width - Theme.u * 30))
                                            elide: Text.ElideRight
                                            font.bold: true
                                            kind: "tiny"
                                            color: Theme.relic ? Theme.relicGold : Theme.text
                                            text: grp.modelData.appName
                                        }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: cntTxt.implicitWidth + Theme.u * 4
                                            height: cntTxt.implicitHeight + Theme.u
                                            radius: Theme.mosaic ? height / 2 : 0
                                            color: Theme.relic ? Theme.relicCrimson : Theme.accent
                                            PxText {
                                                id: cntTxt
                                                anchors.centerIn: parent
                                                kind: "tiny"
                                                color: Theme.relic ? "#f4e6cf" : Theme.desk
                                                text: String(grp.items.length)
                                            }
                                        }
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            kind: "tiny"
                                            dim: true
                                            text: grp.expanded ? "▾" : "▸"
                                        }
                                    }
                                    Row {
                                        id: ghActions
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: Theme.u * 2
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            kind: "tiny"
                                            dim: true
                                            text: Qt.formatTime(new Date(grp.modelData.latestTime), "HH:mm")
                                        }
                                        PxButton {
                                            compact: true
                                            kind: "tiny"
                                            icon: "close"
                                            onClicked: Notifs.removeAppHistory(grp.modelData.key)
                                        }
                                    }
                                }

                                Repeater {
                                    model: grp.shownItems
                                    Item {
                                        id: gh
                                        required property var modelData
                                        width: grpCol.width
                                        height: ghCol.implicitHeight + Theme.u * 5
                                        Rectangle {
                                            anchors.fill: parent
                                            color: ghm.containsMouse ? (Theme.relic ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.2) : Theme.mix(Theme.face, Theme.accent, 0.12)) : (!grp.multi && Theme.relic ? Qt.alpha(Theme.face, 0.55) : "transparent")
                                            border.width: !grp.multi && Theme.relic ? Theme.u : 0
                                            border.color: ghm.containsMouse ? Theme.relicGold : Qt.alpha(Theme.relicBronze, 0.45)
                                        }
                                        MouseArea {
                                            id: ghm
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ev => {
                                                if (ev.button === Qt.MiddleButton)
                                                    Notifs.removeHistory(gh.modelData.hid);
                                                else {
                                                    Notifs.openEntry(gh.modelData);
                                                    root.visible = false;
                                                }
                                            }
                                        }
                                        AppIcon {
                                            id: ghIcon
                                            visible: !grp.multi
                                            x: Theme.u * 2
                                            y: Theme.u * 2
                                            iconName: gh.modelData.icon || ""
                                            size: Theme.u * 10
                                        }
                                        Column {
                                            id: ghCol
                                            x: grp.multi ? Theme.u * 2 : ghIcon.width + Theme.u * 5
                                            y: Theme.u * 2
                                            width: parent.width - x - Theme.u * 12
                                            PxText {
                                                width: parent.width
                                                text: gh.modelData.summary
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                            PxText {
                                                visible: gh.modelData.body !== ""
                                                width: parent.width
                                                text: Notifs.safeMarkup(gh.modelData.body)
                                                textFormat: Text.StyledText
                                                linkColor: Theme.accent2
                                                onLinkActivated: l => Notifs.openLink(l)
                                                wrapMode: Text.Wrap
                                                maximumLineCount: grp.multi && !grp.expanded ? 2 : 3
                                                elide: Text.ElideRight
                                                dim: true
                                            }
                                            PxText {
                                                text: (grp.multi ? "" : (gh.modelData.appName + " · ")) + Qt.formatTime(new Date(gh.modelData.time), "HH:mm")
                                                kind: "tiny"
                                                dim: true
                                            }
                                        }
                                        PxButton {
                                            visible: ghm.containsMouse
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: Theme.u * 2
                                            compact: true
                                            kind: "tiny"
                                            icon: "close"
                                            onClicked: Notifs.removeHistory(gh.modelData.hid)
                                        }
                                    }
                                }

                                // Collapsed "+N more" strip
                                Item {
                                    visible: grp.multi && !grp.expanded
                                    width: parent.width
                                    height: moreTxt.implicitHeight + Theme.u * 2
                                    PxText {
                                        id: moreTxt
                                        x: Theme.u * 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        kind: "tiny"
                                        color: Theme.relic ? Theme.relicGold : Theme.accent
                                        text: I18n.t("Ещё ", "+ ") + (grp.items.length - 1) + I18n.t(" · развернуть", " more · expand")
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleAppGroup(grp.modelData.key)
                                    }
                                }
                            }
                        }
                    }
                    Repeater {
                        model: !root.groupByApp ? root.filteredHistory : []
                        Item {
                            id: h
                            required property var modelData
                            width: list.width
                            height: hcol.implicitHeight + Theme.u * 6
                            Rectangle {
                                anchors.fill: parent
                                color: hm.containsMouse ? (Theme.relic ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.2) : Theme.mix(Theme.face, Theme.accent, 0.12)) : (Theme.relic ? Qt.alpha(Theme.face, 0.55) : "transparent")
                                border.width: Theme.relic ? Theme.u : 0
                                border.color: hm.containsMouse ? Theme.relicGold : Qt.alpha(Theme.relicBronze, 0.45)
                            }
                            AppIcon {
                                id: hicon
                                x: Theme.u * 2
                                y: Theme.u * 3
                                iconName: h.modelData.icon || ""
                                size: Theme.u * 10
                            }
                            Column {
                                id: hcol
                                x: hicon.width + Theme.u * 5
                                y: Theme.u * 3
                                width: parent.width - x - Theme.u * 12
                                PxText {
                                    width: parent.width
                                    text: h.modelData.summary
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                PxText {
                                    width: parent.width
                                    text: Notifs.safeMarkup(h.modelData.body)
                                    textFormat: Text.StyledText
                                    linkColor: Theme.accent2
                                    onLinkActivated: l => Notifs.openLink(l)
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    dim: true
                                }
                                PxText {
                                    text: h.modelData.appName + " · " + Qt.formatTime(new Date(h.modelData.time), "HH:mm")
                                    kind: "tiny"
                                    dim: true
                                }
                            }
                            MouseArea {
                                id: hm
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Notifs.removeHistory(h.modelData.hid)
                            }
                        }
                    }
                }
            }
        }
    }
}

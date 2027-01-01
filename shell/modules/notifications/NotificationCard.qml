pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.widgets

PxWindow {
    id: root
    property real _slideX: Motion.still ? 0 : 14

    required property var notification
    readonly property bool critical: notification && notification.urgency === NotificationUrgency.Critical
    readonly property int timeout: critical ? 0 : (notification && notification.expireTimeout > 0 ? notification.expireTimeout : Config.notifications.timeout)
    property real remaining: 1
    signal menuAsked(real x, real y)        // a right click: NotificationPopups opens Notifs.menuFor

    readonly property bool cozyLook: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth
    readonly property int appBadgeCount: notification && notification.appName ? Notifs.appUnreadCount(notification.appName) : 0
    title: notification ? ((notification.appName || I18n.t("уведомление", "notification")) + (appBadgeCount > 1 ? ("  ×" + appBadgeCount) : "")) : ""
    icon: critical ? "warn" : "bell"
    compact: true
    cozy: cozyLook
    popupChrome: true
    cornerStep: cozyLook ? Theme.u * 2 : 0
    decor: false
    implicitHeight: titleHeight + body.implicitHeight + Theme.pad * 2 + Theme.u * 8 + (Theme.mephisto ? 12 : 0)
    opacity: Motion.still ? 1 : 0
    transform: Translate {
        x: root._slideX
    }
    onCloseClicked: Notifs.close(notification)

    Component.onCompleted: if (!Motion.still)
        cardIn.restart()
    ParallelAnimation {
        id: cardIn
        OpacityAnimator {
            target: root
            from: 0
            to: 1
            duration: Motion.ms(155)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "_slideX"
            from: 14
            to: 0
            duration: Motion.ms(165)
            easing.type: Easing.OutCubic
        }
    }

    property real elapsed: 0
    // the time bar runs down every frame
    FrameAnimation {
        running: root.timeout > 0 && !hover.hovered && !root.replying
        onTriggered: {
            root.elapsed += Math.min(frameTime, 0.1) * 1000;
            root.remaining = Math.max(0, 1 - root.elapsed / root.timeout);
            if (root.remaining <= 0)
                Notifs.dismissPopup(root.notification);
        }
    }

    HoverHandler {
        id: hover
    }

    readonly property bool replying: Notifs.same(Notifs.replyTo, notification)
    // the app's own buttons (Telegram's "Mark as read"); "default" is a click on the card and
    // "Open" here, the reply is "Reply"
    readonly property var buttons: notification ? notification.actions.filter(a => a.identifier !== "default" && a.identifier !== "inline-reply") : []
    readonly property bool canReply: !!notification && notification.hasInlineReply
    readonly property bool canOpen: Notifs.canOpen(notification)

    Column {
        id: body
        width: parent.width
        spacing: Theme.u * 3

        Row {
            width: parent.width
            spacing: Theme.u * 4

            Rectangle {
                visible: root.cozyLook && Theme.dark
                width: 2
                height: Math.max(iconBox.height, notifTextCol.implicitHeight)
                color: root.critical ? Theme.danger : Theme.accent
            }

            Item {
                id: iconBox
                readonly property string img: Notifs.iconFor(root.notification)
                // Mosaic: a system icon as a line icon, in colour and without a frame
                readonly property string lineName: {
                    if (!Theme.mosaic || !root.notification)
                        return "";
                    const m = (String(root.notification.image || "") + " " + String(root.notification.appIcon || "")).match(/(dialog-(warning|error|information)|edit-copy|battery|audio-volume|network|software-install)/);
                    return !m ? "" : ({
                            "dialog-warning": "warn",
                            "dialog-error": "warn",
                            "dialog-information": "info",
                            "edit-copy": "document",
                            "battery": "battery",
                            "audio-volume": "speaker",
                            "network": "wifi",
                            "software-install": "download"
                        })[m[1]] || "";
                }
                readonly property bool useCozyBell: root.cozyLook && (img === "" || iconImage.status === Image.Error)
                visible: img !== "" || root.cozyLook
                width: Theme.u * 24
                height: width
                Rectangle {
                    visible: iconBox.lineName !== ""
                    anchors.fill: parent
                    radius: Theme.radius
                    color: Theme.soft
                    PxIcon {
                        anchors.centerIn: parent
                        name: iconBox.lineName || "bell"
                        ink: root.critical ? Theme.danger : Theme.text
                    }
                }
                PxBox {
                    visible: iconBox.lineName === ""
                    anchors.fill: parent
                    sunken: !root.cozyLook
                    flat: root.cozyLook && Theme.dark
                    outline: !(root.cozyLook && Theme.dark)
                    color: Theme.sunken
                    BorderImage {
                        visible: root.cozyLook && Theme.dark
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
                    Image {
                        id: iconImage
                        source: iconBox.img
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(width * 2, height * 2)
                        asynchronous: true
                        visible: iconBox.img !== "" && status !== Image.Error
                        anchors {
                            fill: parent
                            margins: root.cozyLook && Theme.dark ? 4 : 0
                        }
                    }
                    Image {
                        visible: iconBox.useCozyBell
                        width: 32
                        height: 32
                        anchors.centerIn: parent
                        source: visible ? Qt.resolvedUrl("../../assets/classic/notif_bell.png") : ""
                        sourceSize: Qt.size(48, 48)
                        smooth: true
                        mipmap: true
                        asynchronous: true
                    }
                    // a name the icon theme can't draw (Qt doesn't follow every inherited
                    // theme GTK does): a bell, not the pink-and-black checkerboard (#47)
                    PxIcon {
                        visible: !root.cozyLook && iconImage.status === Image.Error
                        anchors.centerIn: parent
                        name: "bell"
                    }
                }
            }

            Column {
                id: notifTextCol
                width: parent.width - (iconBox.visible ? iconBox.width + Theme.u * 4 : 0) - (root.cozyLook && Theme.dark ? Theme.u * 4 + 2 : 0)
                spacing: Theme.u * 2
                PxText {
                    width: parent.width
                    text: root.notification ? Notifs.shownSummary(root.notification) : ""
                    font.bold: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: root.critical ? Theme.danger : Theme.text
                }
                PxText {
                    width: parent.width
                    visible: text !== ""
                    text: root.notification ? Notifs.safeMarkup(Notifs.shownBody(root.notification)) : ""
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: 5
                    elide: Text.ElideRight
                    linkColor: Theme.accent2
                    onLinkActivated: l => Notifs.openLink(l)
                }
            }
        }

        Flow {
            width: parent.width
            spacing: Theme.u * 3
            visible: !root.replying && (root.canReply || root.canOpen || root.buttons.length > 0)
            PxButton {
                visible: root.canReply
                compact: true
                text: I18n.t("Ответить", "Reply")
                onClicked: {
                    Notifs.replyTo = root.notification;
                    Qt.callLater(() => replyField.focusField());
                }
            }
            Repeater {
                model: root.buttons
                PxButton {
                    required property var modelData
                    compact: true
                    text: modelData.text || modelData.identifier
                    onClicked: {
                        modelData.invoke();
                        Notifs.dismissPopup(root.notification);
                    }
                }
            }
            PxButton {
                visible: root.canOpen
                compact: true
                text: I18n.t("Открыть", "Open")
                onClicked: Notifs.open(root.notification)
            }
            PxButton {
                visible: !root.critical && !!root.notification && String(root.notification.appName || "") !== ""
                compact: true
                text: I18n.t("Тихо 1ч", "Mute 1h")
                onClicked: {
                    Notifs.muteAppFor(root.notification.appName, 60);
                    Notifs.dismissPopup(root.notification);
                }
            }
        }

        // the reply, typed right here: Enter sends it, Esc puts the field away
        Row {
            visible: root.replying
            width: parent.width
            spacing: Theme.u * 3
            PxField {
                id: replyField
                spell: true
                width: parent.width - send.width - Theme.u * 3
                anchors.verticalCenter: parent.verticalCenter
                placeholder: Notifs.replyHint(root.notification) || I18n.t("Ответ… (Enter — отправить)", "Reply… (Enter sends)")
                keepFocus: true
                onAccepted: Notifs.reply(root.notification, text)
                onKeyPressed: e => {
                    if (e.key === Qt.Key_Escape) {
                        Notifs.replyTo = null;
                        e.accepted = true;
                    }
                }
            }
            PxButton {
                id: send
                compact: true
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.t("Отправить", "Send")
                enabled: replyField.text.trim() !== ""
                onClicked: Notifs.reply(root.notification, replyField.text)
            }
        }

        // timeout in Mosaic: a thin line
        Rectangle {
            visible: root.timeout > 0 && Theme.mosaic
            width: parent.width * root.remaining
            height: 3
            radius: 1.5
            color: Theme.accent
        }
        // timeout: draining bar (16-bit Pixelorama recessed trough in Classic)
        PxBox {
            id: notifBarBox
            readonly property bool cozyBar: root.cozyLook && Theme.dark
            visible: root.timeout > 0 && !Theme.mosaic
            width: parent.width
            height: cozyBar ? Theme.u * 5 : Theme.u * 4
            sunken: !cozyBar
            flat: cozyBar
            outline: !cozyBar
            edgeColor: Theme.relic ? Theme.relicBronze : Theme.edge
            color: Theme.sunken
            BorderImage {
                visible: notifBarBox.cozyBar
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../../assets/classic/progress_frame.png") : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                border {
                    left: 4
                    right: 4
                    top: 3
                    bottom: 3
                }
            }
            Rectangle {
                x: notifBarBox.cozyBar ? 2 : 0
                y: notifBarBox.cozyBar ? 2 : 0
                height: notifBarBox.cozyBar ? Math.max(0, parent.height - 4) : parent.height - Theme.u * 2
                width: Math.max(0, (parent.width - (notifBarBox.cozyBar ? 4 : Theme.u * 2)) * root.remaining)
                color: Theme.mephisto ? "#240e0e" : Theme.relic ? Theme.relicCrimson : Theme.accent
                clip: true
                Rectangle {
                    visible: root.cozyLook && Theme.dark && parent.width > 0
                    width: parent.width
                    height: 1
                    color: "#ffffff"
                    opacity: 0.40
                }
                Rectangle {
                    visible: root.cozyLook && Theme.dark && parent.width > 0
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: "#000000"
                    opacity: 0.25
                }
                Image {
                    visible: Theme.mephisto && parent.width > 0
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/mephisto/lava_fill.png") : ""
                    fillMode: Image.TileHorizontally
                    smooth: false
                    mipmap: false
                }
                Rectangle {
                    visible: Theme.relic && parent.width > 0
                    width: parent.width
                    height: Math.max(1, Theme.u / 2)
                    color: Theme.relicGold
                    opacity: 0.75
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: root.titleHeight + Theme.u * 4
        z: -1
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => {
            if (m.button === Qt.MiddleButton) {
                Notifs.close(root.notification);
                return;
            }
            if (m.button === Qt.RightButton) {
                const p = mapToItem(null, m.x, m.y);
                root.menuAsked(p.x, p.y);
                return;
            }
            if (root.replying)
                return;
            Notifs.open(root.notification);
        }
    }
}

import QtQuick
import qs.config
import qs.services

// A group of settings. In Settings (the MephistoOS look, `fluent`): a raised pixel card with its
// caption inside, the rows under it with hairlines between them (SettingRow); the page lays
// the cards out in columns (PxPage, PxCards) — `wide` keeps one across the whole page. Classic:
// a caption above a raised pixel card.
// `advanced` groups are sub-pages: on their page they are not shown,
// the page lists them as links at its top (PxPage) and opens one on its own
// (the window's settingsSub = its title); then the other groups of the page step aside. An
// advanced group that is only there sometimes says so with `shown`, not `visible`.
Item {
    id: root
    // inside the P5 settings window: its colours (Theme.tone)
    readonly property bool p5: settingsSkin === "p5"

    property string title: ""
    // the group's key in the settings tree (modules/settings/tree.json: "page/name"): pages are
    // put together from groups by it, the search and old links find it by it
    property string name: ""
    property string icon: ""
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    // Settings (SettingsView.fluent): a card of rows (SettingRow)
    readonly property bool fluent: Theme.fluentFor(root.parent)
    // the MephistoOS look: the caption inside the card
    readonly property bool angel: fluent
    property int spacing: Theme.u * 5
    property bool advanced: false
    property bool shown: true
    property bool wide: false
    // only its rows, no card or caption: what a catalog page had outside its groups
    // (CatalogPage); the page shows it where it showed those (PxPage.wants)
    property bool bare: false
    // The Pixel settings can opt out of the card frame while keeping the heading.
    property bool outlined: true
    default property alias content: col.data
    // new since you last looked (services/SettingsNews), looked up when the news change
    readonly property bool isNew: {
        if (!SettingsNews.news.count || !name)
            return false;
        for (let p = root.parent; p; p = p.parent)
            if (p.srcName !== undefined)
                return SettingsNews.groupNew(p.srcName, name);
        return false;
    }

    // the page this is on (PxPage: focusGroup), if any
    readonly property var page: {
        for (let p = root.parent; p; p = p.parent)
            if (p.focusGroup !== undefined)
                return p;
        return null;
    }
    readonly property bool pixelLayout: !!page && page.pixelLayout === true
    readonly property int cardPadding: Theme.u * (pixelLayout ? 6 : 5)
    readonly property string openSub: page ? page.focusGroup : ""
    // a part of a page put together from groups shows only the groups it was given
    readonly property bool leftOut: !!page && !!page.wants && !page.wants(root)
    // a sub-page that isn't the one open, or another group while a sub-page is open
    readonly property bool steppedAside: leftOut || (!fluent && !!page && (openSub !== "" ? title !== openSub : advanced))
    // a group's own `visible: …` (a page's) or this one comes back after stepping aside — a
    // binding, never a value: the value read then is the item's effective visibility, false
    // while the page is hidden for a moment (moved into another dress's frame), and the group
    // would stay hidden for good
    visible: root.shown
    Binding {
        target: root
        property: "visible"
        value: root.shown && !root.steppedAside
        when: root.steppedAside || (root.advanced && root.openSub === root.title)
        restoreMode: Binding.RestoreBinding
    }

    readonly property bool classic: !fluent
    readonly property bool cozyGroup: !Theme.mephisto && !Theme.relic && !Theme.smooth && !Theme.hell && !Theme.zine && !root.p5 && Theme.dark
    readonly property int b: Math.max(1, Theme.u / 2)
    implicitWidth: col.implicitWidth + Theme.pad * 2
    implicitHeight: bare ? col.implicitHeight : fluent ? col.y + col.implicitHeight + Theme.u * (pixelLayout ? 5 : 4) : card.y + col.implicitHeight + Theme.pad * 2

    // ---- the MephistoOS look: one raised card, the caption inside ----
    BorderImage {
        visible: Theme.mephisto && root.angel && !root.bare && root.outlined
        width: root.width
        height: root.height
        source: visible ? Qt.resolvedUrl("../assets/mephisto/btn_idle.png") : ""
        border { left: 6; top: 6; right: 6; bottom: 6 }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
    }
    // Classic 16-bit hybrid Aseprite 9-slice settings card (wallpaper-adaptive base + neutral pixel bevel)
    Rectangle {
        visible: root.cozyGroup && root.angel && !root.bare && root.outlined
        x: 1
        y: 1
        width: Math.max(0, root.width - 2)
        height: Math.max(0, root.height - 2)
        color: Theme.mix(Theme.toneOf(root.settingsSkin, "face"), Theme.toneOf(root.settingsSkin, "faceAlt"), 0.35)
    }
    BorderImage {
        visible: root.cozyGroup && root.angel && !root.bare && root.outlined
        width: root.width
        height: root.height
        source: visible ? Qt.resolvedUrl("../assets/classic/card_frame.png") : ""
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        asynchronous: true
        border {
            left: 6
            top: 6
            right: 6
            bottom: 6
        }
    }
    // Classic 16-bit recessed card header plate with left accent pip
    Rectangle {
        visible: root.cozyGroup && root.angel && !root.bare && root.outlined && head.visible
        x: 2
        y: 2
        width: Math.max(0, root.width - 4)
        height: head.y + head.height + Theme.u - 2
        color: Theme.mix(Theme.toneOf(root.settingsSkin, "faceAlt"), Theme.accent, 0.11)
        Rectangle {
            width: Math.max(2, Theme.u)
            color: Theme.accent
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
        }
        Rectangle {
            height: 1
            color: Qt.rgba(6 / 255, 4 / 255, 12 / 255, 0.85)
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
        }
    }
    // Serp: native Liquid Glass rounded card with subtle specular top highlight
    Rectangle {
        visible: Theme.smooth && root.angel && !root.bare && root.outlined
        width: root.width
        height: root.height
        radius: 16
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.045) : Qt.rgba(1, 1, 1, 0.68)
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.09)
        Rectangle {
            height: 1
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.90)
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: 16
                rightMargin: 16
                topMargin: 1
            }
        }
        Rectangle {
            visible: head.visible
            y: head.y + head.height + Theme.u * 2
            height: 1
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)
            anchors {
                left: parent.left
                right: parent.right
                leftMargin: 16
                rightMargin: 16
            }
        }
    }
    PxBox {
        visible: !Theme.mephisto && !Theme.smooth && !root.cozyGroup && root.angel && !root.bare && root.outlined
        width: root.width
        height: root.height
        color: Theme.mix(Theme.toneOf(root.settingsSkin, "face"), Theme.toneOf(root.settingsSkin, "faceAlt"), 0.6)
    }
    // Mephisto: forged iron header strip & ember hairline inside every Settings group card
    Rectangle {
        visible: Theme.mephisto && root.angel && !root.bare && head.visible
        x: Theme.u * 4
        y: Theme.u * 4
        width: Math.max(0, root.width - Theme.u * 8)
        height: head.height + Theme.u * 3
        color: "#1a1214"
        opacity: 0.78
    }
    Rectangle {
        visible: Theme.mephisto && root.angel && !root.bare && head.visible
        x: Theme.u * 4
        y: Theme.u * 4 + head.height + Theme.u * 3
        width: Math.max(0, root.width - Theme.u * 8)
        height: 1
        color: "#b85828"
        opacity: 0.65
    }
    // Relic: engraved header plate & gold hairline divider inside every Settings group card
    Rectangle {
        visible: Theme.relic && root.angel && !root.bare && head.visible
        x: Theme.u * 4
        y: Theme.u * 4
        width: Math.max(0, root.width - Theme.u * 8)
        height: head.height + Theme.u * 3
        color: Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.16)
    }
    Rectangle {
        visible: Theme.relic && root.angel && !root.bare && head.visible
        x: Theme.u * 4
        y: Theme.u * 4 + head.height + Theme.u * 3
        width: Math.max(0, root.width - Theme.u * 8)
        height: Theme.u
        color: Qt.alpha(Theme.relicGold, 0.45)
    }
    Rectangle {
        visible: !Theme.relic && root.angel && !root.outlined && head.visible
        x: col.x
        y: col.y - Theme.u
        width: col.width
        height: root.b
        color: Qt.alpha(Theme.toneOf(root.settingsSkin, "textDim"), 0.35)
    }

    // ---- classic: the card under the caption ----
    PxBox {
        id: card
        visible: root.classic && !root.bare
        y: head.height + Theme.u * 2
        width: root.width
        height: root.height - y
        flat: root.cozyGroup
        outline: !root.cozyGroup
        color: Theme.mix(Theme.toneOf(root.settingsSkin, "face"), Theme.toneOf(root.settingsSkin, "faceAlt"), 0.35)
        BorderImage {
            visible: root.cozyGroup
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/classic/card_frame.png") : ""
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
    }

    Row {
        id: head
        // open as a sub-page, its title is the page's heading already
        visible: root.openSub !== root.title && root.title !== "" && !root.bare
        height: visible ? implicitHeight : 0
        x: root.pixelLayout ? col.x : root.classic ? Theme.u * 2 : root.angel ? Theme.u * 3 : Theme.u * 6
        y: root.classic ? 0 : Theme.relic && root.angel ? Theme.u * 5 + Math.floor(Theme.u / 2) : Theme.u * (root.pixelLayout ? 5 : root.angel ? 4 : 3)
        spacing: Theme.u * 3
        leftPadding: root.classic || root.pixelLayout ? 0 : Theme.u * 2
        rightPadding: root.pixelLayout ? 0 : Theme.u * 2
        Image {
            id: headingHiBit
            readonly property string art: {
                if (!root.cozyGroup || root.icon === "")
                    return "";
                switch (root.icon) {
                case "sparkle": case "star": case "heart": case "heartSmall": return "set_home.png";
                case "terminal": return "set_terminal.png";
                case "bot": return "set_bot.png";
                case "note": case "document": return "set_note.png";
                case "palette": return "set_theme.png";
                case "image": return "set_wallpaper.png";
                case "taskbar": return "set_desktop.png";
                case "window": case "layers": return "set_window.png";
                case "monitor": return "set_display.png";
                case "speaker": case "speakerMute": case "volume": case "headphones": return "set_sound.png";
                case "wifi": case "wifiOff": return "set_network.png";
                case "bluetooth": return "set_bluetooth.png";
                case "gauge": return "set_gauge.png";
                case "keyboard": return "set_input.png";
                case "mouse": case "touchpad": return "set_mouse.png";
                case "battery": case "bolt": return "set_battery.png";
                case "chip": return "set_system.png";
                case "gear": return "set_gear.png";
                case "package": return "set_package.png";
                case "plug": return "set_plug.png";
                case "moon": return "set_night.png";
                case "download": case "check": return "set_updates.png";
                case "lock": return "power_lock.png";
                case "cursor": return "set_cursor.png";
                case "camera": return "set_camera.png";
                case "bell": return "set_bell.png";
                case "eye": return "set_eye.png";
                case "user": case "account": return "set_account.png";
                case "search": return "launcher_search.png";
                default: return "";
                }
            }
            visible: art !== ""
            width: 16
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            source: visible ? Qt.resolvedUrl("../assets/classic/" + art) : ""
            sourceSize: Qt.size(art === "power_lock.png" ? 64 : art === "launcher_search.png" ? 32 : 48, art === "power_lock.png" ? 64 : art === "launcher_search.png" ? 32 : 48)
            smooth: true
            mipmap: true
            asynchronous: true
        }
        PxIcon {
            id: headingIcon
            visible: root.icon !== "" && !headingHiBit.visible
            name: root.icon || "sparkle"
            anchors.verticalCenter: parent.verticalCenter
            pixel: root.classic || root.angel ? Math.max(1, Theme.u - 1) : Theme.u
            lineBox: Theme.mosaic ? Theme.u * 8 : 0
            ink: root.p5 ? Theme.p5AccentInk : Theme.toneOf(root.settingsSkin, "textDim")
        }
        PxText {
            width: root.pixelLayout ? Math.min(implicitWidth, Math.max(0, col.width
                - (headingIcon.visible ? headingIcon.width + head.spacing : 0)
                - (headingStar.visible ? headingStar.width + head.spacing : 0))) : implicitWidth
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            maximumLineCount: 1
            text: root.title
            kind: root.classic || root.fluent ? "body" : "title"
            font.pixelSize: script ? Theme.scriptPx(Math.max(basePx, Theme.sizeTiny + 2)) : p5Body ? Theme.p5BodyPx(basePx) : basePx
            font.capitalization: Font.MixedCase
            font.letterSpacing: 0
            color: root.p5 ? Theme.p5AccentInk : root.angel ? Theme.toneOf(root.settingsSkin, "text") : Theme.toneOf(root.settingsSkin, "textDim")
            font.bold: true
            font.weight: Font.Bold
            anchors.verticalCenter: parent.verticalCenter
        }
        // a group new since you last looked (services/SettingsNews)
        Loader {
            id: headingStar
            active: root.isNew
            visible: active
            sourceComponent: NewStar {}
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Column {
        id: col
        readonly property bool fixedWidth: true // PxToggle wraps its label to fit
        x: root.bare ? 0 : root.angel ? root.cardPadding : Theme.pad
        y: root.bare ? 0 : root.fluent ? head.y + head.height + Theme.u * (Theme.relic && head.visible ? 4 : root.pixelLayout ? 3 : 2) : card.y + Theme.pad
        width: root.bare ? root.width : root.width - (root.angel ? root.cardPadding * 2 : Theme.pad * 2)
        spacing: root.angel ? (Theme.mosaic && !root.bare ? Theme.u * 2 : 0) : root.spacing
    }
}

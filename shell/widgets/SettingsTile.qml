import QtQuick
import qs.config

// The square a settings section wears in the sidebar and in link cards.
// In Classic dark, renders a crisp 16-bit recessed socket + Hi-Bit 32-bit pixel icon.
Rectangle {
    id: root

    property string icon: "gear"
    property string pageId: ""
    property color tint: Theme.accent
    property bool active: false
    property int size: Theme.u * 11
    // how much of the tile the icon takes (a big tile: a title plate's badge, less)
    property real iconFill: 1

    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    readonly property bool cozyTile: !Theme.relic && !Theme.mephisto && !Theme.smooth && !Theme.hell && !Theme.zine && settingsSkin === "classic" && Theme.dark
    readonly property string hiBitArt: {
        if (!cozyTile)
            return "";
        if (pageId === "plugin:cat")
            return "set_cat.png";
        if (pageId === "plugin:osu-mini")
            return "set_rhythm.png";
        if (pageId === "widgets")
            return "set_widgets.png";
        if (pageId === "animations")
            return "set_anim.png";
        if (pageId === "about")
            return "set_updates.png";
        switch (icon) {
        case "sparkle":
        case "star":
        case "heart":
        case "heartSmall":
            return "set_home.png";
        case "terminal":
            return "set_terminal.png";
        case "bot":
            return "set_bot.png";
        case "note":
        case "document":
            return "set_note.png";
        case "palette":
            return "set_theme.png";
        case "image":
            return "set_wallpaper.png";
        case "taskbar":
            return "set_desktop.png";
        case "window":
        case "layers":
            return "set_window.png";
        case "monitor":
            return "set_display.png";
        case "speaker":
        case "speakerMute":
        case "volume":
        case "headphones":
            return "set_sound.png";
        case "wifi":
        case "wifiOff":
            return "set_network.png";
        case "bluetooth":
            return "set_bluetooth.png";
        case "gauge":
            return "set_gauge.png";
        case "keyboard":
            return "set_input.png";
        case "mouse":
        case "touchpad":
            return "set_mouse.png";
        case "battery":
        case "bolt":
            return "set_battery.png";
        case "chip":
            return "set_system.png";
        case "gear":
            return "set_gear.png";
        case "package":
            return "set_package.png";
        case "plug":
            return "set_plug.png";
        case "moon":
            return "set_night.png";
        case "download":
        case "check":
            return "set_updates.png";
        case "lock":
            return "power_lock.png";
        case "cursor":
            return "set_cursor.png";
        case "camera":
            return "set_camera.png";
        case "bell":
            return "set_bell.png";
        case "eye":
            return "set_eye.png";
        case "user":
        case "account":
            return "set_account.png";
        case "search":
            return "launcher_search.png";
        default:
            return "";
        }
    }
    readonly property bool useHiBit: hiBitArt !== ""
    readonly property int artPx: size >= 52 ? 48 : size >= 34 ? 32 : Math.max(20, size - 4)
    readonly property int artSrcPx: hiBitArt === "power_lock.png" ? 64 : hiBitArt === "launcher_search.png" ? 32 : 48
    readonly property color inkColor: root.active ? Theme.accent : Theme.toneOf(settingsSkin, "text")

    width: size
    height: size
    color: Theme.smooth ? (root.active ? Qt.alpha(Theme.accent, 0.24) : (Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))) : root.cozyTile ? Qt.rgba(0, 0, 0, 0) : root.active ? Theme.mix(Theme.sunken, Theme.accent, 0.24) : Theme.mix(Theme.toneOf(settingsSkin, "face"), Theme.toneOf(settingsSkin, "faceAlt"), 0.55)
    radius: Theme.smooth ? Math.round(size * 0.28) : 0
    border.width: Theme.smooth ? 1 : root.cozyTile ? 0 : Math.max(1, Theme.u / 2)
    border.color: Theme.smooth ? (root.active ? Qt.alpha(Theme.accent, 0.65) : (Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10))) : root.active ? Theme.accent : Qt.alpha(Theme.toneOf(settingsSkin, "lo"), Theme.dark ? 0.9 : 0.5)

    // Classic Hi-Bit recessed 16-bit socket (wallpaper-adaptive)
    Rectangle {
        visible: root.cozyTile
        color: root.active ? Theme.mix(Theme.sunken, Theme.accent, 0.22) : Theme.sunken
        anchors {
            fill: parent
            margins: 1
        }
    }
    BorderImage {
        visible: root.cozyTile
        anchors.fill: parent
        source: visible ? Qt.resolvedUrl("../assets/classic/input_frame.png") : ""
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        asynchronous: true
        border {
            left: 4
            right: 4
            top: 4
            bottom: 4
        }
    }
    Rectangle {
        visible: root.cozyTile && root.active
        color: Qt.rgba(0, 0, 0, 0)
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.78)
        anchors {
            fill: parent
            margins: 1
        }
    }

    Image {
        visible: root.useHiBit
        anchors.centerIn: parent
        width: root.artPx
        height: root.artPx
        source: visible ? Qt.resolvedUrl("../assets/classic/" + root.hiBitArt) : ""
        sourceSize: Qt.size(root.artSrcPx, root.artSrcPx)
        smooth: root.artPx !== root.artSrcPx
        mipmap: root.artPx !== root.artSrcPx
        asynchronous: true
    }

    MacIcon {
        visible: Theme.smooth && !Theme.mosaic && !root.useHiBit
        anchors.centerIn: parent
        name: ({
                "sparkle": "sparkles",
                "star": "star",
                "palette": "palette",
                "image": "image",
                "taskbar": "layout",
                "window": "layout",
                "layers": "layers",
                "monitor": "monitor",
                "speaker": "volume",
                "wifi": "wifi",
                "bluetooth": "bluetooth",
                "keyboard": "keyboard",
                "mouse": "mouse",
                "battery": "battery",
                "bolt": "bolt",
                "chip": "cpu",
                "gear": "settings",
                "package": "package",
                "plug": "plug",
                "moon": "moon",
                "lock": "lock",
                "cursor": "mouse",
                "camera": "camera",
                "bell": "bell",
                "eye": "eye",
                "user": "user",
                "account": "user",
                "search": "search",
                "terminal": "terminal",
                "note": "file"
            })[root.icon] || "settings"
        size: Math.max(14, Math.round(root.size * 0.56))
        color: root.active ? Theme.accent : Theme.text
    }

    PxIcon {
        visible: (!Theme.smooth || Theme.mosaic) && !root.useHiBit
        anchors.centerIn: parent
        name: root.icon
        pixel: Math.max(1, Math.floor((root.size * root.iconFill - Theme.u * 2) / 9))
        ink: root.inkColor
        fill: root.active ? Theme.accent : Theme.accent2
        fill2: root.active ? Theme.accent2 : Theme.toneOf(root.settingsSkin, "textDim")
        fill3: Theme.toneOf(root.settingsSkin, "text")
        light: Theme.toneOf(root.settingsSkin, "text")
        bad: Theme.toneOf(root.settingsSkin, "danger")
        body: Theme.toneOf(root.settingsSkin, "faceAlt")
    }
}

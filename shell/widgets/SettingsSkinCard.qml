import QtQuick
import qs.config
import qs.services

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
            "classic": [I18n.t("Классика MephistoOS", "MephistoOS classic"), I18n.t("пиксельные окна Win98", "Win98 pixel windows")],
            "nocturne": [I18n.t("Ноктюрн", "Nocturne"), I18n.t("пиксельные углы, кристаллы и адаптация под обои", "stepped pixel corners, crystals & wallpaper colors")],
            "relic": [I18n.t("Реликвия", "Relic / Sanctum"), I18n.t("кармин, золото и старый пергамент", "crimson, gilding and parchment")],
            "mephisto": [I18n.t("Мефисто", "Mephisto"), I18n.t("обсидиан, ковка, пергамент и пламя", "obsidian, forged iron, parchment & flame")],
            "serp": [I18n.t("Serpantinum", "Serpantinum"), I18n.t("острова, жидкое стекло и док (из AngelOS)", "floating islands, liquid glass & dock (from AngelOS)")]
        })
    implicitWidth: Theme.u * 92
    implicitHeight: pic.height + caption.implicitHeight + hint.implicitHeight + Theme.u * 12

    PxBox {
        anchors.fill: parent
        prominent: root.checked || mouse.containsMouse
        color: root.checked ? Theme.mix(Theme.face, Theme.accent, 0.25) : mouse.containsMouse ? Theme.mix(Theme.face, Theme.accent, 0.1) : Theme.face
        edgeColor: Theme.edge
        hiColor: Theme.hi
        loColor: Theme.lo
        sunken: root.checked
    }
    Rectangle {
        anchors.fill: parent
        visible: root.activeFocus
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
    }

    // the little window
    Item {
        id: pic
        x: Theme.u * 4
        y: Theme.u * 4
        width: parent.width - Theme.u * 8
        height: Math.round(width * 0.62)
        clip: true
        // serp: Serpantinum floating islands & liquid-glass dock preview
        Rectangle {
            visible: root.skin === "serp"
            anchors.fill: parent
            radius: 10
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#141824" }
                GradientStop { position: 1.0; color: "#1e2638" }
            }
            // top floating islands
            Row {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 8
                spacing: 6
                Rectangle {
                    width: 48; height: 14; radius: 7
                    color: Qt.rgba(0.16, 0.20, 0.29, 0.90)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
                    Row {
                        anchors.centerIn: parent; spacing: 3
                        Rectangle { width: 12; height: 5; radius: 2.5; color: "#89b4fa" }
                        Rectangle { width: 5; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.5) }
                        Rectangle { width: 5; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.25) }
                    }
                }
                Item { width: Math.max(1, parent.width - 108); height: 1 }
                Rectangle {
                    width: 42; height: 14; radius: 7
                    color: Qt.rgba(0.16, 0.20, 0.29, 0.90)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
                }
            }
            // bottom floating dock
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottomMargin: 8
                width: 84; height: 18; radius: 9
                color: Qt.rgba(0.16, 0.20, 0.29, 0.90)
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16)
                Row {
                    anchors.centerIn: parent; spacing: 5
                    Rectangle { width: 10; height: 10; radius: 3; color: "#89b4fa" }
                    Rectangle { width: 10; height: 10; radius: 3; color: "#a6e3a1" }
                    Rectangle { width: 10; height: 10; radius: 3; color: "#f9e2af" }
                    Rectangle { width: 10; height: 10; radius: 3; color: "#cba6f7" }
                }
            }
        }
        // mephisto: forged iron frame + horned Mephistopheles mask
        Item {
            visible: root.skin === "mephisto"
            anchors.fill: parent
            BorderImage {
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../assets/mephisto/window_frame_active.png") : ""
                border { left: 21; top: 21; right: 21; bottom: 21 }
                smooth: false
            }
            Image {
                anchors.centerIn: parent
                width: 36
                height: 36
                source: visible ? Qt.resolvedUrl("../assets/mephisto/start_mask.png") : ""
                smooth: false
                mipmap: false
                fillMode: Image.PreserveAspectFit
            }
        }
        // relic: gilded frame and crimson seal
        Rectangle {
            visible: root.skin === "relic"
            anchors.fill: parent
            color: "#0e090d"
            Rectangle {
                x: Theme.u * 2
                y: Theme.u * 2
                width: parent.width - Theme.u * 4
                height: parent.height - Theme.u * 4
                color: "#1e151d"
                border.width: Theme.u
                border.color: "#cfa04a"
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Theme.u * 2
                    color: "#271c25"
                    border.width: Theme.u
                    border.color: "#42303c"
                }
                Repeater {
                    model: 4
                    Item {
                        required property int index
                        readonly property int s: Theme.u
                        x: index % 2 ? parent.width - s * 6 : s * 3
                        y: index >= 2 ? parent.height - s * 6 : s * 3
                        width: s * 3
                        height: s * 3
                        Rectangle { x: Theme.u; width: Theme.u; height: parent.height; color: "#cfa04a" }
                        Rectangle { y: Theme.u; width: parent.width; height: Theme.u; color: "#cfa04a" }
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.height * 0.42
                    height: width
                    color: "#cfa04a"
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: Theme.u * 2
                        color: "#c93848"
                        Rectangle { anchors.centerIn: parent; width: Theme.u * 2; height: parent.height * 0.68; color: "#efe4d4" }
                        Rectangle { anchors.centerIn: parent; width: parent.width * 0.68; height: Theme.u * 2; color: "#efe4d4" }
                    }
                }
            }
        }
        // nocturne: obsidian-plum pixel bevels, crimson-amber bars & diamond slider
        Rectangle {
            visible: root.skin === "nocturne"
            anchors.fill: parent
            color: "#140e12"
            border.width: Math.max(1, Theme.u)
            border.color: "#7a595c"
            Rectangle {
                width: parent.width - 2
                x: 1
                y: 1
                height: parent.height * 0.22
                color: "#2a1e24"
                Rectangle {
                    width: 6
                    height: 6
                    color: "#e8b66c"
                    anchors {
                        left: parent.left
                        leftMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                }
            }
            Row {
                y: parent.height * 0.34
                spacing: 4
                anchors {
                    left: parent.left
                    right: parent.right
                    margins: 8
                }
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: Math.floor((pic.width - 24) / 3)
                        height: pic.height * 0.24
                        color: index === 2 ? "#9e3242" : "#241920"
                        border.width: 1
                        border.color: index === 2 ? "#e8b66c" : "#6c4e52"
                    }
                }
            }
            Rectangle {
                y: parent.height * 0.72
                height: 6
                color: "#0b070a"
                border.width: 1
                border.color: "#4a3338"
                anchors {
                    left: parent.left
                    right: parent.right
                    margins: 8
                }
                Rectangle {
                    x: 1
                    y: 1
                    width: parent.width * 0.68
                    height: 4
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#c94555" }
                        GradientStop { position: 1.0; color: "#e8b66c" }
                    }
                }
            }
        }
        Rectangle {
            visible: root.skin === "classic"
            anchors.fill: parent
            color: Theme.face
            border.width: Math.max(1, Theme.u / 2)
            border.color: Theme.edge
            Rectangle {
                width: parent.width
                height: parent.height * 0.16
                color: Theme.menuHeader
            }
            Grid {
                x: parent.width * 0.08
                y: parent.height * 0.26
                columns: 4
                spacing: parent.width * 0.03
                Repeater {
                    model: 8
                    Rectangle {
                        width: pic.width * 0.19
                        height: pic.height * 0.28
                        color: Theme.faceAlt
                        border.width: 1
                        border.color: Theme.hi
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
        text: (root.checked ? (Theme.nocturne ? "✦ " : "♡ ") : "") + (root.names[root.skin] || [root.skin])[0]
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
        elide: Text.ElideRight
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

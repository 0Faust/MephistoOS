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
            "relic": [I18n.t("Реликвия", "Relic / Sanctum"), I18n.t("кармин, золото и старый пергамент", "crimson, gilding and parchment")],
            "mephisto": [I18n.t("Мефисто", "Mephisto"), I18n.t("обсидиан, ковка, пергамент и пламя", "obsidian, forged iron, parchment & flame")]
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
        text: (root.checked ? "♡ " : "") + (root.names[root.skin] || [root.skin])[0]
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

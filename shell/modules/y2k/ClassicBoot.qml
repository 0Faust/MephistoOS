pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// MephistoOS Classic 16-bit Boot Screen — Cozy Night Desk power-on sequence (p: 0..1):
// CRT beam flash -> stepped 16-bit BIOS POST lines + LED progress -> cat wakes up (sleep -> alert -> happy).
Item {
    id: root

    property real p: 0
    property string screenName: ""
    readonly property bool opensDesktop: false    // it fades (BootScreen)
    readonly property int u: Theme.u
    readonly property int s: Math.max(2, Math.min(4, Math.floor(Math.min((width - 40) / 240, (height - 140) / 160))))
    readonly property real crtBeam: p < 0.14 ? Math.max(0.04, p / 0.14) : 1.0
    readonly property int postLines: p < 0.16 ? 0 : Math.min(5, Math.floor((p - 0.16) / 0.12) + 1)
    readonly property bool readyFlash: p >= 0.78
    readonly property int steamFrame: Math.floor(p * 12) % 4

    readonly property string catSprite: {
        if (p >= 0.78)
            return "cat_happy.png";
        if (p >= 0.36)
            return "cat_alert.png";
        return "cat_sleep_0.png";
    }

    function art(name) {
        return Qt.resolvedUrl("../../assets/classic/" + name);
    }

    Item {
        id: deskStage
        width: 240 * root.s
        height: 136 * root.s
        anchors.centerIn: parent

        // Warm lamp halo rises as the system wakes up
        Item {
            x: 31 * root.s
            y: 66 * root.s
            opacity: Math.min(1.0, root.p * 2.5)
            Rectangle {
                width: 84 * root.s
                height: 76 * root.s
                radius: 42 * root.s
                color: "#ffb84d"
                opacity: 0.05
                anchors.centerIn: parent
            }
            Rectangle {
                width: 52 * root.s
                height: 48 * root.s
                radius: 26 * root.s
                color: "#ffc766"
                opacity: 0.08
                anchors.centerIn: parent
            }
        }

        // CRT phosphor aura
        Rectangle {
            x: 52 * root.s
            y: 8 * root.s
            width: 136 * root.s
            height: 92 * root.s
            radius: 16 * root.s
            color: root.readyFlash ? Theme.accent2 : Theme.accent
            opacity: root.p < 0.08 ? 0.03 : (root.readyFlash ? 0.28 : 0.14)
        }

        // ---- Live CRT Boot Screen (104 x 60 cutout at x=68, y=22) ----
        Item {
            id: crtScreen
            x: 68 * root.s
            y: 22 * root.s
            width: 104 * root.s
            height: 60 * root.s
            clip: true

            Rectangle {
                color: "#09060e"
                anchors.fill: parent
            }

            // CRT power-on horizontal beam expanding into full phosphor screen
            Item {
                width: parent.width
                height: Math.max(2 * root.s, Math.round(parent.height * root.crtBeam))
                anchors.centerIn: parent
                clip: true

                Rectangle {
                    color: root.p < 0.12 ? "#f4efff" : Theme.sunken
                    anchors.fill: parent
                }

                Rectangle {
                    visible: root.p >= 0.12
                    color: root.readyFlash ? Theme.accent2 : Theme.accent
                    opacity: root.readyFlash ? 0.18 : 0.07
                    anchors.fill: parent
                }

                Column {
                    visible: root.p >= 0.14
                    spacing: root.s
                    opacity: 0.16
                    anchors.fill: parent
                    Repeater {
                        model: 30
                        delegate: Rectangle {
                            width: crtScreen.width
                            height: Math.max(1, Math.floor(root.s / 2))
                            color: "#000000"
                        }
                    }
                }

                // Stepped 16-bit BIOS POST sequence
                Column {
                    visible: root.p >= 0.15 && !root.readyFlash
                    spacing: 2 * root.s
                    anchors {
                        fill: parent
                        leftMargin: 6 * root.s
                        rightMargin: 6 * root.s
                        topMargin: 5 * root.s
                        bottomMargin: 5 * root.s
                    }

                    Text {
                        text: "MEPHISTO-OS 16-BIT BIOS"
                        color: Theme.accent
                        font {
                            family: Theme.fontTitle
                            pixelSize: Theme.fontPx(9, Theme.fontTitle)
                            bold: true
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Math.max(1, Math.floor(root.s / 2))
                        color: Theme.accent
                        opacity: 0.35
                    }

                    Text {
                        visible: root.postLines >= 1
                        text: "> MEMORY CHECK ........ OK"
                        color: Theme.textDim
                        font {
                            family: Theme.fontBody
                            pixelSize: Theme.fontPx(13, Theme.fontBody)
                        }
                    }
                    Text {
                        visible: root.postLines >= 2
                        text: "> UMBRIEL GPU FX ...... OK"
                        color: Theme.textDim
                        font {
                            family: Theme.fontBody
                            pixelSize: Theme.fontPx(13, Theme.fontBody)
                        }
                    }
                    Text {
                        visible: root.postLines >= 3
                        text: "> PIPEWIRE AUDIO ...... OK"
                        color: Theme.textDim
                        font {
                            family: Theme.fontBody
                            pixelSize: Theme.fontPx(13, Theme.fontBody)
                        }
                    }
                    Text {
                        visible: root.postLines >= 4
                        text: "> DESKTOP SHELL ....... OK"
                        color: Theme.text
                        font {
                            family: Theme.fontBody
                            pixelSize: Theme.fontPx(13, Theme.fontBody)
                        }
                    }

                    // Chunky 16-bit stepped progress bar
                    Item {
                        width: parent.width
                        height: 6 * root.s

                        Rectangle {
                            color: Qt.rgba(0, 0, 0, 0.5)
                            border.width: Math.max(1, Math.floor(root.s / 2))
                            border.color: Theme.accent
                            anchors.fill: parent
                        }

                        Rectangle {
                            readonly property real frac: Math.max(0, Math.min(1, (root.p - 0.15) / 0.63))
                            readonly property int steps: Math.floor(frac * 16)
                            width: Math.round((parent.width - 2 * root.s) * (steps / 16.0))
                            color: Theme.accent
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                                margins: root.s
                            }
                        }
                    }
                }

                // Final WELCOME ★ splash (p >= 0.78)
                Column {
                    visible: root.readyFlash
                    spacing: 3 * root.s
                    anchors.centerIn: parent

                    Text {
                        text: "MEPHISTO-OS"
                        color: Theme.accent2
                        anchors.horizontalCenter: parent.horizontalCenter
                        font {
                            family: Theme.fontTitle
                            pixelSize: Theme.fontPx(18, Theme.fontTitle)
                            bold: true
                        }
                    }

                    Text {
                        text: I18n.t("ДОБРО ПОЖАЛОВАТЬ ★", "WELCOME ★")
                        color: Theme.text
                        anchors.horizontalCenter: parent.horizontalCenter
                        font {
                            family: Theme.fontBody
                            pixelSize: Theme.fontPx(13, Theme.fontBody)
                        }
                    }
                }
            }

            Image {
                source: root.art("crt_glare.png")
                sourceSize: Qt.size(104, 60)
                smooth: false
                mipmap: false
                anchors.fill: parent
            }
        }

        // Desk foreground (day & night)
        Image {
            source: root.art(Theme.dark ? "desk_scene.png" : "desk_scene_day.png")
            sourceSize: Qt.size(240, 136)
            smooth: false
            mipmap: false
            anchors.fill: parent
        }

        // Power LED: amber while booting, bright emerald when ready
        Rectangle {
            x: 165 * root.s
            y: 90 * root.s
            width: 4 * root.s
            height: 3 * root.s
            color: root.readyFlash ? "#6ef7c8" : "#ffd166"
            opacity: root.readyFlash ? 1.0 : (Math.floor(root.p * 24) % 2 === 0 ? 0.95 : 0.4)
        }

        // Coffee steam
        Image {
            x: 184 * root.s
            y: 62 * root.s
            width: 24 * root.s
            height: 28 * root.s
            source: root.art("steam_" + root.steamFrame + ".png")
            sourceSize: Qt.size(24, 28)
            smooth: false
            mipmap: false
        }

        // Cat waking up: sleep -> alert -> happy!
        Image {
            x: 96 * root.s
            y: -10 * root.s
            width: 48 * root.s
            height: 32 * root.s
            source: root.art(root.catSprite)
            sourceSize: Qt.size(48, 32)
            smooth: false
            mipmap: false
        }
    }

    BootWords {
        width: parent.width * 0.8
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.min(parent.height * 0.88, deskStage.y + deskStage.height + root.u * 10)
        size: parent.height * 0.04
        p: root.p
        until: 0.95
        ink: "#f4efff"
        dim: "#b8b3c8"
    }
}

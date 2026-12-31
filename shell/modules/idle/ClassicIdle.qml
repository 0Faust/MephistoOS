pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// MephistoOS Classic 16-bit Idle Screensaver — Cozy Night Desk in sleep mode:
// slow anti-burn-in drift, breathing sleep LED, steaming coffee mug, sleeping pixel cat,
// and a dim CRT terminal displaying live clock, date, and currently playing track.
Item {
    id: root

    readonly property int u: Theme.u
    readonly property int s: Math.max(2, Math.min(4, Math.floor(Math.min((width - 40) / 240, (height - 140) / 160))))
    property date now: new Date()
    property real secs: 0
    property int driftStep: 0

    readonly property real driftX: Math.round(Math.sin(driftStep * 1.1) * 10 * u)
    readonly property real driftY: Math.round(Math.cos(driftStep * 0.8) * 8 * u)
    readonly property string catSprite: (Math.floor(secs * 1.1) % 2 === 0) ? "cat_sleep_0.png" : "cat_sleep_1.png"
    readonly property int steamFrame: Math.floor(secs * 3.0) % 4

    function art(name) {
        return Qt.resolvedUrl("../../assets/classic/" + name);
    }

    function timeText() {
        return Qt.formatTime(now, "HH") + (now.getSeconds() % 2 ? " " : ":") + Qt.formatTime(now, "mm");
    }

    function dateText() {
        const isRu = I18n.t("ru", "en") === "ru";
        return Qt.locale(isRu ? "ru_RU" : "en_US").toString(now, "dddd, d MMMM");
    }

    NumberAnimation on secs {
        running: root.visible && !Motion.still
        from: 0
        to: 3600
        duration: 3600 * 1000
        loops: Animation.Infinite
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        onTriggered: {
            root.now = new Date();
            if (root.now.getSeconds() === 0)
                root.driftStep++;
        }
    }

    // ---- 18 slow twinkling pixel fireflies ----
    Repeater {
        model: root.visible ? 18 : 0
        delegate: Rectangle {
            required property int index
            readonly property real sx: ((index * 67 + 17) % 97) / 97.0
            readonly property real sy: ((index * 43 + 13) % 89) / 89.0
            readonly property real speed: 0.004 + (index % 4) * 0.002
            readonly property real phase: index * 1.51
            readonly property int pxSize: (index % 3 === 0 ? 2 : 1) * root.u
            x: Math.round(((sx + root.secs * speed * 0.03) % 1.0) * root.width)
            y: Math.round(((sy - root.secs * speed + 100.0) % 1.0) * root.height)
            width: pxSize
            height: pxSize
            color: index % 4 === 0 ? Theme.accent3 : index % 2 === 0 ? Theme.accent2 : Theme.text
            opacity: 0.08 + 0.30 * (0.5 + 0.5 * Math.sin(root.secs * (0.8 + (index % 3) * 0.25) + phase))
        }
    }

    // ---- Drifting CRT Desk Stage (anti-burn-in) ----
    Item {
        id: deskStage
        width: 240 * root.s
        height: 136 * root.s
        anchors {
            centerIn: parent
            horizontalCenterOffset: root.driftX
            verticalCenterOffset: root.driftY
        }

        Behavior on anchors.horizontalCenterOffset {
            NumberAnimation {
                duration: 1800
                easing.type: Easing.InOutSine
            }
        }
        Behavior on anchors.verticalCenterOffset {
            NumberAnimation {
                duration: 1800
                easing.type: Easing.InOutSine
            }
        }

        // Soft dimmed lamp ambient halo
        Item {
            readonly property real flicker: 0.92 + 0.08 * Math.sin(root.secs * 1.8)
            x: 31 * root.s
            y: 66 * root.s
            Rectangle {
                width: 80 * root.s
                height: 72 * root.s
                radius: 40 * root.s
                color: "#ffb84d"
                opacity: 0.04 * parent.flicker
                anchors.centerIn: parent
            }
            Rectangle {
                width: 50 * root.s
                height: 46 * root.s
                radius: 25 * root.s
                color: "#ffc766"
                opacity: 0.06 * parent.flicker
                anchors.centerIn: parent
            }
        }

        // Subtle phosphor aura
        Rectangle {
            x: 52 * root.s
            y: 8 * root.s
            width: 136 * root.s
            height: 92 * root.s
            radius: 16 * root.s
            color: Theme.accent
            opacity: 0.09
        }

        // ---- Live CRT Screensaver Screen (104 x 60 cutout at x=68, y=22) ----
        Item {
            id: crtScreen
            x: 68 * root.s
            y: 22 * root.s
            width: 104 * root.s
            height: 60 * root.s
            clip: true

            Rectangle {
                color: Theme.sunken
                anchors.fill: parent
            }

            Rectangle {
                color: Theme.accent
                opacity: 0.05
                anchors.fill: parent
            }

            Column {
                spacing: root.s
                opacity: 0.18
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

            Column {
                spacing: 3 * root.s
                anchors.centerIn: parent
                width: parent.width - 12 * root.s

                Text {
                    text: root.timeText()
                    color: Theme.text
                    anchors.horizontalCenter: parent.horizontalCenter
                    font {
                        family: Theme.fontTitle
                        pixelSize: Theme.fontPx(27, Theme.fontTitle)
                        bold: true
                    }
                }

                Text {
                    text: root.dateText()
                    color: Theme.textDim
                    anchors.horizontalCenter: parent.horizontalCenter
                    font {
                        family: Theme.fontBody
                        pixelSize: Theme.fontPx(13, Theme.fontBody)
                    }
                }

                Rectangle {
                    width: parent.width * 0.65
                    height: Math.max(1, Math.floor(root.s / 2))
                    color: Theme.accent
                    opacity: 0.3
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: Lyrics.playing && Lyrics.title
                        ? ("♪ " + Lyrics.title + (Lyrics.artist ? " — " + Lyrics.artist : ""))
                        : I18n.t("спящий режим · любая клавиша", "sleep mode · any key to wake")
                    color: Lyrics.playing && Lyrics.title ? Theme.accent : Theme.textDim
                    opacity: Lyrics.playing && Lyrics.title ? 0.95 : 0.7
                    font {
                        family: Theme.fontBody
                        pixelSize: Theme.fontPx(13, Theme.fontBody)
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

        // Desk foreground (day & night, slightly dimmed for cozy screensaver mood)
        Image {
            source: root.art(Theme.dark ? "desk_scene.png" : "desk_scene_day.png")
            sourceSize: Qt.size(240, 136)
            smooth: false
            mipmap: false
            opacity: 0.92
            anchors.fill: parent
        }

        // Soft breathing sleep-mode power LED
        Rectangle {
            x: 165 * root.s
            y: 90 * root.s
            width: 4 * root.s
            height: 3 * root.s
            color: "#5ce67e"
            opacity: 0.25 + 0.65 * (0.5 + 0.5 * Math.sin(root.secs * 1.6))
        }

        // Slow coffee steam
        Image {
            x: 184 * root.s
            y: 62 * root.s
            width: 24 * root.s
            height: 28 * root.s
            source: root.art("steam_" + root.steamFrame + ".png")
            sourceSize: Qt.size(24, 28)
            smooth: false
            mipmap: false
            opacity: 0.72
        }

        // Sleeping pixel cat on top of monitor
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
}

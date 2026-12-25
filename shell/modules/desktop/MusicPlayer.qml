import QtQuick
import qs.config
import qs.services
import qs.widgets

// The music widget's player (MusicWidget: M alone, L over the spectrum): cover, track and
// controls of the current MPRIS player.
// In hell (Theme.realm) the cover is the label of a burning record: a pixel disc
// that turns while the music plays, flames licking up from under it.
Item {
    id: root

    property string screenName
    property var widget
    property bool face: true
    readonly property var p: Lyrics.player
    property real pos: 0
    readonly property bool playing: !!p && p.isPlaying
    readonly property bool live: visible && face && !Shell.desktopCovered(screenName)
    readonly property bool cozyArt: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine
    readonly property var cassetteFrames: ["cassette_idle.png", "cassette_spin.png", "cassette_spin2.png", "cassette_spin3.png"]
    property int eqTick: 0
    property int reelFrame: 0

    function fmtTime(sec) {
        const s = Math.max(0, Math.floor(Number(sec) || 0));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    implicitWidth: Theme.u * 156
    implicitHeight: Theme.u * 48

    Timer {
        interval: 140
        running: root.live && root.cozyArt && (!root.p || !Lyrics.title) && idleCassetteHover.containsMouse && !Motion.still
        repeat: true
        onTriggered: root.reelFrame = (root.reelFrame + 1) % 4
    }

    Timer {
        interval: Motion.calm ? 360 : 220
        running: root.live && root.playing && !!root.p && !!Lyrics.title && !Motion.still && !Theme.hell
        repeat: true
        onTriggered: root.eqTick = (root.eqTick + 1) % 64
    }

    Timer {
        interval: 1000
        running: root.live && root.playing && !!root.p && !!Lyrics.title
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.p.positionChanged();
            root.pos = root.p.position;
        }
    }

    Column {
        visible: !root.p || !Lyrics.title
        anchors.centerIn: parent
        spacing: Theme.u * 3
        Image {
            visible: root.cozyArt
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.u * 40
            height: Theme.u * 26
            source: visible ? Qt.resolvedUrl("../../assets/classic/" + (idleCassetteHover.containsMouse ? root.cassetteFrames[root.reelFrame] : "cassette_idle.png")) : ""
            sourceSize: Qt.size(40, 26)
            smooth: false
            mipmap: false
            MouseArea {
                id: idleCassetteHover
                anchors.fill: parent
                hoverEnabled: true
            }
        }
        PxIcon {
            visible: Theme.hell || Theme.relic || Theme.mephisto
            anchors.horizontalCenter: parent.horizontalCenter
            name: "music"
            pixel: Math.max(1, Theme.u)
            ink: Theme.hell ? Theme.hellTextDim : Theme.textDim
            fill: Theme.hell ? Theme.hellRim : Theme.accent
            opacity: 0.65
        }
        PxText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Theme.hell ? I18n.t("тишина", "silence") : I18n.t("ничего не играет", "nothing is playing")
            color: Theme.hell ? Theme.hellTextDim : Theme.mix(Theme.textDim, Theme.text, 0.2)
        }
    }

    Column {
        visible: !!root.p && !!Lyrics.title
        anchors.fill: parent
        spacing: Theme.u * 4

        Row {
            width: parent.width
            height: Theme.u * 34
            spacing: Theme.u * 5

            Item {
                width: parent.height
                height: parent.height

                PxBox {
                    anchors.fill: parent
                    visible: !Theme.hell
                    sunken: true
                    color: Theme.sunken
                    edgeColor: Theme.relic ? Theme.relicGold : Theme.mix(Theme.edge, Theme.accent, 0.55)
                }
                Image {
                    id: coverArt
                    // heaven: crisp 1u accent-framed cover; hell: the record's label in the middle
                    readonly property int side: Theme.hell ? vinyl.labelPx * 2 : Theme.relic ? parent.width - Theme.u * 4 : parent.width - Theme.u * 2
                    anchors.centerIn: parent
                    width: side
                    height: side
                    source: root.p ? Lyrics.artUrl : ""
                    sourceSize: Qt.size(Theme.u * 24, Theme.u * 24)   // tiny source + no smoothing = pixel cover
                    fillMode: Image.PreserveAspectCrop
                    smooth: false
                    asynchronous: true
                }
                // Classic 4-frame clockwise spinning 16-bit cassette when track has no album cover
                Image {
                    visible: root.cozyArt && coverArt.status !== Image.Ready
                    anchors.centerIn: parent
                    width: 40
                    height: 26
                    source: visible ? Qt.resolvedUrl("../../assets/classic/" + (root.playing ? root.cassetteFrames[root.reelFrame] : "cassette_idle.png")) : ""
                    sourceSize: Qt.size(40, 26)
                    smooth: false
                    mipmap: false
                }

                // ---- hell: the record ----
                Canvas {
                    id: vinyl
                    readonly property int n: Math.max(8, Math.floor(width / Theme.u))   // art pixels across
                    readonly property int labelPx: Math.round(n * 0.22) * Theme.u
                    property int step: 0
                    visible: Theme.hell
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    onStepChanged: requestPaint()
                    onNChanged: requestPaint()
                    onVisibleChanged: if (visible)
                        requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        const u = width / n, c = (n - 1) / 2, R = n / 2 - 0.5, L = n * 0.22;
                        ctx.clearRect(0, 0, width, height);
                        const glint = step * Math.PI / 4;
                        for (let y = 0; y < n; y++)
                            for (let x = 0; x < n; x++) {
                                const dx = x - c, dy = y - c, r = Math.sqrt(dx * dx + dy * dy);
                                if (r > R || r <= L)
                                    continue;
                                let col = String(Theme.hellSunken);
                                if (r > R - 1)
                                    col = String(Theme.hellFaceAlt);
                                else if (Math.round(r) % 3 === 0)
                                    col = String(Theme.hellFace);
                                let a = Math.atan2(dy, dx) - glint;
                                a = Math.atan2(Math.sin(a), Math.cos(a));
                                if (Math.abs(a) < 0.28 && r > L + 1 && r < R - 1)
                                    col = String(Theme.hellRim);
                                if (r <= L + 1)
                                    col = String(Theme.hellBlood);
                                ctx.fillStyle = col;
                                ctx.fillRect(Math.round(x * u), Math.round(y * u), Math.ceil(u), Math.ceil(u));
                            }
                    }
                    Timer {
                        interval: 6000
                        repeat: true
                        running: vinyl.visible && root.playing && root.live
                        onTriggered: vinyl.step = (vinyl.step + 1) % 8
                    }
                }
            }

            Column {
                width: parent.width - parent.height - Theme.u * 5
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.u * 2
                PxText {
                    width: parent.width
                    text: Lyrics.title
                    color: Theme.hell ? Theme.hellText : Theme.text
                    elide: Text.ElideRight
                    font {
                        bold: !Theme.hell
                        family: Theme.hell ? Theme.fontHellText : Theme.fontBody
                        pixelSize: Theme.hell ? Theme.hellTextPx(Theme.fs) : Theme.sizeBody
                    }
                }
                PxText {
                    width: parent.width
                    text: Lyrics.artist
                    font.family: Theme.hell ? Theme.fontHellText : Theme.fontBody
                    font.pixelSize: Theme.hell ? Theme.hellTextPx(Theme.fs) : Theme.sizeBody
                    color: Theme.hell ? Theme.hellTextDim : Theme.textDim
                    elide: Text.ElideRight
                }
                Item {
                    width: parent.width
                    height: root.cozyArt ? 28 : Theme.u * 13
                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.u * 2
                        PxButton {
                            compact: true
                            hell: Theme.hell
                            icon: root.cozyArt ? "" : "prev"
                            iconPixel: Math.max(1, Theme.u - 1)
                            width: root.cozyArt ? 32 : implicitWidth
                            height: root.cozyArt ? 28 : implicitHeight
                            onClicked: root.p.previous()
                            Image {
                                visible: root.cozyArt
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: visible ? Qt.resolvedUrl("../../assets/classic/media_prev.png") : ""
                                sourceSize: Qt.size(24, 24)
                                smooth: false
                                mipmap: false
                            }
                        }
                        PxButton {
                            compact: true
                            hell: Theme.hell
                            icon: root.cozyArt ? "" : (root.playing ? "pause" : "play")
                            iconPixel: Math.max(1, Theme.u - 1)
                            width: root.cozyArt ? 32 : implicitWidth
                            height: root.cozyArt ? 28 : implicitHeight
                            onClicked: root.p.togglePlaying()
                            Image {
                                visible: root.cozyArt
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: visible ? Qt.resolvedUrl("../../assets/classic/" + (root.playing ? "media_pause.png" : "media_play.png")) : ""
                                sourceSize: Qt.size(24, 24)
                                smooth: false
                                mipmap: false
                            }
                        }
                        PxButton {
                            compact: true
                            hell: Theme.hell
                            icon: root.cozyArt ? "" : "next"
                            iconPixel: Math.max(1, Theme.u - 1)
                            width: root.cozyArt ? 32 : implicitWidth
                            height: root.cozyArt ? 28 : implicitHeight
                            onClicked: root.p.next()
                            Image {
                                visible: root.cozyArt
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: visible ? Qt.resolvedUrl("../../assets/classic/media_next.png") : ""
                                sourceSize: Qt.size(24, 24)
                                smooth: false
                                mipmap: false
                            }
                        }
                    }
                    // Compact live 6-bar mini pixel equalizer anchored right (never squished)
                    Row {
                        visible: !Theme.hell
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        spacing: Math.max(1, Theme.u)
                        height: Theme.u * 11
                        Repeater {
                            model: 6
                            Item {
                                id: eqBar
                                required property int index
                                readonly property int level: root.playing
                                    ? 2 + Math.floor(Math.abs(Math.sin(root.eqTick * 0.45 + index * 1.15) * 4.5 + Math.cos(root.eqTick * 0.28 - index * 0.8) * 1.5))
                                    : 1
                                readonly property int segs: Math.max(1, Math.min(5, level))
                                width: Theme.u * 2
                                height: parent.height
                                Column {
                                    anchors.bottom: parent.bottom
                                    spacing: 1
                                    Repeater {
                                        model: eqBar.segs
                                        Rectangle {
                                            required property int index
                                            width: eqBar.width
                                            height: Math.max(2, Theme.u)
                                            color: Theme.mix(Theme.accent, "#ffffff", (index / 4) * 0.22)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Full-width bottom progress bar + time readout
        Row {
            width: parent.width
            spacing: Theme.u * 3
            PxBox {
                width: parent.width - (timeLbl.visible ? timeLbl.implicitWidth + parent.spacing : 0)
                anchors.verticalCenter: parent.verticalCenter
                height: root.cozyArt ? Theme.u * 6 : Theme.u * 4
                sunken: !root.cozyArt
                flat: root.cozyArt
                outline: !root.cozyArt
                hell: Theme.hell
                color: Theme.hell ? Theme.hellSunken : Theme.sunken
                BorderImage {
                    visible: root.cozyArt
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
                Item {
                    anchors.fill: parent
                    anchors.margins: root.cozyArt ? Theme.u : 0
                    Rectangle {
                        height: parent.height
                        width: root.p && root.p.length > 0 ? parent.width * Math.min(1, root.pos / root.p.length) : 0
                        color: Theme.hell ? Theme.hellBlood : Theme.relic ? Theme.relicCrimson : Theme.accent
                        Rectangle {
                            visible: root.cozyArt
                            width: parent.width
                            height: Math.max(1, Math.round(Theme.u / 2))
                            color: "#ffffff"
                            opacity: 0.38
                        }
                        Rectangle {
                            visible: !Theme.hell && parent.width >= Theme.u
                            x: parent.width - Theme.u
                            width: Theme.u
                            height: parent.height
                            color: Theme.relic ? Theme.relicGold : Theme.mix(Theme.accent, "#ffffff", 0.45)
                        }
                    }
                }
            }
            PxText {
                id: timeLbl
                visible: !Theme.hell && !!root.p && root.p.length > 0
                anchors.verticalCenter: parent.verticalCenter
                kind: "tiny"
                dim: true
                text: root.fmtTime(root.pos) + " / " + root.fmtTime(root.p ? root.p.length : 0)
            }
        }
    }
}

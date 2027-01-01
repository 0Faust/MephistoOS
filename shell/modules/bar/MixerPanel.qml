pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The volume mixer on the bar. One fixed size: devices on top, programs in a scrolling
// list below — the window no longer grows and shrinks (and jumps around its anchor)
// whenever a program starts or stops playing, or MephistoOS clicks (Audio.appStreams).
BarPopup {
    id: root

    title: I18n.exe(I18n.t("звук", "audio"))
    panelId: "mixer"
    icon: "speaker"
    contentWidth: Theme.u * 176
    contentHeight: Theme.u * 236

    readonly property int rowH: Theme.u * 12
    readonly property bool cozyCards: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark

    Column {
        id: col
        width: parent.width
        spacing: Theme.u * 4

        // Framed cozy Output card
        PxBox {
            width: parent.width
            height: outCol.implicitHeight + Theme.u * 6
            flat: true
            outline: !root.cozyCards
            edgeColor: Theme.edge
            color: Theme.well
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
                visible: !root.cozyCards && !Theme.mosaic
                color: Qt.rgba(0, 0, 0, 0)
                border.width: 1
                border.color: Qt.alpha(Theme.text, 0.20)
                anchors {
                    fill: parent
                    margins: 1
                }
            }
            Column {
                id: outCol
                spacing: Theme.u * 3
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: Theme.u * 3
                }
                PxText {
                    kind: "tiny"
                    color: Theme.textDim
                    font.bold: true
                    text: (Theme.mosaic ? I18n.t("Выход", "Output") : I18n.t("ВЫХОД", "OUTPUT"))
                }
                PxCombo {
                    width: parent.width
                    model: Audio.sinks.map(n => ({
                                "label": Audio.nodeName(n),
                                "value": n.id
                            }))
                    currentValue: Audio.sink ? Audio.sink.id : -1
                    onActivated: v => Audio.setDefaultSink(Audio.sinks.find(n => n.id === v))
                }
                Row {
                    width: parent.width
                    height: root.rowH
                    spacing: Theme.u * 3
                    PxButton {
                        compact: true
                        quietChecked: root.cozyCards
                        width: root.cozyCards ? 28 : implicitWidth
                        height: root.cozyCards ? 26 : implicitHeight
                        anchors.verticalCenter: parent.verticalCenter
                        icon: Audio.muted ? "speakerMute" : "speaker"
                        checked: Audio.muted
                        onClicked: Audio.toggleMute()
                    }
                    PxSlider {
                        width: parent.width - Theme.u * 20
                        anchors.verticalCenter: parent.verticalCenter
                        from: 0
                        to: 1.5
                        value: Audio.volume
                        valueScale: 100
                        suffix: "%"
                        onMoved: v => Audio.setVolume(v)
                    }
                }
            }
        }

        // Framed cozy Microphone card
        PxBox {
            width: parent.width
            height: micCol.implicitHeight + Theme.u * 6
            flat: true
            outline: !root.cozyCards
            edgeColor: Theme.edge
            color: Theme.well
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
                visible: !root.cozyCards && !Theme.mosaic
                color: Qt.rgba(0, 0, 0, 0)
                border.width: 1
                border.color: Qt.alpha(Theme.text, 0.20)
                anchors {
                    fill: parent
                    margins: 1
                }
            }
            Column {
                id: micCol
                spacing: Theme.u * 3
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: Theme.u * 3
                }
                PxText {
                    kind: "tiny"
                    color: Theme.textDim
                    font.bold: true
                    text: (Theme.mosaic ? I18n.t("Микрофон", "Microphone") : I18n.t("МИКРОФОН", "MICROPHONE"))
                }
                PxCombo {
                    width: parent.width
                    enabled: Audio.sources.length > 1
                    model: Audio.sources.map(n => ({
                                "label": Audio.nodeName(n),
                                "value": n.id
                            }))
                    currentValue: Audio.source ? Audio.source.id : -1
                    onActivated: v => Audio.setDefaultSource(Audio.sources.find(n => n.id === v))
                }
                Row {
                    width: parent.width
                    height: root.rowH
                    spacing: Theme.u * 3
                    PxButton {
                        compact: true
                        quietChecked: root.cozyCards
                        width: root.cozyCards ? 28 : implicitWidth
                        height: root.cozyCards ? 26 : implicitHeight
                        anchors.verticalCenter: parent.verticalCenter
                        icon: Audio.micMuted ? "micMute" : "mic"
                        checked: Audio.micMuted
                        onClicked: Audio.toggleMic()
                    }
                    PxSlider {
                        width: parent.width - Theme.u * 20
                        anchors.verticalCenter: parent.verticalCenter
                        from: 0
                        to: 1.5
                        value: Audio.micVolume
                        valueScale: 100
                        suffix: "%"
                        onMoved: v => {
                            if (Audio.source && Audio.source.audio)
                                Audio.source.audio.volume = v;
                        }
                    }
                }
                // live input level: talk and watch it move (only measured while this is open)
                Row {
                    width: parent.width
                    height: root.rowH
                    spacing: Theme.u * 3
                    PxIcon {
                        name: micLevel.clipping ? "warn" : "mic"
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: Audio.micMuted ? 0.4 : 1
                    }
                    PxLevelMeter {
                        id: micLevel
                        width: parent.width - Theme.u * 34
                        anchors.verticalCenter: parent.verticalCenter
                        node: Audio.source
                        active: root.visible
                        opacity: Audio.micMuted ? 0.4 : 1
                    }
                    PxText {
                        width: Theme.u * 20
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        kind: "tiny"
                        dim: !micLevel.clipping
                        color: micLevel.clipping ? Theme.danger : Theme.textDim
                        text: Audio.micMuted ? I18n.t("выкл", "muted") : micLevel.db > -90 ? Math.round(micLevel.db) + " dB" : "—"
                    }
                }
            }
        }
        PxText {
            kind: "tiny"
            color: Theme.textDim
            font.bold: true
            text: (Theme.mosaic ? I18n.t("Приложения", "Applications") : I18n.t("ПРИЛОЖЕНИЯ", "APPLICATIONS")) + (Audio.appStreams.length ? "  ·  " + Audio.appStreams.length : "")
        }
    }

    // the programs: the rest of the window, scrolling when there are many
    PxBox {
        y: col.height + Theme.u * 3
        width: parent.width
        height: root.contentHeight - y
        sunken: !root.cozyCards
        flat: root.cozyCards
        outline: !root.cozyCards
        color: Theme.mix(Theme.sunken, Theme.face, 0.5)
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

        PxText {
            visible: Audio.appStreams.length === 0
            anchors.centerIn: parent
            text: I18n.t("сейчас ничего не звучит", "No audio is playing")
            dim: true
        }
        PxScroll {
            id: apps
            anchors.fill: parent
            anchors.margins: Theme.u * 3
            contentHeight: list.implicitHeight
            Column {
                id: list
                width: apps.flick.width
                spacing: Theme.u * 3
                Repeater {
                    model: Audio.appStreams
                    Column {
                        id: s
                        required property var modelData
                        width: list.width
                        spacing: Theme.u
                        Row {
                            width: parent.width
                            spacing: Theme.u * 2
                            PxText {
                                width: Audio.sinks.length > 1 ? parent.width - Theme.u * 38 : parent.width
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: Audio.streamName(s.modelData)
                                dim: true
                            }
                            PxButton {
                                visible: Audio.sinks.length > 1
                                compact: true
                                width: Theme.u * 36
                                text: Audio.nodeName(Audio.sinks[Audio.streamSinkIndex(s.modelData)])
                                onClicked: Audio.cycleStreamSink(s.modelData)
                            }
                        }
                        Row {
                            width: parent.width
                            height: root.rowH
                            spacing: Theme.u * 3
                            PxButton {
                                compact: true
                                quietChecked: root.cozyCards
                                anchors.verticalCenter: parent.verticalCenter
                                checked: !!(s.modelData.audio && s.modelData.audio.muted)
                                icon: s.modelData.audio && s.modelData.audio.muted ? "speakerMute" : "speaker"
                                onClicked: if (s.modelData.audio)
                                    s.modelData.audio.muted = !s.modelData.audio.muted
                            }
                            PxSlider {
                                width: parent.width - Theme.u * 20
                                anchors.verticalCenter: parent.verticalCenter
                                from: 0
                                to: 1.5
                                // a stream not bound yet reads 0: keep the slider still until it is
                                enabled: !!s.modelData.audio
                                value: s.modelData.audio ? s.modelData.audio.volume : 1
                                valueScale: 100
                                suffix: "%"
                                onMoved: v => {
                                    if (s.modelData.audio)
                                        s.modelData.audio.volume = v;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

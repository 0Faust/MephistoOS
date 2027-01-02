pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Qt.labs.folderlistmodel
import qs.config
import qs.services
import qs.widgets

// What a live tile of Mosaic's Start shows (modules/bar/StartTileBoard): `what` is «~clock» and so
// on, `size` "medium" (2×2 cells) | "wide" (4×2) | "large" (4×4). It is made with Start and gone
// with it: nothing here works while Start is closed.
Item {
    id: root

    required property Item host
    required property string what
    required property string size
    readonly property bool medium: size === "medium"
    readonly property bool large: size === "large"

    Loader {
        anchors.fill: parent
        anchors.margins: root.what === "~photo" ? 0 : root.host.px(12)
        sourceComponent: ({ "~clock": clock, "~weather": weather, "~event": event, "~agents": agents, "~music": music, "~battery": battery, "~load": load, "~photo": photo })[root.what] || null
    }

    component Words: PxText {
        width: parent ? parent.width : implicitWidth
        elide: Text.ElideRight
    }
    // a word, the big one, a word
    component Lines: Item {
        id: lines
        property string over: ""
        property string big: ""
        property string under: ""
        property string icon: ""
        height: root.large ? root.host.px(102) : parent ? parent.height : 0
        width: parent ? parent.width : 0
        Words {
            text: lines.over
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.host.px(root.medium ? 6 : 10)
            PxIcon {
                visible: lines.icon !== ""
                name: lines.icon || "cloud"
                exactPixel: (root.medium ? 2.2 : 2.8) * Theme.fs
                anchors.verticalCenter: parent.verticalCenter
            }
            PxText {
                kind: root.medium ? "big" : "huge"
                text: lines.big
            }
        }
        Words {
            anchors.bottom: parent.bottom
            text: lines.under
        }
    }
    // one event: an accent stroke, its name and when
    component EventLine: Row {
        id: line
        property var e: null
        visible: !!e
        spacing: root.host.px(8)
        Rectangle {
            width: 3
            height: words.height
            radius: 1.5
            color: Theme.accent
        }
        Column {
            id: words
            width: line.width - root.host.px(11)
            Words {
                font.weight: Font.DemiBold
                text: line.e ? line.e.text : ""
            }
            Words {
                dim: true
                kind: "tiny"
                text: line.e ? root.dayOf(line.e.at) : ""
            }
        }
    }
    function dayOf(ms) {
        const d = new Date(ms), now = tick.date;
        const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(now.getFullYear(), now.getMonth(), now.getDate())) / 864e5);
        const day = days === 0 ? I18n.t("сегодня", "today") : days === 1 ? I18n.t("завтра", "tomorrow") : I18n.locale.toString(d, days < 7 ? "dddd" : I18n.english ? "MMMM d" : "d MMMM");
        return day + ", " + I18n.time(d, false);
    }
    function till(ms) {
        const min = Math.max(0, Math.round((ms - tick.date.getTime()) / 60000));
        if (min < 1)
            return I18n.t("сейчас", "now");
        const h = Math.floor(min / 60), days = Math.floor(h / 24);
        return I18n.t("через ", "in ") + (days ? days + I18n.t(" дн", " d") : h ? h + I18n.t(" ч", " h") + (h < 6 && min % 60 ? " " + min % 60 + I18n.t(" мин", " min") : "") : min + I18n.t(" мин", " min"));
    }

    Component {
        id: clock
        Column {
            spacing: root.host.px(14)
            Lines {
                over: I18n.locale.toString(tick.date, "dddd")
                big: I18n.time(tick.date, false)
                under: I18n.locale.toString(tick.date, I18n.english ? "MMMM d" : "d MMMM")
            }
            Repeater {
                model: root.large ? Math.min(3, StartTiles.events.length) : 0
                EventLine {
                    required property int index
                    width: parent.width
                    e: StartTiles.events[index] || null
                }
            }
            Words {
                visible: root.large && !StartTiles.events.length
                dim: true
                text: I18n.t("Событий впереди нет", "No events ahead")
            }
        }
    }
    Component {
        id: weather
        Item {
            id: sky
            readonly property var now: Forecast.now
            readonly property var next: now && now.next ? now.next.slice(0, 5) : []
            Lines {
                over: Forecast.place && Forecast.place.name ? Forecast.place.name : I18n.t("Погода", "Weather")
                icon: sky.now ? Forecast.icon(sky.now.code, sky.now.day) : ""
                big: sky.now ? Forecast.deg(sky.now.temp) : ""
                under: sky.now ? Forecast.words(sky.now.code) + (root.medium || sky.now.wind === undefined ? "" : I18n.t(", ветер ", ", wind ") + Math.round(sky.now.wind) + I18n.t(" м/с", " m/s")) : ""
            }
            Row {
                visible: root.large
                anchors.bottom: parent.bottom
                width: parent.width
                Repeater {
                    model: sky.next
                    Column {
                        id: day
                        required property var modelData
                        width: parent.width / Math.max(1, sky.next.length)
                        spacing: root.host.px(5)
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            kind: "tiny"
                            dim: true
                            text: I18n.locale.toString(new Date(day.modelData.at + "T12:00:00"), "ddd")
                        }
                        PxIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: Forecast.icon(day.modelData.code, true)
                            exactPixel: 1.8 * Theme.fs
                        }
                        PxText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Forecast.deg(day.modelData.max)
                        }
                    }
                }
            }
        }
    }
    Component {
        id: event
        Item {
            Words {
                dim: true
                text: I18n.t("Ближайшее", "Next")
            }
            Column {
                y: root.large ? root.host.px(34) : Math.round((parent.height - height) / 2)
                width: parent.width
                spacing: root.host.px(12)
                Repeater {
                    model: Math.min(root.large ? 4 : 1, StartTiles.events.length)
                    EventLine {
                        required property int index
                        width: parent.width
                        e: StartTiles.events[index] || null
                    }
                }
            }
            Words {
                anchors.bottom: parent.bottom
                dim: true
                text: StartTiles.events.length ? root.till(StartTiles.events[0].at) : ""
            }
        }
    }
    Component {
        id: agents
        Item {
            Component.onCompleted: AiAgents.viewers++
            Component.onDestruction: AiAgents.viewers--
            Words {
                dim: true
                text: I18n.t("Агенты ИИ", "AI agents")
            }
            Column {
                y: root.host.px(28)
                width: parent.width
                spacing: root.host.px(4)
                Repeater {
                    model: AiAgents.agents.slice(0, root.large ? 6 : 2)
                    Rectangle {
                        id: agent
                        required property var modelData
                        readonly property bool calls: modelData.state === "waiting" || modelData.state === "error"
                        width: parent.width
                        height: root.host.px(32)
                        radius: 6
                        color: agentArea.containsMouse ? Qt.alpha(Theme.text, 0.1) : "transparent"
                        PxIcon {
                            id: mark
                            x: root.host.px(2)
                            anchors.verticalCenter: parent.verticalCenter
                            name: agent.calls ? "warn" : agent.modelData.state === "working" ? "play" : agent.modelData.state === "done" ? "check" : "bot"
                            ink: agent.modelData.state === "error" ? Theme.danger : agent.calls ? Theme.accent : Theme.text
                            exactPixel: 1.4 * Theme.fs
                        }
                        Words {
                            x: root.host.px(26)
                            width: parent.width - x - root.host.px(4)
                            anchors.verticalCenter: parent.verticalCenter
                            text: AiAgents.nameOf(agent.modelData.agent) + (root.medium ? "" : "  " + AiAgents.stateText(agent.modelData) + (agent.modelData.state === "working" ? " " + AiAgents.timeText(agent.modelData) : ""))
                        }
                        MouseArea {
                            id: agentArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.host.act(() => AiAgents.goTo(agent.modelData))
                        }
                    }
                }
            }
        }
    }
    Component {
        id: music
        Item {
            id: song
            readonly property bool art: Lyrics.artUrl !== ""
            ClippingRectangle {
                id: cover
                visible: song.art
                width: root.large ? root.host.px(146) : root.medium ? root.host.px(56) : parent.height
                height: width
                radius: 6
                color: Theme.softCard
                Image {
                    anchors.fill: parent
                    source: Lyrics.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(Math.ceil(cover.width * 2), Math.ceil(cover.width * 2))
                }
            }
            Column {
                id: names
                x: song.art && !root.medium && !root.large ? cover.width + root.host.px(12) : 0
                y: !song.art ? 0 : root.large ? cover.height + root.host.px(8) : root.medium ? parent.height - height : 0
                width: parent.width - x
                Words {
                    font.weight: Font.DemiBold
                    text: Lyrics.title
                }
                Words {
                    dim: true
                    text: Lyrics.artist
                }
            }
            Row {
                visible: !root.medium || !song.art
                x: root.large ? parent.width - width : names.x
                anchors.bottom: parent.bottom
                spacing: root.host.px(4)
                Repeater {
                    model: [["prev", () => Lyrics.player.previous(), I18n.t("Предыдущая", "Previous")], [Lyrics.playing ? "pause" : "play", () => Lyrics.player.togglePlaying(), I18n.t("Играть или пауза", "Play or pause")], ["next", () => Lyrics.player.next(), I18n.t("Следующая", "Next")]]
                    PxButton {
                        required property var modelData
                        width: root.host.px(34)
                        height: width
                        flat: true
                        icon: modelData[0]
                        Accessible.name: modelData[2]
                        onClicked: if (Lyrics.player)
                            modelData[1]()
                    }
                }
            }
        }
    }
    Component {
        id: battery
        Lines {
            over: I18n.t("Батарея", "Battery")
            icon: Power.charging ? "bolt" : "battery"
            big: Power.percent + "%"
            under: Power.secondsLeft > 0 ? (root.medium ? "" : Power.charging ? I18n.t("полная через ", "full in ") : I18n.t("хватит на ", "lasts ")) + Power.duration(Power.secondsLeft) : Power.statusText
        }
    }
    Component {
        id: load
        Item {
            id: busy
            property real cpu: 0
            property real ram: 0
            property var was: null
            FileView {
                id: stat
                path: "/proc/stat"
                printErrors: false
                onLoaded: {
                    const v = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
                    const now = { "all": v.reduce((a, b) => a + b, 0), "idle": v[3] + v[4] };
                    if (busy.was && now.all > busy.was.all)
                        busy.cpu = 1 - (now.idle - busy.was.idle) / (now.all - busy.was.all);
                    busy.was = now;
                }
            }
            FileView {
                id: mem
                path: "/proc/meminfo"
                printErrors: false
                onLoaded: {
                    const of = k => Number((text().match(new RegExp(k + ":\\s+(\\d+)")) || [0, 0])[1]);
                    busy.ram = of("MemTotal") ? 1 - of("MemAvailable") / of("MemTotal") : 0;
                }
            }
            Timer {
                interval: busy.was ? 2000 : 400
                running: busy.visible && root.host.awake
                repeat: true
                triggeredOnStart: true
                onTriggered: {
                    stat.reload();
                    mem.reload();
                }
            }
            Words {
                dim: true
                text: I18n.t("Загрузка", "Load")
            }
            Column {
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: root.host.px(10)
                Repeater {
                    model: [[I18n.t("Процессор", "Processor"), "cpu"], [I18n.t("Память", "Memory"), "ram"]]
                    Column {
                        id: meter
                        required property var modelData
                        readonly property real part: busy[modelData[1]]
                        width: parent.width
                        spacing: root.host.px(5)
                        Words {
                            kind: "tiny"
                            text: meter.modelData[0] + " " + Math.round(meter.part * 100) + "%"
                        }
                        Rectangle {
                            width: parent.width
                            height: 4
                            radius: 2
                            color: Qt.alpha(Theme.text, 0.14)
                            Rectangle {
                                width: Math.max(4, parent.width * meter.part)
                                height: 4
                                radius: 2
                                color: Theme.accent
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: photo
        ClippingRectangle {
            id: frame
            radius: 6
            color: "transparent"
            FolderListModel {
                id: files
                folder: Config.bar.startPhotos ? "file://" + encodeURI(Config.bar.startPhotos).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
                nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.avif"]
                showDirs: false
                caseSensitive: false
                onStatusChanged: frame.another()
            }
            property url shown: ""
            function another() {
                shown = files.status === FolderListModel.Ready && files.count ? files.get(Math.floor(Math.random() * files.count), "fileUrl") : "";
            }
            Connections {
                target: root.host
                function onOpened() {
                    frame.another();
                }
            }
            Image {
                anchors.fill: parent
                source: frame.shown
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                autoTransform: true
                sourceSize: Qt.size(Math.ceil(frame.width * 1.5), 0)
            }
            PxText {
                visible: frame.shown.toString() === ""
                anchors.centerIn: parent
                width: parent.width - root.host.px(24)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                dim: true
                text: I18n.t("В папке нет фотографий", "No photos in the folder")
            }
        }
    }
    SystemClock {
        id: tick
        precision: SystemClock.Minutes
    }
}

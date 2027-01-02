pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// «Now» at the top of the AI centre: the agents, what each is doing, its window (services/AiAgents)
Column {
    id: root

    property int maxHeight: Theme.u * 80
    property string asking: ""      // the agent whose settings are about to be changed

    signal jumped

    spacing: Theme.u * 2

    Component.onCompleted: AiAgents.viewers++
    Component.onDestruction: AiAgents.viewers--

    PxText {
        kind: "tiny"
        dim: true
        text: I18n.t("Сейчас", "Now")
    }
    PxText {
        visible: AiAgents.agents.length === 0
        text: I18n.t("Агенты не работают", "No agents running")
    }
    Flickable {
        width: parent.width
        height: Math.min(contentHeight, root.maxHeight)
        visible: AiAgents.agents.length > 0
        contentHeight: rows.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: contentHeight > height
        Column {
            id: rows
            width: parent.width
            spacing: Theme.u * 2
            Repeater {
                model: AiAgents.agents
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool calls: modelData.state === "waiting" || modelData.state === "error"
                    readonly property var exact: AiAgents.exact[modelData.agent] || null
                    readonly property int window: AiAgents.windowOf(modelData)
                    width: rows.width
                    height: Theme.u * 19
                    radius: Theme.radius
                    color: Theme.plates !== "" ? "transparent" : Theme.face
                    border.width: Theme.plates !== "" ? 0 : 1
                    border.color: calls ? Theme.accent : Theme.edge
                    SkinPlate {
                        visible: Theme.plates !== ""
                        anchors.fill: parent
                        plate: "key"
                    }
                    PxIcon {
                        id: sign
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                        name: ({
                                "waiting": "help",
                                "error": "warn",
                                "working": "play",
                                "done": "check",
                                "stopped": "close"
                            })[row.modelData.state] || "bot"
                    }
                    Column {
                        anchors.left: sign.right
                        anchors.leftMargin: Theme.u * 4
                        anchors.right: state.left
                        anchors.rightMargin: Theme.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                        PxText {
                            width: parent.width
                            elide: Text.ElideRight
                            font.bold: true
                            text: AiAgents.nameOf(row.modelData.agent)
                        }
                        PxText {
                            width: parent.width
                            elide: Text.ElideRight
                            kind: "tiny"
                            dim: true
                            text: AiAgents.about(row.modelData)
                        }
                    }
                    Column {
                        id: state
                        anchors.right: keys.left
                        anchors.rightMargin: Theme.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                        PxText {
                            anchors.right: parent.right
                            font.bold: row.calls
                            text: AiAgents.stateText(row.modelData)
                        }
                        PxText {
                            visible: text !== ""
                            anchors.right: parent.right
                            kind: "tiny"
                            dim: true
                            text: AiAgents.timeText(row.modelData)
                        }
                    }
                    Row {
                        id: keys
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.u * 3
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.u * 2
                        PxButton {
                            visible: !!row.exact
                            compact: true
                            icon: row.exact && row.exact.on ? "check" : ""
                            text: I18n.t("Точнее", "Exact")
                            onClicked: root.asking = root.asking === row.modelData.agent ? "" : row.modelData.agent
                        }
                        PxButton {
                            visible: row.window >= 0
                            compact: true
                            text: I18n.t("К окну", "Go to window")
                            onClicked: {
                                AiAgents.goTo(row.modelData);
                                root.jumped();
                            }
                        }
                    }
                }
            }
        }
    }
    // «Exact»: what will be changed is said before it is
    Column {
        id: ask
        readonly property var how: AiAgents.exact[root.asking] || null
        visible: !!how
        width: parent.width
        spacing: Theme.u * 2
        PxText {
            width: parent.width
            wrapMode: Text.Wrap
            text: AiAgents.exactText(root.asking)
        }
        PxText {
            visible: AiAgents.hookError !== ""
            width: parent.width
            wrapMode: Text.Wrap
            kind: "tiny"
            text: I18n.t("Не получилось, файл не тронут: ", "It did not work, the file is as it was: ") + AiAgents.hookError
        }
        Row {
            spacing: Theme.u * 2
            PxButton {
                compact: true
                enabled: !AiAgents.hookBusy
                accent: !(ask.how && ask.how.on)
                text: ask.how && ask.how.on ? I18n.t("Убрать", "Remove") : I18n.t("Добавить", "Add")
                onClicked: AiAgents.setExact(root.asking, !ask.how.on)
            }
            PxButton {
                compact: true
                text: I18n.t("Закрыть", "Close")
                onClicked: root.asking = ""
            }
        }
    }
}

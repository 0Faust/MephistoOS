pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

// Compact taskbar button that groups AI companion / LLM bar plugins into one tabbed popup.
PxButton {
    id: root

    property bool above: true
    property bool vertical: false
    property string screenName: ""
    property var barWindow: null
    property string activeId: ""

    readonly property var plugins: BarLayout.aiPlugins
    readonly property var activePlugin: plugins.find(p => p.id === activeId) || (plugins.length ? plugins[0] : null)
    readonly property bool barOpen: pop.visible
    readonly property string barTip: I18n.t("Нейросети", "AI") + (plugins.length ? ": " + plugins.map(p => shortName(p)).join(", ") : "")

    function shortName(p) {
        if (!p)
            return "";
        const raw = I18n.label(p.name) || p.id;
        return raw.replace(/\s+Companion$/i, "").trim();
    }

    Accessible.name: I18n.t("Нейросети", "AI")
    Accessible.description: plugins.map(p => shortName(p)).join(", ")

    compact: true
    flat: !Theme.barKeyFrame
    icon: "bot"
    iconSource: Theme.mephisto && !barInk ? Qt.resolvedUrl("../../../assets/mephisto/tray/ai_daemon.png") : ""
    text: !vertical && plugins.length > 1 && !(Theme.mosaic && !barInk) ? String(plugins.length) : ""
    checked: pop.visible
    onClicked: pop.toggle()

    LazyPopup {
        id: pop
        panelId: "ai-group"
        anchorItem: root
        warm: root.hovered
        BarPopup {
            id: popup
            panelId: "ai-group"
            anchorItem: root
            above: root.above
            title: I18n.t("Нейросети", "AI")
            icon: "bot"
            contentWidth: Theme.u * 196
            contentHeight: Theme.u * 224

            Column {
                anchors.fill: parent
                spacing: Theme.u * 3

                Flow {
                    id: tabBar
                    width: parent.width
                    spacing: Theme.u * 2
                    Repeater {
                        model: root.plugins
                        PxButton {
                            id: tabBtn
                            required property var modelData
                            compact: true
                            icon: modelData.icon || "bot"
                            text: root.shortName(modelData)
                            checked: !!root.activePlugin && root.activePlugin.id === modelData.id
                            onClicked: root.activeId = modelData.id
                        }
                    }
                }

                PxBox {
                    width: parent.width
                    height: Math.max(Theme.u * 60, parent.height - tabBar.height - Theme.u * 6)
                    flat: true
                    outline: true
                    edgeColor: Theme.edge
                    color: Theme.mix(Theme.sunken, Theme.face, 0.28)
                    Rectangle {
                        color: Qt.rgba(0, 0, 0, 0)
                        border.width: 1
                        border.color: Qt.alpha(Theme.hi, 0.28)
                        anchors {
                            fill: parent
                            margins: 1
                        }
                    }
                    PxScroll {
                        id: scroll
                        contentHeight: panelLoader.item ? panelLoader.item.implicitHeight : Theme.u * 40
                        anchors {
                            fill: parent
                            margins: Theme.u * 3
                        }

                    Loader {
                        id: panelLoader
                        width: scroll.width
                        property int stage: 0
                        readonly property var cur: root.activePlugin

                        function loadPlugin() {
                            source = "";
                            stage = 0;
                            if (!cur)
                                return;
                            setSource(Plugins.url(cur, "Panel.qml"), {
                                "plugin": Plugins.context(cur)
                            });
                        }

                        onCurChanged: loadPlugin()
                        Component.onCompleted: loadPlugin()
                        onStatusChanged: {
                            if (!cur)
                                return;
                            if (status === Loader.Error) {
                                if (stage === 0 && cur.sidebarWidget) {
                                    stage = 1;
                                    setSource(Plugins.url(cur, cur.sidebarWidget), {
                                        "plugin": Plugins.context(cur)
                                    });
                                } else if (stage <= 1 && cur.barWidget) {
                                    stage = 2;
                                    setSource(Plugins.url(cur, cur.barWidget), {
                                        "plugin": Plugins.context(cur),
                                        "screenName": root.screenName,
                                        "barWindow": root.barWindow
                                    });
                                }
                            } else if (status === Loader.Ready && item && stage < 2) {
                                item.width = Qt.binding(() => scroll.width);
                            }
                        }
                    }
                    }
                }
            }
        }
    }
}

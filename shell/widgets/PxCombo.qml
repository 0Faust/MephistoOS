import QtQuick
import QtQuick.Templates as T
import qs.config
import qs.services
import "A11y.js" as A11y

// Dropdown. model: array of strings or {label, value, icon}.
Item {
    id: root
    // inside the P5 settings window: its colours (Theme.tone)
    readonly property bool p5: settingsSkin === "p5"

    property var model: []
    property var currentValue
    property string placeholder: "—"
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    signal activated(var value)

    Accessible.role: Accessible.ComboBox
    Accessible.name: A11y.rowLabel(root)
    Accessible.description: currentLabel
    Accessible.focusable: true
    Accessible.onPressAction: popup.opened ? popup.close() : popup.open()
    Keys.enabled: activeFocusOnTab
    Keys.onReturnPressed: popup.open()
    Keys.onEnterPressed: popup.open()
    Keys.onSpacePressed: popup.open()

    function choose(picked) {
        // Keep the owner's binding when it accepts the value (issue #15).
        activated(picked);
        if (currentValue !== picked)
            currentValue = picked;
        popup.close();
    }
    Rectangle {
        anchors.fill: parent
        z: 1
        visible: root.activeFocusOnTab && root.activeFocus
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
    }

    readonly property var items: (model || []).map(m => typeof m === "object" ? m : {
                label: String(m),
                value: m
            })
    readonly property int currentIndex: items.findIndex(i => i.value === currentValue)
    readonly property string currentLabel: currentIndex >= 0 ? items[currentIndex].label : placeholder

    // in a box marked fixedWidth (SettingRow's control column) no wider than it, as PxSegmented
    implicitWidth: parent && parent.fixedWidth === true ? Math.min(Theme.u * 100, parent.width) : Theme.u * 100
    implicitHeight: Theme.sizeBody + Theme.u * 10

    readonly property bool plated: Theme.plates !== "" && !root.p5
    readonly property bool serpCombo: Theme.smooth && !Theme.hell && !root.p5

    PxBox {
        visible: !root.serpCombo
        anchors.fill: parent
        sunken: true
        color: Theme.toneOf(root.settingsSkin, "sunken")
        edgeColor: popup.opened ? Theme.accent : Theme.toneOf(root.settingsSkin, "edge")
    }
    // Serpantinum Liquid Glass rounded dropdown field
    Rectangle {
        visible: root.serpCombo
        radius: 10
        color: Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.72)
        border.width: 1
        border.color: (mouse.containsMouse || popup.opened) ? Qt.alpha(Theme.accent, 0.65) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
        anchors.fill: parent
    }
    PxText {
        anchors.left: parent.left
        anchors.right: arrow.left
        anchors.leftMargin: Theme.u * 5
        anchors.verticalCenter: parent.verticalCenter
        text: root.currentLabel
        elide: Text.ElideRight
    }
    SkinPlate {
        visible: root.plated
        plate: mouse.pressed || popup.opened ? "keyDown" : mouse.containsMouse ? "keyHover" : "key"
        anchors.fill: arrow
    }
    PxIcon {
        visible: root.plated
        anchors.centerIn: arrow
        name: "arrowDown"
        pixel: Math.max(1, Theme.u - 1)
    }
    PxBox {
        id: arrow
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Theme.u * 2
        width: height
        visible: !root.plated
        sunken: !root.serpCombo && mouse.pressed
        flat: root.serpCombo
        outline: !root.serpCombo
        color: root.serpCombo ? Qt.rgba(0, 0, 0, 0) : Theme.toneOf(root.settingsSkin, "face")
        edgeColor: Theme.edge
        PxIcon {
            anchors.centerIn: parent
            name: "arrowDown"
            pixel: Math.max(1, Theme.u - 1)
            ink: Theme.relic ? Theme.relicGold : (Theme.dark ? Theme.text : Theme.edge)
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.opened ? popup.close() : popup.open()
    }

    T.Popup {
        id: popup
        y: root.height
        width: root.width
        height: Math.min(root.items.length * optHeight + padding * 2, Theme.u * 150)
        readonly property real optHeight: Theme.sizeBody + Theme.u * 7
        // the list is made the first time it opens: a settings page has dozens of these
        property bool made: false
        onAboutToShow: made = true
        // kept inside the window: near the bottom of Settings a long list (apps for a
        // shortcut) was cut off by the window edge and its last entries never showed (#80)
        margins: Theme.u * 2
        padding: root.plated ? 6 * Theme.plateScale : Theme.u * 2
        modal: false
        focus: true
        closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
        onOpened: if (root.activeFocusOnTab) {
            list.currentIndex = Math.max(0, root.currentIndex);
            list.forceActiveFocus();
        }

        background: PxBox {
            SkinFrame {
                visible: root.plated
                plate: "menu"
                ground: Theme.relic ? Theme.desk : Theme.mephisto ? Theme.face : Theme.panel
                anchors {
                    fill: parent
                    margins: -parent.parent.inset
                }
            }
            flat: root.serpCombo
            outline: !root.serpCombo
            color: root.serpCombo ? Qt.rgba(0, 0, 0, 0) : Theme.toneOf(root.settingsSkin, "face")
            edgeColor: Theme.edge
            shadow: !root.serpCombo
            Rectangle {
                visible: root.serpCombo
                radius: 12
                color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.94)
                border.width: 1
                border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                anchors.fill: parent
            }
        }
        contentItem: ListView {
            id: list
            clip: true
            model: popup.made ? root.items : []
            keyNavigationEnabled: root.activeFocusOnTab
            Keys.enabled: root.activeFocusOnTab
            Keys.onReturnPressed: chooseCurrent()
            Keys.onEnterPressed: chooseCurrent()
            Keys.onSpacePressed: chooseCurrent()
            Keys.onEscapePressed: {
                popup.close();
                root.forceActiveFocus();
            }
            function chooseCurrent() {
                if (currentIndex >= 0 && currentIndex < count) {
                    root.choose(root.items[currentIndex].value);
                    root.forceActiveFocus();
                }
            }
            boundsBehavior: Flickable.StopAtBounds
            // a long list scrolls: show that it does
            T.ScrollIndicator.vertical: T.ScrollIndicator {
                active: list.contentHeight > list.height
                contentItem: Rectangle {
                    implicitWidth: Theme.u * 2
                    color: Theme.toneOf(root.settingsSkin, "text")
                    opacity: 0.5
                    visible: parent.active
                }
            }
            delegate: Rectangle {
                id: opt
                required property var modelData
                required property int index
                readonly property bool highlighted: optMouse.containsMouse || (list.activeFocus && root.activeFocusOnTab && list.currentIndex === index)
                width: list.width
                height: popup.optHeight
                color: highlighted && !root.plated ? Theme.select : index === root.currentIndex ? Theme.toneOf(root.settingsSkin, "faceAlt") : "transparent"
                SkinPlate {
                    visible: root.plated && opt.highlighted
                    plate: "row"
                    anchors.fill: parent
                }
                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.u * (root.plated ? 6 : 4)
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    spacing: Theme.u * 3
                    PxIcon {
                        visible: !!opt.modelData.icon
                        name: opt.modelData.icon || "heart"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PxText {
                        text: opt.modelData.label
                        color: opt.highlighted ? (root.plated ? "#fff6e6" : Theme.selectText) : Theme.toneOf(root.settingsSkin, "text")
                    }
                }
                MouseArea {
                    id: optMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.choose(opt.modelData.value)
                }
            }
        }
    }
}

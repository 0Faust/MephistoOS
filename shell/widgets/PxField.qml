import QtQuick
import qs.config
import qs.services
import "A11y.js" as A11y

Item {
    id: root
    // inside the P5 settings window: its colours (Theme.tone)
    readonly property bool p5: settingsSkin === "p5"

    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property bool password: false
    property string icon: ""
    property string kind: "body"
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    // Enter applies and leaves the field, Esc just leaves it (issue #9) — unless
    // the field is the whole point of its window (launcher, search, passwords)
    property bool keepFocus: false
    // underline misspelt words (PxSpell): for fields a sentence is typed in, not names or searches
    property bool spell: false
    signal accepted
    signal edited
    // Enter, or the field left any other way (a click elsewhere, Tab, the window closed): a
    // setting saved on `accepted` alone was lost unless Enter was pressed
    signal editingFinished
    signal keyPressed(var event)

    // in a box marked fixedWidth (SettingRow's control column) no wider than it, as PxSegmented
    implicitWidth: parent && parent.fixedWidth === true ? Math.min(Theme.u * 100, parent.width) : Theme.u * 100
    implicitHeight: input.font.pixelSize + Theme.u * 10

    function focusField() {
        input.forceActiveFocus();
    }

    TapHandler {
        onTapped: input.forceActiveFocus()
    }

    readonly property bool serpField: Theme.smooth && !Theme.hell && !root.p5
    readonly property bool cozyField: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && !Theme.smooth && !root.p5 && Theme.dark

    PxBox {
        id: fieldBox
        readonly property bool cozy: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && !Theme.smooth && !root.p5
        anchors.fill: parent
        visible: !Theme.relic && !root.cozyField && !root.serpField
        flat: cozy
        cornerStep: cozy ? Theme.u : 0
        color: cozy ? Theme.mix(Theme.sunken, "#000000", 0.36) : Theme.toneOf(root.settingsSkin, "sunken")
        edgeColor: input.activeFocus ? Theme.accent : Theme.toneOf(root.settingsSkin, "edge")
        Behavior on edgeColor {
            ColorAnimation {
                duration: Motion.ms(120)
            }
        }
        Rectangle {
            visible: fieldBox.cozy
            color: Qt.rgba(0, 0, 0, 0)
            border.width: 1
            border.color: input.activeFocus ? Qt.alpha(Theme.accent, 0.75) : Qt.alpha(Theme.text, 0.22)
            anchors {
                fill: parent
                margins: 1
            }
        }
    }
    // Serpantinum Liquid Glass input field
    Rectangle {
        visible: root.serpField
        radius: 10
        color: Qt.rgba(Theme.sunken.r, Theme.sunken.g, Theme.sunken.b, 0.74)
        border.width: 1
        border.color: input.activeFocus ? Qt.alpha(Theme.accent, 0.78) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
        anchors.fill: parent
        Behavior on border.color {
            ColorAnimation {
                duration: Motion.ms(120)
            }
        }
    }
    Rectangle {
        visible: root.cozyField
        color: Theme.sunken
        anchors {
            fill: parent
            margins: 1
        }
    }
    // Classic 16-bit Pixelorama 9-slice recessed terminal input slot
    BorderImage {
        visible: root.cozyField
        anchors.fill: parent
        source: visible ? Qt.resolvedUrl("../assets/classic/input_frame.png") : ""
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
        Rectangle {
            visible: input.activeFocus
            color: Qt.rgba(0, 0, 0, 0)
            border.width: 1
            border.color: Qt.alpha(Theme.accent, 0.72)
            anchors {
                fill: parent
                margins: 1
            }
        }
    }
    BorderImage {
        visible: Theme.relic
        anchors.fill: parent
        source: visible ? Qt.resolvedUrl("../assets/relic/halo_input_9slice_48x28.png") : ""
        border { left: 8; right: 8; top: 6; bottom: 6 }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        asynchronous: true
        Rectangle {
            visible: input.activeFocus
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, parent.width - 16)
            height: 1
            color: Theme.relicGold
        }
    }

    Image {
        id: cozySearchIco
        visible: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && !root.p5 && root.icon === "search"
        x: Theme.u * 4
        width: 20
        height: 20
        anchors.verticalCenter: parent.verticalCenter
        source: visible ? Qt.resolvedUrl("../assets/classic/launcher_search.png") : ""
        sourceSize: Qt.size(32, 32)
        smooth: true
        mipmap: true
        asynchronous: true
    }

    MacIcon {
        id: serpFieldIco
        visible: root.serpField && root.icon !== ""
        name: root.icon === "search" ? "search" : "sparkles"
        size: 14
        x: Theme.u * 5
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.textDim
    }

    PxIcon {
        id: ico
        visible: root.icon !== "" && !cozySearchIco.visible && !serpFieldIco.visible
        name: root.icon || "search"
        x: Theme.u * 5
        anchors.verticalCenter: parent.verticalCenter
        ink: Theme.dark ? Theme.toneOf(root.settingsSkin, "text") : Theme.toneOf(root.settingsSkin, "edge")
    }

    TextInput {
        id: input
        // handwritten in the grimoire (Theme.scriptWindows), like PxText
        readonly property bool script: Theme.scriptWindows.length > 0 && Theme.scriptWindows.includes(Window.window)
        clip: true
        color: Theme.toneOf(root.settingsSkin, "text")
        selectionColor: Theme.select
        selectedTextColor: Theme.selectText
        font.family: script ? Theme.fontScript : root.kind === "title" ? Theme.fontTitle : Theme.fontBody
        font.pixelSize: script ? Theme.scriptPx(root.kind === "title" ? Theme.sizeTitle : Theme.sizeBody) : root.kind === "title" ? Theme.sizeTitle : Theme.sizeBody
        font.hintingPreference: Font.PreferFullHinting
        Accessible.name: A11y.name(A11y.rowLabel(root), null, root.placeholder)
        anchors {
            left: cozySearchIco.visible ? cozySearchIco.right : serpFieldIco.visible ? serpFieldIco.right : ico.visible ? ico.right : parent.left
            right: parent.right
            leftMargin: Theme.u * 5
            rightMargin: Theme.u * 5
            verticalCenter: parent.verticalCenter
        }
        renderType: script ? Text.QtRendering : Text.NativeRendering
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        selectByMouse: true
        onAccepted: {
            root.accepted();
            if (!root.keepFocus)
                input.focus = false;
        }
        Keys.onPressed: e => {
            root.keyPressed(e);
            if (!e.accepted && !root.keepFocus && e.key === Qt.Key_Escape) {
                input.focus = false;
                e.accepted = true;
            }
        }
        onTextEdited: root.edited()
        onEditingFinished: root.editingFinished()

        property bool entered: false
        onActiveFocusChanged: if (activeFocus)
            entered = true
        Loader {
            anchors.fill: parent
            active: root.spell && !root.password && input.entered && Spell.on
            sourceComponent: PxSpell {
                target: input
            }
        }

        cursorDelegate: Rectangle {
            id: caret
            width: Theme.mosaic ? 2 : Theme.u * 2
            color: Theme.accent
            visible: input.activeFocus
            onVisibleChanged: opacity = 1
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: input.activeFocus && !Motion.still
                onStopped: caret.opacity = 1
                PropertyAction {
                    value: 1
                }
                PauseAnimation {
                    duration: Motion.ms(480)
                }
                PropertyAction {
                    value: 0
                }
                PauseAnimation {
                    duration: Motion.ms(480)
                }
            }
        }
    }

    PxText {
        anchors.fill: input
        visible: input.text === "" && !input.inputMethodComposing
        text: root.placeholder
        dim: true
        font: input.font
        elide: Text.ElideRight
    }

    // a password typed here is never shown by the keys on screen (services/KeyCast)
    readonly property bool _secretHeld: root.password && input.activeFocus
    on_SecretHeldChanged: KeyCast.secretFields += _secretHeld ? 1 : -1
    Component.onDestruction: if (_secretHeld)
        KeyCast.secretFields -= 1
}

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

PxButton {
    id: root

    // screen readers (widgets/A11y.js): what this icon is
    Accessible.name: I18n.t("Громкость", "Volume")
    Accessible.description: Audio.muted ? I18n.t("без звука", "muted") : Math.round(Audio.volume * 100) + "%"

    property bool above: true
    // the bubble over it (BarItem)
    readonly property string barTip: Audio.muted ? I18n.t("Без звука", "Muted") : I18n.t("Громкость ", "Volume ") + Math.round(Audio.volume * 100) + " %"

    readonly property bool mephistoIcon: Theme.mephisto && !barInk
    compact: true
    flat: !Theme.barKeyFrame
    icon: mephistoIcon ? "" : (Audio.muted || Audio.volume <= 0.001 ? "speakerMute" : "speaker")
    // the number stays in the tooltip and the mixer, so the key keeps its width and the bar
    // doesn't shift while the volume changes (the hell bar keeps the number always)
    text: barInk ? Math.round(Audio.volume * 100) + "%" : ""
    checked: pop.visible

    Image {
        visible: root.mephistoIcon && root.text === ""
        anchors.centerIn: parent
        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
        width: Math.round(26 * ps)
        height: Math.round(26 * ps)
        source: visible ? Qt.resolvedUrl("../../../assets/mephisto/tray/" + (Audio.muted || Audio.volume <= 0.001 ? "volume_muted.png" : "volume.png")) : ""
        sourceSize: Qt.size(26, 26)
        smooth: false
        mipmap: false
    }
    onClicked: pop.toggle()
    onRightClicked: Audio.toggleMute()

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: w => Audio.step(w.angleDelta.y > 0 ? 0.02 : -0.02)
    }

    // built when the pointer comes to the button, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: I18n.exe(I18n.t("звук", "audio"))
        anchorItem: root
        warm: root.hovered
        popup: mixer
    }
    Component {
        id: mixer
        MixerPanel {
            anchorItem: root
            above: root.above
        }
    }
}

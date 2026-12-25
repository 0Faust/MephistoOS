import QtQuick
import qs.config

// Flickable with a chunky pixel scrollbar.
Item {
    id: root

    property alias flick: flick
    property alias contentHeight: flick.contentHeight
    property alias contentY: flick.contentY
    default property alias content: flick.flickableData
    // false: as tall as its content, the wheel and drags go to the scroll it sits in (a part
    // of a settings page put together from groups, ComposedPage)
    property bool scrolls: true
    property bool compactScrollbar: false
    property bool reserveScrollbar: false
    readonly property int scrollbarWidth: Theme.u * (compactScrollbar ? 3 : 8)
    readonly property int scrollbarGutter: scrollbarWidth + Theme.u * 3
    // a resize: the content follows the width at most every `widthLag` ms (0: each step) and
    // exactly when it ends: the edge moves every frame, the content is laid out a few times a
    // second (a Settings page: laying it all out again each pixel is what made a resize stutter)
    property int widthLag: 0
    property real laidWidth: 0
    // a resize is going on (and a moment after its last step): PxCards leaves what is below
    // the view for its end
    readonly property bool resizing: resizeEnd.running

    // The bar takes width from the content. A page that gets no taller when it is
    // narrower (a grid that changes its columns, text that rewraps) can fit once the
    // bar is shown and overflow once it is hidden: show, hide, show… in one layout
    // pass, a polish loop that froze the whole shell (Settings → Capture, stream
    // skin, on GitHub's check). So the bar is decided after the pass, and a bar that
    // has flipped back and forth stays shown until the content settles.
    readonly property bool overflows: flick.contentHeight > flick.height + 1
    property bool barVisible: false
    property color trackColor: Theme.sunken  // a menu's look recolours its bar (PxMenuList)
    property color handleColor: Theme.relic ? Theme.mix(Theme.relicCrimson, Theme.faceAlt, 0.35) : Theme.faceAlt
    property int barFlips: 0
    onOverflowsChanged: Qt.callLater(decideBar)
    Component.onCompleted: {
        laidWidth = flick.width;
        Qt.callLater(decideBar);
    }
    function decideBar() {
        if (!scrolls) {
            barVisible = false;
            return;
        }
        if (overflows === barVisible)
            return;
        if (!overflows && barFlips >= 2)
            return;
        barVisible = overflows;
        barFlips++;
        flipsReset.restart();
    }
    Timer {
        id: resizeEnd
        interval: 150
    }
    Timer {
        id: widthLater
        interval: root.widthLag
        onTriggered: root.laidWidth = flick.width
    }
    Timer {
        id: flipsReset
        interval: 600
        onTriggered: root.barFlips = 0
    }

    // Mouse wheel: fixed steps with a short glide. Flickable's own wheel
    // handling is velocity based and crawls on long settings pages.
    function scrollBy(dy) {
        const max = Math.max(0, flick.contentHeight - flick.height);
        const from = glide.running ? glide.to : flick.contentY;
        const to = Math.max(0, Math.min(max, from + dy));
        glide.stop();
        if (to === flick.contentY)
            return;
        glide.from = flick.contentY;
        glide.to = to;
        glide.start();
    }
    NumberAnimation {
        id: glide
        target: flick
        property: "contentY"
        duration: Motion.ms(110)
        easing.type: Easing.OutCubic
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.rightMargin: root.reserveScrollbar || root.barVisible ? root.scrollbarGutter : 0
        clip: true
        contentWidth: root.widthLag > 0 ? root.laidWidth : width
        // the content a moment wider than the view doesn't make it scroll sideways
        flickableDirection: root.widthLag > 0 ? Flickable.VerticalFlick : Flickable.AutoFlickDirection
        onWidthChanged: {
            if (root.widthLag > 0 && root.laidWidth > 0)
                resizeEnd.restart();
            if (root.widthLag <= 0 || root.laidWidth <= 0)
                root.laidWidth = width;
            else if (!widthLater.running)
                widthLater.start();
        }
        boundsBehavior: Flickable.StopAtBounds
        interactive: root.scrolls
        flickDeceleration: 4000
        maximumFlickVelocity: 3000
        pixelAligned: true

        WheelHandler {
            target: null
            enabled: root.scrolls
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => {
                if (flick.contentHeight <= flick.height)
                    return;
                const dy = e.pixelDelta.y !== 0 ? -e.pixelDelta.y : -e.angleDelta.y / 120 * Theme.u * 40;
                root.scrollBy(dy);
            }
        }
    }

    readonly property bool cozyScroll: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && Theme.dark && !root.compactScrollbar

    PxBox {
        id: bar
        visible: root.barVisible
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.scrollbarWidth
        Binding on flat {
            when: root.compactScrollbar || root.cozyScroll
            value: true
        }
        Binding on bevel {
            when: root.compactScrollbar
            value: Math.max(1, Math.floor(Theme.u / 2))
        }
        outline: !root.cozyScroll
        sunken: !root.cozyScroll
        color: root.cozyScroll ? Qt.rgba(0, 0, 0, 0) : root.trackColor

        BorderImage {
            visible: root.cozyScroll
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/classic/progress_frame.png") : ""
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

        PxBox {
            id: handle
            x: root.cozyScroll ? 2 : 0
            width: parent.width - (root.cozyScroll ? 4 : bar.inset * 2)
            height: Math.max(Theme.u * 12, (parent.height - (root.cozyScroll ? 4 : bar.inset * 2)) * flick.visibleArea.heightRatio)
            y: (root.cozyScroll ? 2 : 0) + (parent.height - (root.cozyScroll ? 4 : bar.inset * 2) - height) * (flick.contentY / Math.max(1, flick.contentHeight - flick.height))
            color: root.cozyScroll ? Qt.rgba(0, 0, 0, 0) : handleMouse.pressed ? Theme.accent : root.handleColor
            Binding on flat {
                when: root.compactScrollbar || root.cozyScroll
                value: true
            }
            Binding on outline {
                when: root.compactScrollbar || root.cozyScroll
                value: false
            }

            BorderImage {
                visible: root.cozyScroll
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../assets/classic/" + (handleMouse.pressed ? "keycap_pressed.png" : handleMouse.containsMouse ? "keycap_hover.png" : "keycap_idle.png")) : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                border {
                    left: 5
                    top: 5
                    right: 5
                    bottom: 5
                }
                Rectangle {
                    visible: handleMouse.containsMouse || handleMouse.pressed
                    anchors.centerIn: parent
                    width: Theme.u * 2
                    height: Theme.u * 2
                    color: Theme.accent
                }
            }

            MouseArea {
                id: handleMouse
                anchors.fill: parent
                hoverEnabled: true
                anchors.leftMargin: root.compactScrollbar ? -bar.inset : 0
                anchors.rightMargin: anchors.leftMargin
                property real startY
                property real startContent
                onPressed: m => {
                    startY = mapToItem(bar, 0, m.y).y;
                    startContent = flick.contentY;
                }
                onPositionChanged: m => {
                    if (!pressed)
                        return;
                    const dy = mapToItem(bar, 0, m.y).y - startY;
                    const range = bar.height - handle.height;
                    const maxY = flick.contentHeight - flick.height;
                    flick.contentY = Math.max(0, Math.min(maxY, startContent + dy / Math.max(1, range) * maxY));
                }
            }
        }
    }
}

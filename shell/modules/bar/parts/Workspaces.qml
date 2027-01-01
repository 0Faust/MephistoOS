pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.workspace

// Hearts (or the Y2K star / CD, Config.workspaces.sprite): filled = active,
// lavender = has windows, hollow = empty.
Item {
    id: root

    required property string screenName
    readonly property var list: Niri.workspacesOn(screenName)
    // the hell bar (BarItem): the active desk is the accent (a state), a desk with windows the
    // sprite tone, an empty one only its outline; app icons in the circle's ramp
    property bool barInk: false
    // a taskbar on the left or the right edge (BarItem): the hearts in a column, no name badge
    // beside them (it would run off the bar)
    property bool vertical: false

    // Classic Dark: Hi-Bit Night-Sky Celestial Workspaces (golden crescent moon + stars + shooting comet)
    readonly property bool cozyWs: !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && !root.barInk && Theme.dark
    // Relic: a rose window for each desk, lit from inside for the one shown
    readonly property bool roses: Theme.plates === "relic" && !root.barInk
    // either: a spark flies from the old desk to the new one
    readonly property bool sparks: cozyWs || roses
    property bool moonTwinkle: false
    // the badge only takes room while it is shown: the slot opens, then closes again
    readonly property real badgeWidth: Math.min(Theme.u * 64, badgeMetrics.advanceWidth("✧ " + flashText) + Theme.u * 10)
    property real slot: 0
    implicitWidth: row.implicitWidth + slot
    implicitHeight: row.implicitHeight

    Timer {
        interval: 1400
        repeat: true
        running: root.cozyWs && root.visible && !Motion.still && !Shell.locked && !Idle.active
        onRunningChanged: if (!running)
            root.moonTwinkle = false
        onTriggered: root.moonTwinkle = !root.moonTwinkle
    }
    // the active cell before the switch: the animation starts there (niri updates
    // the workspace list before it reports the activation)
    readonly property int activeIndex: list.findIndex(w => w.is_active)
    property int currentIndex: -1
    property int previousIndex: -1
    onActiveIndexChanged: {
        previousIndex = currentIndex;
        currentIndex = activeIndex;
    }
    Component.onCompleted: currentIndex = activeIndex
    FontMetrics {
        id: badgeMetrics
        font: badgeText.font
    }

    Grid {
        id: row
        columns: root.vertical ? 1 : Math.max(1, root.list.length + (zeroCell.visible ? 1 : 0))
        spacing: root.sparks ? Theme.u : Theme.u * 2

        // the clean desk 0 above desk 1 (angel-niri, Niri.zeroDesk): a faint "+" before the
        // hearts, lit while it is the one shown; a window put there makes it desk 1
        Item {
            id: zeroCell
            readonly property var desk: Niri.zeroDesk(root.screenName)
            readonly property bool lit: !!desk && desk.is_active
            visible: !!desk
            width: plus.width + Theme.u * 4
            height: Theme.u * 13
            PxIcon {
                id: plus
                anchors.centerIn: parent
                name: "plus"
                pixel: Theme.u
                ink: root.barInk ? (zeroCell.lit ? Theme.hellAccent : Theme.hellSprite) : zeroCell.lit ? Theme.accent : Theme.accent4
                opacity: zeroCell.lit || zeroMouse.containsMouse ? 1 : 0.45
            }
            MouseArea {
                id: zeroMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: WorkspaceAnim.goDesk(zeroCell.desk)
            }
        }

        // model = the count, not the list: niri rebuilds the list on every switch and
        // a list model would recreate every heart (no layout yet when the animation
        // measures them, no smooth scale on the old heart)
        Repeater {
            id: cells
            model: root.list.length
            Item {
                id: cell
                required property int index
                readonly property var modelData: root.list[index] || ({})
                readonly property bool active: modelData.is_active
                readonly property bool mephistoWs: Theme.mephisto && !root.barInk
                readonly property real sealPs: Theme.artScaleV5(Screen.devicePixelRatio)
                readonly property int sealSz: Theme.snapPx(28 * sealPs, Screen.devicePixelRatio)
                // looks inactive while the classic animation is still flying here (Mephisto uses its own 5-frame heat transfer)
                readonly property bool lit: active && (mephistoWs || root.sparks || anim.hiddenIndex !== index)
                readonly property int cozyTileSz: root.roses ? 26 * Theme.plateScale : 26
                property int heatStep: active ? 4 : 0
                onActiveChanged: {
                    if (!mephistoWs)
                        return;
                    if (!Config.appearance.mephistoAnim || Motion.calm) {
                        heatStep = active ? 4 : 0;
                    } else {
                        heatTimer.restart();
                    }
                }
                readonly property alias heartItem: heart
                readonly property var wins: Niri.sortedWindows(Niri.windowsOn(modelData.id))
                readonly property bool occupied: wins.length > 0
                readonly property string style: Config.bar.workspaceStyle
                readonly property bool showIcons: style !== "hearts" && occupied
                readonly property bool showHeart: style !== "icons" || !occupied
                readonly property var icons: wins.slice(0, Math.max(1, Config.bar.workspaceIcons))
                width: (showHeart ? (mephistoWs ? sealSz : root.sparks ? cozyTileSz : heart.width) : 0) + (showIcons ? iconRow.width + (showHeart ? Theme.u * 2 : 0) : 0) + (mephistoWs ? 4 : root.sparks ? 2 : Theme.u * 4)
                height: mephistoWs ? Math.max(sealSz, Theme.u * 15) : root.sparks ? Theme.u * 15 : Math.max(heart.height, Theme.u * 9) + Theme.u * 4

                Timer {
                    id: heatTimer
                    interval: 45
                    repeat: true
                    onTriggered: {
                        const target = cell.active ? 4 : 0;
                        if (cell.heatStep < target)
                            cell.heatStep++;
                        else if (cell.heatStep > target)
                            cell.heatStep--;
                        if (cell.heatStep === target)
                            stop();
                    }
                }

                // active workspace gets a soft plate when icons are shown
                Rectangle {
                    visible: cell.showIcons
                    anchors.fill: parent
                    anchors.topMargin: Theme.u
                    anchors.bottomMargin: Theme.u
                    color: root.barInk ? (cell.lit ? Theme.hellBarActive : mouse.containsMouse ? Theme.hellBarHover : "transparent") : cell.mephistoWs ? (cell.lit ? "#331714" : mouse.containsMouse ? "#241719" : "#171012") : cell.lit ? Qt.alpha(Theme.accent, 0.28) : mouse.containsMouse ? Qt.alpha(Theme.accent, 0.12) : "transparent"
                    border.width: (cell.lit || cell.mephistoWs) && !root.barInk ? Math.max(1, Theme.u / 2) : 0
                    border.color: cell.mephistoWs ? (cell.lit ? Theme.accent : "#3d2a28") : Theme.accent
                }
                Row {
                    id: iconRow
                    visible: cell.showIcons
                    anchors.verticalCenter: parent.verticalCenter
                    x: (cell.showHeart ? (cell.mephistoWs ? 2 + cell.sealSz : root.sparks ? 1 + cell.cozyTileSz : heart.x + heart.width) + Theme.u * 2 : Theme.u * 2)
                    spacing: Theme.u
                    Repeater {
                        model: cell.showIcons ? cell.icons : []
                        AppIcon {
                            required property var modelData
                            appId: modelData.app_id || ""
                            size: Theme.u * 8
                            opacity: cell.lit || root.barInk ? 1 : 0.7
                            tint: Config.bar.tintTasks && !cell.lit ? Config.bar.trayTint : "off"
                            hellBar: root.barInk
                        }
                    }
                    PxText {
                        visible: cell.wins.length > cell.icons.length
                        anchors.verticalCenter: parent.verticalCenter
                        text: "+" + (cell.wins.length - cell.icons.length)
                        kind: "tiny"
                        dim: true
                    }
                }

                // Mephisto circular forged-iron seal with Roman numeral (28x28, 5 distinct states + 5-frame heat transfer)
                Image {
                    visible: cell.showHeart && cell.mephistoWs
                    x: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: cell.sealSz
                    height: cell.sealSz
                    readonly property int romanIdx: Math.max(1, Math.min(10, cell.index + 1))
                    readonly property string sealState: cell.modelData.is_urgent ? "urgent"
                        : cell.heatStep > 0 ? ("heat_" + cell.heatStep)
                        : mouse.containsMouse ? "hover"
                        : cell.occupied ? "occupied"
                        : "empty"
                    source: visible ? Qt.resolvedUrl("../../../assets/mephisto/ws/ws_" + romanIdx + "_" + sealState + ".png") : ""
                    smooth: false
                    mipmap: false
                }

                // Classic Dark Hi-Bit Night-Sky Celestial Sprite (frameless 22x22 golden crescent moon & stars)
                Image {
                    id: cozyTile
                    readonly property string spriteFile: cell.modelData.is_urgent ? "ws_star_urgent.png" : cell.lit ? (root.moonTwinkle ? "ws_moon_active_1.png" : "ws_moon_active_0.png") : mouse.containsMouse ? "ws_star_hover.png" : cell.occupied ? "ws_star_occupied.png" : "ws_star_empty.png"
                    visible: cell.showHeart && root.cozyWs
                    x: 1
                    anchors.verticalCenter: parent.verticalCenter
                    width: cell.cozyTileSz
                    height: cell.cozyTileSz
                    source: visible ? Qt.resolvedUrl("../../../assets/classic/" + spriteFile) : ""
                    sourceSize: Qt.size(52, 52)
                    smooth: true
                    mipmap: true
                    asynchronous: true
                    scale: cell.lit ? 1.0 : mouse.containsMouse ? 1.06 : 0.94
                    Behavior on scale {
                        NumberAnimation {
                            duration: Motion.ms(190)
                            easing.type: Easing.OutBack
                        }
                    }
                    SequentialAnimation on opacity {
                        running: cell.modelData.is_urgent && root.cozyWs && !Motion.still
                        alwaysRunToEnd: true
                        loops: Animation.Infinite
                        PropertyAction {
                            value: 1
                        }
                        PauseAnimation {
                            duration: Motion.ms(280)
                        }
                        PropertyAction {
                            value: 0.4
                        }
                        PauseAnimation {
                            duration: Motion.ms(280)
                        }
                    }
                }

                SkinPlate {
                    visible: cell.showHeart && root.roses
                    x: 1
                    anchors.verticalCenter: parent.verticalCenter
                    width: naturalWidth
                    height: naturalHeight
                    plate: cell.lit ? "roseOn" : mouse.containsMouse || cell.modelData.is_urgent ? "roseHover" : cell.occupied ? "roseFull" : "rose"
                    opacity: cell.modelData.is_urgent && root.blinkOff ? 0.4 : 1
                }

                WsSprite {
                    id: heart
                    visible: cell.showHeart && !cell.mephistoWs && !root.sparks
                    x: Theme.u * 2
                    anchors.verticalCenter: parent.verticalCenter
                    pixel: Theme.u
                    lit: cell.lit
                    hollow: !cell.lit && !cell.occupied
                    tone: root.barInk ? (cell.modelData.is_urgent ? Theme.hellAccent : Theme.hellSprite) : cell.modelData.is_urgent ? Theme.danger : Theme.accent4
                    fill: root.barInk ? (cell.modelData.is_urgent || cell.lit ? Theme.hellAccent : Theme.hellSprite) : cell.modelData.is_urgent ? Theme.danger : cell.lit ? Theme.accent : Theme.accent4
                    barInk: root.barInk
                    opacity: cell.lit || mouse.containsMouse || root.barInk ? 1 : 0.75
                    scale: cell.lit ? 1.0 : 0.8
                    Behavior on scale {
                        NumberAnimation {
                            duration: Motion.ms(Theme.fast)
                            easing.type: Easing.OutBack
                        }
                    }
                    SequentialAnimation on opacity {
                        running: cell.modelData.is_urgent && !Motion.still
                        alwaysRunToEnd: true
                        loops: Animation.Infinite
                        PropertyAction {
                            value: 1
                        }
                        PauseAnimation {
                            duration: Motion.ms(300)
                        }
                        PropertyAction {
                            value: 0.3
                        }
                        PauseAnimation {
                            duration: Motion.ms(300)
                        }
                    }
                }
                PxText {
                    visible: !!cell.modelData.name
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: heart.bottom
                    text: cell.modelData.name || ""
                    kind: "tiny"
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // on the focused screen through MephistoOS (animated transitions)
                    onClicked: WorkspaceAnim.goDesk(cell.modelData)
                }
            }
        }
    }

    // an urgent desk's rose blinks
    property bool blinkOff: false
    Timer {
        interval: 400
        repeat: true
        running: root.roses && root.visible && !Motion.still && root.list.some(w => w.is_urgent)
        onRunningChanged: if (!running)
            root.blinkOff = false
        onTriggered: root.blinkOff = !root.blinkOff
    }

    Connections {
        target: Shell
        function onHeartDemo(from, to) {
            if (Theme.mephisto && !root.barInk)
                return;
            if (from >= 0 && to >= 0 && from < root.list.length && to < root.list.length) {
                if (root.sparks)
                    cozyArc.launch(from, to);
                else
                    anim.play(from, to);
            }
        }
    }
    WsAnimator {
        id: anim
        visible: (!Theme.mephisto && !root.sparks) || root.barInk
        x: row.x
        y: row.y
        width: row.width
        height: row.height
        z: 5
        style: Config.workspaces.heartAnim
        sprite: Config.workspaces.sprite
        heart: Config.bar.workspaceStyle !== "icons"
        plate: Config.bar.workspaceStyle !== "hearts"
        cellRect: i => {
            row.forceLayout();
            const c = cells.itemAt(i);
            return c ? c.mapToItem(anim, 0, 0, c.width, c.height) : Qt.rect(0, 0, 0, 0);
        }
        heartRect: i => {
            row.forceLayout();
            const c = cells.itemAt(i);
            return c && c.heartItem.visible ? c.heartItem.mapToItem(anim, 0, 0, c.heartItem.width, c.heartItem.height) : (c ? c.mapToItem(anim, 0, 0, c.width, c.height) : Qt.rect(0, 0, 0, 0));
        }
    }

    // "bar" popup mode: the workspace name pops out next to the hearts, on top of the bar
    property string flashText: ""
    // Mephisto taskbar workspace-switch animation: pixel ember arc flying from old seal to new seal
    // with 3-step trailing sparks and a brief arrival heat ring (zero queue on rapid switches).
    Item {
        id: mephistoArc
        visible: Theme.mephisto && !root.barInk && sparkProg > 0 && sparkProg < 1
        anchors.fill: row
        z: 8

        property real fromX: 0
        property real fromY: 0
        property real toX: 0
        property real toY: 0
        property real sparkProg: 0

        function launch(fromIdx, toIdx) {
            if (!Theme.mephisto || root.barInk || !Config.appearance.mephistoAnim || Motion.calm)
                return;
            if (fromIdx < 0 || toIdx < 0 || fromIdx === toIdx)
                return;
            row.forceLayout();
            const c0 = cells.itemAt(fromIdx);
            const c1 = cells.itemAt(toIdx);
            if (!c0 || !c1)
                return;
            fromX = c0.x + c0.width / 2;
            fromY = c0.y + c0.height / 2;
            toX = c1.x + c1.width / 2;
            toY = c1.y + c1.height / 2;
            sparkAnim.restart();
        }

        function arcX(t) {
            const cl = Math.max(0, Math.min(1, t));
            return Math.round(fromX + (toX - fromX) * cl);
        }
        function arcY(t) {
            const cl = Math.max(0, Math.min(1, t));
            const lift = root.vertical ? 0 : Math.sin(cl * Math.PI) * 6;
            return Math.round(fromY + (toY - fromY) * cl - lift);
        }

        NumberAnimation {
            id: sparkAnim
            target: mephistoArc
            property: "sparkProg"
            from: 0.01
            to: 1.0
            duration: Motion.ms(210)
            easing.type: Easing.OutQuad
        }

        // Trailing pixel embers (3 discrete stepped sparks behind the lead ember)
        Repeater {
            model: [
                { lag: 0.18, sz: 2, col: "#9c341a" },
                { lag: 0.11, sz: 3, col: "#d45c2a" },
                { lag: 0.05, sz: 4, col: "#e09648" }
            ]
            Rectangle {
                required property var modelData
                readonly property real t: mephistoArc.sparkProg - modelData.lag
                visible: t > 0.01 && t < 0.96
                x: mephistoArc.arcX(t) - Math.floor(width / 2)
                y: mephistoArc.arcY(t) - Math.floor(height / 2)
                width: modelData.sz
                height: modelData.sz
                color: modelData.col
            }
        }

        // Lead pixel ember core
        Rectangle {
            visible: mephistoArc.sparkProg < 0.92
            x: mephistoArc.arcX(mephistoArc.sparkProg) - 3
            y: mephistoArc.arcY(mephistoArc.sparkProg) - 3
            width: 6
            height: 6
            color: "#d45c2a"
            Rectangle {
                anchors.centerIn: parent
                width: 4
                height: 4
                color: "#f0c472"
            }
        }

        // Brief arrival heat burst ring around the destination seal
        Rectangle {
            readonly property real burst: Math.max(0, (mephistoArc.sparkProg - 0.65) / 0.35)
            visible: burst > 0 && burst < 1
            readonly property int sz: Math.round(24 + burst * 10)
            x: Math.round(mephistoArc.toX - sz / 2)
            y: Math.round(mephistoArc.toY - sz / 2)
            width: sz
            height: sz
            color: "transparent"
            border.width: 1
            border.color: "#e09648"
            opacity: 1.0 - burst
        }
    }

    // Classic Dark workspace-switch animation: golden shooting pixel comet with 5-step
    // shimmering stardust tail + 6-star twinkling burst on arrival (zero queue on rapid switches).
    Item {
        id: cozyArc
        property real fromX: 0
        property real fromY: 0
        property real toX: 0
        property real toY: 0
        property real prog: 0
        visible: root.sparks && prog > 0 && prog < 1
        anchors.fill: row
        z: 8

        function launch(fromIdx, toIdx) {
            if (!root.sparks || Motion.still)
                return;
            if (fromIdx < 0 || toIdx < 0 || fromIdx === toIdx)
                return;
            row.forceLayout();
            const c0 = cells.itemAt(fromIdx);
            const c1 = cells.itemAt(toIdx);
            if (!c0 || !c1)
                return;
            fromX = c0.x + c0.width / 2;
            fromY = c0.y + c0.height / 2;
            toX = c1.x + c1.width / 2;
            toY = c1.y + c1.height / 2;
            cozyArcAnim.restart();
        }
        function arcX(t) {
            const cl = Math.max(0, Math.min(1, t));
            return Math.round(fromX + (toX - fromX) * cl);
        }
        function arcY(t) {
            const cl = Math.max(0, Math.min(1, t));
            const lift = root.vertical ? 0 : Math.sin(cl * Math.PI) * 7;
            return Math.round(fromY + (toY - fromY) * cl - lift);
        }

        NumberAnimation {
            id: cozyArcAnim
            target: cozyArc
            property: "prog"
            from: 0.01
            to: 1.0
            duration: Motion.ms(260)
            easing.type: Easing.OutCubic
        }

        // 5-step shimmering pixel stardust tail behind the shooting comet
        Repeater {
            model: 5
            Rectangle {
                required property int index
                readonly property real lag: [0.24, 0.18, 0.13, 0.08, 0.04][index]
                readonly property int sz: [2, 2, 2, 3, 3][index]
                readonly property int dyOff: [1, -1, 1, 0, 0][index]
                readonly property color tintCol: (root.roses ? ["#7d1222", "#b02236", "#e0aa44", "#ffd67a", "#fff3c0"] : ["#7e62a8", "#b894d8", "#d89e3c", "#f0c45e", "#fff0b3"])[index]
                readonly property real t: cozyArc.prog - lag
                visible: t > 0.01 && t < 0.86
                x: cozyArc.arcX(t) - Math.floor(width / 2)
                y: cozyArc.arcY(t) - Math.floor(height / 2) + dyOff
                width: sz
                height: sz
                color: tintCol
                opacity: Math.max(0, 1.0 - Math.max(0, (cozyArc.prog - 0.65) / 0.35))
            }
        }

        // Radiant golden shooting comet head
        Rectangle {
            visible: cozyArc.prog < 0.78
            x: cozyArc.arcX(cozyArc.prog) - 2
            y: cozyArc.arcY(cozyArc.prog) - 2
            width: 5
            height: 5
            color: "#f0c45e"
            Rectangle {
                anchors.centerIn: parent
                width: 3
                height: 3
                color: "#fff8d6"
            }
        }

        // 6 twinkling pixel stars bursting radially on arrival at the newly lit Crescent Moon
        Repeater {
            model: 6
            Rectangle {
                required property int index
                readonly property real dxDir: [-1.0, 1.0, -1.1, 1.1, 0.0, 0.0][index]
                readonly property real dyDir: [-0.9, -0.9, 0.8, 0.8, -1.2, 1.2][index]
                readonly property color starCol: ["#fff8d6", "#f0c45e", "#f0c45e", "#fff8d6", "#ffe494", "#c49ce0"][index]
                readonly property real burst: Math.max(0, (cozyArc.prog - 0.56) / 0.44)
                visible: burst > 0 && burst < 1
                x: Math.round(cozyArc.toX + dxDir * (5 + burst * 8)) - 1
                y: Math.round(cozyArc.toY + dyDir * (5 + burst * 7)) - 1
                width: 2
                height: 2
                color: starCol
                opacity: 1.0 - burst
            }
        }
    }

    Connections {
        target: Niri
        function onWorkspaceActivated(ws, focused) {
            if (ws.output !== root.screenName)
                return;
            const toIdx = root.list.findIndex(w => w.id === ws.id);
            if (root.sparks)
                cozyArc.launch(root.previousIndex, toIdx);
            else if (!Theme.mephisto || root.barInk)
                anim.play(root.previousIndex, toIdx);
            else
                mephistoArc.launch(root.previousIndex, toIdx);
            if (Config.workspaces.popupMode !== "bar" || root.vertical)
                return;
            const names = Config.workspaces.names || {};
            root.flashText = ws.idx === 0 ? I18n.t("чистый стол", "clean desk") : names[ws.output + ":" + ws.idx] || ws.name || String(ws.idx);
            flash.restart();
        }
    }
    PxBox {
        id: badge
        z: 10
        visible: opacity > 0
        opacity: 0
        x: row.x + row.width + Theme.u * 3
        anchors.verticalCenter: parent.verticalCenter
        width: root.badgeWidth
        height: Theme.u * 11
        color: root.barInk ? Theme.hellAccent : Theme.accent
        PxText {
            id: badgeText
            anchors.centerIn: parent
            width: parent.width - Theme.u * 6
            text: "✧ " + root.flashText
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            color: root.barInk ? Theme.hellPlate : Theme.mephisto ? "#f2e8de" : Theme.selectText
            font.bold: true
        }
    }
    SequentialAnimation {
        id: flash
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "slot"
                to: root.badgeWidth + Theme.u * 6
                duration: Motion.ms(120)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: badge
                property: "opacity"
                from: 0
                to: 1
                duration: Motion.ms(120)
            }
        }
        PauseAnimation {
            duration: Motion.ms(Math.max(250, Config.workspaces.popupMs))
        }
        ParallelAnimation {
            NumberAnimation {
                target: badge
                property: "opacity"
                to: 0
                duration: Motion.ms(140)
            }
            NumberAnimation {
                target: root
                property: "slot"
                to: 0
                duration: Motion.ms(180)
                easing.type: Easing.InCubic
            }
        }
    }

    MouseArea {
        // wheel anywhere on the row switches this screen's workspaces (the row isn't on the bar
        // in Desktop), another screen's too (WorkspaceAnim.stepDesk)
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: w => WorkspaceAnim.stepDesk(root.screenName, w.angleDelta.y > 0)
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.widgets
import "../../widgets/Place.js" as Place

// Stack of notification cards in the top-right corner of the chosen screen.
PanelWindow {
    id: win

    screen: Notifs.popupTarget
    // over the first-run wizard nothing pops up (they wait in the history)
    visible: Notifs.popups.length > 0 && !Shell.setupLocked
    readonly property string pos: Config.notifications.position || "top-right"
    anchors.top: Place.top(pos)
    anchors.bottom: Place.bottom(pos)
    anchors.left: Place.left(pos)
    anchors.right: Place.right(pos)
    margins.top: Theme.u * 4
    margins.bottom: Theme.u * 4
    margins.left: Theme.u * 4
    margins.right: Theme.u * 4
    implicitWidth: Theme.u * 175
    implicitHeight: Math.max(1, col.implicitHeight + Theme.u * 3)
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "mephistoos-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    // the keyboard only while a reply is being typed in a card (Enter sends it, Esc gives it back)
    WlrLayershell.keyboardFocus: Notifs.replyTo ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Config.appearance.blur ? blurRegion : null
    Region {
        id: blurRegion
        radius: Theme.radius
        item: Theme.glass ? null : col
        // the glass lies under each card, not in the gaps between them
        regions: Theme.glass ? cards.grounds : []
    }

    Column {
        id: col
        width: parent.width - Theme.u * 3
        spacing: Theme.u * 5

        Repeater {
            id: cards
            property list<Region> grounds: []
            function regroup() {
                const all = [];
                for (let i = 0; i < count; i++)
                    if (itemAt(i))
                        all.push(itemAt(i).ground);
                grounds = all;
            }
            model: Notifs.popups
            onItemAdded: regroup()
            onItemRemoved: Qt.callLater(regroup)
            NotificationCard {
                id: card
                readonly property Region ground: Region {
                    // by numbers: an item's own slide would not move its region
                    x: Math.round(col.x + card.x + card._slideX)
                    y: Math.round(col.y + card.y)
                    width: card.width
                    height: card.height
                    radius: Theme.radius
                }
                required property var modelData
                notification: modelData
                width: col.width
                onMenuAsked: (x, y) => cardMenu.popup(Notifs.menuFor(modelData), "", x, y)
            }
        }
    }

    // a card's right-click menu (Notifs.menuFor)
    PxMenu {
        id: cardMenu
        parentWindow: win
        kind: "panel"
    }

    RightClickGuard {}
}

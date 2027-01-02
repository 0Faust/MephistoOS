pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// Mosaic's light: in every window that has an EdgeLight one lamp follows the pointer and tells the
// plates near it where it is. It works only while the pointer moves; at rest it costs nothing.
Singleton {
    id: root

    readonly property real reach: 110

    function lampOf(ground: Item): Item {
        for (const c of ground.children)
            if (c.isLamp === true)
                return c;
        return lamp.createObject(ground);
    }

    Component {
        id: lamp
        Item {
            id: self
            readonly property bool isLamp: true
            property var plates: []
            property var lit: []
            property bool stale: false
            property point seen
            anchors.fill: parent
            z: 1e6

            function add(plate) {
                if (!plates.includes(plate))
                    plates.push(plate);
            }
            function drop(plate) {
                plates = plates.filter(p => p !== plate);
                lit = lit.filter(p => p !== plate);
            }
            function look() {
                const at = hover.point.position, far = root.reach, now = [];
                if (hover.hovered)
                    for (const p of plates) {
                        if (!p.visible)
                            continue;
                        const q = p.mapFromItem(self, at.x, at.y);
                        if (q.x > -far && q.y > -far && q.x < p.width + far && q.y < p.height + far) {
                            p.spot = Qt.vector2d(q.x, q.y);
                            p.lit = true;
                            now.push(p);
                        }
                    }
                for (const p of lit)
                    if (!now.includes(p))
                        p.lit = false;
                lit = now;
            }

            // on the window's ground itself, not on the lamp lying over it: there it took the pointer
            // from the ground's own handlers, and a hidden taskbar no longer came out
            HoverHandler {
                id: hover
                parent: self.parent
                // each frame tells the point anew, moved or not: without the check frames would call frames
                onPointChanged: if (point.position !== self.seen) {
                    self.seen = point.position;
                    self.stale = true;
                }
                onHoveredChanged: self.stale = true
            }
            // a mouse speaks up to a thousand times a second: one look a frame is enough
            FrameAnimation {
                running: self.stale
                onTriggered: {
                    self.stale = false;
                    self.look();
                }
            }
        }
    }
}

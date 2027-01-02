pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The note as stained glass (widgets/NoteWidget, `src`): the heading and how much of the list is done
// on the bright pane, a pane to every box of the list, one to a run of plain text. A click on a box
// ticks it, anywhere else opens the editor.
PaneSheet {
    id: root

    readonly property string size: src.size
    cols: size === "s" ? 2 : size === "l" ? 4 : 3
    // as high as its lines, in whole cells
    rows: Math.max(size === "l" ? 3 : 2, Math.ceil((lines.implicitHeight + DesktopWidgets.gutter) / (Theme.u * 56)))
    readonly property string tone: ["a", "b", "c", "ta"][Math.max(0, Math.min(3, src.st.tint || 0))]
    readonly property var boxes: src.parsed.filter(l => l.kind === "box")
    readonly property bool hasHead: src.parsed.length > 0 && src.parsed[0].kind === "head"

    // the lines as panes: text under text is one
    readonly property var blocks: {
        const out = [];
        for (const l of src.parsed.slice(0, src.maxLines)) {
            const before = out[out.length - 1];
            if (l.kind === "text" && before && before.kind === "text")
                before.text += "\n" + l.text;
            else if (l.kind !== "text" || l.text.trim())
                out.push(Object.assign({}, l));
        }
        if (!hasHead)
            out.unshift({
                "kind": "head",
                "text": I18n.t("Заметка", "Note"),
                "at": -1
            });
        return out;
    }
    readonly property int hidden: Math.max(0, src.parsed.length - src.maxLines)

    // the room the lines leave is glass too
    Pane {
        y: lines.height + 2
        x: 0
        width: root.width
        height: Math.max(0, root.height - y)
        PaneText {
            on: parent.parent
            soft: true
            kind: "tiny"
            visible: root.hidden > 0
            x: Theme.u * 7
            y: Theme.u * 3
            text: "… +" + root.hidden
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: !root.src.face && !DesktopWidgets.editMode
        cursorShape: Qt.IBeamCursor
        onClicked: root.src.editorState.open()
    }

    Column {
        id: lines
        readonly property bool bare: root.bare
        width: parent.width
        spacing: 2
        Repeater {
            model: root.blocks
            Pane {
                id: line
                required property var modelData
                required property int index
                readonly property bool box: modelData.kind === "box"
                readonly property bool head: modelData.kind === "head"
                readonly property bool first: index === 0
                tone: first ? root.tone : head ? "ta" : "glass"
                x: 0
                width: lines.width
                height: Math.max(Theme.u * (head ? 19 : 15), words.implicitHeight + Theme.u * (head ? 8 : 6))
                hot: box && area.containsMouse
                Rectangle {
                    id: tick
                    visible: line.box
                    x: Theme.u * 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.u * 8
                    height: width
                    radius: Theme.u * 2
                    color: line.modelData.done ? MosaicGlass.colours.marka : "transparent"
                    border.width: line.modelData.done ? 0 : 1.5
                    border.color: line.soft
                    MosaicIcon {
                        visible: !!line.modelData.done
                        anchors.centerIn: parent
                        name: "check"
                        size: parent.width - 2
                        stroke: 3
                        ink: Theme.dark ? "#101418" : "#ffffff"
                    }
                }
                PaneText {
                    id: words
                    on: line
                    soft: line.box && !!line.modelData.done
                    x: line.box ? tick.x + tick.width + Theme.u * 5 : Theme.u * 7
                    width: parent.width - x - Theme.u * 6 - (count.visible ? count.width + Theme.u * 3 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    px: line.head ? 15 : 0
                    font.bold: line.head
                    font.strikeout: line.box && !!line.modelData.done
                    wrapMode: Text.Wrap
                    maximumLineCount: line.modelData.kind === "text" ? 12 : 3
                    elide: Text.ElideRight
                    text: line.modelData.text || " "
                }
                PaneText {
                    id: count
                    on: line
                    visible: line.first && root.boxes.length > 0
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.u * 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.boxes.filter(b => b.done).length + I18n.t(" из ", " of ") + root.boxes.length
                }
                MouseArea {
                    id: area
                    enabled: line.box && !root.src.face
                    visible: enabled
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.src.tick(line.modelData.at)
                    onDoubleClicked: {}
                }
            }
        }
    }
}

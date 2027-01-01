import QtQuick
import qs.config
import qs.services

// "label ........ control" row with an optional hint below the label.
// With `preview` set to a scene (widgets/previews/<scene>.qml), controls call
// show(value, caption) when an option is clicked and a looping preview.exe
// opens under the row; its × folds it away.
Item {
    id: root
    // inside the P5 settings window: its colours (Theme.tone)
    readonly property bool p5: settingsSkin === "p5"

    property string label: ""
    property string hint: ""
    readonly property string settingsSkin: Theme.settingsSkinFor(root.parent)
    // Settings (SettingsView.fluent): a row of its group's card, the control on its right, a
    // hairline between rows
    readonly property bool fluent: Theme.fluentFor(root.parent)
    property bool stackControls: false
    property bool pixelLayout: false
    // Mosaic: a switch on its own stands at the row's right edge, the words take the rest (its width; 0 = a column)
    property real tailWidth: Theme.mosaic ? loneSwitch(slot, 0) : 0
    function loneSwitch(item, depth) {
        const kids = item.children;
        let seen = null;
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i];
            // a Repeater has no look of its own; what is hidden by a property of its own has no size either
            if (k.bareSwitch === undefined && k.implicitWidth === 0 && k.children.length === 0)
                continue;
            if (seen)
                return 0;
            seen = k;
        }
        return !seen ? 0 : seen.bareSwitch === true ? seen.implicitWidth : seen.bareSwitch === undefined && depth < 4 ? loneSwitch(seen, depth + 1) : 0;
    }
    readonly property bool tailed: Theme.mosaic && tailWidth > 0
    readonly property bool stacked: !tailed && stackControls && width < Theme.fit(pixelLayout ? 220 : 160)
    readonly property int stackedPadding: pixelLayout ? Theme.u * 3 : Theme.gap / 2
    readonly property int stackedGap: pixelLayout ? Theme.u * 3 : Theme.gap
    readonly property int rightInset: 0
    property int labelWidth: tailed ? Math.max(0, width - tailWidth - Theme.u * 7) : stacked ? width - labels.x - rightInset : Math.min(Theme.u * 120, width * 0.45)
    default property alias control: slot.data
    property string preview: ""
    property string previewVariant: ""
    property string previewCaption: ""
    property bool previewOpen: false
    // where it sits in its card: a catalog's row sits in a slot of its own (CatalogPage)
    readonly property real placeY: parent && parent.catRow === true ? parent.y : y
    readonly property int rowHeight: {
        const content = stacked ? labels.implicitHeight + slot.height : Math.max(labels.implicitHeight, slot.height);
        if (stacked)
            return content + stackedPadding * 2 + stackedGap;
        if (fluent)
            return Math.max(Theme.fit(17), content + Theme.u * 7);
        return content + Theme.u * 2;
    }

    // new since you last looked (services/SettingsNews): a star after the label. The row's group
    // and page file come from its place on the page
    // (looked up when the news change: by then the page is put together)
    readonly property bool isNew: {
        if (!SettingsNews.news.count || !label)
            return false;
        let group = null, src = "";
        for (let p = root.parent; p; p = p.parent) {
            if (!group && p.advanced !== undefined && p.name !== undefined && p.title !== undefined)
                group = p;
            if (p.srcName !== undefined) {
                src = p.srcName;
                break;
            }
        }
        return !!group && SettingsNews.rowNew(src, group.name, label);
    }

    function show(value, caption) {
        if (!preview)
            return;
        previewVariant = String(value);
        previewCaption = caption || "";
        previewOpen = true;
        if (gif.item)
            gif.item.restart();
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: rowHeight + (gif.item ? gif.item.implicitHeight + Theme.u * 3 : 0)

    // the hairline above every row but the first of its card
    Rectangle {
        visible: root.fluent && root.placeY > 0
        width: parent.width
        height: Math.max(1, Theme.u / 2)
        color: Qt.alpha(Theme.toneOf(root.settingsSkin, "lo"), Theme.dark ? 0.7 : 0.35)
    }
    // classic: a hairline between the rows of a card, in the middle of the gap above
    Rectangle {
        visible: !root.fluent && root.placeY > 0 && !!root.parent && root.parent.fixedWidth === true
        y: -Math.round((root.parent && root.parent.spacing ? root.parent.spacing : Theme.u * 4) / 2) - height / 2
        width: parent.width
        height: Math.max(1, Theme.u / 2)
        color: Qt.alpha(Theme.toneOf(root.settingsSkin, "lo"), Theme.dark ? 0.9 : 0.55)
    }

    Column {
        id: labels
        x: 0
        width: root.labelWidth
        spacing: Theme.u * 2
        y: root.stacked ? root.stackedPadding : (root.rowHeight - implicitHeight) / 2
        PxText {
            id: labelText
            width: parent.width - (root.isNew ? newStar.width + Theme.u * 3 : 0)
            text: root.label
            wrapMode: Text.Wrap
            lineHeight: 1.2
            Loader {
                id: newStar
                active: root.isNew
                visible: active
                sourceComponent: NewStar {}
                x: Math.min(labelText.contentWidth, labelText.width) + Theme.u * 2
                y: Math.max(0, (Math.min(labelText.contentHeight, labelText.font.pixelSize * 1.4) - height) / 2)
            }
        }
        PxText {
            visible: root.hint !== ""
            width: parent.width
            text: root.hint
            kind: "tiny"
            dim: true
            wrapMode: Text.Wrap
            lineHeight: 1.2
        }
    }
    Item {
        id: slot
        readonly property bool fixedWidth: true // PxToggle wraps its label to fit
        x: root.stacked ? labels.x : labels.x + root.labelWidth + Theme.u * (root.fluent ? 5 : 6)
        width: root.stackControls ? Math.max(0, root.width - x - root.rightInset) : root.width - x - root.rightInset
        y: root.stacked ? labels.y + labels.implicitHeight + root.stackedGap : (root.rowHeight - height) / 2
        height: childrenRect.height
    }
    Loader {
        id: gif
        active: root.preview !== "" && root.previewOpen
        y: root.rowHeight + Theme.u
        x: root.stackControls && root.stacked ? labels.x : Math.min(root.labelWidth, Theme.u * 20)
        width: Math.min(root.width - x, Theme.u * 230)
        sourceComponent: PxPreview {
            width: gif.width
            height: implicitHeight
            scene: root.preview
            variant: root.previewVariant
            caption: root.previewCaption
            onCloseClicked: root.previewOpen = false
        }
    }
}

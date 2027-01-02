import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Current lyric line on the bar: typewriter reveal, old line slides away.
// The box is as wide as the song's longest line (up to maxWidth), so it stays
// put during a song; a line that still doesn't fit glides sideways instead of
// being cut. Left click: Lyrics settings, right click: the song's menu, middle click: pause / play.
Item {
    id: root

    required property string screenName
    property real maxWidth: Theme.u * 250
    property bool fixedWidth: false        // keep one width per song so the bar doesn't jump
    property string place: "bar"           // "halo": the line inside the Halo (Lyrics.placeOn)
    readonly property bool onThisScreen: Lyrics.placeOn(screenName) === place
    readonly property bool active: Config.lyrics.enabled && Lyrics.visibleToggle && Lyrics.hasLyrics && onThisScreen
    readonly property string line: Lyrics.current !== "" ? Lyrics.current : "♪ ~ ♪"
    readonly property real chrome: note.width + Theme.u * 6
    readonly property string fontFamily: Theme.fontBody
    readonly property int fontPx: Theme.sizeBody

    // widest line of the current song, measured once per song
    property real songText: 0
    function measureSong() {
        let w = fm.advanceWidth("♪ ~ ♪");
        for (const l of Lyrics.lines)
            w = Math.max(w, fm.advanceWidth(l.text || ""));
        songText = Math.ceil(w);
    }
    Connections {
        target: Lyrics
        function onLinesChanged() {
            root.measureSong();
        }
    }
    FontMetrics {
        id: fm
        font.family: root.fontFamily
        font.pixelSize: root.fontPx
        font.hintingPreference: Font.PreferFullHinting
        onFontChanged: root.measureSong()
    }

    visible: active && maxWidth >= Theme.u * 50
    // brightness follows the volume (services/LyricsGlow): a RØDECaster's fader, or how
    // loud the player really plays; never under 30 %
    opacity: LyricsGlow.opacity
    Behavior on opacity {
        NumberAnimation {
            duration: Motion.ms(260)
            easing.type: Easing.OutCubic
        }
    }
    implicitWidth: Math.min(maxWidth, (fixedWidth ? songText : fullW) + chrome)
    implicitHeight: Theme.u * 13
    clip: true

    readonly property bool coverReady: cover.status === Image.Ready
    property string shown: ""
    property string previous: ""
    property int typed: 0
    readonly property int typeStep: 1
    // widths as drawn: a hidden copy of the text (the probes below). FontMetrics' advances drift
    // from the native rendering by a few px over a line: the clip cut words in the middle and a
    // snug Halo cut the line's first letter
    readonly property real fullW: fullProbe.implicitWidth
    readonly property real typedW: typed >= shown.length ? fullW : typedProbe.implicitWidth
    readonly property real overflowW: Math.max(0, fullW - textBox.width)
    property real scrollX: 0

    // word by word (Lyrics.wordTimed): the words sung so far, no typewriter. The word just sung
    // rises into place (`fresh`, freshIn); the ones before it stand (`settled` characters)
    readonly property bool byWord: Lyrics.wordTimed && Lyrics.current !== ""
    property int settled: 0
    component Probe: PxText {
        visible: false
        font.family: root.fontFamily
        font.pixelSize: root.fontPx
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
    }
    Probe {
        id: fullProbe
        text: root.shown
    }
    Probe {
        id: typedProbe
        text: root.typed < root.shown.length ? root.shown.slice(0, root.typed) : ""
    }
    Probe {
        id: clipProbe
        text: root.clipChars < root.typed ? root.shown.slice(0, root.clipChars) : ""
    }
    readonly property int clipChars: byWord ? settled : typed
    readonly property real clipW: clipChars >= shown.length ? fullW : clipChars === typed ? typedW : clipProbe.implicitWidth
    Connections {
        target: Lyrics
        enabled: root.byWord
        function onWordCharsChanged() {
            const n = Math.min(root.shown.length, Lyrics.wordChars);
            if (n > root.typed && root.visible) {
                root.settled = root.typed;
                root.typed = n;
                freshIn.restart();
            } else {
                freshIn.stop();
                root.typed = n;
                root.settled = n;
            }
            // sung to its end: it stays where the caret pulled it (as the typewriter's line does)
            if (root.typed >= root.shown.length)
                root.scrollX = root.overflowW;
        }
    }

    onLineChanged: {
        previous = shown;
        shown = line;
        glide.stop();
        scrollX = 0;
        if (byWord) {
            typer.stop();
            freshIn.stop();
            typed = Math.min(shown.length, Lyrics.wordChars);
            settled = typed;
            if (visible) {
                slide.restart();
            }
            if (typed >= shown.length)
                startGlide();
            return;
        }
        // unseen (no lyrics room, another screen): no typing and no slide to animate
        if (!Config.lyrics.typewriter || !visible) {
            typed = shown.length;
            startGlide();
            return;
        } else {
            typed = 0;
            const dur = Math.max(0.3, Lyrics.lineEnd - Lyrics.lineStart);
            // a few characters a tick (same total time): fewer text rebuilds and measurements
            typer.interval = Math.max(12, Math.min(38, dur * 1000 * 0.45 / Math.max(1, shown.length))) * typeStep;
            typer.restart();
        }
        slide.restart();
    }
    Component.onCompleted: {
        shown = line;
        typed = shown.length;
        measureSong();
    }
    // long line: read the start, then glide to the end within the line's time
    function startGlide() {
        if (overflowW <= 0)
            return;
        const dur = Math.max(1.2, Lyrics.lineEnd - Lyrics.lineStart);
        glideMove.to = overflowW;
        glideMove.duration = Math.max(900, Math.min(8000, dur * 1000 * 0.55));
        glide.restart();
    }

    Timer {
        id: typer
        repeat: true
        onTriggered: {
            let n = Math.min(root.shown.length, root.typed + root.typeStep);
            // never cut a surrogate pair (emoji) in the middle
            const c = root.shown.charCodeAt(n - 1);
            if (n < root.shown.length && c >= 0xD800 && c <= 0xDBFF)
                n++;
            root.typed = n;
            if (root.typed >= root.shown.length) {
                stop();
                // the caret already pulled the text to its end
                root.scrollX = root.overflowW;
            }
        }
    }
    SequentialAnimation {
        id: glide
        PauseAnimation {
            duration: Motion.ms(700)
        }
        NumberAnimation {
            id: glideMove
            target: root
            property: "scrollX"
            easing.type: Easing.InOutSine
        }
    }

    Item {
        id: note
        width: Config.lyrics.artwork === "cover" ? Theme.u * 12 : Theme.u * 8
        height: Theme.u * 12
        anchors.verticalCenter: parent.verticalCenter
        // note + text centred as one piece
        x: Math.max(0, Math.round((root.width - root.chrome - Math.min(root.fullW, root.width - root.chrome)) / 2))
        Behavior on x {
            NumberAnimation {
                duration: Motion.ms(160)
                easing.type: Easing.OutCubic
            }
        }
        opacity: Lyrics.playing ? 1 : 0.6
        Image {
            id: cover
            anchors.fill: parent
            source: Config.lyrics.artwork === "cover" ? Lyrics.artUrl : ""
            // in the Halo a source pixel an art pixel, no smoothing: square and sharp, as music.sh's
            sourceSize: root.place === "halo" ? Qt.size(Math.max(4, Math.round(width / Theme.u)), Math.max(4, Math.round(height / Theme.u))) : Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: status === Image.Ready
            smooth: root.place !== "halo"
            clip: true
        }
        PxIcon {
            anchors.centerIn: parent
            name: Lyrics.playing ? "music" : "pause"
            visible: cover.status !== Image.Ready || !Lyrics.playing
            pixel: Math.max(1, Theme.u - 1)
        }
    }

    Item {
        id: textBox
        anchors.left: note.right
        anchors.leftMargin: Theme.u * 4
        anchors.right: parent.right
        anchors.rightMargin: Theme.u * 2
        height: parent.height
        clip: true

        // previous line sliding up and out
        PxText {
            id: old
            width: parent.width
            height: implicitHeight
            anchors.verticalCenter: parent.verticalCenter
            text: root.previous
            elide: Text.ElideRight
            color: Theme.textDim
            font.family: root.fontFamily
            font.pixelSize: root.fontPx
            renderType: Text.NativeRendering
            opacity: 0
        }
        PxText {
            id: cur
            // typing: the whole line is laid out once and a clip uncovers it (+ a caret item), instead of
            // rebuilding the rich text on every character
            readonly property bool typing: root.clipChars < root.shown.length
            width: typing ? root.clipW + Theme.u * 3 : Math.max(parent.width, root.fullW + Theme.u * 4)
            clip: typing
            height: implicitHeight
            font.family: root.fontFamily
            font.pixelSize: root.fontPx
            renderType: Text.NativeRendering
            // while typing (or the words coming), the caret pulls a long line along; afterwards
            // scrollX holds / glides
            x: typer.running || root.byWord && typing ? -Math.min(Math.max(0, root.typedW + Theme.u * 3 - textBox.width), root.byWord ? root.overflowW : Infinity) : -Math.min(root.scrollX, root.overflowW)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.StyledText
            color: Lyrics.current === "" || !Lyrics.playing ? Theme.textDim : Theme.text
            text: Qt.escapeHtml(root.shown)
            PxText {
                visible: cur.typing
                x: root.typedW
                font.family: cur.font.family
                font.pixelSize: cur.font.pixelSize
                renderType: Text.NativeRendering
                color: Theme.accent
                text: "▌"
            }
        }

        // word by word: the word just sung, coming up into its place over the line
        PxText {
            id: fresh
            visible: root.byWord && root.settled < root.typed
            x: cur.x + root.clipW
            anchors.verticalCenter: parent.verticalCenter
            // the hop in whole art pixels and the fade in tenths: the window draws a frame per
            // step, not each frame of the monitor for every word sung (03.11)
            property int hop: 0
            property int fade: 10
            anchors.verticalCenterOffset: hop * Theme.u
            opacity: fade / 10
            font.family: cur.font.family
            font.pixelSize: cur.font.pixelSize
            renderType: Text.NativeRendering
            textFormat: Text.PlainText
            color: cur.color
            text: root.shown.slice(root.settled, root.typed)
        }
        ParallelAnimation {
            id: freshIn
            NumberAnimation {
                target: fresh
                property: "fade"
                from: 3
                to: 10
                duration: Motion.ms(90)
                easing.type: Easing.OutQuad
            }
            // a hop on the beat: up from below, a little past its place and back
            NumberAnimation {
                target: fresh
                property: "hop"
                from: 3
                to: 0
                duration: Motion.ms(200)
                easing.type: Easing.OutBack
                easing.overshoot: 3
            }
            onFinished: root.settled = root.typed
        }

        ParallelAnimation {
            id: slide
            NumberAnimation {
                target: old
                property: "anchors.verticalCenterOffset"
                from: 0
                to: -Theme.u * 8
                duration: Motion.ms(220)
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: old
                property: "opacity"
                from: 0.8
                to: 0
                duration: Motion.ms(220)
            }
            NumberAnimation {
                target: cur
                property: "anchors.verticalCenterOffset"
                from: Theme.u * 6
                to: 0
                duration: Motion.ms(180)
                easing.type: Easing.OutBack
            }
        }
    }

    MouseArea {
        id: lineArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            if (m.button === Qt.MiddleButton) {
                if (Lyrics.player && Lyrics.player.canTogglePlaying)
                    Lyrics.player.togglePlaying();
            } else if (m.button === Qt.RightButton) {
                songMenu.active = true;
                const p = lineArea.mapToItem(null, m.x, m.y);
                if (songMenu.item)
                    songMenu.item.popup(Lyrics.playerMenu(), "", p.x, p.y);
            } else
                Shell.openSettings("lyrics");
        }
    }
    LazyLoader {
        id: songMenu
        PxMenu {
            parentWindow: root.QsWindow.window
            kind: root.place === "halo" ? "halo" : "panel"
        }
    }
}

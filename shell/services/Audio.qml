pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default sink/source volume + device lists. Only changes things on explicit calls.
Singleton {
    id: root

    // the default output; with mono audio on (services/MonoAudio) the system's default is the mono
    // twin, and this is the real device behind it, so volume and lists stay on the device
    readonly property PwNode sink: MonoAudio.isTwin(Pipewire.defaultAudioSink) ? (byName(MonoAudio.master) || Pipewire.defaultAudioSink) : Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool ready: !!sink && !!sink.audio
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    readonly property real micVolume: source && source.audio ? source.audio.volume : 0
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false

    readonly property var nodes: Pipewire.nodes.values
    readonly property var sinks: nodes.filter(n => n.audio && n.isSink && !n.isStream && n.name !== MonoAudio.twinName)
    function byName(name) {
        return name ? sinks.find(n => n.name === name) || null : null;
    }
    readonly property var sources: nodes.filter(n => n.audio && !n.isSink && !n.isStream)
    readonly property var streams: nodes.filter(n => n.audio && n.isStream && n.isSink)
    // what the mixers list: programs playing sound. Not MephistoOS's own clicks and chimes
    // (quickshell's SoundEffect, pw-play): they come and go every click and made the
    // mixer jump. Not virtual-sink plumbing either (loopbacks: node.virtual / link-group).
    readonly property var appStreams: streams.filter(n => isAppStream(n)).sort((a, b) => a.id - b.id)
    property string _streamOverridesJson: "{}"
    readonly property var streamOverrides: JSON.parse(_streamOverridesJson)
    function isAppStream(n) {
        const p = n.properties || {};
        if (String(p["node.virtual"]) === "true" || String(p["node.link-group"] || "").startsWith("loopback"))
            return false;
        const app = String(p["application.name"] || p["node.name"] || n.name || "");
        if (app === "quickshell" || app === "pw-play" || app === "pw-cat" || app === "mephistoos-sfx")
            return false;
        return String(p["media.name"] || "").indexOf("/mephistoos/sounds/") < 0;
    }
    function streamName(n) {
        const p = n.properties || {};
        return p["application.name"] || p["media.name"] || nodeName(n);
    }

    signal changed(string what)

    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.sinks).concat(root.sources).concat(root.streams)
    }

    function nodeName(n) {
        if (!n)
            return "—";
        return n.description || n.nickname || n.name || "?";
    }

    function setVolume(v) {
        if (!ready)
            return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1.5, v));
        changed("volume");
    }
    function step(delta) {
        setVolume(Math.round((volume + delta) * 100) / 100);
    }
    function toggleMute() {
        if (!ready)
            return;
        sink.audio.muted = !sink.audio.muted;
        changed("volume");
    }
    function toggleMic() {
        if (!source || !source.audio)
            return;
        source.audio.muted = !source.audio.muted;
        changed("mic");
    }
    function setDefaultSink(node) {
        Pipewire.preferredDefaultAudioSink = node;
    }
    function setDefaultSource(node) {
        Pipewire.preferredDefaultAudioSource = node;
    }
    // Route an individual PipeWire app stream to a specific output sink (per-app audio router)
    function moveStreamToSink(streamNode, sinkNode) {
        if (!streamNode || !sinkNode)
            return;
        const sid = String(streamNode.id);
        const sname = String(sinkNode.name || "");
        if (!sid || !sname)
            return;
        Quickshell.execDetached(["pw-metadata", "-n", "default", sid, "target.object", sname]);
        const next = Object.assign({}, streamOverrides);
        next[sid] = sname;
        _streamOverridesJson = JSON.stringify(next);
        changed("route");
    }
    function streamSinkIndex(streamNode) {
        if (!streamNode || sinks.length === 0)
            return 0;
        const sid = String(streamNode.id);
        const target = streamOverrides[sid] || (streamNode.properties && streamNode.properties["target.object"]) || (sink ? sink.name : "");
        const idx = sinks.findIndex(s => s && s.name === target);
        return idx >= 0 ? idx : 0;
    }
    function cycleStreamSink(streamNode) {
        if (!streamNode || sinks.length < 2)
            return;
        const nextIdx = (streamSinkIndex(streamNode) + 1) % sinks.length;
        moveStreamToSink(streamNode, sinks[nextIdx]);
    }
}

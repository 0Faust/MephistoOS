.pragma library
// A plugin's command (manifest "menu": exec) written when the shell had another name and was started
// as `qs -c NAME`: the same call to the shell that runs now. `names` are the old ones
// (data/old-names.json "shell"), of the configuration and of its main IPC target alike; everything
// else in the command stays as it is. A plugin's own QML starting such a command is not seen here.
function command(text, names, shellDir) {
    const old = names.map(n => n.replace(/[^\w]/g, "\\$&")).join("|");
    if (!old)
        return text;
    const dir = /^[\w@%+=:,.\/-]+$/.test(shellDir) ? shellDir : "'" + shellDir.replace(/'/g, "'\\''") + "'";
    return String(text).replace(new RegExp("\\b(?:qs|quickshell)\\s+(?:-c|--config)[\\s=]+(?:" + old + ")(\\s+ipc\\s+)(?:(call\\s+)(?:" + old + ")(?=\\s))?", "g"), (all, ipc, call) => "qs -p " + dir + ipc + (call ? call + "mephistoos" : ""));
}

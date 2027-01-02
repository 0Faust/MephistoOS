.pragma library
// A plugin's command (manifest "menu": exec) written when the shell had another name and was started
// as `qs -c NAME`: the same call to the shell that runs now. `names` are the old ones
// (data/old-names.json "shell"); everything else in the command stays as it is.
function command(text, names, shellDir) {
    const old = names.map(n => n.replace(/[^\w]/g, "\\$&")).join("|");
    if (!old)
        return text;
    const dir = /^[\w@%+=:,.\/-]+$/.test(shellDir) ? shellDir : "'" + shellDir.replace(/'/g, "'\\''") + "'";
    return String(text).replace(new RegExp("\\b(?:qs|quickshell)\\s+(?:-c|--config)[\\s=]+(?:" + old + ")(?=\\s+ipc\\s)", "g"), () => "qs -p " + dir);
}

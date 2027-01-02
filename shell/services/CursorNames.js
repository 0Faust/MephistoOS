.pragma library
// A cursor set of ours this shell no longer makes: named <our name>-…, and not in the list of sets
// (`made`; empty: not read yet). `names` are our names, old → new (data/old-names.json "names").
// Sets of others (macOS-BigSur, We10XOS-dark) are never ours.
function isGone(name, made, names) {
    const ours = Object.keys(names).concat(Object.values(names));
    return made.length > 0 && !made.includes(name) && ours.some(n => String(name || "").startsWith(n + "-"));
}

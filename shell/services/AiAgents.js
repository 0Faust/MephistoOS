.pragma library

// The thinking part of AiAgents.qml: what is worth a notification, and whose window is whose.

const SHORT = 20000     // ms: an answer quicker than this is not worth a notification

// known: {key: {state, began}} of the last look, null before the first; focused: keys whose window is in front
function news(known, agents, focused) {
    const now = {}, out = []
    for (const a of agents) {
        const was = known ? known[a.key] : null
        const busy = s => s === "working" || s === "waiting"
        const began = was && busy(was.state) ? was.began : a.since
        now[a.key] = { state: a.state, began: began }
        if (!was || was.state === a.state || focused.includes(a.key))
            continue
        if (a.state === "waiting" || ((a.state === "done" || a.state === "error") && busy(was.state) && a.since - began >= SHORT))
            out.push(a)
    }
    return { known: now, news: out }
}

// the window an agent runs in, -1 when there is none to be sure of
function windowOf(agent, windows) {
    for (const pid of agent.pids) {
        const own = windows.filter(w => w.pid === pid)
        if (!own.length)
            continue
        // one terminal process may hold many windows
        const named = s => s ? own.find(w => String(w.title || "").includes(s)) : undefined
        return (named(agent.title) || named(agent.project) || own[0]).id
    }
    const app = agent.agent === "antigravity" ? windows.find(w => String(w.app_id || "").toLowerCase().includes("antigravity")) : null
    return app ? app.id : -1
}

function order(agents) {
    const rank = ["waiting", "error", "working", "done", "stopped", "open"]
    return agents.slice().sort((a, b) => rank.indexOf(a.state) - rank.indexOf(b.state) || b.since - a.since)
}

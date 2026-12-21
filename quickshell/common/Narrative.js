.pragma library
.import "Timeline.js" as T

// Text for the terminal and the event log, picked from the current event. Nothing
// typed into the password field gets here.
function payoffLine(f) {
    switch (f.payoff || f.finale) {
        case "clean": return "Ghost / Clean exit. Even the log says we left early.";
        case "rescue": return "ICEbreaker / Three out. I’ll close the door.";
        case "shatter": return "Leech / Save me a piece of that eye.";
        case "spoof": return "Wraith / Look who just made payroll.";
        case "hijack": return "Ghost / Their cameras see an empty room.";
        case "swarm": return "Leech / Relay stripped. Bring it home, B73.";
        case "bite": return "Leech / That seal looked expensive.";
        case "header": return "Ghost / I changed the visitor policy.";
        case "crew": return "Wraith / Everybody in the frame.";
        case "farewell": return "Ghost / Last one out, kill the lights.";
        default: return "Wraith / Smile for the audit.";
    }
}

function terminal(f, method, serviceFailed, names) {
    const {type, daemonIndex, hops} = f.event;
    const jammer = f.daemons[f.jammer].id + ":~";
    const command = (prefix, text, note) => ({prefix, text, note});
    switch (type) {
        case "trace":
            return command("ice@03", "trace " + f.route.hops[2].id, [
                names[f.jammer] + " throws a decoy over " + names[f.outer] + ".",
                "Decoy recognized. Black ICE marks " + names[f.outer] + ".",
                "Split trace on " + names[f.outer] + " and " + names[f.damageOrder[1]] + ".",
                "Elite ICE rotates the scan. No blind side."
            ][f.tier - 1]);
        case "lost":
            if (hops === 2)
                return command("ice@03", "exit burned", names[daemonIndex] + " is down. "
                    + (f.tier === 1 ? "ICE copied the decoy." : "Two hops left."));
            if (hops === 1)
                return command("ice@03", "proxy burned",
                    "One proxy left. " + names[f.target] + " holds the line.");
            return command("ice@03", "seal tty03", "Last proxy burned. The deck cuts the link.");
        case "rejected":
            return command("ice@03", serviceFailed ? "channel error" : "reject credential",
                "Militech is closing the route");
        case "patch":
            return command("deck:~", "load icebreaker", "ICEbreaker / I have local power. Give me the line.");
        case "jam":
            return command(jammer, "jam trace", daemonIndex === 0
                ? "Wraith / I’ve got the scanner. Somebody get Ghost."
                : "Ghost / Trace stalled. Two hops breathing.");
        case "restore":
            return command(jammer, "restore " + f.daemons[daemonIndex].id,
                f.history[0].name + " → " + f.route.hops[2].name + ". Reloading " + names[daemonIndex] + ".");
        case "flood":
            return command("leech:~", "flood relay", "Leech / Wings open. Take the relay.");
        case "open":
            return command("runner@03", "open session", payoffLine(f));
        default:
            return command("runner@03", ["submit credential", "scan face", "scan fingerprint"][method],
                "Awaiting Militech response");
    }
}

function eventText(f, names) {
    if (f.sessionOpen)
        return ["session granted / proxies released", "false trail planted / route closed",
            "signal clear / crew extracted"][f.variant];
    if (f.atPrompt) {
        if (f.resumed)
            return [
                "Ghost / Back on watch. Gate's yours.",
                "Leech / Still here. All 96 of us.",
                "Wraith / Cold deck. Warm trail."
            ][f.variant];
        switch (f.incident) {
            case "sweep": return f.phase < .6 ? "Militech / routine scan" : "Ghost / probe deflected";
            case "lag": return "route / " + f.route.hops.find(h => h.status === "DELAYED").name
                + " latency spike";
            case "swarm": return "Leech / Count wings. Somebody drifted.";
            case "glitch": return "Wraith / Nice badge. Mine now.";
            case "counterfeit": return f.phase < .5 ? "deck / two Ghost images. One silent."
                : "Wraith / Fake. Ghost always blinks twice.";
            case "courier": return f.phase < .5 ? "Leech / B73, where’d you go?"
                : "Leech / Back with a piece of their seal.";
            case "echo": return f.phase < .5 ? "route / ping from burned " + f.history[2].name
                : "Ghost / Let them follow the echo.";
        }
        if (f.repairs && f.repairAge >= 0 && f.repairAge < T.repairDebrief)
            return [
                "Ghost / They remember our pattern.",
                "Wraith / New badge. Same crooked grin.",
                "Leech / All wings accounted for."
            ][f.variant];
        return f.repairs ? "fresh route / ready for retry" : "waiting for operator";
    }
    if (f.booting) {
        const started = T.launch.filter(t => t <= f.t).length;
        if (!started)
            return "bringing monitors online";
        return started <= 3 ? "starting " + names[started - 1] : "loading ICEbreaker into standby";
    }
    if (f.recovering) {
        if (f.t < T.bridgeReady)
            return "ICEbreaker / bridging isolated deck";
        if (f.t < T.daemonsReady)
            return "rebuilding chain / " + f.hops + " hops online";
        return "ICEbreaker / Keep the stitches.";
    }
    const {type, daemonIndex, hops} = f.event;
    switch (type) {
        case "trace": return ["cover / " + names[f.jammer] + " masks " + names[f.outer],
            "ambush / decoy traced to " + names[f.outer], "containment / split trace",
            "elite ICE / rotating sweep"][f.tier - 1];
        case "lost": return f.route.sealed ? "uplink severed / deck isolated"
            : f.route.hops[hops].name + " burned / " + names[daemonIndex] + " offline";
        case "rejected": return "ICE / sealing the route";
        case "patch": return "loading emergency patch";
        case "denied": return "recovery image verified";
        case "jam": return names[daemonIndex] + " / trace stalled";
        case "restore": return names[daemonIndex] + " / new proxy";
        case "flood": return "Leech / ICE integrity falling";
        case "open": return "relay offline / opening session";
        default: return "credential pending";
    }
}

function bootCue(t, login) {
    if (t >= T.terminalBound) {
        const note = login
            ? "Three proxies in place. First contact."
            : "Leech is back. Three proxies in place.";
        return {start: T.terminalBound, prefix: "runner@03", text: "bind tty03",
                note: t >= T.inputRestored ? "Local input restored" : note};
    }
    if (t >= T.ghostAttached)
        return {start: T.ghostAttached, prefix: "wraith:~", text: "attach ghost",
                note: "Ghost is watching for a trace"};
    if (t >= T.loginFound) {
        const note = login ? "Wraith finds the login prompt." : "Wraith recognizes your session.";
        return {start: T.loginFound, prefix: "mt:/auth", text: "input buffered", note};
    }
    return {
        start: 0, prefix: "mt:/auth", text: login ? "locate ingress" : "resume link",
        note: login ? "Wraith is looking for a way in." : "Ghost kept the channel open. Reconnecting."
    };
}

function recoveryCue(frame) {
    const t = frame.t;
    if (t >= T.rebind)
        return {start: T.rebind, prefix: "runner@03", text: "bind tty03",
            note: "The terminal is yours again"};
    if (t >= T.daemonsReady)
        return {start: T.daemonsReady, prefix: "breaker:~", text: "detach --clean",
                note: "ICEbreaker / Your bridge now. Stay ghost."};
    if (t >= T.reload[1]) {
        const note = [
            "Leech / Ghost, Wraith. Sound off.",
            "Leech / Give that eye a false trail.",
            "Leech / Wraith, steal us a service badge.",
            "Leech / Three channels. Change formation."
        ][frame.tier - 1];
        return {start: T.reload[1], prefix: "leech:~", text: "spawn ghost wraith", note};
    }
    if (t >= T.bridgeReady)
        return {start: T.bridgeReady, prefix: "breaker:~", text: "reload leech",
                note: "ICEbreaker / Leech first. I need those wings."};
    return {start: T.sessionReady, prefix: "breaker:~", text: "bridge online",
            note: "ICEbreaker / " + frame.history[2].name + " burned. Bypass on my mark."};
}

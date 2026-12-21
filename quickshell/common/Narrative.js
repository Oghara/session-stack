.pragma library
.import "Timeline.js" as Timeline

// Text for the terminal and the event log, picked from the current event. Nothing
// typed into the password field gets here.
function payoffLine(frame) {
    switch (frame.payoff || frame.finale) {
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

function terminal(frame, method, serviceFailed, names) {
    const { type, daemonIndex, hops } = frame.event;
    const jammer = frame.daemons[frame.jammer].id + ":~";

    function command(prefix, text, note) {
        return { prefix: prefix, text: text, note: note };
    }

    switch (type) {
        case "trace": {
            const traceNotes = [
                names[frame.jammer] + " throws a decoy over " + names[frame.outer] + ".",
                "Decoy recognized. Black ICE marks " + names[frame.outer] + ".",
                "Split trace on " + names[frame.outer] + " and " + names[frame.damageOrder[1]] + ".",
                "Elite ICE rotates the scan. No blind side."
            ];
            return command("ice@03", "trace " + frame.route.hops[2].id, traceNotes[frame.tier - 1]);
        }
        case "lost":
            if (hops === 2) {
                const detail = frame.tier === 1 ? "ICE copied the decoy." : "Two hops left.";
                return command("ice@03", "exit burned", names[daemonIndex] + " is down. " + detail);
            }
            if (hops === 1) {
                return command("ice@03", "proxy burned",
                    "One proxy left. " + names[frame.target] + " holds the line.");
            }
            return command("ice@03", "seal tty03", "Last proxy burned. The deck cuts the link.");
        case "rejected":
            return command("ice@03", serviceFailed ? "channel error" : "reject credential",
                "Militech is closing the route");
        case "patch":
            return command("deck:~", "load icebreaker",
                "ICEbreaker / I have local power. Give me the line.");
        case "jam":
            return command(jammer, "jam trace", daemonIndex === 0
                ? "Wraith / I’ve got the scanner. Somebody get Ghost."
                : "Ghost / Trace stalled. Two hops breathing.");
        case "restore":
            return command(jammer, "restore " + frame.daemons[daemonIndex].id,
                frame.history[0].name + " → " + frame.route.hops[2].name
                    + ". Reloading " + names[daemonIndex] + ".");
        case "flood":
            return command("leech:~", "flood relay", "Leech / Wings open. Take the relay.");
        case "open":
            return command("runner@03", "open session", payoffLine(frame));
        default: {
            const action = ["submit credential", "scan face", "scan fingerprint"][method];
            return command("runner@03", action, "Awaiting Militech response");
        }
    }
}

function eventText(frame, names) {
    if (frame.sessionOpen) {
        const lines = [
            "session granted / proxies released",
            "false trail planted / route closed",
            "signal clear / crew extracted"
        ];
        return lines[frame.variant];
    }

    if (frame.atPrompt) {
        if (frame.resumed) {
            const resumeLines = [
                "Ghost / Back on watch. Gate's yours.",
                "Leech / Still here. All 96 of us.",
                "Wraith / Cold deck. Warm trail."
            ];
            return resumeLines[frame.variant];
        }

        switch (frame.incident) {
            case "sweep":
                return frame.phase < 0.6 ? "Militech / routine scan" : "Ghost / probe deflected";
            case "lag": {
                const delayedHop = frame.route.hops.find(hop => hop.status === "DELAYED");
                return "route / " + delayedHop.name + " latency spike";
            }
            case "swarm":
                return "Leech / Count wings. Somebody drifted.";
            case "glitch":
                return "Wraith / Nice badge. Mine now.";
            case "counterfeit":
                return frame.phase < 0.5
                    ? "deck / two Ghost images. One silent."
                    : "Wraith / Fake. Ghost always blinks twice.";
            case "courier":
                return frame.phase < 0.5
                    ? "Leech / B73, where’d you go?"
                    : "Leech / Back with a piece of their seal.";
            case "echo":
                return frame.phase < 0.5
                    ? "route / ping from burned " + frame.history[2].name
                    : "Ghost / Let them follow the echo.";
        }

        if (frame.repairs && frame.repairAge >= 0 && frame.repairAge < Timeline.repairDebrief) {
            const debriefLines = [
                "Ghost / They remember our pattern.",
                "Wraith / New badge. Same crooked grin.",
                "Leech / All wings accounted for."
            ];
            return debriefLines[frame.variant];
        }

        return frame.repairs ? "fresh route / ready for retry" : "waiting for operator";
    }

    if (frame.booting) {
        const started = Timeline.launch.filter(time => time <= frame.t).length;
        if (!started)
            return "bringing monitors online";
        return started <= 3 ? "starting " + names[started - 1] : "loading ICEbreaker into standby";
    }

    if (frame.recovering) {
        if (frame.t < Timeline.bridgeReady)
            return "ICEbreaker / bridging isolated deck";
        if (frame.t < Timeline.daemonsReady)
            return "rebuilding chain / " + frame.hops + " hops online";
        return "ICEbreaker / Keep the stitches.";
    }

    const { type, daemonIndex, hops } = frame.event;
    switch (type) {
        case "trace": {
            const traceLines = [
                "cover / " + names[frame.jammer] + " masks " + names[frame.outer],
                "ambush / decoy traced to " + names[frame.outer],
                "containment / split trace",
                "elite ICE / rotating sweep"
            ];
            return traceLines[frame.tier - 1];
        }
        case "lost":
            if (frame.route.sealed)
                return "uplink severed / deck isolated";
            return frame.route.hops[hops].name + " burned / " + names[daemonIndex] + " offline";
        case "rejected":
            return "ICE / sealing the route";
        case "patch":
            return "loading emergency patch";
        case "denied":
            return "recovery image verified";
        case "jam":
            return names[daemonIndex] + " / trace stalled";
        case "restore":
            return names[daemonIndex] + " / new proxy";
        case "flood":
            return "Leech / ICE integrity falling";
        case "open":
            return "relay offline / opening session";
        default:
            return "credential pending";
    }
}

function bootCue(t, login) {
    if (t >= Timeline.terminalBound) {
        const note = login
            ? "Three proxies in place. First contact."
            : "Leech is back. Three proxies in place.";
        return {
            start: Timeline.terminalBound,
            prefix: "runner@03",
            text: "bind tty03",
            note: t >= Timeline.inputRestored ? "Local input restored" : note
        };
    }

    if (t >= Timeline.ghostAttached) {
        return {
            start: Timeline.ghostAttached,
            prefix: "wraith:~",
            text: "attach ghost",
            note: "Ghost is watching for a trace"
        };
    }

    if (t >= Timeline.loginFound) {
        const note = login ? "Wraith finds the login prompt." : "Wraith recognizes your session.";
        return { start: Timeline.loginFound, prefix: "mt:/auth", text: "input buffered", note: note };
    }

    return {
        start: 0,
        prefix: "mt:/auth",
        text: login ? "locate ingress" : "resume link",
        note: login
            ? "Wraith is looking for a way in."
            : "Ghost kept the channel open. Reconnecting."
    };
}

function recoveryCue(frame) {
    const t = frame.t;

    if (t >= Timeline.rebind) {
        return {
            start: Timeline.rebind,
            prefix: "runner@03",
            text: "bind tty03",
            note: "The terminal is yours again"
        };
    }

    if (t >= Timeline.daemonsReady) {
        return {
            start: Timeline.daemonsReady,
            prefix: "breaker:~",
            text: "detach --clean",
            note: "ICEbreaker / Your bridge now. Stay ghost."
        };
    }

    if (t >= Timeline.reload[1]) {
        const notes = [
            "Leech / Ghost, Wraith. Sound off.",
            "Leech / Give that eye a false trail.",
            "Leech / Wraith, steal us a service badge.",
            "Leech / Three channels. Change formation."
        ];
        return {
            start: Timeline.reload[1],
            prefix: "leech:~",
            text: "spawn ghost wraith",
            note: notes[frame.tier - 1]
        };
    }

    if (t >= Timeline.bridgeReady) {
        return {
            start: Timeline.bridgeReady,
            prefix: "breaker:~",
            text: "reload leech",
            note: "ICEbreaker / Leech first. I need those wings."
        };
    }

    return {
        start: Timeline.sessionReady,
        prefix: "breaker:~",
        text: "bridge online",
        note: "ICEbreaker / " + frame.history[2].name + " burned. Bypass on my mark."
    };
}

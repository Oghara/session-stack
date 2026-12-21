.pragma library
.import "CrimsonTheme.js" as Theme
.import "Timeline.js" as T
.import "EncounterEvents.js" as Events
.import "SwitchboardModel.js" as Model
.import "Narrative.js" as Narrative

const WRAITH = 0, GHOST = 1, LEECH = 2;
var daemonNames = ["WRAITH", "GHOST", "LEECH"];
const targets = ["LOGIN PROMPT", "TRACE SCANNER", "ICE RELAY"];
var paneX = [0, 474, 990];
var paneWidth = [474, 516, 450];

function paneStart(index) {
    return .02 + .17 * index;
}

function tint(from, to, amount) {
    let color = "#";
    for (let i = 1; i < 7; i += 2) {
        const a = parseInt(from.slice(i, i + 2), 16);
        const b = parseInt(to.slice(i, i + 2), 16);
        const channel = Math.round(a * (1 - amount) + b * amount);
        color += channel.toString(16).padStart(2, "0");
    }
    return color;
}

// The core stays at x=800. Extra width spreads the cards and lengthens the cables.
function layout(width, height, room) {
    const margin = (width - 1600) / 2;
    const spread = margin * .73;
    const extra = height - 900;
    const compact = T.span(height / (900 + 180 * room), 1.1, 1.35);
    const boardY = 10 + extra * .14 + 36 * compact;
    const boardScale = .9 + .1 * room + .1 * compact;
    const sx = 1324 / 1440 + (width - 1600) * .0004 + .05 * compact;
    const sy = .88 + .16 * room + .09 * compact;
    const deck = {x: 800 - 720 * sx, y: height - 190 - 46 * room - 22 * compact, sx, sy};
    return {
        width, height, margin, spread, room, boardY, boardScale, deck,
        rail: deck.y - 22 - 9 * room,
        accessY: 515 + extra * .52,
        accessScale: 1 + .075 * room + .23 * compact,
        cards: [175 - spread, 1150 + spread, 175 - spread, 1150 + spread],
        ports: [522 - spread * .58, 1078 + spread * .58],
        rows: [211, 398 + 18 * room]
    };
}

function uplinkStrength(frame) {
    const t = frame.t;
    if (frame.recovering)
        return T.span(t, T.rebuildHops[2], T.daemonsReady);
    if (frame.booting)
        return T.span(t, .42, T.bootHops[2]);
    if (frame.accepted)
        return 1 - T.span(t, T.uplinkReleased, T.sessionReady);
    return 1 - T.span(t, T.lastProxyLost, T.uplinkLost);
}

// When ICE reaches each hop, indexed by how many are left.
const traceSteps = [T.lastProxyLost, T.secondProxyLost, T.firstProxyLost, T.traceStarted];

function sharedRoute(frame) {
    const {t, generation, recovering, sessionOpen} = frame;
    const building = frame.booting || recovering;
    const count = frame.event.hops;
    const target = count - 1;
    const sealed = !building && !count && !sessionOpen;
    const traced = frame.fighting && !building && !frame.accepted && count > 0;
    const surge = frame.incident === "lag" ? (generation + 1) % 3 : -1;
    const firstId = (generation - 1) * 3 + 1;
    const hops = [];
    let totalMs = 0;
    for (let i = 0; i < 3; ++i) {
        const live = i < count;
        const nextExit = i === 2 && frame.accepted && t >= T.exitRestored;
        const id = firstId + i + (recovering ? 3 : Number(nextExit));
        const burned = !live && !building && !sessionOpen;
        const targeted = traced && i === target;
        const delay = surge === i ? 108 * Math.sin(Math.PI * frame.phase) : 0;
        const ms = live ? 11 + 12 * i + Math.round(3 * Math.sin(frame.clock * 2 + i) + delay) : 0;

        let status = "ONLINE";
        if (sessionOpen)
            status = "RELEASED";
        else if (burned)
            status = "BURNED";
        else if (!live)
            status = "STAGING";
        else if (targeted)
            status = "TRACED";
        else if (surge === i)
            status = "DELAYED";
        else if (frame.jamming && i === target)
            status = "JAMMED";

        hops.push(Object.assign(Events.hopIdentity(id), {ms, live, burned, targeted, status}));
        totalMs += ms;
    }
    return {
        hops, count, building, sealed, traced, target, ms: totalMs,
        progress: traced ? T.span(t, traceSteps[count], traceSteps[target]) : 0,
        uplink: uplinkStrength(frame),
        patch: recovering
            ? T.span(t, T.sessionReady, T.bridgeReady) * (1 - T.span(t, T.bridgeReturn, T.patchReleased))
            : 0
    };
}

// Pick incidents from elapsed time so a second monitor can join mid-scene.
const routines = ["sweep", "lag", "swarm", "glitch"];

function ambientScene(frame) {
    frame.incident = "";
    frame.phase = 0;
    frame.probe = -1;
    if (!frame.atPrompt || frame.resumed)
        return;

    const {seed, repairs, repairAge, clock} = frame;
    const elapsed = repairAge >= 0 ? repairAge : clock;
    const slot = Math.floor(elapsed / T.incidentSlot);
    const cycle = Math.floor(slot / routines.length);
    const roll = (13 * seed + 11 * repairs + 7 * slot + 3 * cycle) % 41;
    const start = T.repairDebrief - (slot === 0 ? 0 : (roll % 7) * .25);
    const age = elapsed % T.incidentSlot - start;
    if (age < 0 || (roll >= 34 && roll <= 36))
        return;

    let kind;
    let duration = 2.5;
    if (roll === 40)
        kind = "counterfeit";
    else if (roll === 38)
        kind = "courier";
    else if (roll === 37 && frame.history.length >= 3)
        kind = "echo";
    else {
        const stride = (seed + cycle + repairs) % 2 ? 3 : 1;
        const offset = seed + 2 * (cycle + Math.floor(cycle / 4));
        kind = routines[(offset + slot * stride) % routines.length];
        duration = kind === "glitch" ? .75 : 2;
    }
    if (age >= duration)
        return;
    frame.incident = kind;
    frame.phase = age / duration;
    if (kind === "sweep")
        frame.probe = GHOST;
    if (kind === "counterfeit" && frame.phase >= .5)
        frame.assist = WRAITH;
    if (kind === "courier")
        frame.assist = LEECH;
    if (kind === "echo")
        frame.assist = GHOST;
}

function incidentTask(frame, index, task) {
    const phase = frame.phase;
    switch (frame.incident) {
        case "sweep":
            if (index === GHOST)
                return phase < .6
                    ? task("INTERCEPT", "scanner sweep", phase / .6)
                    : task("DEFLECTED", "probe deflected");
            break;
        case "glitch":
            if (index === WRAITH)
                return task("SPOOFING", "spoofing logo", null, false, "HOST SEAL");
            break;
        case "swarm":
            if (index === LEECH)
                return task("REJOINING", "syncing swarm", phase);
            break;
        case "counterfeit":
            if (index === GHOST && phase < .5)
                return task("DUPLICATE", "unknown image", null, true, "GHOST COPY");
            if (index === WRAITH)
                return phase < .5 ? task("CHECKING", "testing blink", phase * 2, false, "GHOST COPY")
                                  : task("REMOVED", "copy discarded", null, false, "GHOST COPY");
            break;
        case "courier":
            if (index === LEECH)
                return phase < .5 ? task("CALLING", "one bat short", phase * 2, false, "BOT B73")
                                  : task("RETRIEVED", "B73 back in sync", null, false, "BOT B73");
            break;
        case "echo":
            if (index === GHOST)
                return task("DIVERTING", "looping old ID", phase, false, frame.history[2].id + " ECHO");
    }
    return null;
}

function counterattackTask(frame, index, task) {
    if (index === frame.jammer) {
        if (frame.jamming)
            return task("JAMMING", "blocking trace");
        if (frame.scrubbing)
            return task("SCRUBBING", "erasing trail", 1 - 2 * frame.trace);
        return task("CLEAR", "trace cleared");
    }
    if (index === LEECH) {
        if (!frame.breaching)
            return task("CHARGING", "priming swarm");
        if (frame.iceIntegrity > 0)
            return task("FLOODING", "flooding relay", 1 - frame.iceIntegrity);
        return task("DOWN", "relay offline");
    }
    if (frame.encore)
        return task("OPENING", "opening session", frame.nodes.access.claim);
    return task("HOLDING", "holding prompt");
}

function taskAt(frame, index) {
    const daemon = frame.daemons[index];
    // When Wraith jams the trace, Ghost takes over the login prompt.
    const swap = frame.accepted && frame.jammer === WRAITH && index !== LEECH;
    const post = swap ? 1 - index : index;
    const task = (label, detail, progress = null, danger = false, target = targets[post]) =>
        ({label, detail, progress, danger, target});

    if (frame.incident) {
        const incident = incidentTask(frame, index, task);
        if (incident)
            return incident;
    }
    if (frame.sessionOpen)
        return task(["UNLOCKED", "CLEAR", "DOWN"][post], "session open");
    if (daemon.dead)
        return task(["LOCKED OUT", "EVICTED", "LINK LOST"][index], "ICE quarantine", null, true);
    if (frame.booting) {
        if (frame.t <= daemon.start)
            return task("WAITING", "standby");
        const boot = T.span(frame.t, daemon.start, daemon.start + T.bootDuration);
        if (boot < 1)
            return task("LOADING", "loading " + Math.round(boot * 100) + "%", boot);
    }
    if (daemon.loading)
        return task("RELOADING", "mounting image",
            T.span(frame.t, daemon.seedAt, daemon.seedAt + T.imageDuration));
    if (frame.accepted)
        return counterattackTask(frame, index, task);

    if (frame.assist === index) {
        if (index === WRAITH)
            return task("SPOOFING", "decoy signature", null, false, "TRACE SCANNER");
        if (index === GHOST)
            return task("SHIELDING", "decoy route");
        return task("SWARMING", "covering crew");
    }
    if (frame.fighting && !frame.recovering) {
        if (daemon.attacked)
            return task(["LOSING", "FIGHTING", "UNDER FIRE"][index], "under trace", daemon.health, true);
        if (index === GHOST)
            return task("TRACKING", "tracking ICE");
        if (index === WRAITH)
            return task("HOLDING", "holding prompt");
    }
    if (daemon.claim < .999)
        return task(["BINDING", "LINKING", "ARMING"][index],
                    ["binding prompt", "linking scanner", "arming flood"][index], daemon.claim);
    return task(["HIJACKED", "WATCHING", "ARMED"][index],
        ["prompt bound", "watching ICE", "swarm loaded"][index]);
}

function relay(daemon, index, frame) {
    const lost = daemon.dead;
    const chip = daemon.attacked && daemon.health < .999;
    const retired = frame.sessionOpen;
    const boot = T.span(frame.t, daemon.start + T.bootDuration, daemon.start + .92);
    const linked = daemon.running ? Math.min(daemon.health, boot) : 0;
    const connected = retired || lost ? 0 : Math.min(8, Math.ceil(linked * 8));
    const start = daemon.replacement ? daemon.seedAt : daemon.start;
    const since = lost ? daemon.lossAge : frame.t - start;
    const flash = since >= 0 ? 1 - T.span(since, .08, .88) : 0;
    const color = lost ? Theme.danger : Theme.daemonColors[index];

    let status;
    if (retired)
        status = "RELEASED";
    else if (lost)
        status = "LINK LOST";
    else if (daemon.loading)
        status = "LOADING";
    else if (!daemon.running)
        status = "STANDBY";
    else if (chip)
        status = "TRACED";
    else if (connected < 8)
        status = "SYNCING";
    else
        status = daemon.replacement ? "REJOINED" : "LINKED";

    const bots = botsOnLink(daemon, index, frame, connected);
    return {lost, retired, connected, chip, since, flash, color, status, bots};
}

function botnetHealth(frame) {
    const {t, clock} = frame;
    let load = 0;
    if (frame.recovering) {
        load = 50 * (1 - T.span(t, T.sessionReady, T.loadRecovered));
    } else if (t > T.credentialReady) {
        load = 22 * T.span(t, T.credentialReady, T.firstProxyLost)
            + 14 * T.span(t, T.firstProxyLost, T.authResult);
        if (frame.accepted) {
            load += 15 * T.span(t, T.exitRestored, T.relayBreached);
            load *= 1 - T.span(t, T.relayBreached, T.sessionReady);
        } else {
            load += 20 * T.span(t, T.authResult, T.lastProxyLost)
                - 6 * T.span(t, T.lastProxyLost, T.sessionReady);
        }
    }
    const sway = 2 - 1.4 * Math.cos(3.1 * clock) - .9 * Math.cos(5.3 * clock);
    return Math.max(40, Math.min(100, Math.round(100 - load - sway)));
}

// Each of the eight bars on a link represents four bots.
const botsPerDaemon = 32;
function botsOnLink(daemon, index, frame, connected) {
    const step = Math.floor(frame.clock * 1.35);
    const fluctuation = connected === 8 ? Math.floor(1.35 * (1 + Math.sin(step * 2.33 + index * 7.9))) : 0;
    const swarm = frame.incident === "swarm" && index === LEECH;
    const drift = swarm ? Math.round(6 * Math.sin(frame.phase * Math.PI)) : 0;
    const courier = frame.incident === "courier" && index === LEECH;
    const missing = Number(courier && frame.phase < .5);
    const live = Math.max(0, connected * 4 - fluctuation - drift - missing);

    let busted = 0;
    if (daemon.dead) {
        const cut = T.span(frame.t, daemon.lostAt, daemon.lostAt + .37);
        busted = Math.round(6 + frame.tier + cut * (3 + index * 2));
    } else if (daemon.attacked && !frame.sessionOpen) {
        const hits = Math.round((1 - daemon.health) * (6 + frame.tier));
        busted = Math.min(botsPerDaemon - live, hits);
    }

    // Pick the offset so that the missing bot is B73.
    let offset = 0;
    if (courier)
        offset = botsPerDaemon - botRank(index, 8) - missing;
    else if (live >= 30)
        offset = (index * 11 + Math.floor(step / 4) * 3) % botsPerDaemon;
    return {live, busted, offset};
}

function botRank(daemonIndex, slot) {
    return (slot * 13 + daemonIndex * 7) % botsPerDaemon;
}

function botState({live, busted, offset}, daemonIndex, slot) {
    const rank = botRank(daemonIndex, slot);
    if (rank < busted)
        return "busted";
    const position = (rank - busted + offset) % (botsPerDaemon - busted);
    return position < live ? "online" : "standby";
}

function botName(daemonIndex, slot) {
    return "B" + String(daemonIndex * botsPerDaemon + slot + 1).padStart(2, "0");
}

function watchText(frame, index, link) {
    const name = daemonNames[index] + "  #" + frame.daemons[index].pid;
    return name + "  " + link.status + (link.retired ? "" : "  " + link.bots.live + "/32");
}

function poolCount(link) {
    if (link.retired)
        return "FREE";
    return link.lost ? "−" + link.bots.busted : link.bots.live + "/32";
}

function botCount(frame) {
    if (frame.sessionOpen)
        return "96 RELEASED";
    let live = 0;
    let lost = 0;
    for (const link of frame.links) {
        live += link.bots.live;
        lost += link.bots.busted;
    }
    return lost ? live + " LIVE  /  " + lost + " LOST" : live + " / 96 LIVE";
}

function healthStyle(frame) {
    const free = frame.free;
    if (frame.sessionOpen)
        return {color: Theme.ink, status: "IDLE"};
    if (frame.accepted && (free < 70 || frame.encore)) {
        const status = frame.t < T.relayAssault
            ? "RALLYING"
            : frame.iceIntegrity > 0
            ? "PEAK LOAD"
            : "COOLING";
        return {color: Theme.ink, status};
    }
    if (frame.alarm && frame.t >= T.lastProxyLost)
        return {color: Theme.danger, status: "ISOLATED"};
    if (frame.recovering)
        return {color: "#76cbff", status: "REBUILDING"};
    if (frame.booting && frame.t < T.vitalsOnline)
        return {color: Theme.terminal.dim, status: "STANDBY"};
    if (free >= 90)
        return {color: "#57ffcf", status: "NOMINAL"};
    if (free >= 70)
        return {color: "#ffe361", status: "UNDER LOAD"};
    if (free >= 55)
        return {color: "#ff9b43", status: "DEGRADED"};
    return {color: "#ff5968", status: "CRITICAL"};
}

function decorate(model, generation, seed = model.seed, clock = 0, lastRepairTime = -1, resumed = false) {
    // Replays can change the seed without altering the live encounter.
    let frame;
    if (seed === model.seed && generation === model.generation) {
        frame = Object.assign({}, model);
    } else {
        const plan = Model.plan(seed, generation, model.repairs, model.lastBurned, model.burnedGenerations);
        const outcome = model.accepted ? "success" : "failure";
        frame = Model.frame(model.t, outcome, model.recovering, generation, plan);
    }
    frame.clock = clock;
    frame.resumed = resumed;
    frame.repairAge = lastRepairTime < 0 ? -1 : clock - lastRepairTime;
    frame.sec = frame.t + clock + (generation - 1) * (T.recoveryComplete - T.credentialReady);
    ambientScene(frame);
    if (frame.probe >= 0)
        frame.sight = frame.target = frame.probe;
    frame.route = sharedRoute(frame);
    frame.hops = frame.route.count;
    frame.links = frame.daemons.map((daemon, index) => relay(daemon, index, frame));
    frame.tasks = frame.daemons.map((_, index) => taskAt(frame, index));
    frame.free = botnetHealth(frame);
    frame.vitals = healthStyle(frame);
    return frame;
}

function headline(frame) {
    const route = frame.route;
    if (frame.sessionOpen)
        return "route released";
    if (frame.recovering)
        return frame.hops === 3 ? "new route masked" : "rebuilding route";
    if (frame.booting)
        return "linking proxies";
    if (frame.incident === "lag")
        return "latency spike";
    if (frame.accepted) {
        if (frame.jamming)
            return "trace jammed";
        return frame.scrubbing ? "erasing trail" : "trail erased";
    }
    if (route.sealed)
        return "link cut / identity safe";
    return route.traced ? "ICE tracing " + route.hops[route.target].name : "identity masked";
}

function eventText(frame) {
    return Narrative.eventText(frame, daemonNames);
}

function revealText(text, elapsed, duration) {
    if (elapsed >= duration)
        return text;
    const count = Math.floor(elapsed * (text.length / duration));
    const noise = elapsed < duration * .65 ? "░▒▓".slice(0, Math.min(3, text.length - count)) : "";
    return text.slice(0, count) + noise;
}

function channelState(frame, method, login, animate, serviceFailed) {
    const {t, atPrompt, denied, sessionOpen} = frame;
    const running = !atPrompt && !denied && !sessionOpen;
    let title, label, cue, paint;
    let owned = false;
    let progress = 0;
    const error = serviceFailed ? "Authentication unavailable"
        : ["Incorrect password", "Face not recognized", "Fingerprint not recognized"][method]
            || "Access denied";

    if (atPrompt) {
        title = login ? "Sign in" : "Unlock session";
        label = login ? "" : "OPERATOR   /   NODE 03";
        cue = {prefix: "runner@03", text: ["Enter password", "Face recognition", "Fingerprint scan"][method],
            note: ""};
        owned = true;
        paint = Theme.ink;
    } else if (denied) {
        title = "Access denied";
        label = "BLACK ICE  /  SEALED  " + ["I", "II", "III", "IV"][frame.tier - 1];
        cue = {prefix: "ice@03", text: error, note: "PROXY CHAIN DISCONNECTED  /  PATCH READY"};
        paint = Theme.danger;
    } else if (sessionOpen) {
        title = "Access granted";
        label = "IDENTITY VERIFIED";
        const text = ["session opened. welcome back.", "route clean. welcome back.",
            "trace erased. welcome back."];
        cue = {prefix: "runner@03", text: text[frame.variant],
            note: "TRACE CLEARED    /    PROXIES RELEASED"};
        owned = true;
        paint = Theme.ink;
    } else if (frame.booting) {
        cue = Narrative.bootCue(t, login);
        owned = cue.prefix !== "mt:/auth";
        title = "Credential channel";
        label = owned ? "DECK ATTACHED" : "HOST LOCK";
        progress = T.span(t, 0, T.credentialReady);
        paint = owned ? Theme.ink : Theme.host;
        if (animate && cue.prefix === "wraith:~")
            paint = tint(Theme.host, Theme.ink, T.span(t, cue.start, T.ghostSettled));
    } else if (frame.recovering) {
        cue = Narrative.recoveryCue(frame);
        title = "ICEbreaker";
        label = "RECOVERY";
        progress = T.span(t, T.sessionReady, T.recoveryComplete);
        owned = true;
        paint = Theme.ink;
    } else {
        cue = Narrative.terminal(frame, method, serviceFailed, daemonNames);
        owned = cue.prefix !== "ice@03";
        paint = owned && !frame.alarm ? Theme.ink : Theme.danger;
        if (frame.patching) {
            title = "Emergency patch";
            label = "PATCH";
            progress = T.span(t, T.patchStarted, T.sessionReady);
        } else if (frame.accepted) {
            title = "Counterattack";
            label = "CAPTURE";
            progress = T.span(t, T.authResult, T.sessionReady);
        } else {
            title = frame.alarm ? error : "Black ICE";
            label = frame.alarm ? "CONTAINMENT" : "TRACE";
            progress = frame.trace;
        }
    }

    const {prefix, note, start = frame.event.time} = cue;
    let text = cue.text;
    if (running) {
        label += "  " + Math.round(100 * progress) + "%";
        if (animate && start)
            text = revealText(text, t - start, frame.booting ? .16 : .26);
    }
    return {ready: atPrompt, running, prefix, text, title, note, paint, owned, progress, label};
}

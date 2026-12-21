.pragma library
.import "Timeline.js" as Timeline
.import "EncounterEvents.js" as Events

const daemonSpecs = [
    { id: "wraith", node: "display", start: Timeline.launch[0], capture: Timeline.capture[0] },
    { id: "ghost", node: "policy", start: Timeline.launch[1], capture: Timeline.capture[1] },
    { id: "leech", node: "broker", start: Timeline.launch[2], capture: Timeline.capture[2] }
];

function plan(seed, generation, repairs, lastBurned, burnedGenerations = []) {
    return Events.plan(seed, generation, repairs, lastBurned, burnedGenerations);
}

function breakerDeparture(scene) {
    const t = scene.recovering ? scene.t : 0;
    return {
        active: t >= Timeline.breakerLeaving,
        disconnecting: t >= Timeline.bridgeReturn,
        returning: Timeline.span(t, Timeline.bridgeReturn, Timeline.breakerHome),
        collapse: Timeline.span(t, Timeline.breakerHome, Timeline.breakerCollapsed),
        erase: Timeline.span(t, Timeline.breakerErase[0], Timeline.breakerErase[1]),
        afterglow: Timeline.span(t, Timeline.breakerErase[1], Timeline.recoveryComplete)
    };
}

function daemonState(spec, index, scene, encounter) {
    const { t, accepted, recovering, generation } = scene;
    const attackAt = encounter.attack[index];
    const lostAt = encounter.loss[index];
    const firstHit = index === encounter.outer;

    // A successful counterattack saves everyone except the first target.
    const killed = t >= lostAt && (!accepted || firstHit);
    const lossAge = killed ? t - lostAt : -1;
    const seedAt = accepted ? Timeline.exitRestored : Timeline.reload[index];
    const replacement = killed && (accepted || recovering) && t >= seedAt;
    const dead = killed && !replacement;
    const rebuildEnd = seedAt + (accepted ? 0.4 : 0.7);
    const rebuild = replacement ? Timeline.span(t, seedAt, rebuildEnd) : 0;
    const destruction = killed ? Timeline.span(t, lostAt, lostAt + 0.3) * (1 - rebuild) : 0;
    const bootEnd = spec.start + Timeline.bootDuration;
    const loading = replacement
        ? t < seedAt + Timeline.imageDuration
        : (t >= spec.start && t < bootEnd);
    const running = !dead && !loading && t >= bootEnd;
    const attacked = t >= attackAt && !replacement && (!accepted || t < Timeline.jammerRestored);

    let health;
    let claim = Timeline.span(t, spec.capture[0], spec.capture[1]);
    if (firstHit) {
        health = 1 - Timeline.span(t, attackAt, lostAt);
        claim *= health;
        if (accepted)
            claim = Math.max(claim, Timeline.span(t, Timeline.jammerRestored, Timeline.exitRestored));
    } else {
        // Later targets can take damage before the result, but only collapse on failure.
        const second = index === encounter.damageOrder[1];
        const collapse = second ? Timeline.collapseStarted : Timeline.finalAttack;
        const pressure = attackAt < Timeline.authPending
            ? Timeline.span(t, attackAt, Timeline.authPending)
            : 0;
        let drain = 0;
        if (second)
            drain = 0.55;
        else if (encounter.tier === 4)
            drain = 0.35;

        const strain = accepted
            ? 1 - Timeline.span(t, Timeline.counterattack, Timeline.jammerRestored)
            : 1;
        const damage = pressure * drain * strain;
        const surviving = accepted ? 1 : 1 - Timeline.span(t, collapse, lostAt);
        health = (1 - damage) * surviving;
        claim *= (1 - damage * 0.73) * surviving;
    }

    if (replacement) {
        health = Timeline.span(t, seedAt + Timeline.imageDuration, rebuildEnd);
        if (recovering)
            claim = health;
    }
    if (!running)
        health = 0;

    const pidGeneration = generation + (replacement ? 1 : 0);
    const pid = (pidGeneration * 256 + index + 1)
        .toString(16)
        .toUpperCase()
        .padStart(3, "0");

    return {
        id: spec.id,
        node: spec.node,
        start: spec.start,
        pid: pid,
        health: health,
        claim: claim,
        dead: dead,
        destruction: destruction,
        rebuild: rebuild,
        replacement: replacement,
        loading: loading,
        running: running,
        attacked: attacked,
        seedAt: seedAt,
        lostAt: lostAt,
        lossAge: lossAge,
        plateImpact: Timeline.pulse(lossAge, 0.055, 0.55),
        opacity: Timeline.span(t, spec.start, spec.start + 0.28),
        reveal: replacement
            ? Timeline.span(t, seedAt, seedAt + Timeline.imageDuration)
            : Timeline.span(t, spec.start, spec.start + 0.35)
    };
}

function defensiveAssist(scene) {
    if (scene.recovering) {
        if (scene.t >= Timeline.daemonsReady)
            return -1;
        if (scene.tier >= 3 && scene.daemons[0].running)
            return 0;
        if (scene.tier >= 2 && scene.daemons[1].running)
            return 1;
        return scene.daemons[2].running ? 2 : -1;
    }

    if (scene.accepted) {
        if (scene.encore)
            return -1;
        return scene.breaching ? 2 : scene.jammer;
    }

    if (scene.tier === 1)
        return scene.cover;
    if (scene.target < 0)
        return -1;

    const preferred = scene.tier === 3 ? [0, 1, 2] : [1, 0, 2];
    for (const index of preferred) {
        if (index !== scene.target && scene.daemons[index].running)
            return index;
    }
    return -1;
}

function iceIntegrity(t, accepted, recovering) {
    if (accepted)
        return 1 - Timeline.span(t, Timeline.relayAssault, Timeline.relayBreached);
    if (!recovering)
        return 1;
    const damage = 0.8 * Timeline.span(t, Timeline.bridgeReady, Timeline.reload[0]);
    return 1 - damage * (1 - Timeline.span(t, Timeline.daemonsReady, Timeline.iceRestored));
}

function traceProgress(t, accepted, recovering) {
    if (recovering)
        return 0;

    const progress = (
        Timeline.span(t, Timeline.traceStarted, Timeline.firstProxyLost)
        + Timeline.span(t, Timeline.secondAttack, Timeline.secondProxyLost)
        + Timeline.span(t, Timeline.lastTraceStarted, Timeline.lastProxyLost)
    ) / 3;

    if (!accepted)
        return progress;
    return Math.min(progress, 0.5) * (1 - Timeline.span(t, Timeline.exitRestored, Timeline.relayBreached));
}

function burnedCount(t, accepted) {
    if (t < Timeline.firstProxyLost)
        return 0;
    if (accepted || t < Timeline.secondProxyLost)
        return 1;
    return t < Timeline.lastProxyLost ? 2 : 3;
}

// Everyone under attack right now. The target is the one that falls next.
function threatsAt(target, daemons) {
    if (target < 0)
        return [];

    const threats = [target];
    for (let i = 0; i < daemons.length; i++) {
        if (i !== target && daemons[i].running && daemons[i].attacked)
            threats.push(i);
    }
    return threats;
}

function frame(t, outcome, recovery, generation, encounter) {
    const attempt = encounter || plan(0, generation, generation - 1, generation - 1);

    // Keep both outcomes identical until the reveal, even if PAM answered early.
    const resultVisible = t >= Timeline.authResult;
    const accepted = resultVisible && outcome === "success";
    const recovering = recovery && !accepted && t >= Timeline.sessionReady;
    const event = Events.at(attempt, t, accepted, recovering);
    const fighting = t >= Timeline.traceStarted;
    const sessionOpen = event.type === "granted";
    const encore = accepted && t >= Timeline.relayBreached;
    const alarm = resultVisible && !accepted && !recovering;
    const {
        seed, repairs, lastBurned, variant, signature,
        outer, jammer, tier, tactic, damageOrder
    } = attempt;
    const covering = event.type === "trace" && tier <= 2;

    const scene = {
        t: t,
        generation: generation,
        seed: seed,
        repairs: repairs,
        lastBurned: lastBurned,
        variant: variant,
        signature: signature,
        outer: outer,
        jammer: jammer,
        tier: tier,
        tactic: tactic,
        damageOrder: damageOrder,
        burnedGenerations: attempt.burned,
        history: attempt.ledger[burnedCount(t, accepted)],
        cover: covering ? (tier === 1 ? jammer : outer) : -1,
        event: event,
        target: event.target,
        accepted: accepted,
        recovering: recovering,
        resultVisible: resultVisible,
        fighting: fighting,
        sessionOpen: sessionOpen,
        encore: encore,
        alarm: alarm,
        booting: t < Timeline.credentialReady,
        atPrompt: t === Timeline.credentialReady,
        denied: event.type === "denied",
        jamming: event.type === "jam",
        scrubbing: accepted && t >= Timeline.exitRestored && !encore,
        patching: event.type === "patch",
        breaching: accepted && t >= Timeline.relayAssault && !sessionOpen,
        tracing: fighting && !resultVisible,
        trace: traceProgress(t, accepted, recovering),
        iceIntegrity: iceIntegrity(t, accepted, recovering),
        closure: alarm ? Timeline.span(t, Timeline.lastProxyLost, Timeline.patchStarted + 0.45) : 0,
        finale: attempt.finale,
        payoff: accepted ? attempt.payoff : ""
    };

    scene.daemons = daemonSpecs.map((spec, index) => daemonState(spec, index, scene, attempt));
    scene.threats = threatsAt(scene.target, scene.daemons);
    scene.sight = scene.target;
    if (tier === 4 && scene.threats.length > 1) {
        const beat = Math.floor((t - event.time) / Timeline.sightBeat);
        scene.sight = scene.threats[beat % scene.threats.length];
    }

    scene.nodes = {
        access: { claim: accepted ? Timeline.span(t, Timeline.portAdvance, Timeline.sessionReady) : 0 }
    };
    for (const daemon of scene.daemons)
        scene.nodes[daemon.node] = { claim: daemon.claim };

    scene.assist = defensiveAssist(scene);
    scene.departure = breakerDeparture(scene);
    return scene;
}

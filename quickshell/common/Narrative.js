.pragma library
.import "Timeline.js" as T

// Both text surfaces follow the event already selected by the encounter.
// Phrases are local fiction. No credential text is passed to the script.
function payoffLine(payoff) {
    switch (payoff) {
    case 'clean': return 'Trace gone. Clean extraction.'
    case 'rescue': return 'ICEbreaker / nobody gets left behind.'
    case 'shatter': return 'Black ICE shattered. Crew clear.'
    case 'spoof': return 'Wraith / borrowing the corporate seal.'
    case 'hijack': return 'Ghost / this terminal is ours.'
    case 'swarm': return 'Leech / relay consumed. Swarm returning.'
    default: return 'Black ICE is down. The credential port opens.'
    }
}

function terminal(f, method, serviceFailed, names) {
    const {type, actor, hops} = f.event
    const jammer = f.workers[f.jammer].id + ':~'
    const command = (prefix, text, note) => ({prefix, text, note})
    switch (type) {
    case 'trace':
        return command('ice@03', 'trace ' + f.route.hops[2].id, [
            'Black ICE finds the exit proxy',
            'Black ICE recognizes the last jammer. ' + names[f.outer] + ' is marked.',
            'Black ICE is tracing two branches at once.',
            'Elite ICE is probing every branch.'
        ][f.tier-1])
    case 'lost':
        if (hops === 2)
            return command('ice@03', 'exit burned', 'Two hops left. ' + names[actor] + ' is down.')
        if (hops === 1)
            return command('ice@03', 'proxy burned', 'One proxy left. ' + names[f.target] + ' holds the line.')
        return command('ice@03', 'seal tty03', 'Last proxy burned. The deck cuts the link.')
    case 'rejected':
        return command('ice@03', serviceFailed ? 'channel error' : 'reject credential', 'Militech is closing the route')
    case 'patch':
        return command('deck:~', 'load icebreaker', 'Deck isolated. ICEbreaker on local power.')
    case 'jam':
        return command(jammer, 'jam trace', names[actor] + ' jams the trace. Two proxies still up.')
    case 'restore':
        return command(jammer, 'restore ' + f.workers[actor].id, 'Exit restored. Reloading ' + names[actor] + '.')
    case 'flood':
        return command('leech:~', 'flood relay', 'The ICE relay is losing integrity')
    case 'open':
        return command('runner@03', 'open session', payoffLine(f.payoff))
    default:
        return command('runner@03', ['submit credential','scan face','scan fingerprint'][method], 'Awaiting Militech response')
    }
}

function eventText(f, names) {
    if (f.held)
        return ['session granted / proxies released','false trail planted / route closed','signal clear / crew extracted'][f.variant]
    if (f.state === 2) {
        switch (f.incident) {
        case 'sweep': return f.phase < .6 ? 'Militech / routine scan' : 'Ghost / probe deflected'
        case 'lag': return 'route / ' + f.route.hops.find(h => h.status === 'DELAYED').name + ' latency spike'
        case 'swarm': return 'Leech / recovering lost bots'
        case 'glitch': return 'Wraith / corporate identity borrowed'
        }
        if (f.repairs && f.repairAge >= 0 && f.repairAge < 2.5) return [
            'Ghost / new signature. same crew.',
            'Wraith / try to stay in one piece.',
            'Leech / all wings accounted for.'
        ][f.variant]
        return f.repairs ? 'fresh route / ready for retry' : 'waiting for operator'
    }
    if (f.state === 1) {
        const started = T.launch.filter(t => t <= f.t).length
        if (!started) return 'bringing monitors online'
        return started <= 3 ? 'starting ' + names[started-1] : 'loading ICEbreaker into standby'
    }
    if (f.recovering) {
        if (f.t < T.bridgeReady) return 'ICEbreaker / bridging isolated deck'
        if (f.t < T.residentReady) return 'rebuilding chain / ' + f.hops + ' hops online'
        return 'route restored / removing bridge'
    }
    const {type, actor, hops} = f.event
    switch (type) {
    case 'trace': return ['exit under trace','ambush / jammer exposed','containment / split trace','elite ICE / rotating sweep'][f.tier-1]
    case 'lost': return f.route.sealed ? 'uplink severed / deck isolated' :
        f.route.hops[hops].name + ' burned / ' + names[actor] + ' offline'
    case 'rejected': return 'ICE / sealing the route'
    case 'patch': return 'loading emergency patch'
    case 'denied': return 'recovery image verified'
    case 'jam': return names[actor] + ' / trace stalled'
    case 'restore': return names[actor] + ' / new proxy'
    case 'flood': return 'Leech / ICE integrity falling'
    case 'open': return 'relay offline / opening session'
    default: return 'credential pending'
    }
}

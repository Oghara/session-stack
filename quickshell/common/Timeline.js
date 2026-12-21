.pragma library

// All times are in seconds. The scene waits at credentialReady, authPending and
// sessionReady until SwitchboardFlow moves it on.
var loginFound = .92;
var clockDocked = 1.08;
var vitalsOnline = 1.3;
var ghostAttached = 1.48;
var ghostSettled = 1.76;
var terminalBound = 2.1;
var inputRestored = 2.56;
var credentialReady = 2.8;
var traceStarted = 3.2;
var firstAttack = 3.35;
var firstProxyLost = 4.05;
var secondAttack = 4.15;
var iceWindup = 4.45;
var authPending = 4.9;
var authResult = 5.2;
var counterattack = authResult;
var collapseStarted = 5.4;
var jammerRestored = 5.5;
var secondProxyLost = 5.8;
var lastTraceStarted = 5.85;
var finalAttack = 6.15;
var exitRestored = 6.15;
var lastProxyLost = 6.55;
var relayAssault = 6.55;
var uplinkLost = 6.91;
var patchStarted = 7.3;
var relayBreached = 7.35;
var portAdvance = 7.55;
var uplinkReleased = 8.52;
var sessionReady = 8.8;
var bridgeReady = 9.7;
var reload = [11.2, 10.8, 10.1];
var residentReady = 11.9;
var breakerLeaving = 12.05;
var bridgeReturn = 12.38;
var rebind = 12.62;
var breakerHome = 12.68;
var patchReleased = 12.8;
var breakerCollapsed = 12.84;
var loadRecovered = 12.9;
var iceRestored = 13;
var recoveryComplete = 13.2;
var imageDuration = .28;
var bootDuration = .6;
var launch = [.90, 1.19, 1.48, 1.77];
var capture = [[1.82, 2.07], [1.99, 2.24], [2.15, 2.42]];
var bootHops = [.55, .98, 1.41];
var rebuildHops = [9.65, 10.15, 10.65];

// Start and end of the fades around the endings and ICEbreaker's exit.
var takeoverIn = [relayBreached, 7.51];
var takeoverOut = [8.51, 8.79];
var farewellIn = [7.78, 8.08];
var farewellOut = [8.49, 8.66];
var screenFold = [8.43, 8.69];
var screenPinch = [8.67, 8.79];
var breakerFade = [9.3, 12.6];
var breakerErase = [13.01, 13.1];

var sightBeat = .32;
var incidentSlot = 5;
var repairDebrief = 2.5;

function span(t, a, b) {
    const x = Math.min(1, Math.max(0, (t - a) / (b - a)));
    return x * x * (3 - 2 * x);
}

// A hit rises to full strength at peak, then fades to zero by end.
function pulse(age, peak, end) {
    if (age <= 0 || age >= end)
        return 0;
    return span(age, 0, peak) * (1 - span(age, peak, end));
}

import QtQuick
import QtTest
import "../../quickshell/common/CrimsonDeck.js" as Deck
import "../../quickshell/common" as Common
import "../../quickshell/session-stack-lock" as Lock

TestCase {
    name: "SessionInput"
    visible: true
    when: windowShown
    width: 1600
    height: 1000
    Component {
        id: fixture
        Item {
            width: 1600
            height: 1000
            property alias flow: flow
            property alias credentials: credentials
            property alias screen: screen
            Common.CredentialState {
                id: credentials
            }
            Common.SwitchboardFlow {
                id: flow
            }
            Common.SessionSurface {
                id: screen
                anchors.fill: parent
                flow: parent.flow
                credentials: parent.credentials
                passwordStatus: "Password ready"
                faceStatus: "Face ready"
                fingerprintStatus: "Fingerprint ready"
                availableMethods: [0, 1]
                busy: false
            }
        }
    }
    Component {
        id: displays
        Common.DisplayState {
            screens: []
        }
    }
    property var ui
    function init() {
        ui = createTemporaryObject(fixture, this);
    }

    function test_artworkFollowsOutputSize() {
        const board = findChild(ui.screen, "sessionArtwork");
        verify(board !== null);
        for (const [width, height] of [[1280, 720], [1920, 1200], [2560, 1440],
                                       [3840, 2160], [3440, 1440], [1600, 900]]) {
            ui.width = width;
            ui.height = height;
            const corner = board.mapToItem(ui.screen, board.width, board.height);
            fuzzyCompare(corner.x, width, .1);
            fuzzyCompare(corner.y, height, .1);
            const l = ui.screen.layout;
            verify(l.accessY + 150 * l.accessScale < l.rail);
            verify(l.deck.y + 158 * l.deck.sy < l.height - 35);
            for (let i = 0; i < 4; i++) {
                const card = findChild(board, i === 3 ? "breaker" : "daemon" + i);
                const origin = card.mapToItem(board, 0, 0);
                fuzzyCompare(origin.x, l.margin + l.cards[i] - [4, 2, 4, 0][i], .1);
                fuzzyCompare(origin.y, l.boardY + l.boardScale * (l.rows[i >> 1] - (i === 3 ? 0 : 21)), .1);
            }
        }
    }

    function readyBoard() {
        ui.flow.reducedMotion = true;
        ui.screen.reducedMotion = true;
        ui.screen.wake();
        ui.screen.forceActiveFocus();
        ui.screen.focusInput();
        wait(50);
        return findChild(ui.screen, "sessionArtwork");
    }

    function test_availableMethodsKeepPasswordFirstWhenEnabled() {
        const credentials = ui.credentials;
        compare(credentials.availableMethods(true, true, true),
            [Common.CredentialState.Password, Common.CredentialState.Face, Common.CredentialState.Fingerprint]);
        compare(credentials.availableMethods(false, false, true), [Common.CredentialState.Fingerprint]);
        compare(credentials.availableMethods(false, true, false), [Common.CredentialState.Face]);
        compare(credentials.availableMethods(false, false, false), []);
    }

    function test_biometricOnlyKeyboard_data() {
        return [{tag: "fingerprint", method: 2}, {tag: "face", method: 1}];
    }
    function test_biometricOnlyKeyboard(data) {
        ui.screen.availableMethods = [data.method];
        let scans = [];
        ui.screen.biometricRetryRequested.connect(() => scans.push(2));
        ui.screen.faceAuthenticationRequested.connect(() => scans.push(1));
        readyBoard();
        compare(ui.credentials.method, data.method);
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_Space);
        compare(scans, [data.method, data.method]);
        compare(ui.credentials.text, "");
    }

    function test_keyboardTransfersDuringSleep() {
        readyBoard();
        keyClick(Qt.Key_A);
        compare(ui.credentials.text, "a");
        ui.flow.sleepPending = true;
        ui.screen.ownsKeyboard = false;
        const second = createTemporaryObject(fixture, this);
        second.screen.ownsKeyboard = false;
        second.screen.flow = ui.flow;
        second.screen.credentials = ui.credentials;
        second.screen.ownsKeyboard = true;
        second.screen.forceActiveFocus(Qt.ActiveWindowFocusReason);
        wait(30);
        compare(ui.credentials.text, "");
        ui.flow.sleepPending = false;
        wait(30);
        keyClick(Qt.Key_B);
        compare(ui.credentials.text, "b");
        second.screen.credentials = second.credentials;
        second.screen.flow = second.flow;
    }

    function test_keyTransferKeepsDraftAndMethod() {
        readyBoard();
        const second = createTemporaryObject(fixture, this);
        second.screen.ownsKeyboard = false;
        second.screen.flow = ui.flow;
        second.screen.credentials = ui.credentials;
        ui.screen.forceActiveFocus();
        ui.screen.restoreInput();
        keyClick(Qt.Key_A);
        compare(ui.credentials.text, "a");
        ui.screen.ownsKeyboard = false;
        second.screen.ownsKeyboard = true;
        second.screen.forceActiveFocus(Qt.ActiveWindowFocusReason);
        wait(30);
        keyClick(Qt.Key_B);
        compare(ui.credentials.text, "ab");
        second.screen.ownsKeyboard = false;
        ui.credentials.method = 1;
        ui.screen.ownsKeyboard = true;
        wait(30);
        compare(ui.credentials.method, 1);
        second.screen.credentials = second.credentials;
        second.screen.flow = second.flow;
    }
    function test_keyboardInspection() {
        const board = readyBoard();
        const deck = findChild(board, "monitors");
        keyClick(Qt.Key_A);
        keyClick(Qt.Key_F4);
        compare(deck.expanded, 2);
        keyClick(Qt.Key_Up);
        keyClick(Qt.Key_Right);
        compare(deck.pinnedBot, 81);
        compare(board.pinned, 2);
        keyClick(Qt.Key_F3);
        keyClick(Qt.Key_Down);
        compare(board.pinned, 1);
        keyClick(Qt.Key_F2);
        keyClick(Qt.Key_Left);
        compare(deck.pinnedId, "P03");
        keyClick(Qt.Key_B);
        compare(ui.credentials.text, "ab");
        ui.flow.paused = true;
        ui.flow.outcome = "success";
        ui.flow.sceneTime = 6.32;
        verify(deck.replaced && deck.info.includes("P03") && deck.info.includes("P04"));
        keyClick(Qt.Key_Escape);
        compare(ui.credentials.text, "");
        compare(deck.expanded, -1);
    }
    function test_followupPrompt() {
        const board = readyBoard();
        ui.screen.passwordStatus = "Verification code\n".repeat(12);
        ui.screen.awaitingResponse = true;
        wait(30);
        const prompt = findChild(ui.screen, "promptScroll");
        verify(prompt.visible && prompt.contentHeight > prompt.height);
        keyClick(Qt.Key_PageDown);
        verify(prompt.contentY > 0);
        keyClick(Qt.Key_F4);
        compare(findChild(board, "monitors").expanded, -1);
        ui.screen.passwordStatus = "New code";
        compare(prompt.contentY, 0);
        ui.screen.awaitingResponse = false;
        verify(!prompt.visible);
        ui.screen.queued = true;
        let cancelled = 0;
        ui.screen.discardQueuedRequested.connect(() => cancelled++);
        keyClick(Qt.Key_Escape);
        compare(cancelled, 1);
    }
    function test_portraitBotMatrix() {
        ui.width = 900;
        ui.height = 1600;
        const board = readyBoard();
        const deck = findChild(board, "monitors");
        keyClick(Qt.Key_F4);
        const bot = findChild(deck, "botCell72");
        verify(bot && bot.visible);
        mouseClick(bot, 20, 10);
        compare(deck.pinnedBot, 72);
        compare(board.pinned, 2);
        verify(deck.info.includes("B73"));
    }
    function test_rareIncidentAndDamageReplay() {
        ui.flow.preview = true;
        const board = findChild(ui.screen, "sessionArtwork");
        const sprite = findChild(findChild(board, "daemon1"), "daemonSprite");
        for (const ambient of [2.75, 3.0, 3.25]) {
            verify(ui.flow.seek({time: 2.8, seed: 22, ambient, outcome: "failure"}));
            const effect = findChild(board, "intercept");
            verify(effect && effect.copy);
            fuzzyCompare(sprite.challenge, (ambient - 2.5) / 2.5, .001);
        }
        const hit = {time: 4.11, seed: 0, outcome: "success"};
        verify(ui.flow.seek(hit));
        const leech = findChild(board, "daemon2");
        const core = findChild(board, "sessionCore");
        verify(leech.cardHit > .9 && core.impactAt(2) > .9);
        verify(ui.flow.seek({time: 6.62, seed: 0, outcome: "success"}));
        compare(core.impactAt(0), 0);
        verify(ui.flow.seek(hit));
        verify(leech.cardHit > .9 && core.impactAt(2) > .9);
    }
    function test_plateRecoilsTowardTheLostCard() {
        ui.flow.preview = true;
        const core = findChild(ui.screen, "sessionCore");
        for (const seed of [0, 1, 2]) {
            verify(ui.flow.seek({time: 4.11, seed, outcome: "failure"}));
            const daemonIndex = ui.flow.visual.outer;
            const direction = daemonIndex === 1 ? 1 : -1;
            verify(core.recoilXAt(daemonIndex) * direction > 0);
            verify(ui.flow.seek({time: 4.9, seed, outcome: "failure"}));
            compare(core.recoilXAt(daemonIndex), 0);
        }
    }

    function test_crewOverprintsFollowCapturedSockets() {
        ui.flow.preview = true;
        const notes = findChild(ui.screen, "crewComment");
        const policy = findChild(ui.screen, "policyAmendment");
        const code = findChild(ui.screen, "relaySerial");
        const consoleLayer = findChild(ui.screen, "runnerConsole");
        const deck = findChild(ui.screen, "localDeck");
        const fields = [0, 1, 2].map(i => findChild(ui.screen, "breachField" + i));
        function sample(time, seed = 0, outcome = "failure", recovery = false) {
            verify(ui.flow.seek({time, seed, outcome, recovery}));
            const f = ui.flow.visual;
            fuzzyCompare(consoleLayer.width / 920, Math.max(f.nodes.display.claim, f.route.patch), .001);
            fuzzyCompare(policy.width / policy.extent, f.nodes.policy.claim, .001);
            compare(findChild(code, "inventoryNumber").text, "04–077 / B");
            for (let i = 0; i < 3; i++)
                compare(fields[i].claim, f.daemons[i].claim);
            return fields.map(field => field.claim);
        }
        sample(.75);
        compare(code.opacity, 0);
        compare(sample(1.7), [0, 0, 0]);
        compare(code.opacity, 1);
        const boot = sample(2.1);
        verify(boot[0] === 1 && boot[1] > 0 && boot[1] < 1 && boot[2] === 0);
        compare(sample(2.8), [1, 1, 1]);
        verify(policy.visible && consoleLayer.visible);
        for (let seed = 0; seed < 3; seed++) {
            const trace = sample(4.9, seed);
            compare(trace.filter(c => c === 0).length, 1);
            compare(sample(4.9, seed, "success"), trace);
            compare(sample(8.8, seed), [0, 0, 0]);
            verify(!consoleLayer.visible && deck.visible);
            compare(notes.text, "still here.");
            compare(sample(9.8, seed, "failure", true), [0, 0, 0]);
            verify(consoleLayer.visible, "local bridge precedes crew recovery");
            compare(sample(10.9, seed, "failure", true), [0, 0, 1]);
            compare(sample(12, seed, "failure", true), [1, 1, 1]);
            compare(sample(7.7, seed, "success"), [1, 1, 1]);
        }
        compare(sample(2.1), boot);
    }

    function test_compactOverprintWithReducedMotion() {
        ui.width = 900;
        ui.height = 1600;
        readyBoard();
        const policy = findChild(ui.screen, "policyAmendment");
        const code = findChild(ui.screen, "relaySerial");
        verify(policy.visible && !policy.clip);
        const clock = findChild(ui.screen, "headerClock");
        verify(policy.mapToItem(ui.screen, policy.width, 0).x < clock.mapToItem(ui.screen, 0, 0).x);
        verify(!code.visible);
        verify(findChild(ui.screen, "crewComment").visible);
        verify(findChild(ui.screen, "runnerConsole").visible);
        keyClick(Qt.Key_A);
        compare(ui.credentials.text, "a");
    }

    function test_stickerCommentsAndRepair() {
        const board = readyBoard();
        const note = findChild(board, "crewComment");
        const heart = findChild(board, "deckHeart");
        const inventory = findChild(ui.screen, "inventoryNumber");
        verify(heart.visible && inventory.visible);
        compare(note.text, "act natural.");
        keyClick(Qt.Key_A);
        for (const [i, line] of [[1, "don't blink."], [2, "free snacks!"], [0, "act natural."]]) {
            mouseClick(findChild(board, "daemon" + i), 40, 50);
            compare(board.pinned, i);
            compare(note.text, line);
            verify(!note.truncated);
        }
        keyClick(Qt.Key_B);
        compare(ui.credentials.text, "ab");
        board.reset();
        verify(ui.flow.resolve(false));
        compare(note.text, "still here.");
        verify(ui.flow.inject());
        compare(note.text, "good as new.");
        compare(inventory.text, "04–077 / B");
        for (const [w, h] of [[1600, 900], [1024, 768], [1600, 1600], [3440, 1440], [900, 1600]]) {
            ui.width = w;
            ui.height = h;
            const corner = note.mapToItem(board, note.width, note.height);
            const l = ui.screen.layout;
            if (l.portrait)
                verify(corner.y < l.boardY + 279);
            else
                verify(corner.x < board.width / 2 - 451 * l.accessScale);
            verify(heart.visible && !note.truncated);
        }
    }

    function test_heldArtwork() {
        const board = findChild(ui.screen, "sessionArtwork");
        ui.flow.preview = true;
        ui.screen.ownsKeyboard = false;
        verify(ui.flow.seek({time: 7.77, seed: 13, outcome: "success"}));
        verify(findChild(board, "victorySkull").visible);
        verify(!board.animate && board.cinematic);
        verify(ui.flow.seek({time: 13.15, seed: 13, outcome: "failure", recovery: true}));
        const light = findChild(board, "breakerAfterglow");
        verify(light.visible && light.opacity > 0 && light.opacity < 1);
    }

    function test_followCircuitWithoutTakingFocus() {
        const board = readyBoard();
        const core = findChild(board, "sessionCore");
        for (let i = 0; i < 3; i++) {
            const point = core.mapToItem(board, 0, [-41, 56, 107][i]);
            mouseMove(board, point.x, point.y);
            tryCompare(core, "hoveredDaemon", i);
            compare(board.watched, i);
            mouseClick(board, point.x, point.y);
            compare(board.pinned, i);
            mouseMove(board, 360, 135);
            compare(board.watched, i);
            const card = findChild(board, "daemon" + i);
            mouseMove(card, 40, 50);
            tryCompare(board, "hoveredCard", i);
            mouseClick(card, 40, 50);
            compare(board.pinned, -1);
        }
        keyClick(Qt.Key_A);
        compare(ui.credentials.text, "a");
    }

    function test_daemonPortraitsFollowTheEncounter() {
        const board = readyBoard();
        const faces = [];
        for (let i = 0; i < 3; i++) {
            const card = findChild(board, "daemon" + i);
            const face = findChild(card, "daemonSprite");
            faces.push(face);
            compare(face.daemonIndex, i);
            compare(face.layers.length, 5);
            verify(face.layers.every(path => path.startsWith("M")));
            verify(!face.live);
            compare(card.liveBots, board.frame.links[i].bots.live);
        }
        ui.screen.reducedMotion = false;
        ui.flow.visualSeed = 0;
        ui.flow.ambientTime = 3;
        verify(faces[1].alert);
        ui.flow.ambientTime = 8;
        verify(!faces[1].alert);
        mouseMove(board, 300, 180);
        verify(faces[1].gazeX < 0);
        mouseMove(board, 1500, 180);
        verify(faces[1].gazeX > 0);
        ui.flow.ambientTime = 13;
        verify(faces[2].load > .5);
        ui.flow.ambientTime = 18;
        // The Wraith header glitch only lasts 750 ms.
        verify(faces[0].vanish);
        verify(ui.flow.resolve(false));
        verify(faces.every(face => face.dead && !face.live && !face.vanish));
        verify(ui.flow.inject());
        verify(faces.every(face => face.live && !face.dead));
        ui.flow.preview = true;
        verify(ui.flow.resolve(true));
        verify(faces.every(face => face.retired && !face.live));
    }

    function test_monitorInspection() {
        const board = readyBoard();
        const monitors = findChild(board, "monitors");
        for (let i = 0; i < 3; i++) {
            mouseClick(monitors, Deck.paneX[i] + 70, 12);
            compare(monitors.expanded, i);
            mouseClick(monitors, 70, 12);
            compare(monitors.expanded, -1);
        }
        mouseClick(monitors, 153, 61);
        compare(board.pinned, -1);
        compare(monitors.pinnedHop, 0);
        mouseMove(board, 360, 135);
        compare(board.watched, -1);
        verify(monitors.info.includes("ORCHID"));
        mouseClick(monitors, 70, 12);
        mouseClick(monitors, 750, 75);
        compare(monitors.pinnedHop, 1);
        compare(board.pinned, -1);
        mouseClick(monitors, 70, 12);
        mouseClick(monitors, 600, 76);
        compare(board.pinned, 1);
        compare(monitors.pinnedHop, -1);
        mouseMove(monitors, 1033, 39);
        mouseClick(monitors, 1033, 39);
        compare(monitors.pinnedBot, 0);
        mouseMove(board, 360, 135);
        compare(board.watched, 0);
        verify(monitors.info.includes("B01"));
        keyClick(Qt.Key_A);
        compare(ui.credentials.text, "a");
        keyClick(Qt.Key_Escape);
        compare(ui.credentials.text, "");
        compare(board.pinned, -1);
        compare(monitors.pinnedBot, -1);
        mouseClick(monitors, 570, 12);
        verify(ui.flow.sleep());
        compare(monitors.expanded, -1);
    }

    function test_clickBreakerAfterRejection() {
        const board = readyBoard();
        verify(ui.flow.resolve(false));
        verify(board.frame.denied);
        const breaker = findChild(board, "breaker");
        mouseClick(breaker, 130, 35);
        compare(ui.flow.generation, 2);
        verify(ui.flow.inputReady);
        keyClick(Qt.Key_B);
        compare(ui.credentials.text, "b");
    }

    function test_wakeSubmitOnce() {
        let submissions = 0;
        ui.screen.submitted.connect(secret => {
            compare(secret, "ab");
            submissions++;
        });
        ui.screen.forceActiveFocus();
        keyClick(Qt.Key_A);
        keyClick(Qt.Key_B);
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_Enter);
        verify(ui.screen.submitOnWake);
        compare(submissions, 0);
        ui.flow.advance(3);
        tryVerify(() => submissions === 1);
        verify(!ui.screen.submitOnWake);
        compare(ui.credentials.text, "");
        keyClick(Qt.Key_Return);
        compare(submissions, 1);
    }

    function test_wakeSubmitCancelled_data() {
        return ["edit", "escape", "sleep", "menu", "selection", "ownership", "backend"].map(tag => ({tag}));
    }
    function test_wakeSubmitCancelled(data) {
        let submissions = 0;
        ui.screen.submitted.connect(() => submissions++);
        ui.screen.forceActiveFocus();
        keyClick(Qt.Key_A);
        keyClick(Qt.Key_Return);
        verify(ui.screen.submitOnWake);
        switch (data.tag) {
            case "edit": keyClick(Qt.Key_B);
                keyClick(Qt.Key_Backspace);
                break;
            case "escape": keyClick(Qt.Key_Escape);
                break;
            case "sleep": ui.flow.sleepPending = true;
                ui.flow.sleepPending = false;
                break;
            case "menu": ui.screen.menuOpen = true;
                ui.screen.menuOpen = false;
                break;
            case "selection": ui.credentials.clear();
                ui.credentials.text = "a";
                break;
            case "ownership": ui.screen.ownsKeyboard = false;
                ui.screen.ownsKeyboard = true;
                break;
            case "backend": ui.screen.busy = true;
                ui.screen.busy = false;
                break;
        }
        verify(!ui.screen.submitOnWake);
        ui.flow.advance(3);
        wait(10);
        compare(submissions, 0);
    }

    function test_portraitAndRecoveryGeometry() {
        const board = readyBoard();
        const deck = findChild(board, "monitors");
        const panels = [0, 1, 2].map(i => findChild(board, "monitor" + i));
        ui.flow.paused = true;
        ui.flow.recovering = true;
        ui.flow.sceneTime = 11.43;
        for (const [width, height] of [[900, 1600], [1080, 1920], [1080, 1440], [1080, 2560],
                                        [1920, 1080], [3840, 1600]]) {
            ui.width = width;
            ui.height = height;
            const portrait = width < height;
            compare(board.portrait, portrait);
            compare(deck.stacked, portrait);
            const first = findChild(board, "daemonNotice0");
            const second = findChild(board, "daemonNotice1");
            verify(first.visible && second.visible);
            verify(first.mapToItem(board, first.width, 0).x < second.mapToItem(board, 0, 0).x);
            if (!portrait)
                continue;
            const box = ui.screen.layout;
            verify(box.accessY + 150 * box.accessScale < box.deck.y);
            verify(box.deck.y + box.deck.height < box.height);
            for (let i = 0; i < 3; i++) {
                const panel = panels[i];
                const bottom = panel.mapToItem(deck, panel.width, panel.height);
                fuzzyCompare(bottom.x, deck.width, .1);
                verify(bottom.y < (i === 2 ? deck.height - 65 : panels[i + 1].y));
            }
        }
    }

    Component {
        id: captured
        Image {
            anchors.fill: parent
        }
    }
    function test_farewellCapturesArtworkUnderCurtain() {
        ui.flow.paused = true;
        ui.flow.visualSeed = 19;
        ui.flow.outcome = "success";
        ui.flow.sceneTime = 8.8;
        verify(ui.screen.farewell);
        let snapshot = null;
        verify(ui.screen.completedArtwork.grabToImage(result => snapshot = result));
        tryVerify(() => snapshot !== null);
        const curtain = grabImage(ui.screen);
        const picture = createTemporaryObject(captured, ui, {source: snapshot.url});
        tryCompare(picture, "status", Image.Ready);
        waitForRendering(picture);
        // A sample well away from the seam must still contain the artwork.
        const exposed = grabImage(ui.screen);
        verify(!curtain.equals(exposed));
        verify(exposed.red(400, 400) > curtain.red(400, 400));
        ui.screen.reducedMotion = true;
        verify(!ui.screen.farewell);
    }

    function test_wakeTypingAndSharedDraft() {
        ui.screen.forceActiveFocus();
        keyClick(Qt.Key_Return);
        compare(ui.credentials.text, "");
        keyClick(Qt.Key_A);
        keyClick(Qt.Key_B);
        compare(ui.credentials.text, "ab");
        ui.flow.advance(3);
        keyClick(Qt.Key_C);
        compare(ui.credentials.text, "abc");
        // A second output receives the existing draft and edits the same state.
        const second = createTemporaryObject(fixture, this);
        second.screen.credentials = ui.credentials;
        second.flow.reducedMotion = true;
        second.screen.wake();
        keyClick(Qt.Key_D);
        compare(ui.credentials.text, "abcd");
        keyClick(Qt.Key_Escape);
        compare(ui.credentials.text, "");
        second.screen.credentials = second.credentials;
    }

    Component {
        id: opening
        Lock.CrimsonDoors {
            width: 801
            height: 450
            progress: 0
        }
    }
    function test_completedFrameOpensFully() {
        let snapshot = null;
        verify(ui.screen.grabToImage(result => snapshot = result));
        tryVerify(() => snapshot !== null);
        const doors = createTemporaryObject(opening, this, {source: snapshot.url});
        tryCompare(doors, "ready", true);
        compare(doors.gap, 0);
        doors.progress = .2;
        verify(doors.seam > 0);
        compare(doors.gap, 0);
        doors.progress = .5;
        verify(doors.gap > 0 && doors.gap < doors.width / 2);
        doors.progress = 1;
        verify(doors.gap >= doors.width / 2);
        compare(doors.light, 0);
    }

    function test_motionPostponesIdleWithoutStealingFocus() {
        const board = readyBoard();
        ui.flow.idleTimeout = 240;
        keyClick(Qt.Key_A);
        // Keep moving for several timeouts, including over child controls.
        const card = findChild(board, "daemon0");
        const deck = findChild(board, "monitors");
        for (const [item, x, y] of [[card, 50, 45], [deck, 153, 61], [board, 800, 651], [board, 800, 656]]) {
            for (let i = 0; i < 4; i++) {
                mouseMove(item, x + i, y);
                wait(75);
                verify(ui.flow.inputReady);
                compare(ui.credentials.text, "a");
            }
        }
        keyClick(Qt.Key_B);
        compare(ui.credentials.text, "ab");
        // Parked on an interactive element, the cursor must still time out.
        mouseMove(card, 50, 45);
        tryCompare(ui.flow, "sceneTime", 0, 1000);
        compare(ui.credentials.text, "");
        mouseMove(ui.screen, 400, 150);
        compare(ui.flow.sceneTime, 0);
    }

    function test_idleClearsDraftButWaitsForAuthentication() {
        ui.flow.reducedMotion = true;
        ui.flow.idleTimeout = 40;
        ui.screen.wake();
        ui.credentials.text = "unfinished";
        ui.flow.idleBlocked = true;
        wait(80);
        verify(ui.flow.inputReady);
        ui.flow.idleBlocked = false;
        tryCompare(ui.flow, "sceneTime", 0);
        compare(ui.credentials.text, "");
        ui.screen.wake();
        ui.flow.busy = true;
        ui.flow.advance(3);
        ui.flow.busy = false;
        ui.flow.awaitingResponse = true;
        verify(ui.flow.inputReady);
        wait(80);
        verify(ui.flow.inputReady);
        verify(!ui.flow.sleep());
    }

    function test_outputChoiceSurvivesRemoval() {
        const state = createTemporaryObject(displays, this, {
            screens: [{name: "eDP-1"}, {name: "DP-1"}]
        });
        compare(state.keyboardScreen, "DP-1");
        state.request("eDP-1");
        compare(state.keyboardScreen, "eDP-1");
        state.screens = [{name: "DP-1"}];
        compare(state.keyboardScreen, "DP-1");
    }

    function verifyClock(screen, before) {
        const after = new Date();
        const header = findChild(screen, "headerClock");
        const dormant = findChild(screen, "dormantClock");
        const timer = screen.flow.clockTimer;
        verify(screen.flow.now >= before && screen.flow.now <= after);
        compare(header.text, Qt.formatTime(screen.flow.now, "HH:mm"));
        compare(dormant.text, header.text);
        verify(timer.running && !timer.repeat);
        compare(timer.interval, 60050 - screen.flow.now.getTime() % 60000);
    }

    function test_clockResumesOnEveryOutput() {
        const second = createTemporaryObject(fixture, this);
        second.screen.flow = ui.flow;
        ui.flow.now = new Date(2000, 0, 1, 4, 25);
        compare(findChild(second.screen, "headerClock").text, "04:25");
        for (let i = 0; i < 2; i++) {
            // The second sleep leaves the displayed minute current.
            ui.flow.sleepPending = true;
            verify(!ui.flow.clockTimer.running);
            ui.flow.clockTimer.interval = 99999;
            const before = new Date();
            ui.flow.sleepPending = false;
            verifyClock(ui.screen, before);
            verifyClock(second.screen, before);
        }
        second.screen.flow = second.flow;
    }

    function test_clockRefreshesOnWakeAndVisibility() {
        const stale = new Date(2000, 0, 1, 4, 25);
        ui.flow.now = stale;
        ui.flow.reducedMotion = true;
        let before = new Date();
        ui.flow.wake();
        verifyClock(ui.screen, before);

        ui.screen.visible = false;
        ui.flow.now = stale;
        before = new Date();
        ui.screen.visible = true;
        verifyClock(ui.screen, before);

        ui.flow.now = stale;
        before = new Date();
        ui.screen.interact();
        verifyClock(ui.screen, before);

        // A second interaction in this minute must leave the deadline alone.
        const minute = ui.flow.displayedMinute;
        ui.flow.clockTimer.interval = 99999;
        ui.screen.interact();
        if (Math.floor(Date.now() / 60000) === minute)
            compare(ui.flow.clockTimer.interval, 99999);
    }

    function test_clockRearmsAfterTick() {
        const before = new Date();
        ui.flow.now = new Date(2000, 0, 1);
        ui.flow.clockTimer.interval = 20;
        ui.flow.clockTimer.restart();
        tryVerify(() => ui.flow.now >= before, 500);
        verifyClock(ui.screen, before);
    }
}

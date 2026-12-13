import QtQuick
import QtTest
import "../../quickshell/common/CrimsonDeck.js" as Art
import "../../quickshell/common" as Common

TestCase {
    name: "SessionInput"
    when: windowShown
    width: 1600; height: 1000
    Component {
        id: fixture
        Item {
            width: 1600; height: 1000
            property alias flow: flow
            property alias credentials: credentials
            property alias screen: screen
            Common.CredentialState { id: credentials }
            Common.SwitchboardFlow { id: flow }
            Common.SessionSurface {
                id: screen
                anchors.fill: parent
                flow: parent.flow
                credentials: parent.credentials
                previewMode: true
                displayName: "TEST"
                passwordStatus: "Password ready"
                faceStatus: "Face ready"
                fingerprintStatus: "Fingerprint ready"
                availableMethods: [0, 1]
                busy: false
            }
        }
    }
    Component { id: displays; Common.DisplayState { screens: [] } }
    property var ui
    function init() { ui = createTemporaryObject(fixture, this); }

    function test_artworkFollowsOutputSize() {
        const image = findChild(ui.screen, "sessionArtwork");
        verify(image !== null);
        for (const [width, height] of [[1280,720], [1920,1200], [2560,1440],
                                       [3840,2160], [3440,1440], [1600,900]]) {
            ui.width = width;
            ui.height = height;
            compare(image.sourceSize, Qt.size(width, height));
            const l = ui.screen.layout;
            verify(l.accessY + 150*l.accessScale < l.rail);
            verify(l.deck.y + 158*l.deck.sy < l.height-35);
            for (let i=0; i<4; i++) {
                const x = l.margin + l.cards[i] + 137;
                const y = l.boardY + l.boardScale * (l.rows[i>>1]+40);
                compare(Art.hitTest(l,x,y), i);
            }
            for (let i=0; i<3; i++) {
                const x = l.margin + l.deck.x;
                const y = l.deck.y + (46+i*31)*l.deck.sy;
                compare(Art.hitTest(l,x+(135+97*i)*l.deck.sx,l.deck.y+65*l.deck.sy),i);
                compare(Art.hitTest(l,x+580*l.deck.sx,y),i);
                compare(Art.hitTest(l,x+1100*l.deck.sx,y),i);
            }
        }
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
}

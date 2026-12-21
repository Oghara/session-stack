pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import "common" as Common
import "common/Timeline.js" as Timeline
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    readonly property string requestedMode:
        Quickshell.env("SESSION_STACK_GREETER_MODE") || "preview"
    readonly property bool liveMode: requestedMode === "live"
    readonly property bool protocolTestMode: requestedMode === "protocol-test"
    readonly property bool biometricProtocolTest: protocolTestMode
        && Quickshell.env("SESSION_STACK_GREETER_BIOMETRIC_TEST") === "1"
    readonly property bool passwordAuthenticationEnabled: !liveMode
        || selection.passwordAuthenticationEnabled
    readonly property bool faceAuthenticationEnabled: (liveMode
        && selection.faceAuthenticationEnabled)
        || biometricProtocolTest
    readonly property bool fingerprintAuthenticationEnabled: (liveMode
        && selection.fingerprintAuthenticationEnabled)
        || biometricProtocolTest
    readonly property bool biometricSelectionEnabled: faceAuthenticationEnabled
        || fingerprintAuthenticationEnabled
    readonly property bool fakeMode: requestedMode === "preview"
    readonly property bool ordinaryWindow: !liveMode
    readonly property var currentSelection: selection
    Common.CredentialState { id: credentialState }
    property string openMenu: ""
    Connections {
        target: selection
        function onSelectionGenerationChanged() { credentialState.clear(); }
    }
    Connections {
        target: controller
        function onClearGenerationChanged() { credentialState.clear(); }
    }

    // Only UI selection and animation state cross the process boundary.
    // Always resolve the actual launch command from this process's inventory.
    FileView {
        id: retryState
        path: root.fakeMode ? "" : (Quickshell.env("SESSION_STACK_RETRY_FILE") || "")
        blockLoading: true
        blockWrites: true
    }

    function changeAccount() {
        if (!controller.canChangeAccount)
            return;
        openMenu = "";
        credentialState.clear();
        controller.cancel();
        if (fakeMode) {
            controller.backendReusable = true;
            openMenu = "user";
            return;
        }
        // Never start another conversation on a cancelled connection.
        if (!retryState.path) {
            Qt.exit(1);
            return;
        }
        retryState.setText(JSON.stringify({ chooseAccount: true }));
        Qt.exit(42);
    }

    function restartForRetry() {
        if (!retryState.path || !controller.authenticationRejected
                || controller.backendReusable || controller.conversationActive) {
            Qt.exit(1);
            return;
        }
        retryState.setText(JSON.stringify({
            user: selection.selectedUsername,
            system: selection.selectedSystem.id,
            generation: sceneFlow.generation,
            seed: sceneFlow.visualSeed,
            burned: sceneFlow.burnedGenerations,
            repairs: sceneFlow.repairs
        }));
        // launch-greeter.sh starts a clean QuickShell and greetd connection.
        Qt.exit(42);
    }

    function resumeRetry() {
        const saved = retryState.text();
        if (!saved)
            return;
        retryState.setText("");
        try {
            const state = JSON.parse(saved);
            if (state.chooseAccount === true) {
                sceneFlow.awaitResponse();
                openMenu = "user";
                return;
            }
            const burned = state.burned || [];
            const burnedValid = Array.isArray(burned)
                && burned.length <= 3
                && burned.length <= state.repairs
                && burned.every((id, i) =>
                    Number.isSafeInteger(id) && id > 0 && id < (i ? burned[i - 1] : state.generation));
            if (!burnedValid)
                throw new Error("Invalid encounter history");

            const system = selection.systems.findIndex(s => s.id === state.system);
            const user = selection.users.findIndex(u => u.username === state.user);
            const selectionValid = typeof state.user === "string"
                && state.user.trim() !== ""
                && Number.isSafeInteger(state.generation)
                && state.generation >= 1
                && Number.isInteger(state.seed)
                && state.seed >= 0
                && state.seed < 60
                && Number.isInteger(state.repairs)
                && state.repairs >= 0
                && state.repairs < state.generation
                && selection.selectSystem(system)
                && (user >= 0 ? selection.selectUser(user) : selection.selectManualUser(state.user));
            if (!selectionValid)
                throw new Error("Invalid retry selection");

            sceneFlow.burnedGenerations = burned;
            sceneFlow.lastBurned = burned[0] || 0;
            sceneFlow.generation = state.generation;
            sceneFlow.visualSeed = state.seed;
            sceneFlow.repairs = state.repairs;
            sceneFlow.endpoint = Timeline.sessionReady;
            sceneFlow.sceneTime = Timeline.sessionReady;
            sceneFlow.inject();
        } catch (error) {
            console.error("Could not restore greeter selection");
            Qt.exit(1);
        }
    }

    function prepareSelectedAuthentication() {
        if (!selection.ready) {
            if (controller.conversationActive)
                return false;
            controller.username = "";
            controller.command = [];
            controller.phase = GreeterController.InfrastructureError;
            return false;
        }
        return controller.begin(selection.selectedUsername,
            selection.selectedSystem.command);
    }

    function submitSelected(response) {
        if (!controller.conversationActive && !prepareSelectedAuthentication())
            return false;
        const accepted = controller.submit(response);
        if (accepted)
            credentialState.clear();
        return accepted;
    }

    function startSelectedFace() {
        if (!controller.conversationActive && !prepareSelectedAuthentication())
            return false;
        return controller.beginFaceAuthentication();
    }

    function startSelectedFingerprint() {
        if (!controller.conversationActive && !prepareSelectedAuthentication())
            return false;
        return controller.retryBiometrics();
    }

    Component.onCompleted: {
        Quickshell.watchFiles = false;
        if (liveMode && selection.generatedData.isDemo) {
            console.error("Live mode refused: stage a host inventory first");
            Qt.callLater(function() { Qt.exit(1); });
            return;
        }
        if (!fakeMode && !Greetd.available) {
            console.error("greetd-backed mode refused: GREETD_SOCK is unavailable");
            Qt.callLater(function() { Qt.exit(1); });
            return;
        }
        if (!fakeMode && retryState.path)
            resumeRetry();
    }

    GreeterSelectionState {
        id: selection
        selectionEnabled: controller.backendReusable
            && !controller.conversationActive
            && !controller.authenticationComplete
    }

    FakeGreetdBackend {
        id: fakeBackend
    }

    GreeterController {
        id: controller
        backend: root.fakeMode ? fakeBackend : Greetd
        biometricSelectionEnabled: root.biometricSelectionEnabled
        methodSelectorEnabled: !root.fakeMode
        passwordAuthenticationEnabled: root.passwordAuthenticationEnabled
        faceAuthenticationEnabled: root.faceAuthenticationEnabled
        fingerprintAuthenticationEnabled: root.fingerprintAuthenticationEnabled

        onLaunchAcknowledged: {
            if (!root.fakeMode)
                Qt.quit();
        }

        onRecoveryRequired: reason => {
            if (root.fakeMode)
                return;
            console.error("Greeter stopped: " + reason);
            Qt.exit(1);
        }
    }

    Common.SwitchboardFlow {
        id: sceneFlow
        accepted: controller.authenticationComplete
        rejected: controller.authenticationRejected
        failed: controller.authenticationError
        busy: controller.busy
        awaitingResponse: controller.responseRequired
        idleBlocked: controller.conversationActive || root.openMenu !== ""
        reducedMotion: ["1","true","yes"].includes(
            (Quickshell.env("SESSION_STACK_LOCK_REDUCED_MOTION") || "").toLowerCase())
        onCompleted: controller.commitLaunch()
        onRecoveringChanged: {
            if (recovering && !root.fakeMode && controller.authenticationRejected)
                root.restartForRetry();
        }
        onRecovered: {
            if (root.fakeMode) {
                controller.backendReusable = true;
                controller.phase = GreeterController.Idle;
            }
        }
    }

    readonly property var availableMethods: {
        const methods = [];
        if (passwordAuthenticationEnabled)
            methods.push(Common.CredentialState.Password);
        if (faceAuthenticationEnabled)
            methods.push(Common.CredentialState.Face);
        if (fingerprintAuthenticationEnabled)
            methods.push(Common.CredentialState.Fingerprint);
        return methods;
    }
    Component {
        id: greeterSurfaceComponent
        Common.SessionSurface {
            id: greeterSurface
            flow: sceneFlow
            credentials: credentialState
            userLabel: selection.selectedUserLabel
            passwordStatus: controller.promptText
            faceStatus: controller.faceStatus
            fingerprintStatus: controller.fingerprintStatus
            faceWorking: controller.faceWorking
            fingerprintWorking: controller.fingerprintWorking
            availableMethods: root.availableMethods
            busy: controller.busy
            queued: controller.passwordQueued
            awaitingResponse: controller.responseRequired
            responseSecret: controller.promptSecret
            reducedMotion: sceneFlow.reducedMotion
            menuOpen: root.openMenu !== ""
            onCloseMenuRequested: root.openMenu = ""
            onDiscardQueuedRequested: controller.discardQueuedResponse()
            footerContent: Component {
                LoginMenus {
                    panelScale: greeterSurface.panelScale
                    selection: root.currentSelection
                    canChangeAccount: controller.canChangeAccount
                    onChangeAccountRequested: root.changeAccount()
                    openMenu: root.openMenu
                    onMenuRequested: name => root.openMenu = name
                    onInteracted: greeterSurface.interact()
                }
            }
            onSubmitted: secret => root.submitSelected(secret)
            onFaceAuthenticationRequested: root.startSelectedFace()
            onBiometricRetryRequested: root.startSelectedFingerprint()
        }
    }

    FloatingWindow {
        id: previewWindow
        visible: root.ordinaryWindow
        onClosed: {
            controller.cancel();
            Qt.quit();
        }
        implicitWidth: 1280
        implicitHeight: 760
        color: "#07090c"
        title: root.fakeMode
            ? "Session Stack login preview. Password: demo"
            : "Session Stack login protocol test"

        Loader {
            id: previewLoader
            anchors.fill: parent
            active: root.ordinaryWindow
            sourceComponent: greeterSurfaceComponent
        }
    }

    Loader {
        id: liveSurfacesLoader
        active: root.liveMode && !selection.generatedData.isDemo
            && Greetd.available
        // Offscreen previews have no PanelWindow backend. Load the Wayland file only when active.
        Component.onCompleted: setSource("LiveGreeterSurfaces.qml", {
            greeterSurfaceComponent: greeterSurfaceComponent
        })
    }

    // Popups are siblings of the preview in the Qt window overlay. Composite
    // both layers on demand without keeping a second live texture per frame.
    Component {
        id: previewComposite
        Item {
            id: composite
            required property Item surface
            width: surface.width
            height: surface.height
            visible: false
            ShaderEffectSource { anchors.fill: parent; sourceItem: composite.surface }
            ShaderEffectSource { anchors.fill: parent; sourceItem: composite.surface.Overlay.overlay }
        }
    }

    IpcHandler {
        target: "sessionStackGreeter"

        function status(): string {
            return JSON.stringify({
                mode: root.requestedMode,
                phase: controller.phase,
                busy: controller.busy,
                inputReady: sceneFlow.inputReady,
                generation: sceneFlow.generation,
                burned: sceneFlow.burnedGenerations,
                repairs: sceneFlow.repairs,
                seed: sceneFlow.visualSeed,
                passwordEnabled: root.passwordAuthenticationEnabled,
                faceEnabled: root.faceAuthenticationEnabled,
                fingerprintEnabled: root.fingerprintAuthenticationEnabled,
                user: selection.selectedUsername,
                system: selection.selectedSystem
                    ? selection.selectedSystem.id : ""
            });
        }

        function capturePreview(path: string): string {
            if (!root.fakeMode || !previewLoader.item)
                return "refused";
            const image = previewComposite.createObject(previewWindow.contentItem, {
                surface: previewLoader
            });
            if (!image)
                return "unavailable";
            if (!image.grabToImage(result => {
                result.saveToFile(path);
                image.destroy();
            })) {
                image.destroy();
                return "unavailable";
            }
            return "capturing";
        }

        function menu(name: string): string {
            if (!root.ordinaryWindow || !previewLoader.item)
                return "refused";
            if (name !== "user" && name !== "system" && name !== "")
                return "invalid";
            sceneFlow.wake();
            root.openMenu = name;
            return name === "" ? "closed" : name;
        }

        function submit(response: string): string {
            if (!root.protocolTestMode)
                return "refused";
            return root.submitSelected(response) ? "submitted" : "not-ready";
        }

        function cancelForAccountChange(): string {
            if (!root.protocolTestMode || !controller.canChangeAccount)
                return "refused";
            Qt.callLater(root.changeAccount);
            return "retiring";
        }

        function retryAuthentication(): string {
            if (!root.protocolTestMode || !previewLoader.item)
                return "refused";
            if (!controller.authenticationRejected || !sceneFlow.inject())
                return "not-ready";
            return "retrying";
        }

        function selectUser(username: string): string {
            if (!root.protocolTestMode)
                return "refused";
            return selection.selectManualUser(username) ? "selected" : "locked";
        }

        function selectSystem(systemId: string): string {
            if (!root.protocolTestMode)
                return "refused";
            for (let index = 0; index < selection.systems.length; index += 1) {
                if (selection.systems[index].id === systemId) {
                    return selection.selectSystem(index)
                        ? "selected" : "locked";
                }
            }
            return "invalid";
        }

        function closePreview(): string {
            if (!root.ordinaryWindow)
                return "refused";
            controller.cancel();
            Qt.quit();
            return "closing";
        }
    }
}

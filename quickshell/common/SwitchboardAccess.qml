pragma ComponentBehavior: Bound
import QtQuick
import "CrimsonTheme.js" as Theme
import "Timeline.js" as Timeline
import "CrimsonDeck.js" as Deck

Item {
    id: access
    required property var frame
    required property bool inputReady
    required property bool busy
    required property var methods
    required property string passwordStatus
    required property string faceStatus
    required property string fingerprintStatus
    required property color accent
    required property CredentialState credentials
    property bool responseSecret: true
    property bool awaitingResponse: false
    property bool queued: false
    property bool faceWorking: false
    property bool fingerprintWorking: false
    readonly property int method: credentials.method
    readonly property bool canSubmit: inputReady && !busy && !queued
        && method === 0 && methods.includes(0)
    readonly property string placeholder: {
        if (queued)
            return "WAITING FOR AUTHENTICATION";
        if (awaitingResponse)
            return passwordStatus;
        if (method === 0)
            return "ENTER CREDENTIAL";
        return method === 1 ? "FACE VECTOR / READY" : "PRINT VECTOR / READY";
    }
    signal interacted()
    signal navigationKey(var event)
    onMethodsChanged: {
        if (methods.length && !methods.includes(credentials.method))
            credentials.method = methods[0];
    }
    signal submitted(string secret)
    signal faceRequested()
    signal fingerprintRequested()
    function focusPassword() {
        if (methods.includes(0))
            credentials.method = 0;
        restoreFocus();
    }
    function restoreFocus() {
        if (awaitingResponse && methods.includes(0))
            credentials.method = 0;
        if (method === 0 && methods.includes(0))
            password.forceActiveFocus();
        else
            methodList.itemAt(methods.indexOf(method))?.forceActiveFocus();
    }
    function clear() {
        credentials.clear();
    }

    property bool login: false
    property bool serviceFailed: false
    property bool animate: true
    property string userLabel: ""
    signal recoverRequested()
    readonly property var copy: Deck.channelState(frame, method, login, animate, serviceFailed)
    readonly property bool ready: frame.atPrompt
    readonly property bool sealed: frame.denied
    readonly property color tone: copy.paint
    readonly property real remaining: frame.booting
        ? Timeline.credentialReady - frame.t
        : frame.recovering
        ? Timeline.recoveryComplete - frame.t
        : 1
    readonly property real erase: animate ? Timeline.span(-remaining, -.42, -.22) : 0
    readonly property real show: animate ? Timeline.span(-remaining, -.22, 0) : 0
    readonly property string status: method === 1
        ? faceStatus
        : method === 2
        ? fingerprintStatus
        : passwordStatus
    width: 902
    height: 150

    component Label: Text {
        renderType: Text.CurveRendering
        font.family: Theme.mono
        font.pixelSize: 17
        color: Theme.muted
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    // Only the backdrop animates. The input fields sit on top of it and never move.
    readonly property color plateInk: sealed || frame.alarm || frame.tracing ? Theme.danger : Theme.host
    readonly property real takeover: Math.max(frame.nodes.display.claim, frame.route.patch)
    SwitchboardPath {
        path: "M0 15L15 0H902V135L887 150H0Z"
        stroke: access.plateInk
        thickness: 2
        fill: Theme.housing
    }
    SwitchboardPath {
        path: "M2 16L16 2H900V42H2ZM1 48H10V105H1ZM892 48H901V105H892Z"
        stroke: "transparent"
        fill: access.plateInk
    }
    SwitchboardPath {
        path: "M0 42V15L15 0H94M808 150H887L902 135V108"
        stroke: access.plateInk
        thickness: 5
    }
    Item {
        objectName: "runnerConsole"
        x: -7
        y: 43
        height: 106
        width: 920 * access.takeover
        visible: width > 0
        clip: access.takeover < 1
        SwitchboardPath {
            path: "M0 7H12V0H916V69H906V79H890V100H19V95H0Z"
            stroke: Theme.terminal.rule
            fill: Theme.terminal.base
        }
        SwitchboardPath {
            path: "M0 9H13V1H165M0 22V72H12M772 100H890V81H904"
            thickness: 3
            stroke: Theme.ink
        }
        Rectangle {
            visible: access.animate && access.takeover < 1
            x: parent.width - 3
            width: 3
            height: 97
            color: Theme.ink
        }
    }
    // Show extra PAM prompts word for word, and say whether the reply will be hidden.
    Rectangle {
        objectName: "conversationPrompt"
        visible: access.ready && access.awaitingResponse
        color: Theme.terminal.base
        border.color: Theme.ink
        width: access.width
        height: Math.min(154, prompt.contentHeight + 44)
        y: -height - 6
        Label {
            x: 16
            y: 5
            height: 23
            font.pixelSize: 16
            text: access.responseSecret
                ? "ADDITIONAL RESPONSE   /   HIDDEN"
                : "ADDITIONAL RESPONSE   /   VISIBLE"
            color: access.responseSecret ? Theme.ink : Theme.warning
        }
        Flickable {
            id: promptScroll
            objectName: "promptScroll"
            x: 16
            y: 30
            width: parent.width - 32
            height: parent.height - 38
            contentHeight: prompt.contentHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Label {
                id: prompt
                width: promptScroll.width
                height: contentHeight
                text: access.passwordStatus
                wrapMode: Text.Wrap
                color: Theme.paper
                font.pixelSize: 21
                elide: Text.ElideNone
                onTextChanged: promptScroll.contentY = 0
            }
        }
    }
    Label {
        x: 28
        y: 3
        width: access.login && access.ready ? 230 : 545
        height: 40
        text: access.show > 0 ? (access.login ? "Sign in" : "Unlock session") : access.copy.title
        opacity: 1 - access.erase + access.show
        font.family: Theme.display
        font.pixelSize: 27
        color: Theme.background
        fontSizeMode: Text.Fit
        minimumPixelSize: 16
    }
    Label {
        visible: !(access.ready && access.login)
        x: 533
        width: 340
        height: 40
        y: 4
        horizontalAlignment: Text.AlignRight
        color: Theme.background
        opacity: 1 - access.erase
        text: access.ready ? access.userLabel.toUpperCase() + "   /   NODE 03" : access.copy.label
        font.pixelSize: 16
        font.letterSpacing: 1
    }
    Rectangle {
        id: field
        x: 28
        y: 48
        width: 846
        height: 57
        color: access.copy.owned ? Theme.terminal.shade : Theme.background
        border.width: 2
        border.color: access.tone
        SwitchboardPath {
            path: "M0 0H157L173 28L157 57H0Z"
            stroke: "transparent"
            fill: access.tone
        }
        Label {
            x: 0
            width: 157
            height: 57
            color: Theme.background
            font.pixelSize: 19
            horizontalAlignment: Text.AlignHCenter
            text: access.copy.prefix + (access.copy.owned ? " $" : " >")
        }
        Item {
            x: 190
            width: 500
            height: 57
            visible: access.ready && access.method === 0 && access.methods.includes(0)
            TextInput {
                id: password
                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    if (access.awaitingResponse
                        && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
                        const step = Math.max(1, promptScroll.height - 25);
                        const next = promptScroll.contentY + (event.key === Qt.Key_PageDown ? step : -step);
                        promptScroll.contentY = Math.max(0,
                            Math.min(promptScroll.contentHeight - promptScroll.height, next));
                        event.accepted = true;
                    } else
                        access.navigationKey(event);
                }
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 8
                anchors.rightMargin: 4
                clip: true
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.paper
                font.family: "DejaVu Sans Mono"
                font.pixelSize: 22
                echoMode: !access.awaitingResponse || access.responseSecret
                    ? TextInput.Password
                    : TextInput.Normal
                passwordCharacter: "●"
                selectByMouse: false
                maximumLength: 512
                readOnly: !access.canSubmit
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                text: access.credentials.text
                onTextEdited: {
                    access.credentials.text = text;
                    access.interacted();
                }
                onAccepted: {
                    if (!readOnly)
                        access.submitted(text);
                }
                Accessible.name: access.placeholder
            }
            Label {
                anchors.fill: parent
                anchors.leftMargin: 12
                text: access.queued ? "Queued   /   Esc to cancel" : access.awaitingResponse
                    ? (access.responseSecret ? "Enter hidden response" : "Enter visible response")
                    : "Enter password"
                visible: password.text.length === 0
                font.pixelSize: 22
                color: Theme.terminal.text
            }
        }
        Label {
            x: 197
            height: 57
            width: access.sealed ? 335 : 625
            visible: !access.ready || access.method !== 0 || !access.methods.includes(0)
            color: access.sealed || access.ready ? Theme.paper : access.tone
            font.pixelSize: 22
            fontSizeMode: Text.Fit
            minimumPixelSize: 15
            text: access.show > 0
                ? (access.methods.includes(0) ? "Enter password"
                    : access.method === 1 ? "Face recognition"
                    : "Fingerprint scan")
                : access.copy.text.slice(0, Math.round(access.copy.text.length * (1 - access.erase)))
            opacity: access.show > 0 ? access.show : 1
        }
        Rectangle {
            visible: access.copy.running
            x: 1
            y: 53
            width: 844 * access.copy.progress
            height: 3
            color: access.tone
            opacity: 1 - access.erase
        }
        Rectangle {
            anchors.right: parent.right
            width: access.sealed ? 291 : 144
            height: 57
            color: access.sealed ? Theme.ink : access.tone
            visible: access.ready || access.sealed || access.show > 0
            opacity: access.ready || access.sealed ? 1 : access.show
            Label {
                anchors.centerIn: parent
                color: Theme.background
                font.family: access.sealed || access.method !== 0 ? Theme.display : "sans-serif"
                font.pixelSize: access.sealed || access.method !== 0 ? 21 : 36
                text: access.sealed ? "Deploy ICEbreaker  ↵" : access.method === 0 ? "→" : "SCAN"
            }
            MouseArea {
                anchors.fill: parent
                enabled: access.sealed || (access.ready
                    && (access.method === 0 ? access.canSubmit : access.inputReady && !access.busy))
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (access.sealed)
                        access.recoverRequested();
                    else if (access.method === 0)
                        access.submitted(password.text);
                    else if (access.method === 1)
                        access.faceRequested();
                    else
                        access.fingerprintRequested();
                }
            }
        }
    }
    Label {
        x: access.ready ? 498 : 28
        y: 110
        width: access.ready ? 375 : 846
        height: 34
        horizontalAlignment: access.ready ? Text.AlignRight : Text.AlignLeft
        font.pixelSize: access.ready ? 15 : 17
        text: !access.ready ? access.copy.note : access.awaitingResponse
            ? (prompt.contentHeight > promptScroll.height ? "Scroll for full prompt" : "Awaiting response")
            : access.queued ? "Esc cancels queued response" : access.status
        opacity: 1 - access.erase
    }
    Row {
        x: 28
        y: 108
        height: 38
        spacing: 13
        visible: access.ready
        Repeater {
            id: methodList
            model: access.methods
            Rectangle {
                id: methodButton
                required property int modelData
                width: modelData === 1 ? 101 : 165
                height: 38
                enabled: access.inputReady && !access.busy && !access.awaitingResponse && !access.queued
                activeFocusOnTab: enabled
                function activate() {
                    access.credentials.method = modelData;
                    access.interacted();
                    if (modelData === 0)
                        access.focusPassword();
                    else if (modelData === 1)
                        access.faceRequested();
                    else
                        access.fingerprintRequested();
                }
                Keys.onReturnPressed: activate()
                Keys.onEnterPressed: activate()
                Keys.onSpacePressed: activate()

                color: "transparent"
                border.color: activeFocus ? access.tone : "transparent"
                Rectangle {
                    x: 4
                    y: 14
                    width: 11
                    height: 11
                    readonly property bool scanning: (methodButton.modelData === 1 && access.faceWorking)
                        || (methodButton.modelData === 2 && access.fingerprintWorking)
                    color: scanning
                        ? Theme.warning
                        : access.method === methodButton.modelData
                        ? access.tone
                        : "transparent"
                    radius: scanning ? 6 : 0
                    Accessible.name: scanning ? "Scanning" : ""
                    border.color: access.method === methodButton.modelData ? access.tone : Theme.muted
                }
                Label {
                    x: 25
                    height: parent.height
                    font.pixelSize: 16
                    font.letterSpacing: .9
                    text: ["PASSWORD", "FACE", "FINGERPRINT"][methodButton.modelData]
                    color: access.method === methodButton.modelData ? access.tone : Theme.muted
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: methodButton.activate()
                }
            }
        }
    }
}

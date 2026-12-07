import QtQuick
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Wayland
import "../../services"

Scope {
    id: lockController

    Connections {
        target: SystemState
        function onLockedChanged() {
            if (SystemState.locked) {
                authGate.reset();
            }
        }
    }

    QtObject {
        id: authGate
        property string buffer: ""
        property string errorMsg: ""
        property bool fail: false
        property bool leaving: false
        readonly property bool busy: pam.active

        function reset() {
            buffer = "";
            errorMsg = "";
            fail = false;
            leaving = false;
        }

        function submit() {
            if (!buffer || pam.active || leaving) return;
            fail = false;
            errorMsg = "";
            pamWatchdog.restart();
            if (pam.start() === false) {
                pamWatchdog.stop();
                fail = true;
                errorMsg = "PAM START FAILED";
            }
        }
    }

    Timer {
        id: pamWatchdog
        interval: 8000
        onTriggered: {
            if (pam.active) {
                pam.abort();
                authGate.buffer = "";
                authGate.fail = true;
                authGate.errorMsg = "pam timeout";
            }
        }
    }

    PamContext {
        id: pam
        config: "lock"
        configDirectory: Quickshell.shellPath("pam")
        user: Quickshell.env("USER") || "noname"

        onResponseRequiredChanged: if (responseRequired) respond(authGate.buffer)
        onPamMessage: (message, messageIsError) => {
            if (messageIsError && message !== "") authGate.errorMsg = message;
        }
        onCompleted: (res) => {
            pamWatchdog.stop();
            authGate.buffer = "";
            if (res === PamResult.Success) {
                authGate.leaving = true;
                unlockTimer.restart();
            } else {
                authGate.fail = true;
                if (authGate.errorMsg === "") authGate.errorMsg = "denied · try again";
            }
        }
        onError: (err) => {
            pamWatchdog.stop();
            authGate.buffer = "";
            authGate.fail = true;
            authGate.errorMsg = "PAM: " + PamError.toString(err);
        }
    }

    Timer {
        id: unlockTimer
        interval: 420
        onTriggered: SystemState.locked = false
    }

    WlSessionLock {
        id: sessionLock
        locked: SystemState.locked

        LockSurface {
            auth: authGate
            layout: SystemState.layout || "EN"
            capsLockOn: SystemState.capsLockOn
            hasBattery: SystemState.hasBattery
            batteryPercent: SystemState.batteryPercent
            onPowerActionRequested: (act) => SystemState.runPowerAction(act)
        }
    }
}
EOFcp -r ~/.config/quickshell ~/.config/quickshell.bak.$(date +%Y%m%d_%H%M%S) && \
mkdir -p ~/.config/quickshell/components/LockScreen && \
cat << 'EOF' > ~/.config/quickshell/components/LockScreen/SessionLockController.qml
import QtQuick
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Wayland
import "../../services"

Scope {
    id: lockController

    Connections {
        target: SystemState
        function onLockedChanged() {
            if (SystemState.locked) {
                authGate.reset();
            }
        }
    }

    QtObject {
        id: authGate
        property string buffer: ""
        property string errorMsg: ""
        property bool fail: false
        property bool leaving: false
        readonly property bool busy: pam.active

        function reset() {
            buffer = "";
            errorMsg = "";
            fail = false;
            leaving = false;
        }

        function submit() {
            if (!buffer || pam.active || leaving) return;
            fail = false;
            errorMsg = "";
            pamWatchdog.restart();
            if (pam.start() === false) {
                pamWatchdog.stop();
                fail = true;
                errorMsg = "PAM START FAILED";
            }
        }
    }

    Timer {
        id: pamWatchdog
        interval: 8000
        onTriggered: {
            if (pam.active) {
                pam.abort();
                authGate.buffer = "";
                authGate.fail = true;
                authGate.errorMsg = "pam timeout";
            }
        }
    }

    PamContext {
        id: pam
        config: "lock"
        configDirectory: Quickshell.shellPath("pam")
        user: Quickshell.env("USER") || "noname"

        onResponseRequiredChanged: if (responseRequired) respond(authGate.buffer)
        onPamMessage: (message, messageIsError) => {
            if (messageIsError && message !== "") authGate.errorMsg = message;
        }
        onCompleted: (res) => {
            pamWatchdog.stop();
            authGate.buffer = "";
            if (res === PamResult.Success) {
                authGate.leaving = true;
                unlockTimer.restart();
            } else {
                authGate.fail = true;
                if (authGate.errorMsg === "") authGate.errorMsg = "denied · try again";
            }
        }
        onError: (err) => {
            pamWatchdog.stop();
            authGate.buffer = "";
            authGate.fail = true;
            authGate.errorMsg = "PAM: " + PamError.toString(err);
        }
    }

    Timer {
        id: unlockTimer
        interval: 420
        onTriggered: SystemState.locked = false
    }

    WlSessionLock {
        id: sessionLock
        locked: SystemState.locked

        LockSurface {
            auth: authGate
            layout: SystemState.layout || "EN"
            capsLockOn: SystemState.capsLockOn
            hasBattery: SystemState.hasBattery
            batteryPercent: SystemState.batteryPercent
            onPowerActionRequested: (act) => SystemState.runPowerAction(act)
        }
    }
}

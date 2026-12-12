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
        repeat: false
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
        configDirectory: "/etc/pam.d"
        config: "system-auth"
        user: Quickshell.env("USER") || "noname"

        onPamMessage: {
            if (messageIsError && message !== "") {
                authGate.errorMsg = message;
            }
            if (responseRequired) {
                respond(authGate.buffer);
            }
        }

        onCompleted: (res) => {
            pamWatchdog.stop();
            authGate.buffer = "";
            if (res === PamResult.Success) {
                authGate.leaving = true;
                unlockTimer.restart();
            } else {
                authGate.fail = true;
                if (authGate.errorMsg === "") {
                    authGate.errorMsg = "denied · try again";
                }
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
        repeat: false
        onTriggered: SystemState.locked = false
    }

    WlSessionLock {
        id: sessionLock
        locked: SystemState.locked === true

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

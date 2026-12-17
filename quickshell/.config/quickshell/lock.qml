import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import "components/LockScreen"

ShellRoot {
    id: shell
    // Отключаем hot-reload, чтобы изменение файлов не пересоздавало WlSessionLock
    settings.watchFiles: false

    QtObject {
        id: gate
        property string buffer: ""
        property string errorMsg: ""
        property bool fail: false
        property bool leaving: false
        readonly property bool busy: pam.active

        function submit() {
            if (!buffer || pam.active || leaving) return;
            fail = false;
            errorMsg = "";
            pam.start();
        }
    }

    PamContext {
        id: pam
        config: "lock"
        configDirectory: Quickshell.shellPath("pam")
        onResponseRequiredChanged: if (responseRequired) respond(gate.buffer)
        onPamMessage: (message, messageIsError) => {
            if (messageIsError && message !== "") gate.errorMsg = message;
        }
        onCompleted: (res) => {
            gate.buffer = "";
            if (res === PamResult.Success) {
                gate.leaving = true;
                unlockT.start();
            } else {
                gate.fail = true;
            }
        }
    }

    Timer {
        id: unlockT
        interval: 470
        onTriggered: lock.locked = false
    }

    property string layout: "EN"
    function shortName(name) {
        return name.toLowerCase().indexOf("russian") !== -1 ? "RU" : name.slice(0, 2).toUpperCase();
    }

    Process {
        running: true
        command: ["sh", "-c", "hyprctl devices -j | jq -r '.keyboards[] | select(.main == true) | .active_keymap' 2>/dev/null || hyprctl devices | awk '/main: yes/{found=1} found && /active keymap:/{print $3; exit}'"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) shell.layout = shell.shortName(text.trim())
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "activelayout") {
                shell.layout = shell.shortName(e.data.split(",").pop());
            }
        }
    }

    WlSessionLock {
        id: lock
        locked: true
        onSecureChanged: if (!secure) Qt.quit()

        LockSurface {
            auth: gate
            layout: shell.layout
            onPowerActionRequested: (act) => {
                if (act === "suspend") Quickshell.execDetached(["systemctl", "suspend"]);
                else if (act === "reboot") Quickshell.execDetached(["systemctl", "reboot"]);
                else if (act === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"]);
            }
        }
    }
}

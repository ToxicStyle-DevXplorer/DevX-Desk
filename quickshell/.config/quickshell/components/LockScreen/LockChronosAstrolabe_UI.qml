// =========================================================================
// [UI] LOCK STYLE 10: CHRONOS ASTROLABE 3D
// - Center interactive 360° 3-Axis Crystal Gyroscopic Armillary (ChronosAstrolabe_UX)
// - Minimal bottom-center glass password pill + eye-line CAPS/LANG & satellite count
// - Crisp top-left digital time stamp + subtle lyrics/telemetry & power bar
// =========================================================================
import QtQuick
import QtQuick.Layouts

Item {
    id: chronoView
    required property var lock
    anchors.fill: parent

    readonly property int passLen: lock.auth.buffer.length
    readonly property string lockState: {
        if (lock.auth.leaving) return "success";
        if (lock.auth.fail || lock.flash) return "error";
        if (lock.auth.busy) return "checking";
        if (passLen > 0) return "typing";
        return "idle";
    }
    readonly property color stateAccent: lockState === "error" ? lock.cDanger : lock.accent
    property real cursorBlink: 1.0

    function pad2(n) { return n < 10 ? "0" + n : "" + n; }

    function stateLabel() {
        if (lockState === "success") return "ECLIPSE LOCKED // ACCESS GRANTED";
        if (lockState === "error") return "GIMBAL SHATTER // INVALID PASSCODE";
        if (lockState === "checking") return "ALIGNING GIMBALS // VERIFYING";
        if (lockState === "typing") return "CONSTELLATION // " + pad2(passLen) + (passLen === 1 ? " NODE" : " NODES");
        return "CHRONOS // DRAG 360° · SCROLL ZOOM";
    }

    Timer {
        interval: 520; running: chronoView.visible && !lock.auth.leaving; repeat: true
        onTriggered: chronoView.cursorBlink = chronoView.cursorBlink > 0.5 ? 0.12 : 1.0
    }

    // 1. Adaptive OLED / Frosted Light Backdrop
    Rectangle {
        anchors.fill: parent
        color: lock.isDark ? Qt.tint("#030408", Qt.alpha(lock.cBg, 0.30)) : lock.cBg
        opacity: lock.auth.leaving ? 0.0 : (lock.solid ? 1.0 : 0.92)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(380)); easing.type: Easing.InOutCubic } }
    }

    // Subtle celestial radial glow behind armillary
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 0.76
        height: width; radius: width * 0.5
        opacity: lock.auth.leaving ? 0.0 : (lock.isDark ? 0.16 : 0.10)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(360)) } }
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(chronoView.stateAccent, 0.45) }
            GradientStop { position: 0.58; color: Qt.alpha(chronoView.stateAccent, 0.06) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // 2. Full-screen 360° Interactive 3D Gyroscopic Astrolabe
    ChronosAstrolabe_UX {
        id: astroStage
        anchors.fill: parent
        lock: chronoView.lock
        allowOrbit: true
        autoOrbit: true
    }

    // 3. Top-Left Clean Astronomical Time Stamp
    Column {
        anchors.top: parent.top; anchors.left: parent.left
        anchors.topMargin: 28; anchors.leftMargin: 34
        spacing: 2
        opacity: lock.auth.leaving ? 0.0 : 0.92
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(260)) } }

        Text {
            text: chronoView.pad2(lock.now.getHours()) + ":" + chronoView.pad2(lock.now.getMinutes()) + ":" + chronoView.pad2(lock.now.getSeconds())
            color: lock.cText
            font.family: lock.fontMono; font.pixelSize: lock.fs(30); font.weight: Font.Light; font.letterSpacing: 2.2
        }
        Text {
            text: Qt.formatDate(lock.now, "ddd · dd MMM yyyy").toUpperCase()
                  + (lock.hasBattery ? ("  //  BAT " + lock.batteryPercent + "%") : "")
            color: lock.cTextDim
            font.family: lock.fontMono; font.pixelSize: lock.fs(10); font.letterSpacing: 1.2
        }
    }

    // 4. Top-Right User & Power Shortcuts
    Row {
        anchors.top: parent.top; anchors.right: parent.right
        anchors.topMargin: 30; anchors.rightMargin: 34
        spacing: 14
        opacity: lock.auth.leaving ? 0.0 : 0.85
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(260)) } }

        Text {
            text: (lock.userName + "@" + lock.hostName).toUpperCase()
            color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(10); font.letterSpacing: 1.0
        }
        Repeater {
            model: [
                { id: "suspend",  lbl: "SLEEP" },
                { id: "reboot",   lbl: "REBOOT" },
                { id: "poweroff", lbl: "POWEROFF" }
            ]
            delegate: Text {
                required property var modelData
                text: modelData.lbl
                color: pMa.containsMouse ? chronoView.stateAccent : lock.cTextDim
                font.family: lock.fontMono; font.pixelSize: lock.fs(9); font.bold: pMa.containsMouse
                MouseArea {
                    id: pMa; anchors.fill: parent; anchors.margins: -4
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: lock.powerActionRequested(modelData.id)
                }
            }
        }
    }

    // 5. Bottom-Center Glass Password Pill + Eye-Line CAPS/LANG + Live Lyrics
    Column {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 30
        spacing: 10
        opacity: lock.auth.leaving ? 0.0 : 1.0
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(260)) } }

        // Optional subtle live lyrics (zero noise when silent)
        Text {
            visible: lock.mediaActive && lock.lyricCurr !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: "♪  " + lock.lyricCurr
            color: lock.cText; font.family: lock.fontUi; font.pixelSize: lock.fs(13); font.weight: Font.Medium
            elide: Text.ElideRight; width: Math.min(540, chronoView.width * 0.6); horizontalAlignment: Text.AlignHCenter
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(390, chronoView.width * 0.44)
            height: 44
            radius: 22
            color: Qt.alpha(lock.cSurface, lock.solid ? 0.96 : (lock.isDark ? 0.56 : 0.78))
            border.width: lockState === "error" || lockState === "checking" ? 1.5 : 1
            border.color: lockState === "error" ? lock.cDanger : Qt.alpha(chronoView.stateAccent, passLen > 0 ? 0.80 : 0.28)
            transform: Translate { x: astroStage.shakeX * 0.55 }
            Behavior on border.color { ColorAnimation { duration: 150 } }

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 14; spacing: 8

                Rectangle { width: 7; height: 7; radius: 4; color: chronoView.stateAccent }

                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 5
                        Text {
                            visible: chronoView.passLen === 0 && !lock.auth.busy
                            text: "ENTER PASSCODE"
                            color: lock.cTextDim; opacity: 0.62
                            font.family: lock.fontMono; font.pixelSize: lock.fs(10); font.letterSpacing: 2.0
                        }
                        Repeater {
                            model: Math.min(24, chronoView.passLen)
                            Rectangle {
                                width: 6; height: 6; radius: 3; rotation: 45
                                anchors.verticalCenter: parent.verticalCenter
                                color: lockState === "error" ? lock.cDanger : chronoView.stateAccent
                            }
                        }
                        Rectangle {
                            visible: !lock.auth.busy && !lock.auth.leaving
                            width: 2; height: 14; radius: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: chronoView.stateAccent; opacity: chronoView.cursorBlink
                        }
                    }
                }

                // Eye-line CAPS & Layout badges
                Rectangle {
                    visible: lock.capsLockOn
                    height: 18; width: cTxt.implicitWidth + 10; radius: 9
                    color: Qt.alpha(lock.cWarning, 0.22); border.width: 1; border.color: lock.cWarning
                    Text { id: cTxt; anchors.centerIn: parent; text: "CAPS"; color: lock.cWarning; font.family: lock.fontMono; font.pixelSize: lock.fs(8); font.bold: true }
                }
                Rectangle {
                    height: 18; width: lTxt.implicitWidth + 10; radius: 9
                    color: Qt.alpha(lock.cText, 0.08); border.width: 1; border.color: Qt.alpha(lock.cText, 0.16)
                    Text { id: lTxt; anchors.centerIn: parent; text: lock.layout || "EN"; color: lock.cText; font.family: lock.fontMono; font.pixelSize: lock.fs(8); font.bold: true }
                }
                Text {
                    text: "[" + chronoView.pad2(chronoView.passLen) + "]"
                    color: chronoView.passLen > 0 ? chronoView.stateAccent : lock.cTextDim
                    font.family: lock.fontMono; font.pixelSize: lock.fs(10); font.bold: true
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: chronoView.stateLabel()
            color: lockState === "error" ? lock.cDanger : (lockState === "checking" || lockState === "success" ? chronoView.stateAccent : lock.cTextDim)
            font.family: lock.fontMono; font.pixelSize: lock.fs(9); font.letterSpacing: 1.0
        }
    }
}

// =========================================================================
// [UI] LOCK STYLE 9: AETHER LOTUS (OLED-Minimal HUD + 360° AetherLotus_UX)
// - Top-left tactical Password HUD (strictly top-left, eye-line CAPS/LANG)
// - Center interactive 360° 3D Glass Lotus mechanism (AetherLotus_UX)
// - Minimal top-right clock + subtle bottom lyrics / system telemetry
// =========================================================================
import QtQuick
import QtQuick.Layouts

Item {
    id: aetherView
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
        if (lockState === "success") return "UNLOCKED // PHASE LOCK";
        if (lockState === "error") return "AUTH_REJECTED // DESYNC";
        if (lockState === "checking") return "VERIFYING // ALIGNING";
        if (lockState === "typing") return "INPUT // " + pad2(passLen) + (passLen === 1 ? " PETAL" : " PETALS");
        return "STANDBY // DRAG 360° · SCROLL ZOOM";
    }

    Timer {
        interval: 520
        running: aetherView.visible && !lock.auth.leaving
        repeat: true
        onTriggered: aetherView.cursorBlink = aetherView.cursorBlink > 0.5 ? 0.12 : 1.0
    }

    // 1. OLED-Minimal / Adaptive Backdrop
    Rectangle {
        anchors.fill: parent
        color: lock.isDark ? Qt.tint("#020204", Qt.alpha(lock.cBg, 0.28)) : lock.cBg
        opacity: lock.auth.leaving ? 0.0 : (lock.solid ? 1.0 : 0.92)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(380)); easing.type: Easing.InOutCubic } }
    }

    // Subtle radial ambient depth behind the 3D lotus
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 0.78
        height: width
        radius: width * 0.5
        opacity: lock.auth.leaving ? 0.0 : (lock.isDark ? 0.16 : 0.10)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(360)) } }
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(aetherView.stateAccent, 0.48) }
            GradientStop { position: 0.55; color: Qt.alpha(aetherView.stateAccent, 0.08) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // 2. Standalone 360° HiDPI 3D Volumetric Glass Lotus Mechanism
    AetherLotus_UX {
        id: lotusStage
        anchors.fill: parent
        lock: aetherView.lock
        allowOrbit: true
        autoOrbit: true
    }

    // 3. Top-Left Tactical Password HUD (strictly top-left, non-intrusive)
    Rectangle {
        id: authHudBox
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 28
        anchors.leftMargin: 32
        width: Math.min(360, parent.width * 0.36)
        height: hudCol.implicitHeight + 24
        radius: Math.max(8, Math.round(14 * (lock.sty ? lock.sty.r : 1.0)))
        color: Qt.alpha(lock.cSurface, lock.solid ? 0.96 : (lock.isDark ? 0.54 : 0.72))
        border.width: lockState === "error" || lockState === "checking" ? 1.5 : 1
        border.color: lockState === "error"
                      ? lock.cDanger
                      : (lockState === "checking" || lockState === "typing"
                         ? Qt.alpha(lock.accent, 0.78)
                         : Qt.alpha(lock.cText, lock.isDark ? 0.16 : 0.18))
        opacity: lock.auth.leaving ? 0.0 : 1.0
        transform: Translate { x: lotusStage.shakeX * 0.55 }
        Behavior on border.color { ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(280)) } }

        ColumnLayout {
            id: hudCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle { width: 7; height: 7; radius: 4; color: aetherView.stateAccent }
                Text {
                    text: (lock.userName + "@" + lock.hostName).toUpperCase()
                    color: lock.cText
                    font.family: lock.fontMono; font.pixelSize: lock.fs(10); font.bold: true; font.letterSpacing: 1.0
                    elide: Text.ElideRight; Layout.fillWidth: true
                }
                Rectangle {
                    height: 18; width: langTxt.implicitWidth + 10; radius: 5
                    color: Qt.alpha(lock.cText, 0.08)
                    border.width: 1; border.color: Qt.alpha(lock.cText, 0.16)
                    Text { id: langTxt; anchors.centerIn: parent; text: lock.layout || "EN"; color: lock.cText; font.family: lock.fontMono; font.pixelSize: lock.fs(9); font.bold: true }
                }
                Rectangle {
                    visible: lock.capsLockOn
                    height: 18; width: capsTxt.implicitWidth + 10; radius: 5
                    color: Qt.alpha(lock.cWarning, 0.22)
                    border.width: 1; border.color: lock.cWarning
                    Text { id: capsTxt; anchors.centerIn: parent; text: "CAPS"; color: lock.cWarning; font.family: lock.fontMono; font.pixelSize: lock.fs(9); font.bold: true }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 36; radius: 8
                color: Qt.alpha(lock.cBg, lock.isDark ? 0.62 : 0.72)
                border.width: 1
                border.color: lockState === "error" ? lock.cDanger : Qt.alpha(aetherView.stateAccent, passLen > 0 ? 0.65 : 0.22)

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 6

                    Text { text: ">"; color: aetherView.stateAccent; font.family: lock.fontMono; font.pixelSize: lock.fs(12); font.bold: true }

                    Item {
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                        Row {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 4
                            Text {
                                visible: aetherView.passLen === 0 && !lock.auth.busy
                                text: "PASSCODE"; color: lock.cTextDim; opacity: 0.55
                                font.family: lock.fontMono; font.pixelSize: lock.fs(11); font.letterSpacing: 2.0
                            }
                            Repeater {
                                model: Math.min(24, aetherView.passLen)
                                Rectangle {
                                    width: 6; height: 6; radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: lockState === "error" ? lock.cDanger : aetherView.stateAccent
                                }
                            }
                            Rectangle {
                                visible: !lock.auth.busy && !lock.auth.leaving
                                width: 2; height: 14; radius: 1
                                anchors.verticalCenter: parent.verticalCenter
                                color: aetherView.stateAccent; opacity: aetherView.cursorBlink
                            }
                        }
                    }

                    Text {
                        text: "[" + aetherView.pad2(aetherView.passLen) + "]"
                        color: aetherView.passLen > 0 ? aetherView.stateAccent : lock.cTextDim
                        font.family: lock.fontMono; font.pixelSize: lock.fs(10); font.bold: true
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: aetherView.stateLabel()
                    color: lockState === "error" ? lock.cDanger : (lockState === "checking" || lockState === "success" ? aetherView.stateAccent : lock.cTextDim)
                    font.family: lock.fontMono; font.pixelSize: lock.fs(9); font.bold: lockState !== "idle"; font.letterSpacing: 0.8
                    Layout.fillWidth: true
                }
                Text { text: "ESC CLEAR · ENTER UNLOCK"; color: lock.cTextDim; opacity: 0.6; font.family: lock.fontMono; font.pixelSize: lock.fs(8) }
            }
        }
    }

    // 4. Minimal Top-Right Clock & Battery
    Column {
        anchors.top: parent.top; anchors.right: parent.right
        anchors.topMargin: 28; anchors.rightMargin: 34
        spacing: 2
        opacity: lock.auth.leaving ? 0.0 : 0.92
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(260)) } }

        Text {
            anchors.right: parent.right
            text: aetherView.pad2(lock.now.getHours()) + ":" + aetherView.pad2(lock.now.getMinutes())
            color: lock.cText; font.family: lock.fontMono; font.pixelSize: lock.fs(32); font.weight: Font.Light; font.letterSpacing: 2
        }
        Text {
            anchors.right: parent.right
            text: Qt.formatDate(lock.now, "ddd, dd MMM").toUpperCase()
                  + (lock.hasBattery ? ("  ·  BAT " + lock.batteryPercent + "%") : "")
            color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(10); font.letterSpacing: 1.2
        }
    }

    // 5. Subtle Bottom Bar: Live Lyrics (if playing) or System Telemetry + Power
    RowLayout {
        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
        anchors.bottomMargin: 24; anchors.leftMargin: 34; anchors.rightMargin: 34
        opacity: lock.auth.leaving ? 0.0 : 0.85
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(260)) } }

        Text {
            text: lock.mediaActive
                  ? ("♪  " + lock.mediaArtist + " — " + lock.mediaTitle)
                  : ("UP " + lock.uptimeStr + (lock.kernelVer ? ("  ·  " + lock.kernelVer) : ""))
            color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(10)
            elide: Text.ElideRight; Layout.maximumWidth: parent.width * 0.34
        }

        Item { Layout.fillWidth: true }

        Text {
            visible: lock.mediaActive && lock.lyricCurr !== ""
            text: lock.lyricCurr
            color: lock.cText; font.family: lock.fontUi; font.pixelSize: lock.fs(13); font.weight: Font.Medium
            elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: parent.width * 0.42
        }

        Item { Layout.fillWidth: true }

        Row {
            spacing: 12
            Repeater {
                model: [
                    { id: "suspend", lbl: "SLEEP" },
                    { id: "reboot",  lbl: "REBOOT" },
                    { id: "poweroff", lbl: "POWEROFF" }
                ]
                delegate: Text {
                    required property var modelData
                    text: modelData.lbl
                    color: pMa.containsMouse ? aetherView.stateAccent : lock.cTextDim
                    font.family: lock.fontMono; font.pixelSize: lock.fs(9); font.bold: pMa.containsMouse
                    MouseArea {
                        id: pMa; anchors.fill: parent; anchors.margins: -4
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: lock.powerActionRequested(modelData.id)
                    }
                }
            }
        }
    }
}

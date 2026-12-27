// =========================================================================
// [UI] PIXEL OS EXCLUSIVE LOCK SCREEN — 8-bit CRT Terminal Lock
// 60-144 FPS: zero Canvas/FBO, Text.QtRendering, integer font.pixelSize,
// 0% idle CPU when animations off, full Dark/Light contrast adaptation.
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: pxRoot
    required property var lock
    anchors.fill: parent

    property bool cursorOn: true
    property int spinIdx: 0
    readonly property var spinChars: ["|", "/", "-", "\\"]

    readonly property bool animOk: !lock.perfMode && !lock.reduceMotion && lock.durMul > 0
    readonly property bool isError: lock.flash || lock.auth.fail
    readonly property bool isBusy: lock.auth.busy
    readonly property bool isSuccess: lock.auth.leaving
    readonly property int passLen: lock.auth.buffer ? lock.auth.buffer.length : 0

    readonly property color frameAccent: isError ? lock.cDanger : (isSuccess ? lock.cSuccess : lock.accent)
    readonly property color frameBorder: isError ? lock.cDanger : Qt.alpha(lock.cText, lock.isDark ? 0.28 : 0.34)
    readonly property color panelBg: Qt.alpha(lock.cSurface, lock.solid ? 1.0 : (lock.isDark ? 0.90 : 0.94))
    readonly property color headerFill: Qt.alpha(frameAccent, lock.isDark ? 0.18 : 0.14)
    readonly property color gridLineCol: Qt.alpha(lock.cText, lock.isDark ? 0.045 : 0.055)

    function pad2(n: int): string {
        return n < 10 ? ("0" + n) : String(n);
    }

    function passBlocks(n: int): string {
        if (n <= 0) return "";
        const vis = Math.min(n, 24);
        let out = "";
        for (let i = 0; i < vis; i++) out += "█";
        return n > 24 ? ("…" + out) : out;
    }

    function statusBanner(): string {
        if (isSuccess) return "ACCESS GRANTED // UNLOCKING";
        if (isBusy) return "VERIFYING PAM [" + spinChars[spinIdx] + "]";
        if (isError) return (lock.auth.errorMsg && lock.auth.errorMsg !== "") ? ("ERR: " + lock.auth.errorMsg.toUpperCase()) : "ACCESS DENIED // RETRY";
        if (passLen > 0) return "INPUT BUFFER: " + passLen + " CHAR" + (passLen === 1 ? "" : "S");
        return "ENTER PASSCODE TO UNLOCK";
    }

    Timer {
        interval: 520
        repeat: true
        running: pxRoot.animOk && !pxRoot.isSuccess && !pxRoot.isBusy
        onTriggered: pxRoot.cursorOn = !pxRoot.cursorOn
    }

    Timer {
        interval: 100
        repeat: true
        running: pxRoot.isBusy && !pxRoot.isSuccess
        onTriggered: pxRoot.spinIdx = (pxRoot.spinIdx + 1) % pxRoot.spinChars.length
    }

    // Subtle static pixel scanlines (pure Rectangles, zero Canvas)
    Repeater {
        model: pxRoot.lock.perfMode ? 0 : 18
        delegate: Rectangle {
            required property int index
            x: 0
            y: index * 60
            width: pxRoot.width
            height: 1
            color: pxRoot.gridLineCol
        }
    }

    // Main CRT Terminal Window
    Item {
        id: crtStage
        anchors.centerIn: parent
        width: 980
        height: 620
        opacity: pxRoot.isSuccess ? 0.0 : (pxRoot.animOk ? pxRoot.lock.uiAlpha : 1.0)
        scale: pxRoot.isSuccess ? 0.96 : 1.0

        transform: Translate { x: pxRoot.lock.glitchSplitX }

        Behavior on opacity {
            enabled: pxRoot.animOk
            NumberAnimation { duration: Math.max(1, pxRoot.lock.dur(220)); easing.type: pxRoot.lock.easeStd }
        }
        Behavior on scale {
            enabled: pxRoot.animOk
            NumberAnimation { duration: Math.max(1, pxRoot.lock.dur(240)); easing.type: Easing.OutCubic }
        }

        // Crisp 8-bit hard offset shadow
        Rectangle {
            x: 8
            y: 8
            width: parent.width
            height: parent.height
            color: Qt.alpha(pxRoot.frameAccent, pxRoot.lock.isDark ? 0.24 : 0.18)
        }

        // Main bordered terminal frame
        Rectangle {
            anchors.fill: parent
            color: pxRoot.panelBg
            border.width: 2
            border.color: pxRoot.frameAccent

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // 1. TOP PIXEL TITLE BAR
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    color: pxRoot.headerFill

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        spacing: 14

                        Rectangle {
                            Layout.preferredWidth: 12
                            Layout.preferredHeight: 12
                            color: pxRoot.frameAccent
                        }

                        Text {
                            text: "PIXEL OS // TTY-LOCK"
                            textFormat: Text.PlainText
                            color: pxRoot.frameAccent
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(15)
                            font.bold: true
                        }

                        Text {
                            text: pxRoot.lock.userName + "@" + pxRoot.lock.hostName
                            textFormat: Text.PlainText
                            color: pxRoot.lock.cText
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(13)
                        }

                        Item { Layout.fillWidth: true }

                        // CAPS LOCK badge
                        Rectangle {
                            visible: pxRoot.lock.capsLockOn
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: capsTxt.implicitWidth + 14
                            color: pxRoot.lock.cWarning
                            Text {
                                id: capsTxt
                                anchors.centerIn: parent
                                text: "CAPS LOCK"
                                textFormat: Text.PlainText
                                color: "#0b0d0c"
                                font.family: pxRoot.lock.fontMono
                                font.pixelSize: pxRoot.lock.fs(11)
                                font.bold: true
                            }
                        }

                        // Keyboard layout badge
                        Rectangle {
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: layTxt.implicitWidth + 14
                            color: "transparent"
                            border.width: 1
                            border.color: pxRoot.frameBorder
                            Text {
                                id: layTxt
                                anchors.centerIn: parent
                                text: "KB:" + pxRoot.lock.layout
                                textFormat: Text.PlainText
                                color: pxRoot.lock.cText
                                font.family: pxRoot.lock.fontMono
                                font.pixelSize: pxRoot.lock.fs(11)
                                font.bold: true
                            }
                        }

                        // Battery / Power badge
                        Text {
                            text: pxRoot.lock.hasBattery ? ("BAT " + pxRoot.lock.batteryPercent + "%") : "PWR AC"
                            textFormat: Text.PlainText
                            color: (pxRoot.lock.hasBattery && pxRoot.lock.batteryPercent <= 20) ? pxRoot.lock.cDanger : pxRoot.lock.cTextDim
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(12)
                            font.bold: true
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 2
                        color: pxRoot.frameAccent
                    }
                }

                // 2. CENTER CLOCK + PASSCODE BODY
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 34
                    spacing: 22

                    Item { Layout.fillHeight: true }

                    // Retro Pixel Clock
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6

                        Text {
                            text: pxRoot.pad2(pxRoot.lock.now.getHours())
                            textFormat: Text.PlainText
                            color: pxRoot.lock.cText
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: 116
                            font.bold: true
                        }
                        Text {
                            text: ":"
                            textFormat: Text.PlainText
                            color: pxRoot.frameAccent
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: 116
                            font.bold: true
                            opacity: (pxRoot.lock.colonBlink || !pxRoot.animOk) ? 1.0 : 0.25
                        }
                        Text {
                            text: pxRoot.pad2(pxRoot.lock.now.getMinutes())
                            textFormat: Text.PlainText
                            color: pxRoot.lock.cText
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: 116
                            font.bold: true
                        }
                    }

                    // Date & Uptime line
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 18

                        Text {
                            text: Qt.formatDate(pxRoot.lock.now, "ddd yyyy-MM-dd").toUpperCase()
                            textFormat: Text.PlainText
                            color: pxRoot.lock.cTextDim
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(16)
                            font.bold: true
                        }
                        Text {
                            text: "::"
                            textFormat: Text.PlainText
                            color: pxRoot.frameAccent
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(16)
                        }
                        Text {
                            text: "SEC " + pxRoot.pad2(pxRoot.lock.now.getSeconds())
                            textFormat: Text.PlainText
                            color: pxRoot.frameAccent
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(16)
                            font.bold: true
                        }
                        Text {
                            text: "::"
                            textFormat: Text.PlainText
                            color: pxRoot.frameBorder
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(16)
                        }
                        Text {
                            text: "UP " + pxRoot.lock.uptimeStr
                            textFormat: Text.PlainText
                            color: pxRoot.lock.cTextDim
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(16)
                        }
                    }

                    // Passcode Terminal Box
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 680
                        Layout.preferredHeight: 68
                        color: pxRoot.lock.cBg
                        border.width: 2
                        border.color: pxRoot.frameAccent

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            spacing: 12

                            Text {
                                text: ">"
                                textFormat: Text.PlainText
                                color: pxRoot.frameAccent
                                font.family: pxRoot.lock.fontMono
                                font.pixelSize: pxRoot.lock.fs(22)
                                font.bold: true
                            }

                            Text {
                                Layout.fillWidth: true
                                text: {
                                    if (pxRoot.isBusy) return "AUTHENTICATING " + pxRoot.spinChars[pxRoot.spinIdx];
                                    const blocks = pxRoot.passBlocks(pxRoot.passLen);
                                    const cur = (pxRoot.cursorOn || !pxRoot.animOk) ? "_" : " ";
                                    return blocks + cur;
                                }
                                textFormat: Text.PlainText
                                color: pxRoot.isError ? pxRoot.lock.cDanger : pxRoot.lock.cText
                                font.family: pxRoot.lock.fontMono
                                font.pixelSize: pxRoot.lock.fs(22)
                                font.bold: true
                                elide: Text.ElideLeft
                            }

                            Text {
                                text: "[" + pxRoot.pad2(pxRoot.passLen) + "]"
                                textFormat: Text.PlainText
                                color: pxRoot.lock.cTextDim
                                font.family: pxRoot.lock.fontMono
                                font.pixelSize: pxRoot.lock.fs(13)
                                font.bold: true
                            }
                        }
                    }

                    // Status Banner
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: pxRoot.statusBanner()
                        textFormat: Text.PlainText
                        color: pxRoot.isError ? pxRoot.lock.cDanger : (pxRoot.isSuccess ? pxRoot.lock.cSuccess : pxRoot.frameAccent)
                        font.family: pxRoot.lock.fontMono
                        font.pixelSize: pxRoot.lock.fs(13)
                        font.bold: true
                    }

                    // Optional compact Now Playing strip
                    Rectangle {
                        visible: pxRoot.lock.mediaActive && pxRoot.lock.mediaTitle !== ""
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 680
                        Layout.preferredHeight: 36
                        color: Qt.alpha(pxRoot.lock.cBg, 0.72)
                        border.width: 1
                        border.color: pxRoot.frameBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 10

                            Text {
                                text: pxRoot.lock.mediaPlaying ? "▶" : "❚❚"
                                textFormat: Text.PlainText
                                color: pxRoot.frameAccent
                                font.family: pxRoot.lock.fontMono
                                font.pixelSize: pxRoot.lock.fs(12)
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (pxRoot.lock.mediaArtist !== "" ? (pxRoot.lock.mediaArtist + " — ") : "") + pxRoot.lock.mediaTitle
                                textFormat: Text.PlainText
                                color: pxRoot.lock.cText
                                font.family: pxRoot.lock.fontMono
                                font.pixelSize: pxRoot.lock.fs(12)
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // 3. BOTTOM STATUS / POWER BAR
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    color: Qt.alpha(pxRoot.lock.cBg, 0.85)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 1
                        color: pxRoot.frameBorder
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        spacing: 14

                        Text {
                            text: pxRoot.lock.pm >= 0 ? "POWER: ←/→ SELECT · ENTER RUN · ESC CANCEL" : "ENTER: UNLOCK  ·  ESC: CLEAR  ·  ↑: POWER"
                            textFormat: Text.PlainText
                            color: pxRoot.lock.cTextDim
                            font.family: pxRoot.lock.fontMono
                            font.pixelSize: pxRoot.lock.fs(11)
                        }

                        Item { Layout.fillWidth: true }

                        Row {
                            spacing: 8
                            Repeater {
                                model: pxRoot.lock.powerActions
                                delegate: Rectangle {
                                    id: pwBtn
                                    required property var modelData
                                    required property int index
                                    readonly property bool sel: pxRoot.lock.pm === index
                                    height: 26
                                    width: pwTxt.implicitWidth + 16
                                    color: sel ? pxRoot.frameAccent : "transparent"
                                    border.width: 1
                                    border.color: sel ? pxRoot.frameAccent : pxRoot.frameBorder

                                    Text {
                                        id: pwTxt
                                        anchors.centerIn: parent
                                        text: pwBtn.modelData.t
                                        textFormat: Text.PlainText
                                        color: pwBtn.sel ? pxRoot.lock.onAccent : pxRoot.lock.cTextDim
                                        font.family: pxRoot.lock.fontMono
                                        font.pixelSize: pxRoot.lock.fs(11)
                                        font.bold: pwBtn.sel
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pxRoot.lock.powerActionRequested(pwBtn.modelData.act)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

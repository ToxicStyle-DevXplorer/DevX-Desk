import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../theme"
import "../services"

WlSessionLock {
    id: sessionLock

    locked: SystemState.locked === true

    onLockedChanged: {
        if (locked) {
            lockState.reset();
        }
    }

    PamContext {
        id: pam
        configDirectory: "/etc/pam.d"
        config: "system-auth"

        onPamMessage: {
            if (responseRequired) {
                respond(lockState.passwordBuffer);
            }
        }

        onCompleted: (result) => {
            lockState.authenticating = false;
            if (result === PamResult.Success) {
                lockState.passwordBuffer = "";
                lockState.errorText = "";
                SystemState.locked = false;
            } else {
                lockState.passwordBuffer = "";
                lockState.errorText = "ACCESS DENIED";
                lockState.authFailed();
            }
        }

        onError: (err) => {
            lockState.authenticating = false;
            lockState.passwordBuffer = "";
            lockState.errorText = "PAM ERROR";
            lockState.authFailed();
            console.error("[LockScreen] PAM error:", PamError.toString(err));
        }
    }

    QtObject {
        id: lockState
        property string passwordBuffer: ""
        property string errorText: ""
        property bool authenticating: false
        property date now: new Date()

        signal authFailed()

        function reset() {
            passwordBuffer = "";
            errorText = "";
            authenticating = false;
            now = new Date();
        }

        function submitPassword() {
            if (authenticating || passwordBuffer.length === 0) return;
            authenticating = true;
            errorText = "";
            if (!pam.start()) {
                authenticating = false;
                passwordBuffer = "";
                errorText = "PAM ERROR";
                authFailed();
            }
        }
    }

    Timer {
        interval: 1000
        running: sessionLock.locked
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            lockState.now = new Date();
            SystemState.tickPlayerPosition();
        }
    }

    WlSessionLockSurface {
        id: lockSurface
        color: Theme.bgBase

        Rectangle {
            anchors.fill: parent
            color: Theme.bgBase

            // Фоновые обои
            Image {
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                opacity: status === Image.Ready ? 0.38 : 0.0
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }

            // Затемнение и виньетка
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#D906080C" }
                    GradientStop { position: 0.5; color: "#8C06080C" }
                    GradientStop { position: 1.0; color: "#E606080C" }
                }
            }

            // Dot-Matrix сетка (стиль Nothing OS)
            Canvas {
                id: dotMatrix
                anchors.fill: parent
                opacity: 0.14
                layer.enabled: true
                property color dotColor: Theme.textPrimary
                onDotColorChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = dotColor;
                    var step = 22;
                    for (var y = 0; y < height; y += step) {
                        for (var x = 0; x < width; x += step) {
                            ctx.fillRect(x, y, 1.2, 1.2);
                        }
                    }
                }
            }

            // Клик по любому месту возвращает фокус полю ввода
            MouseArea {
                anchors.fill: parent
                onClicked: passInput.forceActiveFocus()
            }

            // Верхний островок: Статус + Погода + Раскладка + Уведомления + Батарея
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 18
                anchors.horizontalCenter: parent.horizontalCenter
                height: 30
                width: topRow.implicitWidth + 26
                radius: 15
                color: Qt.rgba(0.04, 0.05, 0.08, 0.88)
                border.width: 1
                border.color: Theme.borderActive

                Row {
                    id: topRow
                    anchors.centerIn: parent
                    spacing: 10

                    Rectangle {
                        width: 6; height: 6; radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: lockState.errorText !== "" ? "#F43F5E" : Theme.accentPrimary
                    }

                    Text {
                        text: "LOCKED"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text { text: "•"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textSecondary }

                    Text {
                        text: SystemState.weatherTemp
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }

                    Text { text: "•"; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.textSecondary }

                    Text {
                        text: SystemState.layout || "EN"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    Text {
                        visible: typeof NotifService !== "undefined" && NotifService.unreadCount > 0
                        text: "•  󰂚 " + (typeof NotifService !== "undefined" ? NotifService.unreadCount : 0)
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    Text {
                        visible: SystemState.hasBattery
                        text: "•  " + SystemState.batteryPercent + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: SystemState.batteryPercent <= 20 ? "#F43F5E" : Theme.textPrimary
                    }
                }
            }

            // Центральная HUD-карточка авторизации
            Rectangle {
                id: centerCard
                anchors.centerIn: parent
                anchors.verticalCenterOffset: (SystemState.playerCount > 0 && SystemState.activeTrackTitle !== "No Player") ? -22 : 0
                width: 360
                height: 280
                radius: 24
                color: Qt.rgba(0.05, 0.06, 0.09, 0.82)
                border.width: 1
                border.color: lockState.errorText !== "" ? "#F43F5E" : Qt.rgba(1, 1, 1, 0.12)

                // Верхний акцентный штрих
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 84
                    height: 3
                    radius: 1.5
                    color: lockState.errorText !== "" ? "#F43F5E" : Theme.accentPrimary
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 8

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "DEVX-DESK // " + (Quickshell.env("USER") || "NONAME").toUpperCase()
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.4
                        color: Theme.accentPrimary
                    }

                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6

                        Text {
                            id: clockHM
                            text: Qt.formatTime(lockState.now, "HH:mm")
                            font.family: Theme.fontMono
                            font.pixelSize: 66
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Text {
                            anchors.baseline: clockHM.baseline
                            text: Qt.formatTime(lockState.now, "ss")
                            font.family: Theme.fontMono
                            font.pixelSize: 20
                            font.bold: true
                            color: Theme.accentPrimary
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDate(lockState.now, "dddd • dd MMM yyyy").toUpperCase()
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }

                    // Предупреждение CapsLock
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        visible: SystemState.capsLockOn
                        text: "⚠ CAPS LOCK ON"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: "#FACC15"
                    }

                    Item { Layout.fillHeight: true }

                    // Пустое поле ввода пароля
                    Rectangle {
                        id: passBox
                        Layout.alignment: Qt.AlignHCenter
                        width: 280
                        height: 44
                        radius: 14
                        color: Qt.rgba(0.02, 0.03, 0.05, 0.92)
                        border.width: 1.5
                        border.color: lockState.errorText !== ""
                                      ? "#F43F5E"
                                      : (lockState.authenticating
                                         ? "#38BDF8"
                                         : (lockState.passwordBuffer.length > 0 ? Theme.accentPrimary : Theme.borderDefault))

                        transform: Translate { id: shakeOffset; x: 0 }

                        SequentialAnimation {
                            id: shakeAnim
                            NumberAnimation { target: shakeOffset; property: "x"; to: -10; duration: 40 }
                            NumberAnimation { target: shakeOffset; property: "x"; to: 10; duration: 40 }
                            NumberAnimation { target: shakeOffset; property: "x"; to: -6; duration: 40 }
                            NumberAnimation { target: shakeOffset; property: "x"; to: 0; duration: 40 }
                        }

                        // Нативный TextInput для надёжного перехвата клавиатуры и раскладок в Wayland
                        TextInput {
                            id: passInput
                            anchors.fill: parent
                            focus: true
                            enabled: !lockState.authenticating
                            echoMode: TextInput.Password
                            color: "transparent"
                            cursorVisible: false
                            selectionColor: "transparent"
                            selectedTextColor: "transparent"
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

                            onTextEdited: {
                                if (lockState.authenticating) return;
                                lockState.passwordBuffer = text;
                                lockState.errorText = "";
                            }

                            onAccepted: lockState.submitPassword()

                            Keys.onReturnPressed: (event) => {
                                event.accepted = true;
                                lockState.submitPassword();
                            }

                            Keys.onEnterPressed: (event) => {
                                event.accepted = true;
                                lockState.submitPassword();
                            }

                            Keys.onEscapePressed: (event) => {
                                lockState.passwordBuffer = "";
                                lockState.errorText = "";
                                event.accepted = true;
                            }

                            Component.onCompleted: forceActiveFocus()
                        }

                        Timer {
                            interval: 50
                            running: sessionLock.locked && !passInput.activeFocus
                            repeat: true
                            onTriggered: passInput.forceActiveFocus()
                        }

                        Connections {
                            target: lockState
                            function onPasswordBufferChanged() {
                                if (passInput.text !== lockState.passwordBuffer) {
                                    passInput.text = lockState.passwordBuffer;
                                }
                            }
                            function onAuthFailed() {
                                shakeAnim.restart();
                                passInput.forceActiveFocus();
                            }
                        }

                        // Точки пароля (видны только при вводе)
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            visible: lockState.passwordBuffer.length > 0 && !lockState.authenticating

                            Repeater {
                                model: Math.min(22, lockState.passwordBuffer.length)
                                delegate: Rectangle {
                                    width: 8; height: 8; radius: 4
                                    color: Theme.accentPrimary
                                }
                            }
                        }

                        // Статус проверки / ошибки
                        Text {
                            anchors.centerIn: parent
                            visible: lockState.authenticating || lockState.errorText !== ""
                            text: lockState.authenticating ? "VERIFYING..." : lockState.errorText
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: lockState.errorText !== "" ? "#F43F5E" : "#38BDF8"
                        }
                    }
                }
            }

            // Нижний мини-плеер (MPRIS)
            Rectangle {
                visible: SystemState.playerCount > 0 && SystemState.activeTrackTitle !== "No Player"
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 22
                anchors.horizontalCenter: parent.horizontalCenter
                width: 360
                height: 58
                radius: 16
                color: Qt.rgba(0.05, 0.06, 0.09, 0.88)
                border.width: 1
                border.color: Theme.borderDefault

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: SystemState.activeTrackTitle
                                elide: Text.ElideRight
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: SystemState.activeTrackArtist
                                elide: Text.ElideRight
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textSecondary
                            }
                        }

                        Row {
                            spacing: 4
                            Rectangle {
                                width: 24; height: 24; radius: 7
                                color: "transparent"
                                Text { anchors.centerIn: parent; text: "󰒮"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textPrimary }
                                MouseArea { anchors.fill: parent; onClicked: SystemState.prevTrack() }
                            }
                            Rectangle {
                                width: 24; height: 24; radius: 7
                                color: Qt.rgba(1, 1, 1, 0.08)
                                Text { anchors.centerIn: parent; text: SystemState.activeTrackPlaying ? "󰏤" : "󰐊"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.accentPrimary }
                                MouseArea { anchors.fill: parent; onClicked: SystemState.togglePlayPause() }
                            }
                            Rectangle {
                                width: 24; height: 24; radius: 7
                                color: "transparent"
                                Text { anchors.centerIn: parent; text: "󰒭"; font.family: Theme.fontMono; font.pixelSize: 11; color: Theme.textPrimary }
                                MouseArea { anchors.fill: parent; onClicked: SystemState.nextTrack() }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 2
                        radius: 1
                        color: Qt.rgba(1, 1, 1, 0.08)
                        Rectangle {
                            width: parent.width * SystemState.activeTrackRatio
                            height: parent.height
                            radius: 1
                            color: Theme.accentPrimary
                        }
                    }
                }
            }

            // Кнопки сна и перезагрузки в правом нижнем углу
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 22
                spacing: 8

                Rectangle {
                    width: 34; height: 34; radius: 10
                    color: Qt.rgba(0.05, 0.06, 0.09, 0.85)
                    border.width: 1
                    border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "󰤄"; font.family: Theme.fontMono; font.pixelSize: 13; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["systemctl", "suspend"]) }
                }

                Rectangle {
                    width: 34; height: 34; radius: 10
                    color: Qt.rgba(0.05, 0.06, 0.09, 0.85)
                    border.width: 1
                    border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "󰜉"; font.family: Theme.fontMono; font.pixelSize: 13; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["systemctl", "reboot"]) }
                }
            }
        }
    }
}

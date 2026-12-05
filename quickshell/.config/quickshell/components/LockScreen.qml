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

    // Блокировка активируется через SystemState.locked = true или IPC
    locked: SystemState.locked === true

    IpcHandler {
        target: "lock"
        function lock() { SystemState.locked = true; }
    }

    // Системная PAM-аутентификация (проверяет пароль пользователя Linux)
    PamContext {
        id: pam
        config: "login"

        onPamMessage: {
            if (responseRequired) {
                respond(lockSurfaceState.passwordBuffer);
            }
        }

        onCompleted: (result) => {
            lockSurfaceState.authenticating = false;
            if (result === PamResult.Success) {
                lockSurfaceState.passwordBuffer = "";
                lockSurfaceState.errorText = "";
                SystemState.locked = false;
            } else {
                lockSurfaceState.passwordBuffer = "";
                lockSurfaceState.errorText = "ACCESS DENIED";
                shakeAnim.restart();
            }
        }
    }

    QtObject {
        id: lockSurfaceState
        property string passwordBuffer: ""
        property string errorText: ""
        property bool authenticating: false
        property date now: new Date()

        function submitPassword() {
            if (authenticating || passwordBuffer.length === 0) return;
            authenticating = true;
            errorText = "";
            pam.start();
        }
    }

    Timer {
        interval: 1000
        running: sessionLock.locked
        repeat: true
        triggeredOnStart: true
        onTriggered: lockSurfaceState.now = new Date()
    }

    // Поверхность блокировки для каждого подключённого монитора
    WlSessionLockSurface {
        id: lockSurface

        Rectangle {
            anchors.fill: parent
            color: Theme.bgBase

            // Текущие обои из кэша devx-wall
            Image {
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                opacity: 0.42
            }

            // Затемняющая виньетка
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#B806080C" }
                    GradientStop { position: 0.5; color: "#7806080C" }
                    GradientStop { position: 1.0; color: "#CC06080C" }
                }
            }

            // Обработка ввода пароля с клавиатуры
            FocusScope {
                id: keyHandler
                anchors.fill: parent
                focus: true
                Component.onCompleted: forceActiveFocus()

                Keys.onPressed: (event) => {
                    if (lockSurfaceState.authenticating) return;

                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        lockSurfaceState.submitPassword();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Backspace) {
                        if (lockSurfaceState.passwordBuffer.length > 0) {
                            lockSurfaceState.passwordBuffer = lockSurfaceState.passwordBuffer.slice(0, -1);
                            lockSurfaceState.errorText = "";
                        }
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        lockSurfaceState.passwordBuffer = "";
                        lockSurfaceState.errorText = "";
                        event.accepted = true;
                    } else if (event.text && event.text.length > 0 && !(event.modifiers & Qt.ControlModifier)) {
                        lockSurfaceState.passwordBuffer += event.text;
                        lockSurfaceState.errorText = "";
                        event.accepted = true;
                    }
                }
            }

            // Верхний островок статуса в стиле MainIsland
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 18
                anchors.horizontalCenter: parent.horizontalCenter
                height: 30
                width: topPillRow.implicitWidth + 24
                radius: 15
                color: Theme.bgBase
                border.width: 1
                border.color: Theme.borderActive

                Row {
                    id: topPillRow
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        text: "󰌾 SESSION LOCKED"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    Text {
                        text: "•"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }

                    Text {
                        text: (SystemState.batteryPercent || 100) + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textPrimary
                    }
                }
            }

            // Центральный блок: Часы + Капсула ввода пароля
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 18

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(lockSurfaceState.now, "HH:mm")
                    font.family: Theme.fontMono
                    font.pixelSize: 84
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: ("DEVX-DESK // " + Qt.formatDate(lockSurfaceState.now, "ddd, dd MMM")).toUpperCase()
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.accentPrimary
                }

                // Поле ввода пароля (точки в стиле Nothing OS)
                Rectangle {
                    id: passBox
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 10
                    width: 290
                    height: 44
                    radius: 14
                    color: Theme.bgCard
                    border.width: 1.5
                    border.color: lockSurfaceState.errorText !== ""
                                  ? "#F43F5E"
                                  : (lockSurfaceState.passwordBuffer.length > 0 ? Theme.accentPrimary : Theme.borderDefault)

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: passBox; property: "x"; to: passBox.x - 10; duration: 45 }
                        NumberAnimation { target: passBox; property: "x"; to: passBox.x + 10; duration: 45 }
                        NumberAnimation { target: passBox; property: "x"; to: passBox.x - 6; duration: 45 }
                        NumberAnimation { target: passBox; property: "x"; to: passBox.x; duration: 45 }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        visible: lockSurfaceState.passwordBuffer.length > 0 && !lockSurfaceState.authenticating

                        Repeater {
                            model: Math.min(20, lockSurfaceState.passwordBuffer.length)
                            delegate: Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.accentPrimary
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: lockSurfaceState.passwordBuffer.length === 0 || lockSurfaceState.authenticating
                        text: lockSurfaceState.authenticating
                              ? "VERIFYING..."
                              : (lockSurfaceState.errorText !== "" ? lockSurfaceState.errorText : "ENTER PASSWORD")
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: lockSurfaceState.errorText !== "" ? "#F43F5E" : Theme.textSecondary
                    }
                }
            }
        }
    }
}
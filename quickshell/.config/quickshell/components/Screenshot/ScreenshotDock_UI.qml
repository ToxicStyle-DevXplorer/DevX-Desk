// =========================================================================
// [UI] DEVX SCREENSHOT — FLOATING BOTTOM ACTION & MODE DOCK
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

    Rectangle {
    required property var host
    property alias noSelFlash: noSelFlash
        id: bottomDock
        visible: !host.actionRunning
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: host.dockPosition === "bottom" ? parent.bottom : undefined
        anchors.top: host.dockPosition === "top" ? parent.top : undefined
        anchors.bottomMargin: host.dockPosition === "bottom" ? 26 : 0
        anchors.topMargin: host.dockPosition === "top" ? 22 : 0
        height: 54
        width: dockRow.implicitWidth + 22
        radius: host.cardRadius
        color: host.bgCard
        border.width: 1
        border.color: host.borderCard

        property real shakeOffset: 0
        transform: Translate { x: bottomDock.shakeOffset }

        SequentialAnimation {
            id: noSelFlash
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -8; duration: 45 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 8; duration: 55 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -5; duration: 45 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 0; duration: 40 }
        }

        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: modesSegRow.implicitWidth + 8
                radius: host.pillRadius
                color: host.bgSubtle
                border.width: 1
                border.color: host.borderCard

                Row {
                    id: modesSegRow
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "region", label: "Region", key: "1" },
                            { id: "window", label: "Window", key: "2" },
                            { id: "screen", label: "Screen", key: "3" },
                            { id: "color",  label: "Color",  key: "4" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: host.mode === modelData.id
                            height: 30
                            width: modeItemRow.implicitWidth + 18
                            radius: Math.max(8, host.pillRadius - 3)
                            color: active ? host.accent : (modeMa.containsMouse ? host.accentSoft : "transparent")
                            Behavior on color { ColorAnimation { duration: host.dur(130) } }

                            Row {
                                id: modeItemRow
                                anchors.centerIn: parent
                                spacing: 6

                                Canvas {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14
                                    property color iconCol: active ? host.onAccentColor : host.fgMuted
                                    onIconColChanged: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, 14, 14);
                                        ctx.strokeStyle = iconCol;
                                        ctx.fillStyle = iconCol;
                                        ctx.lineWidth = 1.5;

                                        if (modelData.id === "region") {
                                            ctx.setLineDash([2.5, 2]);
                                            ctx.strokeRect(2, 2, 10, 10);
                                        } else if (modelData.id === "window") {
                                            ctx.strokeRect(1.5, 2.5, 11, 9);
                                            ctx.fillRect(1.5, 2.5, 11, 2.5);
                                        } else if (modelData.id === "screen") {
                                            ctx.strokeRect(1.5, 2, 11, 8);
                                            ctx.beginPath();
                                            ctx.moveTo(4.5, 12);
                                            ctx.lineTo(9.5, 12);
                                            ctx.moveTo(7, 10);
                                            ctx.lineTo(7, 12);
                                            ctx.stroke();
                                        } else if (modelData.id === "color") {
                                            ctx.beginPath();
                                            ctx.arc(7, 7, 4.5, 0, Math.PI * 2);
                                            ctx.stroke();
                                            ctx.beginPath();
                                            ctx.arc(7, 7, 1.6, 0, Math.PI * 2);
                                            ctx.fill();
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    font { family: host.fontSansName; pixelSize: 12; bold: active }
                                    color: active ? host.onAccentColor : host.fg
                                }

                                Text {
                                    visible: host.showShortcutHints && !active
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.key
                                    font { family: Theme.fontMono; pixelSize: 9 }
                                    color: host.fgMuted
                                    opacity: 0.75
                                }
                            }

                            MouseArea {
                                id: modeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: host.switchMode(modelData.id)
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: Math.max(116, statusRow.implicitWidth + 22)
                radius: host.pillRadius
                color: host.bgSubtle
                border.width: 1
                border.color: host.borderCard

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        visible: host.mode === "color"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 13
                        height: 13
                        radius: 4
                        color: host.pickedColor
                        border.width: 1
                        border.color: host.borderCard
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font { family: Theme.fontMono; pixelSize: 12; bold: host.hasSelection || host.mode === "color" }
                        color: (host.hasSelection || host.mode === "color") ? host.fg : host.fgMuted
                        text: {
                            if (host.mode === "color") return host.pickedHex;
                            if (!host.hasSelection) return "Select area";
                            let r = host.scaleRectToImage(host.selX, host.selY, host.selW, host.selH);
                            if (host.mode === "window" && host.activeWinName !== "") {
                                return host.activeWinName + " · " + r.w + "×" + r.h;
                            }
                            return r.w + " × " + r.h;
                        }
                    }
                }
            }

            Rectangle {
                id: captureBtn
                readonly property bool ready: host.hasSelection || host.mode === "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: capRow.implicitWidth + 26
                radius: 19
                color: ready
                       ? (capMa.containsMouse ? Qt.lighter(host.accent, 1.12) : host.accent)
                       : host.bgSubtle
                border.width: ready ? 0 : 1
                border.color: host.borderCard
                Behavior on color { ColorAnimation { duration: host.dur(130) } }

                Row {
                    id: capRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✓"
                        font { family: Theme.fontMono; pixelSize: 13; bold: true }
                        color: captureBtn.ready ? host.onAccentColor : host.fgMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: host.mode === "color" ? "Copy HEX" : "Capture"
                        font { family: host.fontSansName; pixelSize: 12; bold: true }
                        color: captureBtn.ready ? host.onAccentColor : host.fgMuted
                    }
                }

                MouseArea {
                    id: capMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: captureBtn.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: host.executeAction("capture")
                }
            }

            Rectangle {
                visible: host.mode !== "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: editRow.implicitWidth + 22
                radius: 19
                color: editMa.containsMouse ? host.accentSoftHover : host.accentSoft
                opacity: host.hasSelection ? 1.0 : 0.45

                Row {
                    id: editRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✎"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: host.isLight ? host.fg : host.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Edit"
                        font { family: host.fontSansName; pixelSize: 12; bold: true }
                        color: host.fg
                    }
                }

                MouseArea {
                    id: editMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: host.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: host.executeAction("edit")
                }
            }

            Rectangle {
                visible: host.mode !== "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: ocrRow.implicitWidth + 22
                radius: 19
                color: ocrMa.containsMouse ? host.accentSoftHover : host.accentSoft
                opacity: host.hasSelection ? 1.0 : 0.45

                Row {
                    id: ocrRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⎘"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: host.isLight ? host.fg : host.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Text"
                        font { family: host.fontSansName; pixelSize: 12; bold: true }
                        color: host.fg
                    }
                }

                MouseArea {
                    id: ocrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: host.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: host.executeAction("ocr")
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 36
                width: 36
                radius: 18
                color: closeMa.containsMouse ? Qt.rgba(0.95, 0.25, 0.35, 0.22) : host.bgSubtle
                border.width: 1
                border.color: closeMa.containsMouse ? "#F43F5E" : host.borderCard

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    font { family: host.fontSansName; pixelSize: 16; bold: true }
                    color: closeMa.containsMouse ? "#F43F5E" : host.fg
                }

                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: host.executeAction("cleanup")
                }
            }
        }
    }


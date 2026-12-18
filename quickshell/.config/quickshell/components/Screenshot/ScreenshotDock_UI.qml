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
    readonly property var root: host
    property alias noSelFlash: noSelFlash
        id: bottomDock
        visible: !root.actionRunning
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: root.dockPosition === "bottom" ? parent.bottom : undefined
        anchors.top: root.dockPosition === "top" ? parent.top : undefined
        anchors.bottomMargin: root.dockPosition === "bottom" ? 26 : 0
        anchors.topMargin: root.dockPosition === "top" ? 22 : 0
        height: 54
        width: dockRow.implicitWidth + 22
        radius: root.cardRadius
        color: root.bgCard
        border.width: 1
        border.color: root.borderCard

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
                radius: root.pillRadius
                color: root.bgSubtle
                border.width: 1
                border.color: root.borderCard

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
                            readonly property bool active: root.mode === modelData.id
                            height: 30
                            width: modeItemRow.implicitWidth + 18
                            radius: Math.max(8, root.pillRadius - 3)
                            color: active ? root.accent : (modeMa.containsMouse ? root.accentSoft : "transparent")
                            Behavior on color { ColorAnimation { duration: root.dur(130) } }

                            Row {
                                id: modeItemRow
                                anchors.centerIn: parent
                                spacing: 6

                                Canvas {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14
                                    property color iconCol: active ? root.onAccentColor : root.fgMuted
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
                                    font { family: root.fontSansName; pixelSize: 12; bold: active }
                                    color: active ? root.onAccentColor : root.fg
                                }

                                Text {
                                    visible: root.showShortcutHints && !active
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.key
                                    font { family: Theme.fontMono; pixelSize: 9 }
                                    color: root.fgMuted
                                    opacity: 0.75
                                }
                            }

                            MouseArea {
                                id: modeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchMode(modelData.id)
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: Math.max(116, statusRow.implicitWidth + 22)
                radius: root.pillRadius
                color: root.bgSubtle
                border.width: 1
                border.color: root.borderCard

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        visible: root.mode === "color"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 13
                        height: 13
                        radius: 4
                        color: root.pickedColor
                        border.width: 1
                        border.color: root.borderCard
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font { family: Theme.fontMono; pixelSize: 12; bold: root.hasSelection || root.mode === "color" }
                        color: (root.hasSelection || root.mode === "color") ? root.fg : root.fgMuted
                        text: {
                            if (root.mode === "color") return root.pickedHex;
                            if (!root.hasSelection) return "Select area";
                            let r = root.scaleRectToImage(root.selX, root.selY, root.selW, root.selH);
                            if (root.mode === "window" && root.activeWinName !== "") {
                                return root.activeWinName + " · " + r.w + "×" + r.h;
                            }
                            return r.w + " × " + r.h;
                        }
                    }
                }
            }

            Rectangle {
                id: captureBtn
                readonly property bool ready: root.hasSelection || root.mode === "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: capRow.implicitWidth + 26
                radius: 19
                color: ready
                       ? (capMa.containsMouse ? Qt.lighter(root.accent, 1.12) : root.accent)
                       : root.bgSubtle
                border.width: ready ? 0 : 1
                border.color: root.borderCard
                Behavior on color { ColorAnimation { duration: root.dur(130) } }

                Row {
                    id: capRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✓"
                        font { family: Theme.fontMono; pixelSize: 13; bold: true }
                        color: captureBtn.ready ? root.onAccentColor : root.fgMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.mode === "color" ? "Copy HEX" : "Capture"
                        font { family: root.fontSansName; pixelSize: 12; bold: true }
                        color: captureBtn.ready ? root.onAccentColor : root.fgMuted
                    }
                }

                MouseArea {
                    id: capMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: captureBtn.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("capture")
                }
            }

            Rectangle {
                visible: root.mode !== "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: editRow.implicitWidth + 22
                radius: 19
                color: editMa.containsMouse ? root.accentSoftHover : root.accentSoft
                opacity: root.hasSelection ? 1.0 : 0.45

                Row {
                    id: editRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✎"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.isLight ? root.fg : root.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Edit"
                        font { family: root.fontSansName; pixelSize: 12; bold: true }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: editMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("edit")
                }
            }

            Rectangle {
                visible: root.mode !== "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: ocrRow.implicitWidth + 22
                radius: 19
                color: ocrMa.containsMouse ? root.accentSoftHover : root.accentSoft
                opacity: root.hasSelection ? 1.0 : 0.45

                Row {
                    id: ocrRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⎘"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.isLight ? root.fg : root.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Text"
                        font { family: root.fontSansName; pixelSize: 12; bold: true }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: ocrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("ocr")
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 36
                width: 36
                radius: 18
                color: closeMa.containsMouse ? Qt.rgba(0.95, 0.25, 0.35, 0.22) : root.bgSubtle
                border.width: 1
                border.color: closeMa.containsMouse ? "#F43F5E" : root.borderCard

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    font { family: root.fontSansName; pixelSize: 16; bold: true }
                    color: closeMa.containsMouse ? "#F43F5E" : root.fg
                }

                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.executeAction("cleanup")
                }
            }
        }
    }


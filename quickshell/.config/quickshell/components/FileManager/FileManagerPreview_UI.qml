// =========================================================================
// [UI] DEVX FILE MANAGER — RIGHT FLOATING MANGA PREVIEW FRAME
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
    id: floatingPreviewFrame
    required property var host
                            anchors.fill: parent
                            radius: host.r(18)
                            color: host.glass(host.cSurface, 0.72)
                            border.width: 2
                            border.color: host.cMangaBorder
                            clip: true

                            x: host.fxHeavy ? host.previewFlyX : 0
                            scale: host.fxHeavy ? host.previewFlyScale : 1.0
                            rotation: host.fxHeavy ? host.previewTilt : 0
                            opacity: host.selectedItem !== null ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: host.dur(170) } }

                            // Указатель-хвостик реплики манги на левой границе Preview
                            Canvas {
                                id: speechTailCanvas
                                x: 0
                                y: Math.max(24, Math.min(parent.height - 44, host.speechPointerY))
                                width: 10
                                height: 18
                                visible: !host.gridView && host.selectedItem !== null
                                z: 10
                                Behavior on y {
                                    enabled: host.fxHeavy
                                    SpringAnimation { spring: 4.5; damping: 0.36 }
                                }
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    const ac = host.accent
                                    ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.9).toString()
                                    ctx.beginPath()
                                    ctx.moveTo(0, 9)
                                    ctx.lineTo(10, 1)
                                    ctx.lineTo(10, 17)
                                    ctx.closePath()
                                    ctx.fill()
                                }
                                Connections {
                                    target: host
                                    function onAccentChanged() { speechTailCanvas.requestPaint() }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                Text {
                                    Layout.fillWidth: true
                                    text: host.selectedItem ? host.selectedItem.name : ""
                                    wrapMode: Text.WrapAnywhere
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    color: host.cText
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(14)
                                    font.bold: true
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.maximumWidth: catBadgeTxt.implicitWidth + 16
                                        Layout.preferredHeight: 22
                                        radius: host.r(8)
                                        color: host.glass(host.categoryColor(host.selectedItem), 0.18)
                                        Text {
                                            id: catBadgeTxt
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            elide: Text.ElideRight
                                            text: host.selectedItem ? (host.selectedItem.category.toUpperCase() + " · " + host.selectedItem.sizeText) : ""
                                            color: host.categoryColor(host.selectedItem)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            font.bold: true
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                // Превью картинки
                                Rectangle {
                                    visible: host.selectedItem !== null && host.selectedItem.category === "image"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: host.r(14)
                                    color: host.glass(host.cBg, 0.55)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        sourceSize.width: 512
                                        sourceSize.height: 512
                                        source: (host.selectedItem && host.selectedItem.category === "image") ? ("file://" + host.selectedItem.path) : ""
                                        opacity: status === Image.Ready ? 1.0 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: host.dur(200) } }
                                    }
                                }

                                // Превью текста / кода
                                ScrollView {
                                    visible: host.selectedItem !== null && (host.selectedItem.category === "code" || host.selectedItem.category === "text")
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true

                                    TextArea {
                                        readOnly: true
                                        text: host.previewLoading ? "Loading..." : host.previewText
                                        color: host.cText
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(11)
                                        wrapMode: Text.WrapAnywhere
                                        background: Rectangle {
                                            color: host.glass(host.cBg, 0.55)
                                            radius: host.r(14)
                                        }
                                    }
                                }

                                // Карточка телеметрии для папок / медиа / архивов / PDF
                                Rectangle {
                                    visible: host.selectedItem !== null && host.selectedItem.category !== "image" && host.selectedItem.category !== "code" && host.selectedItem.category !== "text"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: host.r(14)
                                    color: host.glass(host.cBg, 0.52)
                                    border.width: 1
                                    border.color: host.glass(host.cText, 0.06)

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: parent.width - 28
                                        spacing: 10

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: host.selectedItem ? host.iconFor(host.selectedItem) : ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 42
                                            color: host.categoryColor(host.selectedItem)
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: host.selectedItem ? host.selectedItem.path : ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            color: host.cTextDim
                                            wrapMode: Text.WrapAnywhere
                                            maximumLineCount: 3
                                            elide: Text.ElideMiddle
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: host.r(10)
                                                color: cpPathM.containsMouse ? host.glass(host.accent, 0.22) : host.glass(host.cSurface, 0.85)
                                                border.width: 1; border.color: host.glass(host.accent, 0.4)
                                                Text { id: cpPathLbl; anchors.centerIn: parent; text: "Copy Path"; elide: Text.ElideRight; font.family: host.fontUi; font.pixelSize: host.fs(10); color: host.accent; font.bold: true }
                                                MouseArea { id: cpPathM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: host.copyPathToSystem(false) }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: host.r(10)
                                                color: cpNameM.containsMouse ? host.glass(host.accent, 0.22) : host.glass(host.cSurface, 0.85)
                                                border.width: 1; border.color: host.glass(host.cText, 0.1)
                                                Text { id: cpNameLbl; anchors.centerIn: parent; text: "Copy Name"; elide: Text.ElideRight; font.family: host.fontUi; font.pixelSize: host.fs(10); color: host.cText }
                                                MouseArea { id: cpNameM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: host.copyPathToSystem(true) }
                                            }
                                        }
                                    }
                                }

                                // Быстрые действия над файлом и буфером (6 кнопок)
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 3
                                    columnSpacing: 6
                                    rowSpacing: 6

                                    Repeater {
                                        model: [
                                            { label: "New Dir",  action: "mkdir",  danger: false },
                                            { label: "New File", action: "mkfile", danger: false },
                                            { label: "Rename",   action: "rename", danger: false },
                                            { label: "Copy",     action: "copy",   danger: false },
                                            { label: "Clone",    action: "clone",  danger: false },
                                            { label: "Trash",    action: "trash",  danger: true  }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            height: 32; radius: host.r(11)
                                            color: actMouse.containsMouse
                                                   ? host.glass(modelData.danger ? host.cDanger : host.accent, 0.18)
                                                   : host.glass(host.cBg, 0.55)
                                            border.width: 1
                                            border.color: actMouse.containsMouse
                                                          ? (modelData.danger ? host.cDanger : host.accent)
                                                          : host.glass(host.cText, 0.08)
                                            scale: actMouse.pressed ? 0.94 : ((host.hoverFx && actMouse.containsMouse) ? 1.03 : 1.0)
                                            Behavior on color { ColorAnimation { duration: host.dur(130) } }
                                            Behavior on border.color { ColorAnimation { duration: host.dur(130) } }
                                            Behavior on scale { NumberAnimation { duration: host.dur(130); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }

                                            Text {
                                                anchors.centerIn: parent
                                                width: parent.width - 8
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                text: modelData.label
                                                color: (modelData.danger && actMouse.containsMouse) ? host.cDanger : host.cText
                                                font.family: host.fontUi
                                                font.pixelSize: host.fs(10)
                                                font.weight: Font.Medium
                                            }
                                            MouseArea {
                                                id: actMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.action === "copy") host.copyOrCutTargets("copy")
                                                    else if (modelData.action === "clone") host.duplicateSelected()
                                                    else host.startAction(modelData.action)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }


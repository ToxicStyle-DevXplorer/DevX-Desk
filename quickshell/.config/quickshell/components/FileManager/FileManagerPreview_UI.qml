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
    readonly property var root: host
                            anchors.fill: parent
                            radius: root.r(18)
                            color: root.glass(root.cSurface, 0.72)
                            border.width: 2
                            border.color: root.cMangaBorder
                            clip: true

                            x: root.fxHeavy ? root.previewFlyX : 0
                            scale: root.fxHeavy ? root.previewFlyScale : 1.0
                            rotation: root.fxHeavy ? root.previewTilt : 0
                            opacity: root.selectedItem !== null ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: root.dur(170) } }

                            // Указатель-хвостик реплики манги на левой границе Preview
                            Canvas {
                                id: speechTailCanvas
                                x: 0
                                y: Math.max(24, Math.min(parent.height - 44, root.speechPointerY))
                                width: 10
                                height: 18
                                visible: !root.gridView && root.selectedItem !== null
                                z: 10
                                Behavior on y {
                                    enabled: root.fxHeavy
                                    SpringAnimation { spring: 4.5; damping: 0.36 }
                                }
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    const ac = root.accent
                                    ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.9).toString()
                                    ctx.beginPath()
                                    ctx.moveTo(0, 9)
                                    ctx.lineTo(10, 1)
                                    ctx.lineTo(10, 17)
                                    ctx.closePath()
                                    ctx.fill()
                                }
                                Connections {
                                    target: root
                                    function onAccentChanged() { speechTailCanvas.requestPaint() }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                Text {
                                    Layout.fillWidth: true
                                    text: root.selectedItem ? root.selectedItem.name : ""
                                    wrapMode: Text.WrapAnywhere
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    color: root.cText
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(14)
                                    font.bold: true
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.maximumWidth: catBadgeTxt.implicitWidth + 16
                                        Layout.preferredHeight: 22
                                        radius: root.r(8)
                                        color: root.glass(root.categoryColor(root.selectedItem), 0.18)
                                        Text {
                                            id: catBadgeTxt
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            elide: Text.ElideRight
                                            text: root.selectedItem ? (root.selectedItem.category.toUpperCase() + " · " + root.selectedItem.sizeText) : ""
                                            color: root.categoryColor(root.selectedItem)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                // Превью картинки
                                Rectangle {
                                    visible: root.selectedItem !== null && root.selectedItem.category === "image"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: root.r(14)
                                    color: root.glass(root.cBg, 0.55)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        sourceSize.width: 512
                                        sourceSize.height: 512
                                        source: (root.selectedItem && root.selectedItem.category === "image") ? ("file://" + root.selectedItem.path) : ""
                                        opacity: status === Image.Ready ? 1.0 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: root.dur(200) } }
                                    }
                                }

                                // Превью текста / кода
                                ScrollView {
                                    visible: root.selectedItem !== null && (root.selectedItem.category === "code" || root.selectedItem.category === "text")
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true

                                    TextArea {
                                        readOnly: true
                                        text: root.previewLoading ? "Loading..." : root.previewText
                                        color: root.cText
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(11)
                                        wrapMode: Text.WrapAnywhere
                                        background: Rectangle {
                                            color: root.glass(root.cBg, 0.55)
                                            radius: root.r(14)
                                        }
                                    }
                                }

                                // Карточка телеметрии для папок / медиа / архивов / PDF
                                Rectangle {
                                    visible: root.selectedItem !== null && root.selectedItem.category !== "image" && root.selectedItem.category !== "code" && root.selectedItem.category !== "text"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: root.r(14)
                                    color: root.glass(root.cBg, 0.52)
                                    border.width: 1
                                    border.color: root.glass(root.cText, 0.06)

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: parent.width - 28
                                        spacing: 10

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: root.selectedItem ? root.iconFor(root.selectedItem) : ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 42
                                            color: root.categoryColor(root.selectedItem)
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: root.selectedItem ? root.selectedItem.path : ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            color: root.cTextDim
                                            wrapMode: Text.WrapAnywhere
                                            maximumLineCount: 3
                                            elide: Text.ElideMiddle
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: root.r(10)
                                                color: cpPathM.containsMouse ? root.glass(root.accent, 0.22) : root.glass(root.cSurface, 0.85)
                                                border.width: 1; border.color: root.glass(root.accent, 0.4)
                                                Text { id: cpPathLbl; anchors.centerIn: parent; text: "Copy Path"; elide: Text.ElideRight; font.family: root.fontUi; font.pixelSize: root.fs(10); color: root.accent; font.bold: true }
                                                MouseArea { id: cpPathM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyPathToSystem(false) }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: root.r(10)
                                                color: cpNameM.containsMouse ? root.glass(root.accent, 0.22) : root.glass(root.cSurface, 0.85)
                                                border.width: 1; border.color: root.glass(root.cText, 0.1)
                                                Text { id: cpNameLbl; anchors.centerIn: parent; text: "Copy Name"; elide: Text.ElideRight; font.family: root.fontUi; font.pixelSize: root.fs(10); color: root.cText }
                                                MouseArea { id: cpNameM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyPathToSystem(true) }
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
                                            height: 32; radius: root.r(11)
                                            color: actMouse.containsMouse
                                                   ? root.glass(modelData.danger ? root.cDanger : root.accent, 0.18)
                                                   : root.glass(root.cBg, 0.55)
                                            border.width: 1
                                            border.color: actMouse.containsMouse
                                                          ? (modelData.danger ? root.cDanger : root.accent)
                                                          : root.glass(root.cText, 0.08)
                                            scale: actMouse.pressed ? 0.94 : ((root.hoverFx && actMouse.containsMouse) ? 1.03 : 1.0)
                                            Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                            Behavior on border.color { ColorAnimation { duration: root.dur(130) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                            Text {
                                                anchors.centerIn: parent
                                                width: parent.width - 8
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                text: modelData.label
                                                color: (modelData.danger && actMouse.containsMouse) ? root.cDanger : root.cText
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(10)
                                                font.weight: Font.Medium
                                            }
                                            MouseArea {
                                                id: actMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.action === "copy") root.copyOrCutTargets("copy")
                                                    else if (modelData.action === "clone") root.duplicateSelected()
                                                    else root.startAction(modelData.action)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }


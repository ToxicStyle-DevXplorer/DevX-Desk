pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: sidebarRoot
    required property var host

    Layout.preferredWidth: 168
    Layout.fillHeight: true
    radius: host.r18
    color: host.cSurf48
    border.width: 2
    border.color: host.cMangaBorder
    clip: true

    // Ленивый кэшированный Halftone-угол (только если !perfMode)
    Loader {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: 96
        height: 96
        active: !sidebarRoot.host.perfMode
        sourceComponent: Component {
            Canvas {
                id: sidebarHalftone
                layer.enabled: true
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const tc = sidebarRoot.host.cText
                    ctx.fillStyle = Qt.rgba(tc.r, tc.g, tc.b, sidebarRoot.host.isDark ? 0.08 : 0.10).toString()
                    const step = 7
                    for (let x = 4; x < width; x += step) {
                        for (let y = 4; y < height; y += step) {
                            const d = (1.0 - x / width) * (y / height)
                            if (d > 0.14) {
                                ctx.beginPath()
                                ctx.arc(x, y, Math.min(2.1, d * 2.4), 0, Math.PI * 2)
                                ctx.fill()
                            }
                        }
                    }
                }
                Connections {
                    target: sidebarRoot.host
                    function onIsDarkChanged() { sidebarHalftone.requestPaint() }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 4

        Text {
            text: "PLACES"
            textFormat: Text.PlainText
            color: sidebarRoot.host.cTextDim
            font.family: sidebarRoot.host.fontUi
            font.pixelSize: sidebarRoot.host.fs10
            font.bold: true
            font.letterSpacing: 1.4
            Layout.leftMargin: 8
            Layout.topMargin: 4
            Layout.bottomMargin: 4
        }

        Repeater {
            model: sidebarRoot.host.bookmarks
            delegate: Rectangle {
                id: bmDelegate
                required property var modelData
                readonly property bool isActive: sidebarRoot.host.currentPath === modelData.path
                Layout.fillWidth: true
                height: Math.round(36 * sidebarRoot.host.densK)
                radius: sidebarRoot.host.r12
                color: isActive ? sidebarRoot.host.accent
                     : (bmMouse.containsMouse ? sidebarRoot.host.cText08 : "transparent")
                scale: bmMouse.pressed ? 0.96 : ((sidebarRoot.host.hoverFx && bmMouse.containsMouse && !isActive) ? 1.02 : 1.0)
                Behavior on color { enabled: !sidebarRoot.host.perfMode; ColorAnimation { duration: sidebarRoot.host.dur(140) } }
                Behavior on scale { enabled: !sidebarRoot.host.perfMode; NumberAnimation { duration: sidebarRoot.host.dur(140); easing.type: sidebarRoot.host.easeEmph } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10
                    Text {
                        text: bmDelegate.modelData.icon
                        textFormat: Text.PlainText
                        color: bmDelegate.isActive ? sidebarRoot.host.cOnAccent : sidebarRoot.host.accent
                        font.family: sidebarRoot.host.fontMono
                        font.pixelSize: sidebarRoot.host.fs13
                    }
                    Text {
                        Layout.fillWidth: true
                        text: bmDelegate.modelData.name
                        textFormat: Text.PlainText
                        color: bmDelegate.isActive ? sidebarRoot.host.cOnAccent : sidebarRoot.host.cText
                        font.family: sidebarRoot.host.fontUi
                        font.pixelSize: sidebarRoot.host.fs12
                        font.weight: bmDelegate.isActive ? Font.Bold : Font.Medium
                        elide: Text.ElideRight
                    }
                }
                MouseArea {
                    id: bmMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        sidebarRoot.host.searchQuery = ""
                        sidebarRoot.host.loadDirectory(bmDelegate.modelData.path, true, 1, "push")
                    }
                }
            }
        }

        Item { Layout.preferredHeight: 6 }

        // CLOUD (rclone) секция
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 4
            spacing: 4
            Text {
                Layout.fillWidth: true
                text: "CLOUD (RCLONE)"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: sidebarRoot.host.cTextDim
                font.family: sidebarRoot.host.fontUi
                font.pixelSize: sidebarRoot.host.fs9
                font.bold: true
                font.letterSpacing: 1.2
            }
            Text {
                text: sidebarRoot.host.rcloneBusy ? "…" : "\uf021"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: rcRefM.containsMouse ? sidebarRoot.host.accent : sidebarRoot.host.cTextDim
                font.family: sidebarRoot.host.fontMono
                font.pixelSize: sidebarRoot.host.fs9
                MouseArea {
                    id: rcRefM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sidebarRoot.host.refreshRclone()
                }
            }
        }

        Text {
            visible: sidebarRoot.host.rcloneRemotes.length === 0
            Layout.fillWidth: true
            Layout.leftMargin: 8
            text: sidebarRoot.host.rcloneInstalled ? "No remotes configured" : "rclone not installed"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: sidebarRoot.host.cTextDim
            opacity: 0.72
            font.family: sidebarRoot.host.fontMono
            font.pixelSize: sidebarRoot.host.fs9
            elide: Text.ElideRight
        }

        Repeater {
            model: sidebarRoot.host.rcloneRemotes
            delegate: Rectangle {
                id: rcRow
                required property var modelData
                readonly property bool isMnt: Boolean(modelData && modelData.mounted)
                readonly property bool isCur: Boolean(modelData && sidebarRoot.host.currentPath === modelData.mountPath)
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(30 * sidebarRoot.host.densK)
                radius: sidebarRoot.host.r10
                color: isCur ? sidebarRoot.host.accent : (rcM.containsMouse ? sidebarRoot.host.cText08 : "transparent")

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 6
                    spacing: 7

                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: 3.5
                        color: rcRow.isMnt ? "#22C55E" : sidebarRoot.host.cTextDim
                        opacity: rcRow.isMnt ? 1.0 : 0.45
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: rcRow.modelData ? rcRow.modelData.name : ""
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: rcRow.isCur ? sidebarRoot.host.cOnAccent : sidebarRoot.host.cText
                        font.family: sidebarRoot.host.fontUi
                        font.pixelSize: sidebarRoot.host.fs11
                        font.weight: rcRow.isMnt ? Font.DemiBold : Font.Normal
                    }

                    Rectangle {
                        visible: rcRow.isMnt
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 5
                        color: unmM.containsMouse ? sidebarRoot.host.cDanger22 : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "\uf052"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: unmM.containsMouse ? sidebarRoot.host.cDanger : (rcRow.isCur ? sidebarRoot.host.cOnAccent : sidebarRoot.host.cTextDim)
                            font.family: sidebarRoot.host.fontMono
                            font.pixelSize: sidebarRoot.host.fs9
                        }
                        MouseArea {
                            id: unmM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                mouse.accepted = true
                                sidebarRoot.host.unmountRclone(rcRow.modelData.name)
                            }
                        }
                    }
                }

                MouseArea {
                    id: rcM
                    anchors.fill: parent
                    z: -1
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (rcRow.isMnt) {
                            sidebarRoot.host.duplicatesMode = false
                            sidebarRoot.host.loadDirectory(rcRow.modelData.mountPath, true, 1, "push")
                        } else {
                            sidebarRoot.host.mountAndOpenRclone(rcRow.modelData.name)
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Кнопка режима поиска дубликатов (ленивый Loader в FileManager)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: sidebarRoot.host.r10
            color: sidebarRoot.host.duplicatesMode ? sidebarRoot.host.accent : (dupBtnM.containsMouse ? sidebarRoot.host.cAccent18 : sidebarRoot.host.cText06)
            border.width: 1
            border.color: (sidebarRoot.host.duplicatesMode || dupBtnM.containsMouse) ? sidebarRoot.host.accent : sidebarRoot.host.cText08

            Row {
                anchors.centerIn: parent
                spacing: 6
                Text {
                    text: "\uf24d"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: sidebarRoot.host.duplicatesMode ? sidebarRoot.host.cOnAccent : sidebarRoot.host.accent
                    font.family: sidebarRoot.host.fontMono
                    font.pixelSize: sidebarRoot.host.fs10
                }
                Text {
                    text: "Duplicates"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: sidebarRoot.host.duplicatesMode ? sidebarRoot.host.cOnAccent : sidebarRoot.host.cText
                    font.family: sidebarRoot.host.fontUi
                    font.pixelSize: sidebarRoot.host.fs11
                    font.weight: Font.Medium
                }
            }
            MouseArea {
                id: dupBtnM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sidebarRoot.host.openDuplicates()
            }
        }

        // Ленивый Док буфера обмена (загружается только когда clipboardPaths не пуст)
        Loader {
            Layout.fillWidth: true
            active: sidebarRoot.host.clipboardPaths.length > 0
            visible: active
            sourceComponent: Component {
                Rectangle {
                    implicitHeight: clipCol.implicitHeight + 16
                    radius: sidebarRoot.host.r12
                    color: sidebarRoot.host.clipboardMode === "cut" ? sidebarRoot.host.cGold16 : sidebarRoot.host.cAccent14
                    border.width: 1
                    border.color: sidebarRoot.host.clipboardMode === "cut" ? sidebarRoot.host.cGold55 : sidebarRoot.host.cAccent55

                    ColumnLayout {
                        id: clipCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: sidebarRoot.host.clipboardMode === "cut" ? "\uf0c4 CUT" : "\uf0c5 COPIED"
                                textFormat: Text.PlainText
                                color: sidebarRoot.host.clipboardMode === "cut" ? sidebarRoot.host.cGold : sidebarRoot.host.accent
                                font.family: sidebarRoot.host.fontMono
                                font.pixelSize: sidebarRoot.host.fs10
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: sidebarRoot.host.clipboardPaths.length + " item(s)"
                                textFormat: Text.PlainText
                                color: sidebarRoot.host.cTextDim
                                font.family: sidebarRoot.host.fontUi
                                font.pixelSize: sidebarRoot.host.fs10
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                Layout.fillWidth: true
                                height: 24
                                radius: sidebarRoot.host.r8
                                color: pasteDockM.containsMouse ? sidebarRoot.host.accent : sidebarRoot.host.cAccent20
                                Text {
                                    anchors.centerIn: parent
                                    text: "Paste"
                                    textFormat: Text.PlainText
                                    color: pasteDockM.containsMouse ? sidebarRoot.host.cOnAccent : sidebarRoot.host.cText
                                    font.family: sidebarRoot.host.fontUi
                                    font.pixelSize: sidebarRoot.host.fs10
                                    font.bold: true
                                }
                                MouseArea {
                                    id: pasteDockM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: sidebarRoot.host.pasteClipboard(false)
                                }
                            }
                            Rectangle {
                                width: 24; height: 24
                                radius: sidebarRoot.host.r8
                                color: clrDockM.containsMouse ? sidebarRoot.host.cDanger22 : sidebarRoot.host.cText08
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    textFormat: Text.PlainText
                                    color: clrDockM.containsMouse ? sidebarRoot.host.cDanger : sidebarRoot.host.cTextDim
                                    font.family: sidebarRoot.host.fontMono
                                    font.pixelSize: sidebarRoot.host.fs10
                                }
                                MouseArea {
                                    id: clrDockM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        sidebarRoot.host.clipboardPaths = []
                                        sidebarRoot.host.clipboardMode = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Быстрые кнопки создания
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: sidebarRoot.host.r10
                color: mkdM.containsMouse ? sidebarRoot.host.cAccent18 : sidebarRoot.host.cText06
                border.width: 1
                border.color: mkdM.containsMouse ? sidebarRoot.host.accent : sidebarRoot.host.cText08
                Text {
                    anchors.centerIn: parent
                    text: "\uf07b +"
                    textFormat: Text.PlainText
                    color: mkdM.containsMouse ? sidebarRoot.host.accent : sidebarRoot.host.cText
                    font.family: sidebarRoot.host.fontMono
                    font.pixelSize: sidebarRoot.host.fs11
                }
                MouseArea {
                    id: mkdM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sidebarRoot.host.startAction("mkdir")
                }
            }
            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: sidebarRoot.host.r10
                color: mkfM.containsMouse ? sidebarRoot.host.cAccent18 : sidebarRoot.host.cText06
                border.width: 1
                border.color: mkfM.containsMouse ? sidebarRoot.host.accent : sidebarRoot.host.cText08
                Text {
                    anchors.centerIn: parent
                    text: "\uf15b +"
                    textFormat: Text.PlainText
                    color: mkfM.containsMouse ? sidebarRoot.host.accent : sidebarRoot.host.cText
                    font.family: sidebarRoot.host.fontMono
                    font.pixelSize: sidebarRoot.host.fs11
                }
                MouseArea {
                    id: mkfM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sidebarRoot.host.startAction("mkfile")
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: dupRoot
    required property var host

    spacing: 8

    function fmtBytes(b: real): string {
        if (b <= 0) return "0 B"
        if (b >= 1073741824) return (b / 1073741824.0).toFixed(2) + " GB"
        if (b >= 1048576) return (b / 1048576.0).toFixed(2) + " MB"
        if (b >= 1024) return (b / 1024.0).toFixed(1) + " KB"
        return Math.round(b) + " B"
    }

    function shortPath(p: string): string {
        const base = dupRoot.host.currentPath || ""
        if (base !== "" && p.indexOf(base + "/") === 0) return p.slice(base.length + 1)
        return p
    }

    // Top bar
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 42
        radius: dupRoot.host.r12
        color: dupRoot.host.cSurf58
        border.width: 1
        border.color: dupRoot.host.cAccent55

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10

            Text {
                text: "\uf24d DUPLICATES"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: dupRoot.host.accent
                font.family: dupRoot.host.fontMono
                font.pixelSize: dupRoot.host.fs11
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: dupRoot.host.dupScanning
                      ? ("Scanning " + dupRoot.host.currentPath + "…")
                      : (dupRoot.host.dupGroups.length > 0
                         ? (dupRoot.host.dupGroups.length + " groups · Reclaimable: " + dupRoot.fmtBytes(dupRoot.host.dupReclaimBytes) + " (" + dupRoot.host.dupEngine + ")")
                         : "No duplicate files found in current folder")
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: dupRoot.host.cText
                font.family: dupRoot.host.fontMono
                font.pixelSize: dupRoot.host.fs10
            }

            Rectangle {
                Layout.preferredHeight: 26
                Layout.preferredWidth: Math.ceil(rescanTxt.implicitWidth) + 18
                radius: dupRoot.host.r8
                color: rescanM.containsMouse ? dupRoot.host.cAccent18 : dupRoot.host.cText06
                border.width: 1
                border.color: rescanM.containsMouse ? dupRoot.host.accent : dupRoot.host.cText08
                opacity: dupRoot.host.dupScanning ? 0.5 : 1.0

                Text {
                    id: rescanTxt
                    anchors.centerIn: parent
                    text: dupRoot.host.dupScanning ? "Scanning…" : "\uf021 Rescan"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: dupRoot.host.cText
                    font.family: dupRoot.host.fontMono
                    font.pixelSize: dupRoot.host.fs10
                    font.bold: true
                }
                MouseArea {
                    id: rescanM
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !dupRoot.host.dupScanning
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: dupRoot.host.scanDuplicates()
                }
            }

            Rectangle {
                Layout.preferredHeight: 26
                Layout.preferredWidth: Math.ceil(backTxt.implicitWidth) + 18
                radius: dupRoot.host.r8
                color: backM.containsMouse ? dupRoot.host.accent : dupRoot.host.cText06
                border.width: 1
                border.color: backM.containsMouse ? dupRoot.host.accent : dupRoot.host.cText08

                Text {
                    id: backTxt
                    anchors.centerIn: parent
                    text: "Close"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: backM.containsMouse ? dupRoot.host.cOnAccent : dupRoot.host.cText
                    font.family: dupRoot.host.fontUi
                    font.pixelSize: dupRoot.host.fs10
                    font.bold: true
                }
                MouseArea {
                    id: backM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dupRoot.host.duplicatesMode = false
                }
            }
        }
    }

    // Groups list
    ListView {
        id: dupList
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        model: dupRoot.host.dupGroups
        reuseItems: true
        pixelAligned: true
        boundsBehavior: Flickable.StopAtBounds

        Text {
            anchors.centerIn: parent
            visible: !dupRoot.host.dupScanning && dupRoot.host.dupGroups.length === 0
            text: "Clean! Zero duplicate files in this directory."
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: dupRoot.host.cTextDim
            font.family: dupRoot.host.fontMono
            font.pixelSize: dupRoot.host.fs12
        }

        delegate: Rectangle {
            id: grpCard
            required property var modelData
            required property int index
            readonly property var filesArr: (modelData && Array.isArray(modelData.files)) ? modelData.files : []
            readonly property real fSize: modelData ? (Number(modelData.size) || 0) : 0
            readonly property real reclaim: fSize * Math.max(0, filesArr.length - 1)

            width: ListView.view ? ListView.view.width : 0
            height: grpCol.implicitHeight + 18
            radius: dupRoot.host.r12
            color: dupRoot.host.cSurf58
            border.width: 1
            border.color: dupRoot.host.cText08

            ColumnLayout {
                id: grpCol
                anchors.fill: parent
                anchors.margins: 9
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: grpCard.filesArr.length + " identical copies · " + dupRoot.fmtBytes(grpCard.fSize) + " each (save " + dupRoot.fmtBytes(grpCard.reclaim) + ")"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: dupRoot.host.accent
                        font.family: dupRoot.host.fontMono
                        font.pixelSize: dupRoot.host.fs10
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    // Safe bulk trash: ALWAYS leaves filesArr[0] untouched!
                    Rectangle {
                        visible: grpCard.filesArr.length >= 2
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: Math.ceil(trAllTxt.implicitWidth) + 14
                        radius: dupRoot.host.r8
                        color: trAllM.containsMouse ? dupRoot.host.cDanger : dupRoot.host.cDanger22
                        border.width: 1
                        border.color: dupRoot.host.cDanger

                        Text {
                            id: trAllTxt
                            anchors.centerIn: parent
                            text: "\uf1f8 В корзину (" + (grpCard.filesArr.length - 1) + ")"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: trAllM.containsMouse ? "#FFFFFF" : dupRoot.host.cDanger
                            font.family: dupRoot.host.fontMono
                            font.pixelSize: dupRoot.host.fs9
                            font.bold: true
                        }
                        MouseArea {
                            id: trAllM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (grpCard.filesArr.length >= 2) {
                                    dupRoot.host.trashDuplicateFiles(grpCard.filesArr.slice(1))
                                }
                            }
                        }
                    }
                }

                Repeater {
                    model: grpCard.filesArr
                    delegate: Rectangle {
                        id: fRow
                        required property string modelData
                        required property int index
                        readonly property bool isKeep: index === 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        radius: dupRoot.host.r8
                        color: dupRoot.host.cText06

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 6

                            Rectangle {
                                Layout.preferredHeight: 16
                                Layout.preferredWidth: fRow.isKeep ? 38 : 34
                                radius: 4
                                color: fRow.isKeep ? dupRoot.host.cAccent18 : dupRoot.host.cDanger22
                                Text {
                                    anchors.centerIn: parent
                                    text: fRow.isKeep ? "KEEP" : "DUP"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: fRow.isKeep ? dupRoot.host.accent : dupRoot.host.cDanger
                                    font.family: dupRoot.host.fontMono
                                    font.pixelSize: dupRoot.host.fs8
                                    font.bold: true
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                text: dupRoot.shortPath(fRow.modelData)
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: dupRoot.host.cText
                                font.family: dupRoot.host.fontMono
                                font.pixelSize: dupRoot.host.fs10
                            }

                            // Single extra copy trash (disabled on index 0 when only 1 left)
                            Rectangle {
                                visible: !fRow.isKeep && grpCard.filesArr.length >= 2
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: 24
                                radius: 5
                                color: sTrM.containsMouse ? dupRoot.host.cDanger : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf1f8"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: sTrM.containsMouse ? "#FFFFFF" : dupRoot.host.cTextDim
                                    font.family: dupRoot.host.fontMono
                                    font.pixelSize: dupRoot.host.fs9
                                }
                                MouseArea {
                                    id: sTrM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: dupRoot.host.trashDuplicateFiles([fRow.modelData])
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

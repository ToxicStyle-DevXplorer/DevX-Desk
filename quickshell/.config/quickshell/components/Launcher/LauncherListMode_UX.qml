pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: listModeRoot
    required property var host
    property alias listRef: centeredList

    radius: host.rad24
    color: host.cListBg
    border.width: 1
    border.color: host.cBorder75

    PathView {
        id: centeredList
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 16
        anchors.topMargin: 6
        anchors.bottomMargin: 6
        clip: true
        visible: listModeRoot.host.filteredApps.length > 0
        model: listModeRoot.host.filteredApps
        currentIndex: listModeRoot.host.appSel
        onCurrentIndexChanged: {
            if (listModeRoot.host.appViewMode === "list" && currentIndex >= 0 && listModeRoot.host.appSel !== currentIndex) {
                listModeRoot.host.appSel = currentIndex;
            }
        }

        readonly property real rowPitch: Math.round(64 * listModeRoot.host.densK)
        readonly property int targetSlots: Math.max(5, Math.ceil((height + rowPitch) / rowPitch) + 1)
        readonly property int visibleSlots: Math.min(Math.max(1, listModeRoot.host.filteredApps.length), targetSlots)
        readonly property real halfSpan: (visibleSlots * rowPitch) / 2.0

        pathItemCount: visibleSlots
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: listModeRoot.host.fxHeavy ? listModeRoot.host.dur(220) : 0
        dragMargin: 120

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property real accum: 0
            onWheel: (event) => {
                listModeRoot.host.triggerBeatPulse();
                const dy = event.angleDelta.y;
                if ((dy > 0 && accum < 0) || (dy < 0 && accum > 0)) accum = 0;
                accum += dy;
                while (accum >= 90) {
                    centeredList.decrementCurrentIndex();
                    accum -= 90;
                }
                while (accum <= -90) {
                    centeredList.incrementCurrentIndex();
                    accum += 90;
                }
                event.accepted = true;
            }
        }

        path: Path {
            startX: centeredList.width / 2
            startY: centeredList.height / 2 - centeredList.halfSpan

            PathAttribute { name: "edgeFade"; value: 0.72 }
            PathAttribute { name: "rowZ"; value: 1 }

            PathLine { x: centeredList.width / 2; y: centeredList.height / 2 }

            PathAttribute { name: "edgeFade"; value: 1.0 }
            PathAttribute { name: "rowZ"; value: 100 }

            PathLine { x: centeredList.width / 2; y: centeredList.height / 2 + centeredList.halfSpan }

            PathAttribute { name: "edgeFade"; value: 0.72 }
            PathAttribute { name: "rowZ"; value: 1 }
        }

        delegate: Item {
            id: centerRow
            required property var modelData
            required property int index

            readonly property bool isSel: PathView.isCurrentItem
            readonly property real edgeFade: PathView.edgeFade !== undefined ? PathView.edgeFade : 1.0
            readonly property real vZ: PathView.rowZ !== undefined ? PathView.rowZ : 1.0

            width: centeredList.width - 16
            height: centeredList.rowPitch
            z: vZ

            property real cutInShift: isSel ? 16 : 0
            Behavior on cutInShift {
                enabled: listModeRoot.host.fxHeavy
                SpringAnimation { spring: 4.5; damping: 0.38; epsilon: 0.2 }
            }

            transform: Translate { x: Math.round(centerRow.cutInShift) }

            Rectangle {
                id: rowCard
                anchors.fill: parent
                anchors.topMargin: 3
                anchors.bottomMargin: 3
                radius: listModeRoot.host.rad16
                color: centerRow.isSel ? listModeRoot.host.cSelBg : (cRowMouse.containsMouse ? listModeRoot.host.cText06 : "transparent")
                border.width: centerRow.isSel ? 1.5 : 0
                border.color: centerRow.isSel ? listModeRoot.host.cAccent70 : "transparent"

                opacity: centerRow.isSel ? 1.0 : (0.55 * centerRow.edgeFade)
                scale: centerRow.isSel ? 1.0 : 0.96

                Behavior on color { enabled: listModeRoot.host.fxHeavy; ColorAnimation { duration: listModeRoot.host.dur(120) } }
                Behavior on opacity { enabled: listModeRoot.host.fxHeavy; NumberAnimation { duration: listModeRoot.host.dur(140) } }
                Behavior on scale { enabled: listModeRoot.host.fxHeavy; NumberAnimation { duration: listModeRoot.host.dur(160); easing.type: Easing.OutExpo } }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 5
                    height: parent.height - 14
                    radius: 2.5
                    color: listModeRoot.host.cAccent
                    visible: centerRow.isSel
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 16
                    spacing: 12

                    Text {
                        Layout.preferredWidth: 24
                        text: listModeRoot.host.pad2(centerRow.index + 1)
                        textFormat: Text.PlainText
                        font.family: listModeRoot.host.fontMono
                        font.pixelSize: listModeRoot.host.fs11
                        font.bold: centerRow.isSel
                        color: centerRow.isSel ? listModeRoot.host.cAccent : listModeRoot.host.cSubtext
                    }

                    // Фиксированный 38x38 слот + GPU scale (0 релейаута RowLayout на кадр!)
                    Item {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        scale: centerRow.isSel ? 1.0 : 0.79
                        Behavior on scale {
                            enabled: listModeRoot.host.fxHeavy
                            NumberAnimation { duration: 150; easing.type: Easing.OutBack }
                        }

                        Image {
                            id: cRowIcon
                            anchors.fill: parent
                            source: centerRow.modelData ? (centerRow.modelData._iconSrc || "") : ""
                            sourceSize: Qt.size(40, 40)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: cRowIcon.status !== Image.Ready
                            text: (centerRow.modelData && centerRow.modelData.terminal) ? "\uf120" : "\uf135"
                            textFormat: Text.PlainText
                            font.family: listModeRoot.host.fontMono
                            font.pixelSize: listModeRoot.host.fs22
                            color: centerRow.isSel ? listModeRoot.host.cAccent : listModeRoot.host.cSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: centerRow.modelData ? centerRow.modelData.name : ""
                            textFormat: Text.PlainText
                            font.family: listModeRoot.host.fontUi
                            font.pixelSize: centerRow.isSel ? listModeRoot.host.fs15 : listModeRoot.host.fs13
                            font.bold: centerRow.isSel
                            color: centerRow.isSel ? listModeRoot.host.cText : listModeRoot.host.cSubtext
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: Boolean(centerRow.modelData && centerRow.modelData.comment !== "")
                            text: centerRow.modelData ? centerRow.modelData.comment : ""
                            textFormat: Text.PlainText
                            font.family: listModeRoot.host.fontUi
                            font.pixelSize: listModeRoot.host.fs11
                            color: listModeRoot.host.cSubtext
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: Math.round(rowBadge.implicitWidth + 14)
                        Layout.preferredHeight: 22
                        radius: listModeRoot.host.rad10
                        color: centerRow.isSel ? listModeRoot.host.cAccent16 : "transparent"
                        border.width: centerRow.isSel ? 1 : 0
                        border.color: listModeRoot.host.cAccent50

                        Text {
                            id: rowBadge
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: (centerRow.modelData && centerRow.modelData.terminal) ? "CLI" : "GUI"
                            textFormat: Text.PlainText
                            font.family: listModeRoot.host.fontMono
                            font.pixelSize: listModeRoot.host.fs10
                            font.bold: true
                            color: centerRow.isSel ? listModeRoot.host.cAccent : listModeRoot.host.cSubtext
                        }
                    }
                }
            }

            MouseArea {
                id: cRowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (centerRow.isSel) {
                        listModeRoot.host.launchApp(centerRow.modelData);
                    } else {
                        centeredList.currentIndex = centerRow.index;
                        listModeRoot.host.focusSearch();
                    }
                }
            }
        }
    }
}

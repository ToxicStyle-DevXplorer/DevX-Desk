pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

GridView {
    id: appGrid
    required property var host
    property alias gridRef: appGrid

    clip: true
    reuseItems: true
    pixelAligned: true
    cacheBuffer: 240
    interactive: contentHeight > height
    cellWidth: Math.max(1, Math.floor(width / 3))
    cellHeight: Math.round(118 * host.densK)
    model: host.filteredApps
    boundsBehavior: Flickable.StopAtBounds

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => {
            appGrid.host.triggerBeatPulse();
            event.accepted = false;
        }
    }

    delegate: Item {
        id: appCardCell
        required property var modelData
        required property int index
        readonly property bool isSel: index === appGrid.host.appSel
        readonly property real cascadeVal: appGrid.host.fxHeavy
                                         ? Math.max(0.0, Math.min(1.0, (appGrid.host.modeCascadeProgress * 1.35) - Math.min(index, 12) * 0.03))
                                         : 1.0

        width: GridView.view ? GridView.view.cellWidth : 180
        height: GridView.view ? GridView.view.cellHeight : 118
        opacity: cascadeVal
        z: isSel ? 50 : 1

        Rectangle {
            id: tacticalTile
            anchors.fill: parent
            anchors.margins: 5
            radius: appGrid.host.rad20
            color: appCardCell.isSel ? appGrid.host.cSelBg : appGrid.host.cCardBg
            border.width: appCardCell.isSel ? 2 : 1
            border.color: appCardCell.isSel ? appGrid.host.cAccent : appGrid.host.cBorder85

            scale: (cardCellM.pressed ? 0.95 : (appCardCell.isSel ? 1.025 : ((appGrid.host.hoverFx && cardCellM.containsMouse) ? 1.015 : 1.0))) * (0.93 + 0.07 * appCardCell.cascadeVal)

            Behavior on color { enabled: appGrid.host.fxHeavy; ColorAnimation { duration: appGrid.host.dur(140) } }
            Behavior on border.color { enabled: appGrid.host.fxHeavy; ColorAnimation { duration: appGrid.host.dur(140) } }
            Behavior on scale {
                enabled: appGrid.host.fxHeavy
                NumberAnimation {
                    duration: cardCellM.pressed ? 60 : appGrid.host.dur(160)
                    easing.type: cardCellM.pressed ? Easing.OutQuad : appGrid.host.easeEmph
                    easing.overshoot: appGrid.host.overshoot
                }
            }

            // Ленивый диагональный уголок (рендерится ровно 1 уголок на активной плитке)
            Loader {
                anchors.top: parent.top
                anchors.right: parent.right
                width: 32
                height: 32
                active: appCardCell.isSel
                sourceComponent: Component {
                    Item {
                        clip: true
                        Rectangle {
                            width: 44
                            height: 44
                            x: 10
                            y: -22
                            rotation: 45
                            color: appGrid.host.cAccent
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 46
                    scale: (appGrid.host.fxHeavy && appCardCell.isSel) ? 1.06 : 1.0
                    Behavior on scale { enabled: appGrid.host.fxHeavy; NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                    Image {
                        id: gridIcon
                        anchors.fill: parent
                        source: appCardCell.modelData ? (appCardCell.modelData._iconSrc || "") : ""
                        sourceSize: Qt.size(48, 48)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: gridIcon.status !== Image.Ready
                        text: (appCardCell.modelData && appCardCell.modelData.terminal) ? "\uf120" : "\uf135"
                        textFormat: Text.PlainText
                        font.family: appGrid.host.fontMono
                        font.pixelSize: appGrid.host.fs28
                        color: appCardCell.isSel ? appGrid.host.cAccent : appGrid.host.cSecondary
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: appCardCell.modelData ? appCardCell.modelData.name : ""
                    textFormat: Text.PlainText
                    font.family: appGrid.host.fontUi
                    font.pixelSize: appGrid.host.fs11
                    font.bold: appCardCell.isSel
                    color: appCardCell.isSel ? appGrid.host.cText : appGrid.host.cSubtext
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: cardCellM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: appGrid.host.appSel = appCardCell.index
                onClicked: {
                    if (appCardCell.isSel) appGrid.host.launchApp(appCardCell.modelData);
                    else appGrid.host.appSel = appCardCell.index;
                    appGrid.host.focusSearch();
                }
            }
        }
    }
}

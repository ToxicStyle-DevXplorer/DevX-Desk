pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

PathView {
    id: coverFlow
    required property var host

    model: host.filteredApps
    currentIndex: host.appSel
    onCurrentIndexChanged: {
        if (host.appViewMode === "flow" && currentIndex >= 0 && host.appSel !== currentIndex) {
            host.appSel = currentIndex;
        }
    }
    pathItemCount: 7
    preferredHighlightBegin: 0.5
    preferredHighlightEnd: 0.5
    highlightRangeMode: PathView.StrictlyEnforceRange
    highlightMoveDuration: host.fxHeavy ? host.dur(240) : 0
    dragMargin: 120

    readonly property real arcPeakY: height * 0.44
    readonly property real arcEdgeY: arcPeakY + 48

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real accum: 0
        onWheel: (event) => {
            const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                        ? event.angleDelta.x : event.angleDelta.y;
            coverFlow.host.triggerBeatPulse();
            if ((delta > 0 && accum < 0) || (delta < 0 && accum > 0)) accum = 0;
            accum += delta;
            while (accum >= 100) {
                coverFlow.decrementCurrentIndex();
                accum -= 100;
            }
            while (accum <= -100) {
                coverFlow.incrementCurrentIndex();
                accum += 100;
            }
            event.accepted = true;
        }
    }

    path: Path {
        startX: -20
        startY: coverFlow.arcEdgeY

        PathAttribute { name: "itemScale"; value: 0.72 }
        PathAttribute { name: "itemTilt"; value: -16 }
        PathAttribute { name: "itemOpacity"; value: 0.44 }
        PathAttribute { name: "itemZ"; value: 1 }

        PathQuad {
            x: coverFlow.width / 2
            y: coverFlow.arcPeakY
            controlX: coverFlow.width * 0.25
            controlY: coverFlow.arcPeakY
        }

        PathAttribute { name: "itemScale"; value: 1.0 }
        PathAttribute { name: "itemTilt"; value: 0 }
        PathAttribute { name: "itemOpacity"; value: 1.0 }
        PathAttribute { name: "itemZ"; value: 100 }

        PathQuad {
            x: coverFlow.width + 20
            y: coverFlow.arcEdgeY
            controlX: coverFlow.width * 0.75
            controlY: coverFlow.arcPeakY
        }

        PathAttribute { name: "itemScale"; value: 0.72 }
        PathAttribute { name: "itemTilt"; value: 16 }
        PathAttribute { name: "itemOpacity"; value: 0.44 }
        PathAttribute { name: "itemZ"; value: 1 }
    }

    delegate: Item {
        id: flowCardWrap
        required property var modelData
        required property int index

        readonly property bool isCenter: PathView.isCurrentItem
        readonly property real vScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
        readonly property real vTilt: PathView.itemTilt !== undefined ? PathView.itemTilt : 0.0
        readonly property real vOpacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
        readonly property real vZ: PathView.itemZ !== undefined ? PathView.itemZ : 1.0

        property real centerThrust: isCenter ? 1.12 : 1.0

        width: 210
        height: 268
        scale: vScale * centerThrust * (0.94 + 0.06 * coverFlow.host.modeCascadeProgress)
        opacity: vOpacity
        z: vZ

        Behavior on centerThrust {
            enabled: coverFlow.host.fxHeavy
            NumberAnimation { duration: coverFlow.host.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
        }

        transform: Rotation {
            origin.x: flowCardWrap.width / 2
            origin.y: flowCardWrap.height * 0.88
            axis { x: 0; y: 0; z: 1 }
            angle: flowCardWrap.vTilt
        }

        Rectangle {
            anchors.fill: parent
            radius: coverFlow.host.rad26
            color: flowCardWrap.isCenter ? coverFlow.host.cSelBg : coverFlow.host.cCardBg
            border.width: flowCardWrap.isCenter ? 2.5 : 1
            border.color: flowCardWrap.isCenter ? coverFlow.host.cAccent : coverFlow.host.cBorder85

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.round(flowBadge.implicitWidth + 14)
                    Layout.preferredHeight: 22
                    radius: coverFlow.host.rad10
                    color: coverFlow.host.cBase55
                    border.width: 1
                    border.color: flowCardWrap.isCenter ? coverFlow.host.cAccent60 : coverFlow.host.cBorder70

                    Text {
                        id: flowBadge
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: (flowCardWrap.modelData && flowCardWrap.modelData.terminal) ? "TERMINAL" : "GUI APP"
                        textFormat: Text.PlainText
                        font.family: coverFlow.host.fontMono
                        font.pixelSize: coverFlow.host.fs9
                        font.bold: true
                        color: flowCardWrap.isCenter ? coverFlow.host.cAccent : coverFlow.host.cSubtext
                    }
                }

                Item { Layout.fillHeight: true }

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 84
                    Layout.preferredHeight: 84

                    Image {
                        id: flowIcon
                        anchors.fill: parent
                        source: flowCardWrap.modelData ? (flowCardWrap.modelData._iconSrc || "") : ""
                        sourceSize: Qt.size(84, 84)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: flowIcon.status !== Image.Ready
                        text: (flowCardWrap.modelData && flowCardWrap.modelData.terminal) ? "\uf120" : "\uf135"
                        textFormat: Text.PlainText
                        font.family: coverFlow.host.fontMono
                        font.pixelSize: coverFlow.host.fs56
                        color: flowCardWrap.isCenter ? coverFlow.host.cAccent : coverFlow.host.cSecondary
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: flowCardWrap.modelData ? flowCardWrap.modelData.name : ""
                    textFormat: Text.PlainText
                    font.family: coverFlow.host.fontUi
                    font.pixelSize: coverFlow.host.fs14
                    font.bold: flowCardWrap.isCenter
                    color: flowCardWrap.isCenter ? coverFlow.host.cText : coverFlow.host.cSubtext
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (flowCardWrap.isCenter) {
                        coverFlow.host.launchApp(flowCardWrap.modelData);
                    } else {
                        coverFlow.currentIndex = flowCardWrap.index;
                        coverFlow.host.focusSearch();
                    }
                }
            }
        }
    }
}

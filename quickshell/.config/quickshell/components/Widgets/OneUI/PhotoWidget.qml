pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import "../../../theme"

Item {
    id: root

    property string sizeMode: "2x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.92
    property string imagePath: ""
    property bool previewMode: false

    readonly property int wWidth: (sizeMode === "4x2") ? 370 : 178
    readonly property int wHeight: (sizeMode === "2x1") ? 84 : 178
    readonly property int wRadius: (sizeMode === "2x1") ? 42 : 32
    readonly property bool imgReady: imagePath !== "" && photoImg.status === Image.Ready

    implicitWidth: wWidth
    implicitHeight: wHeight

    Rectangle {
        anchors.fill: parent
        radius: root.wRadius
        color: root.surfaceOpacity <= 0.01 ? "transparent"
             : (root.styleMode === "light" ? Qt.rgba(0.96, 0.96, 0.98, root.surfaceOpacity)
             : (root.styleMode === "dark" ? Qt.rgba(0.11, 0.12, 0.14, root.surfaceOpacity) : Qt.alpha(Theme.uiCard, root.surfaceOpacity)))
        border.width: root.surfaceOpacity <= 0.01 ? 0 : 1
        border.color: Qt.alpha(Theme.uiText, 0.09)

        Image {
            id: photoImg
            anchors.fill: parent
            source: root.imagePath !== "" ? ("file://" + root.imagePath) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.round(root.wWidth * 2), Math.round(root.wHeight * 2))
            cache: true
            asynchronous: true
            visible: false
            layer.enabled: root.imgReady
            layer.smooth: true
        }

        Rectangle {
            id: photoMask
            anchors.fill: parent
            radius: root.wRadius
            visible: false
            layer.enabled: root.imgReady
        }

        MultiEffect {
            anchors.fill: parent
            source: photoImg.layer.enabled ? photoImg : null
            maskEnabled: photoMask.layer.enabled
            maskSource: photoMask.layer.enabled ? photoMask : null
            visible: root.imgReady
        }

        Column {
            visible: !root.imgReady
            anchors.centerIn: parent
            spacing: 4
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                textFormat: Text.PlainText
                text: "\uf03e"
                color: Theme.uiAccent
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: root.sizeMode === "2x1" ? 20 : 28
            }
            Text {
                visible: !root.previewMode
                anchors.horizontalCenter: parent.horizontalCenter
                textFormat: Text.PlainText
                text: "Tap to choose photo"
                color: Theme.uiTextDim
                font.family: "sans-serif"
                font.pixelSize: 11
            }
        }
    }
}

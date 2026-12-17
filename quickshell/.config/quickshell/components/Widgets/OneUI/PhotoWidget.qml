import QtQuick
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

        Canvas {
            id: photoCanvas
            anchors.fill: parent
            visible: root.imagePath !== ""
            antialiasing: true

            property string src: root.imagePath !== "" ? ("file://" + root.imagePath) : ""
            property string loadedSrc: ""

            onSrcChanged: {
                if (src !== "") loadImage(src)
                else { loadedSrc = ""; requestPaint() }
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onImageLoaded: { loadedSrc = src; requestPaint() }

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                if (!loadedSrc || !isImageLoaded(loadedSrc)) return

                var w = width, h = height, r = root.wRadius
                ctx.save()
                ctx.beginPath()
                ctx.roundedRect(0, 0, w, h, r, r)
                ctx.clip()

                var img = loadedSrc
                var iw = img.width || w
                var ih = img.height || h
                var scale = Math.max(w / iw, h / ih)
                var dw = iw * scale
                var dh = ih * scale
                ctx.drawImage(loadedSrc, (w - dw) / 2, (h - dh) / 2, dw, dh)
                ctx.restore()
            }
        }

        Column {
            visible: root.imagePath === ""
            anchors.centerIn: parent
            spacing: 4
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "\uf03e"
                color: Theme.uiAccent
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: root.sizeMode === "2x1" ? 20 : 28
            }
            Text {
                visible: !root.previewMode
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Tap to choose photo"
                color: Theme.uiTextDim
                font.family: "sans-serif"
                font.pixelSize: 11
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: previewRoot
    required property var host

    anchors.fill: parent
    radius: host.r18
    color: host.cSurf52
    border.width: 2
    border.color: host.cMangaBorder
    clip: false

    rotation: host.fxHeavy ? host.previewTilt : 0
    scale: host.fxHeavy ? host.previewFlyScale : 1.0
    transformOrigin: Item.Center
    transform: Translate {
        x: previewRoot.host.fxHeavy ? Math.round(previewRoot.host.previewFlyX) : 0
    }

    readonly property var curItem: host.selectedItem
    readonly property string previewMode: {
        if (!curItem) return "none"
        if (host.studioPeekData || host.studioPeekLoading) return "peek"
        if (curItem.category === "image") return "image"
        if (curItem.category === "code" || curItem.category === "text") return "text"
        return "telemetry"
    }

    readonly property var quickActions: [
        { label: "Copy",   icon: "\uf0c5", danger: false, kind: "copy" },
        { label: "Cut",    icon: "\uf0c4", danger: false, kind: "cut" },
        { label: "Path",   icon: "\uf0c1", danger: false, kind: "path" },
        { label: "Rename", icon: "\uf044", danger: false, kind: "rename" },
        { label: "Trash",  icon: "\uf1f8", danger: true,  kind: "trash" }
    ]

    function runQuickAction(kind) {
        if (kind === "copy") host.copyOrCutTargets("copy")
        else if (kind === "cut") host.copyOrCutTargets("cut")
        else if (kind === "path") host.copyPathToSystem(false)
        else if (kind === "rename") host.startAction("rename")
        else if (kind === "trash") host.startAction("trash")
    }

    // GPU Speech Bubble Tail (0 Canvas.requestPaint)
    Item {
        visible: previewRoot.curItem !== null
        x: -7
        y: 0
        width: 14
        height: 14
        z: 5
        clip: false
        transform: Translate {
            y: Math.max(24, Math.min(previewRoot.height - 38, Math.round(previewRoot.host.speechPointerY - 7)))
        }
        Rectangle {
            anchors.centerIn: parent
            width: 11
            height: 11
            rotation: 45
            antialiasing: true
            color: previewRoot.host.cSurf85
            border.width: 2
            border.color: previewRoot.host.cMangaBorder
        }
        // Перекрытие внутренней половины ромба, чтобы он сливался с рамкой превью
        Rectangle {
            x: 7
            y: -2
            width: 8
            height: 18
            color: previewRoot.host.cSurf52
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10
        visible: previewRoot.curItem !== null

        // Заголовок файла
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                width: 38; height: 38; radius: previewRoot.host.r12
                color: previewRoot.host.cAccent14
                border.width: 1
                border.color: previewRoot.host.cAccent35
                Text {
                    anchors.centerIn: parent
                    text: previewRoot.host.iconFor(previewRoot.curItem)
                    textFormat: Text.PlainText
                    color: previewRoot.host.categoryColor(previewRoot.curItem)
                    font.family: previewRoot.host.fontMono
                    font.pixelSize: previewRoot.host.fs15
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: previewRoot.curItem ? previewRoot.curItem.name : ""
                    textFormat: Text.PlainText
                    color: previewRoot.host.cText
                    font.family: previewRoot.host.fontUi
                    font.pixelSize: previewRoot.host.fs13
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: {
                        const it = previewRoot.curItem
                        if (!it) return ""
                        const cat = (it.category || "file").toUpperCase()
                        return it.isDir ? "DIRECTORY" : (cat + "  •  " + (it.sizeText || "0 B"))
                    }
                    textFormat: Text.PlainText
                    color: previewRoot.host.cTextDim
                    font.family: previewRoot.host.fontMono
                    font.pixelSize: previewRoot.host.fs10
                    elide: Text.ElideRight
                }
            }
        }

        // Основная область превью — единый Loader (в памяти только активная ветка)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: previewRoot.host.r12
            color: previewRoot.host.cBg82
            border.width: 1
            border.color: previewRoot.host.cText08
            clip: true

            Loader {
                anchors.fill: parent
                anchors.margins: 8
                sourceComponent: {
                    const m = previewRoot.previewMode
                    if (m === "peek") return peekComp
                    if (m === "image") return imageComp
                    if (m === "text") return textComp
                    if (m === "telemetry") return telemetryComp
                    return null
                }
            }
        }

        // Быстрые действия
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: previewRoot.quickActions
                delegate: Rectangle {
                    id: qaBtn
                    required property var modelData
                    Layout.fillWidth: true
                    height: 30
                    radius: previewRoot.host.r10
                    color: qaM.containsMouse
                           ? (qaBtn.modelData.danger ? previewRoot.host.cDanger22 : previewRoot.host.cAccent18)
                           : previewRoot.host.cText06
                    border.width: 1
                    border.color: qaM.containsMouse
                                  ? (qaBtn.modelData.danger ? previewRoot.host.cDanger : previewRoot.host.accent)
                                  : previewRoot.host.cText08

                    Text {
                        anchors.centerIn: parent
                        text: qaBtn.modelData.icon
                        textFormat: Text.PlainText
                        color: qaM.containsMouse
                               ? (qaBtn.modelData.danger ? previewRoot.host.cDanger : previewRoot.host.accent)
                               : previewRoot.host.cText
                        font.family: previewRoot.host.fontMono
                        font.pixelSize: previewRoot.host.fs12
                    }
                    MouseArea {
                        id: qaM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: previewRoot.runQuickAction(qaBtn.modelData.kind)
                    }
                }
            }
        }

        // Кнопка Open / Edit
        Rectangle {
            Layout.fillWidth: true
            height: 34
            radius: previewRoot.host.r12
            color: openBtnM.containsMouse ? previewRoot.host.accent : previewRoot.host.cAccent20
            border.width: 1
            border.color: previewRoot.host.accent

            Text {
                anchors.centerIn: parent
                text: (previewRoot.curItem && previewRoot.curItem.isDir) ? "Open Folder  (Enter)" : "Open / Edit  (Enter)"
                textFormat: Text.PlainText
                color: openBtnM.containsMouse ? previewRoot.host.cOnAccent : previewRoot.host.cText
                font.family: previewRoot.host.fontUi
                font.pixelSize: previewRoot.host.fs12
                font.bold: true
            }
            MouseArea {
                id: openBtnM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: previewRoot.host.activateItem(previewRoot.curItem)
            }
        }
    }

    // --- 4 ленивые ветки превью ---
    Component {
        id: peekComp
        ColumnLayout {
            spacing: 8
            Text {
                visible: previewRoot.host.studioPeekLoading && !previewRoot.host.studioPeekData
                Layout.alignment: Qt.AlignCenter
                text: "Loading Studio Peek..."
                textFormat: Text.PlainText
                color: previewRoot.host.cTextDim
                font.family: previewRoot.host.fontMono
                font.pixelSize: previewRoot.host.fs11
            }
            ColumnLayout {
                visible: previewRoot.host.studioPeekData !== null
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: (previewRoot.host.studioPeekData && previewRoot.host.studioPeekData.title)
                          ? previewRoot.host.studioPeekData.title : "Studio Peek"
                    textFormat: Text.PlainText
                    color: previewRoot.host.accent
                    font.family: previewRoot.host.fontMono
                    font.pixelSize: previewRoot.host.fs11
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: Boolean(previewRoot.host.studioPeekData && previewRoot.host.studioPeekData.summary)
                    text: (previewRoot.host.studioPeekData && previewRoot.host.studioPeekData.summary) || ""
                    textFormat: Text.PlainText
                    color: previewRoot.host.cText
                    font.family: previewRoot.host.fontUi
                    font.pixelSize: previewRoot.host.fs11
                    wrapMode: Text.Wrap
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    TextArea {
                        readOnly: true
                        selectByMouse: true
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        color: previewRoot.host.cTextDim
                        font.family: previewRoot.host.fontMono
                        font.pixelSize: previewRoot.host.fs10
                        background: null
                        text: {
                            const d = previewRoot.host.studioPeekData
                            if (!d) return ""
                            if (typeof d.preview === "string" && d.preview !== "") return d.preview
                            if (Array.isArray(d.lines)) return d.lines.join("\n")
                            return ""
                        }
                    }
                }
            }
        }
    }

    Component {
        id: imageComp
        Image {
            source: previewRoot.curItem
                    ? ("file://" + encodeURI(previewRoot.curItem.path).replace(/#/g, "%23").replace(/\?/g, "%3F"))
                    : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: true
            mipmap: false
            sourceSize.width: 560
            sourceSize.height: 560
        }
    }

    Component {
        id: textComp
        Item {
            Text {
                visible: previewRoot.host.previewLoading
                anchors.centerIn: parent
                text: "Loading preview..."
                textFormat: Text.PlainText
                color: previewRoot.host.cTextDim
                font.family: previewRoot.host.fontMono
                font.pixelSize: previewRoot.host.fs11
            }
            ScrollView {
                anchors.fill: parent
                visible: !previewRoot.host.previewLoading
                clip: true
                TextArea {
                    readOnly: true
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    text: previewRoot.host.previewText
                    color: previewRoot.host.cText
                    font.family: previewRoot.host.fontMono
                    font.pixelSize: previewRoot.host.fs10
                    background: null
                }
            }
        }
    }

    Component {
        id: telemetryComp
        Column {
            anchors.centerIn: parent
            width: parent ? parent.width - 16 : 240
            spacing: 8
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: previewRoot.host.iconFor(previewRoot.curItem)
                textFormat: Text.PlainText
                color: previewRoot.host.categoryColor(previewRoot.curItem)
                font.family: previewRoot.host.fontMono
                font.pixelSize: 42
                opacity: 0.85
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: previewRoot.curItem ? previewRoot.curItem.path : ""
                textFormat: Text.PlainText
                color: previewRoot.host.cTextDim
                font.family: previewRoot.host.fontMono
                font.pixelSize: previewRoot.host.fs9
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 4
                elide: Text.ElideMiddle
            }
        }
    }
}

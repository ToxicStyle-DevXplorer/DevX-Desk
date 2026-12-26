pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    id: dlTab
    required property var host
    required property var keyFocusTarget

    spacing: 10

    readonly property var dlModes: [
        { key: "best",       label: "Best Video" },
        { key: "4k",         label: "4K MP4" },
        { key: "1080p",      label: "1080p MP4" },
        { key: "audio_mp3",  label: "Audio MP3" },
        { key: "audio_opus", label: "Audio OPUS" },
        { key: "direct",     label: "Direct (aria2c)" }
    ]

    readonly property string missingDlHint: {
        if (!host.depsLoaded) return "";
        if (host.dlMode === "direct" && !host.deps.aria2c) return "sudo pacman -S aria2";
        if (host.dlMode !== "direct" && !host.deps["yt-dlp"]) return "sudo pacman -S yt-dlp";
        return "";
    }

    // Missing downloader CLI hint
    Rectangle {
        visible: dlTab.missingDlHint !== ""
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: dlTab.host.rad8
        color: dlTab.host.cWarning14
        border.width: 1
        border.color: dlTab.host.cWarning40

        Text {
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            text: "Downloader missing — click to copy: " + dlTab.missingDlHint
            textFormat: Text.PlainText; renderType: Text.QtRendering
            font.family: dlTab.host.fMono; font.pixelSize: dlTab.host.fs(9); font.bold: true
            color: dlTab.host.cWarning
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: dlTab.host.copyInstallCmd(dlTab.missingDlHint)
        }
    }

    // URL + Output Folder Card
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: urlCol.implicitHeight + 20
        radius: dlTab.host.rad12
        color: dlTab.host.cCard
        border.width: 1
        border.color: dlTab.host.dlUrl.trim() !== "" ? dlTab.host.cAccent38 : dlTab.host.cBorder

        ColumnLayout {
            id: urlCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            Text {
                text: "MEDIA / FILE URL (YOUTUBE · TIKTOK · INSTAGRAM · SOUNDCLOUD · DIRECT)"
                textFormat: Text.PlainText; renderType: Text.QtRendering
                font.family: dlTab.host.fMono; font.pixelSize: dlTab.host.fs(9); font.bold: true
                color: dlTab.host.cAccent
            }

            TextField {
                id: urlField
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                text: dlTab.host.dlUrl
                onTextEdited: dlTab.host.dlUrl = text
                placeholderText: "https://youtube.com/watch?v=... or drop a link anywhere"
                font.family: dlTab.host.fMono
                font.pixelSize: dlTab.host.fs(10)
                color: dlTab.host.cText
                placeholderTextColor: dlTab.host.cTextDim
                selectByMouse: true
                clip: true
                background: Rectangle {
                    radius: dlTab.host.rad8
                    color: dlTab.host.cElevated
                    border.width: 1
                    border.color: urlField.activeFocus ? dlTab.host.cAccent : dlTab.host.cBorder
                }
                onAccepted: dlTab.host.startCurrentTab()
                Keys.onEscapePressed: {
                    focus = false;
                    if (dlTab.keyFocusTarget) dlTab.keyFocusTarget.forceActiveFocus();
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: "SAVE TO"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: dlTab.host.fMono; font.pixelSize: dlTab.host.fs(9); font.bold: true
                    color: dlTab.host.cTextDim
                }
                TextField {
                    id: outDirField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    text: dlTab.host.dlOutDir
                    onTextEdited: dlTab.host.dlOutDir = text
                    placeholderText: "~/Downloads"
                    font.family: dlTab.host.fMono
                    font.pixelSize: dlTab.host.fs(10)
                    color: dlTab.host.cText
                    selectByMouse: true
                    background: Rectangle {
                        radius: dlTab.host.rad6
                        color: dlTab.host.cElevated
                        border.width: 1
                        border.color: outDirField.activeFocus ? dlTab.host.cAccent : dlTab.host.cBorder
                    }
                    Keys.onEscapePressed: {
                        focus = false;
                        if (dlTab.keyFocusTarget) dlTab.keyFocusTarget.forceActiveFocus();
                    }
                }
            }
        }
    }

    // Download Profile Grid
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: dlTab.host.rad12
        color: dlTab.host.cCard
        border.width: 1
        border.color: dlTab.host.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            Text {
                text: "DOWNLOAD PROFILE"
                textFormat: Text.PlainText; renderType: Text.QtRendering
                font.family: dlTab.host.fMono; font.pixelSize: dlTab.host.fs(9); font.bold: true
                color: dlTab.host.cTextDim
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: dlTab.dlModes
                    delegate: Rectangle {
                        id: dmChip
                        required property var modelData
                        readonly property bool sel: dlTab.host.dlMode === modelData.key
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: dlTab.host.rad8
                        color: sel ? dlTab.host.cAccent : dlTab.host.cElevated
                        border.width: 1
                        border.color: sel ? dlTab.host.cAccent : dlTab.host.cBorder
                        scale: dmMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: dlTab.host.allowAnims; NumberAnimation { duration: dlTab.host.dur(160); easing.type: Easing.OutBack } }

                        Text {
                            anchors.centerIn: parent
                            text: dmChip.modelData.label
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: dlTab.host.fMono; font.pixelSize: dlTab.host.fs(10); font.bold: dmChip.sel
                            color: dmChip.sel ? dlTab.host.cOnAccent : dlTab.host.cText
                        }
                        MouseArea {
                            id: dmMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: dlTab.host.dlMode = dmChip.modelData.key
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}

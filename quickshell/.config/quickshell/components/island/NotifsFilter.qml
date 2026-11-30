import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property bool expanded: false
    signal requestCollapse()
    property string filterId: "notifs"
    property string icon: NotifService.dndEnabled ? "󰂛" : "󰂚"
    property string label: "NOTIFS"

    property bool groupByApp: false
    property int replyingNotifId: -1
    property string replyDraft: ""

    readonly property bool anyPrivacyActive: SystemState.micActive || SystemState.camActive || SystemState.screenShareActive || SystemState.isRecording

    function onMiddleAction() {
        NotifService.toggleDnd();
    }

    function buildVisibleList() {
        let total = Math.min(10, NotifService.history.count);
        let out = [];
        if (!root.groupByApp) {
            for (let i = 0; i < total; i++) {
                let it = NotifService.history.get(i);
                out.push({
                    notifId: it.notifId,
                    appName: it.appName,
                    summary: it.summary,
                    body: it.body,
                    time: it.time,
                    hasReply: !!it.hasReply,
                    replyPlaceholder: it.replyPlaceholder || "Quick reply...",
                    count: 1
                });
            }
            return out;
        }
        let map = {};
        for (let i = 0; i < total; i++) {
            let it = NotifService.history.get(i);
            let k = it.appName || "System";
            if (!map[k]) {
                let entry = {
                    notifId: it.notifId,
                    appName: k,
                    summary: it.summary,
                    body: it.body,
                    time: it.time,
                    hasReply: !!it.hasReply,
                    replyPlaceholder: it.replyPlaceholder || "Quick reply...",
                    count: 1
                };
                map[k] = entry;
                out.push(entry);
            } else {
                map[k].count += 1;
            }
        }
        return out;
    }

    property Component compactView: Item {
        RowLayout {
            anchors.centerIn: parent
            spacing: 7

            Row {
                visible: root.anyPrivacyActive
                spacing: 4

                Rectangle {
                    visible: SystemState.camActive
                    width: 7; height: 7; radius: 4
                    color: "#EF4444"
                }
                Rectangle {
                    visible: SystemState.micActive
                    width: 7; height: 7; radius: 4
                    color: "#F59E0B"
                }
                Rectangle {
                    visible: SystemState.screenShareActive || SystemState.isRecording
                    width: 7; height: 7; radius: 4
                    color: "#8B5CF6"
                }
            }

            Text {
                text: NotifService.dndEnabled ? "󰂛" : "󰂚"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: NotifService.dndEnabled ? "#F43F5E" : (NotifService.history.count > 0 ? Theme.accentPrimary : Theme.textSecondary)
            }

            Text {
                text: NotifService.dndEnabled
                      ? "DND ACTIVE"
                      : (NotifService.history.count > 0
                         ? (NotifService.history.get(0).appName.toUpperCase() + ": " + (NotifService.history.get(0).summary || NotifService.history.get(0).body))
                         : (root.anyPrivacyActive ? "PRIVACY ACTIVE" : "NO ALERTS"))
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
                Layout.maximumWidth: 210
            }
        }
    }

    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Row {
                    spacing: 4
                    Rectangle {
                        visible: SystemState.camActive
                        height: 16; width: camRow.implicitWidth + 8; radius: 5
                        color: Qt.rgba(0.94, 0.27, 0.27, 0.22)
                        border.width: 1; border.color: "#EF4444"
                        Row {
                            id: camRow; anchors.centerIn: parent; spacing: 3
                            Text { text: "󰄀"; font.family: Theme.fontMono; font.pixelSize: 9; color: "#EF4444" }
                            Text { text: "CAM"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#FCA5A5" }
                        }
                    }
                    Rectangle {
                        visible: SystemState.micActive
                        height: 16; width: micRow.implicitWidth + 8; radius: 5
                        color: Qt.rgba(0.96, 0.62, 0.04, 0.22)
                        border.width: 1; border.color: "#F59E0B"
                        Row {
                            id: micRow; anchors.centerIn: parent; spacing: 3
                            Text { text: "󰍬"; font.family: Theme.fontMono; font.pixelSize: 9; color: "#F59E0B" }
                            Text { text: "MIC"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#FCD34D" }
                        }
                    }
                    Rectangle {
                        visible: SystemState.screenShareActive || SystemState.isRecording
                        height: 16; width: scrRow.implicitWidth + 8; radius: 5
                        color: Qt.rgba(0.55, 0.36, 0.96, 0.22)
                        border.width: 1; border.color: "#8B5CF6"
                        Row {
                            id: scrRow; anchors.centerIn: parent; spacing: 3
                            Text { text: "󰍹"; font.family: Theme.fontMono; font.pixelSize: 9; color: "#A78BFA" }
                            Text { text: "CAST"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#DDD6FE" }
                        }
                    }
                    Text {
                        visible: !root.anyPrivacyActive
                        text: "󰒘 SENSORS IDLE"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.textSecondary
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: focusTxt.implicitWidth + 10
                    radius: 5
                    color: SystemState.cfgAutoDndEnabled ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1; border.color: Theme.borderDefault
                    Text {
                        id: focusTxt; anchors.centerIn: parent
                        text: SystemState.cfgAutoDndEnabled ? "SCHED ON" : "SCHED"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: SystemState.cfgAutoDndEnabled ? Theme.bgBase : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SystemState.cfgAutoDndEnabled = !SystemState.cfgAutoDndEnabled;
                            if (SystemState.cfgAutoDndEnabled) SystemState.checkAutoDndSchedule();
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: grpTxt.implicitWidth + 10
                    radius: 5
                    color: root.groupByApp ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1; border.color: Theme.borderDefault
                    Text {
                        id: grpTxt; anchors.centerIn: parent
                        text: root.groupByApp ? "GROUPED" : "ALL"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: root.groupByApp ? Theme.bgBase : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: root.groupByApp = !root.groupByApp
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: dndTxt.implicitWidth + 10
                    radius: 5
                    color: NotifService.dndEnabled ? "#F43F5E" : Theme.bgElevated
                    border.width: 1; border.color: NotifService.dndEnabled ? "#F43F5E" : Theme.borderDefault
                    Text {
                        id: dndTxt; anchors.centerIn: parent
                        text: NotifService.dndEnabled ? "DND ON" : "DND"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: NotifService.dndEnabled ? "#FFFFFF" : Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: NotifService.toggleDnd()
                    }
                }

                Rectangle {
                    visible: NotifService.history.count > 0
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: clrTxt.implicitWidth + 10
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1; border.color: Theme.borderDefault
                    Text {
                        id: clrTxt; anchors.centerIn: parent
                        text: "CLEAR"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: "#F87171"
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.replyingNotifId = -1;
                            NotifService.clearHistory();
                        }
                    }
                }
            }

            ListView {
                id: notifList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: {
                    let _c = NotifService.history.count;
                    let _g = root.groupByApp;
                    return root.buildVisibleList();
                }

                delegate: Rectangle {
                    width: notifList.width
                    height: colItem.implicitHeight + 8
                    radius: 7
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: (root.replyingNotifId === modelData.notifId) ? Theme.accentPrimary : Theme.borderDefault

                    ColumnLayout {
                        id: colItem
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 4
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            Text {
                                text: modelData.appName.toUpperCase()
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: Theme.accentPrimary
                            }

                            Rectangle {
                                visible: modelData.count > 1
                                height: 13; width: cntBadge.implicitWidth + 6; radius: 4
                                color: Theme.accentPrimary
                                Text {
                                    id: cntBadge; anchors.centerIn: parent
                                    text: "+" + (modelData.count - 1)
                                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                    color: Theme.bgBase
                                }
                            }

                            Text {
                                text: modelData.summary ? (modelData.summary + (modelData.body ? " — " + modelData.body : "")) : modelData.body
                                font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.time
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.textSecondary
                            }

                            Rectangle {
                                visible: modelData.hasReply
                                Layout.preferredHeight: 15
                                Layout.preferredWidth: repLbl.implicitWidth + 8
                                radius: 4
                                color: (root.replyingNotifId === modelData.notifId) ? Theme.accentPrimary : Theme.bgCard
                                border.width: 1; border.color: Theme.accentPrimary
                                Text {
                                    id: repLbl; anchors.centerIn: parent
                                    text: "REPLY"
                                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                    color: (root.replyingNotifId === modelData.notifId) ? Theme.bgBase : Theme.accentPrimary
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.replyingNotifId === modelData.notifId) {
                                            root.replyingNotifId = -1;
                                        } else {
                                            root.replyingNotifId = modelData.notifId;
                                            root.replyDraft = "";
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: root.replyingNotifId === modelData.notifId
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22
                            radius: 5
                            color: Theme.bgBase
                            border.width: 1; border.color: Theme.accentPrimary

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6; anchors.rightMargin: 4
                                spacing: 4

                                TextInput {
                                    id: replyInput
                                    Layout.fillWidth: true
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textPrimary
                                    clip: true
                                    focus: visible
                                    onTextChanged: root.replyDraft = text
                                    Keys.onReturnPressed: {
                                        NotifService.sendInlineReply(modelData.notifId, text);
                                        text = "";
                                        root.replyingNotifId = -1;
                                    }
                                    Keys.onEscapePressed: root.replyingNotifId = -1

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: replyInput.text.length === 0
                                        text: modelData.replyPlaceholder
                                        font.family: Theme.fontMono; font.pixelSize: 9
                                        color: Theme.textSecondary
                                    }
                                }

                                Text {
                                    text: "↵"
                                    font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true
                                    color: Theme.accentPrimary
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            NotifService.sendInlineReply(modelData.notifId, replyInput.text);
                                            replyInput.text = "";
                                            root.replyingNotifId = -1;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: NotifService.history.count === 0
                    text: "INBOX CLEAN • NO MISSED EVENTS"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }
            }
        }
    }
}

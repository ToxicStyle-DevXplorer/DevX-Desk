import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "notifs"
    property string icon: unreadCount > 0 ? "󱅫" : "󰂚"
    property string label: "NOTIFS"
    property bool expanded: false
    signal requestCollapse()

    readonly property real expandedHeight: 168

    // --- Состояние вкладок и защиты поля быстрого ответа ---
    property string categoryFilter: "ALL" // "ALL", "CHAT", "SYS"
    property int replyingNotifId: -1
    readonly property bool hasActiveInput: replyingNotifId !== -1
    property bool _pendingSync: false

    property var notifItems: []
    readonly property int unreadCount: notifItems.length

    onReplyingNotifIdChanged: {
        if (replyingNotifId === -1 && _pendingSync) {
            _pendingSync = false;
            syncNotifs(true);
        }
    }

    function appGlyph(name) {
        let n = (name || "").toLowerCase();
        if (n.indexOf("telegram") !== -1) return "󰈎";
        if (n.indexOf("discord") !== -1) return "󰙯";
        if (n.indexOf("github") !== -1) return "󰊤";
        if (n.indexOf("spotify") !== -1 || n.indexOf("music") !== -1 || n.indexOf("mpv") !== -1) return "󰎆";
        if (n.indexOf("firefox") !== -1 || n.indexOf("zen") !== -1 || n.indexOf("chrom") !== -1) return "󰖟";
        if (n.indexOf("battery") !== -1 || n.indexOf("power") !== -1) return "󰂄";
        return "󰂚";
    }

    function isChatApp(name) {
        let n = (name || "").toLowerCase();
        return n.indexOf("telegram") !== -1 || n.indexOf("discord") !== -1 || n.indexOf("slack") !== -1 || n.indexOf("whatsapp") !== -1;
    }

    // Синхронизирует модель без уничтожения делегатов во время активного набора ответа
    function syncNotifs(force) {
        if (!force && root.replyingNotifId !== -1) {
            root._pendingSync = true;
            return;
        }
        let hist = NotifService.history;
        if (!hist) {
            root.notifItems = [];
            return;
        }
        let cnt = hist.count !== undefined ? hist.count : (hist.length || 0);
        let out = [];
        for (let i = 0; i < cnt; i++) {
            let item = hist.get ? hist.get(i) : hist[i];
            if (!item) continue;
            let app = item.appName || item.app || "System";
            if (root.categoryFilter === "CHAT" && !isChatApp(app)) continue;
            if (root.categoryFilter === "SYS" && isChatApp(app)) continue;
            out.push({
                nid: item.id !== undefined ? item.id : i,
                appName: app,
                summary: item.summary || "",
                body: item.body || "",
                timeStr: item.time || item.timeStr || "",
                urgency: item.urgency !== undefined ? item.urgency : 1,
                hasReply: !!item.hasReply
            });
        }
        root.notifItems = out;
    }

    function dismissItem(nid) {
        if (root.replyingNotifId === nid) root.replyingNotifId = -1;
        if (NotifService.dismiss) {
            NotifService.dismiss(nid);
        } else if (NotifService.remove) {
            NotifService.remove(nid);
        }
        root.notifItems = root.notifItems.filter(x => x.nid !== nid);
    }

    function clearAllNotifs() {
        root.replyingNotifId = -1;
        if (NotifService.clearAll) {
            NotifService.clearAll();
        } else if (NotifService.history && NotifService.history.clear) {
            NotifService.history.clear();
        }
        root.notifItems = [];
    }

    function onMiddleAction() {
        clearAllNotifs();
    }

    Connections {
        target: NotifService
        function onLastNotifSeqChanged() { root.syncNotifs(false); }
    }

    Timer {
        interval: 2000
        running: root.expanded
        repeat: true
        triggeredOnStart: true
        onTriggered: root.syncNotifs(false)
    }

    Component.onCompleted: syncNotifs(true)

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (СЧЁТЧИК + ПОСЛЕДНИЙ ЗАГОЛОВОК / СТАТУС ЗАПИСИ)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: SystemState.isRecording || SystemState.screenShareActive
            height: 14
            width: recBadge.implicitWidth + 6
            radius: 4
            color: Qt.rgba(0.96, 0.25, 0.37, 0.22)
            border.width: 1
            border.color: "#F43F5E"

            Text {
                id: recBadge
                anchors.centerIn: parent
                text: "REC"
                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                color: "#FCA5A5"
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(136, implicitWidth)
            elide: Text.ElideRight
            text: root.unreadCount > 0
                  ? (root.notifItems[0].appName + ": " + (root.notifItems[0].summary || root.notifItems[0].body))
                  : "NO NEW ALERTS"
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: root.unreadCount > 0
            color: root.unreadCount > 0 ? Theme.textPrimary : Theme.textSecondary
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.unreadCount > 0
            height: 14
            width: cntTxt.implicitWidth + 6
            radius: 4
            color: Theme.accentPrimary

            Text {
                id: cntTxt
                anchors.centerIn: parent
                text: String(root.unreadCount)
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.bgBase
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ФИЛЬТРЫ КАТЕГОРИЙ + СПИСОК С INLINE REPLY)
    // =========================================================================
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // Верхняя панель фильтров и очистки
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: ["ALL", "CHAT", "SYS"]
                    delegate: Rectangle {
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: catTxt.implicitWidth + 10
                        radius: 5
                        color: root.categoryFilter === modelData ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: root.categoryFilter === modelData ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: catTxt
                            anchors.centerIn: parent
                            text: modelData
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: root.categoryFilter === modelData ? Theme.bgBase : Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.replyingNotifId = -1;
                                root.categoryFilter = modelData;
                                root.syncNotifs(true);
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.unreadCount + " INBOX"
                    font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                }

                Rectangle {
                    visible: root.unreadCount > 0
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: clrTxt.implicitWidth + 10
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: "#F43F5E"

                    Text {
                        id: clrTxt
                        anchors.centerIn: parent
                        text: "CLEAR ALL"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: "#FCA5A5"
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.clearAllNotifs()
                    }
                }
            }

            // Список уведомлений (показывает последние 4 без уничтожения активного поля ответа)
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                    visible: root.notifItems.length === 0
                    anchors.centerIn: parent
                    text: "󰂛 INBOX ZERO"
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: Theme.textSecondary
                }

                ColumnLayout {
                    visible: root.notifItems.length > 0
                    anchors.fill: parent
                    spacing: 4

                    Repeater {
                        model: root.notifItems.slice(0, 3)
                        delegate: Rectangle {
                            id: notifCard
                            property bool isReplying: root.replyingNotifId === modelData.nid
                            Layout.fillWidth: true
                            Layout.preferredHeight: isReplying ? 56 : 34
                            radius: 7
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: isReplying ? Theme.accentPrimary : (modelData.urgency === 2 ? "#F43F5E" : Theme.borderDefault)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 7; anchors.rightMargin: 6; anchors.topMargin: 3; anchors.bottomMargin: 3
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: root.appGlyph(modelData.appName)
                                        font.family: Theme.fontMono; font.pixelSize: 12
                                        color: modelData.urgency === 2 ? "#F43F5E" : Theme.accentPrimary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text {
                                                text: modelData.appName.toUpperCase()
                                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                                color: Theme.accentPrimary
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: modelData.summary
                                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                                color: Theme.textPrimary
                                            }
                                        }

                                        Text {
                                            visible: modelData.body.length > 0
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.body
                                            font.family: Theme.fontMono; font.pixelSize: 7
                                            color: Theme.textSecondary
                                        }
                                    }

                                    // Кнопка REPLY (если уведомление поддерживает inline reply)
                                    Rectangle {
                                        visible: modelData.hasReply
                                        Layout.preferredHeight: 16
                                        Layout.preferredWidth: 36
                                        radius: 4
                                        color: notifCard.isReplying ? Theme.accentPrimary : Theme.bgCard
                                        border.width: 1
                                        border.color: Theme.accentPrimary

                                        Text {
                                            anchors.centerIn: parent
                                            text: "REPLY"
                                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                            color: notifCard.isReplying ? Theme.bgBase : Theme.accentPrimary
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.replyingNotifId = notifCard.isReplying ? -1 : modelData.nid;
                                            }
                                        }
                                    }

                                    // Закрыть одно уведомление
                                    Rectangle {
                                        Layout.preferredHeight: 16
                                        Layout.preferredWidth: 16
                                        radius: 4
                                        color: Theme.bgCard
                                        border.width: 1
                                        border.color: Theme.borderDefault

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                            color: Theme.textSecondary
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.dismissItem(modelData.nid)
                                        }
                                    }
                                }

                                // Поле быстрого ответа
                                Rectangle {
                                    visible: notifCard.isReplying
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 20
                                    radius: 4
                                    color: Theme.bgCard
                                    border.width: 1
                                    border.color: Theme.accentPrimary

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6; anchors.rightMargin: 5
                                        spacing: 4

                                        TextInput {
                                            id: inlineReplyInput
                                            Layout.fillWidth: true
                                            font.family: Theme.fontMono; font.pixelSize: 8
                                            color: Theme.textPrimary
                                            clip: true
                                            focus: notifCard.isReplying
                                            Keys.onReturnPressed: {
                                                if (text.trim().length > 0) {
                                                    NotifService.sendInlineReply(modelData.nid, text.trim());
                                                    text = "";
                                                    root.replyingNotifId = -1;
                                                    root.dismissItem(modelData.nid);
                                                }
                                            }
                                            Keys.onEscapePressed: root.replyingNotifId = -1

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: inlineReplyInput.text.length === 0
                                                text: "Type reply and press Enter..."
                                                font.family: Theme.fontMono; font.pixelSize: 7
                                                color: Theme.textSecondary
                                            }
                                        }

                                        Text {
                                            text: "↵"
                                            font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                            color: Theme.accentPrimary
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (inlineReplyInput.text.trim().length > 0) {
                                                        NotifService.sendInlineReply(modelData.nid, inlineReplyInput.text.trim());
                                                        inlineReplyInput.text = "";
                                                        root.replyingNotifId = -1;
                                                        root.dismissItem(modelData.nid);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
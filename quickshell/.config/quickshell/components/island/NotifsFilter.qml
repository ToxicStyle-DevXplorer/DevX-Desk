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
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Адаптивная высота: 146 базовый (без пустоты снизу) -> 168 при ответе ---
    readonly property real expandedHeight: replyingNotifId !== -1 ? 168 : 146

    // --- Состояние вкладок и защиты поля быстрого ответа ---
    property string categoryFilter: "ALL" // "ALL", "CHAT", "SYS"
    property int replyingNotifId: -1
    readonly property bool hasActiveInput: replyingNotifId !== -1
    property bool _pendingSync: false

    // Кэшированные данные для compactView (чтобы не дёргать ListModel на каждый биндинг)
    property int unreadCount: 0
    property string latestTitle: "NO NEW ALERTS"

    // Модель только для видимых карточек (макс. 3) — предотвращает пересоздание делегатов
    ListModel { id: visibleNotifsModel }

    // Предкомпилированные RegExp (быстрее множества indexOf при переборе истории)
    readonly property var _chatRegex: /telegram|ayugram|discord|slack|whatsapp|thunderbird|mail/i
    readonly property var _glyphRules: [
        { re: /telegram|ayugram/i,      glyph: "󰈎" },
        { re: /discord/i,               glyph: "󰙯" },
        { re: /github/i,                glyph: "󰊤" },
        { re: /spotify|music|mpv/i,     glyph: "󰎆" },
        { re: /firefox|zen|chrom/i,     glyph: "󰖟" },
        { re: /battery|power/i,         glyph: "󰂄" },
        { re: /screenshot|grim|slurp/i, glyph: "󰄀" },
        { re: /kdeconnect|phone/i,      glyph: "󰄜" }
    ]

    onExpandedChanged: {
        if (expanded) {
            syncNotifs(false);
        } else if (replyingNotifId !== -1) {
            replyingNotifId = -1;
        }
    }

    onReplyingNotifIdChanged: {
        if (replyingNotifId === -1 && _pendingSync) {
            _pendingSync = false;
            syncNotifs(true);
        }
    }

    function appGlyph(name) {
        if (!name) return "󰂚";
        for (let i = 0; i < _glyphRules.length; i++) {
            if (_glyphRules[i].re.test(name)) return _glyphRules[i].glyph;
        }
        return "󰂚";
    }

    function isChatApp(name) {
        return !!name && _chatRegex.test(name);
    }

    // Синхронизирует ListModel без пересоздания делегатов и без срыва ввода
    function syncNotifs(force) {
        if (!force && root.replyingNotifId !== -1) {
            root._pendingSync = true;
            return;
        }
        let hist = NotifService.history;
        if (!hist) {
            visibleNotifsModel.clear();
            root.unreadCount = 0;
            root.latestTitle = "NO NEW ALERTS";
            return;
        }

        let cnt = hist.count !== undefined ? hist.count : (hist.length || 0);
        let filteredCount = 0;
        let firstTitle = "";
        let topItems = [];

        for (let i = 0; i < cnt; i++) {
            let item = hist.get ? hist.get(i) : hist[i];
            if (!item) continue;

            let app = item.appName || item.app || "System";
            let chat = isChatApp(app);
            if (root.categoryFilter === "CHAT" && !chat) continue;
            if (root.categoryFilter === "SYS" && chat) continue;

            let summary = item.summary || "";
            let body = item.body || "";
            if (filteredCount === 0) {
                firstTitle = app + ": " + (summary || body);
            }

            if (topItems.length < 3) {
                topItems.push({
                    nid: item.id !== undefined ? item.id : i,
                    appName: app,
                    glyph: appGlyph(app),
                    summary: summary,
                    body: body,
                    timeStr: item.time || item.timeStr || "",
                    urgency: item.urgency !== undefined ? item.urgency : 1,
                    hasReply: !!item.hasReply
                });
            }
            filteredCount++;
        }

        root.unreadCount = filteredCount;
        root.latestTitle = filteredCount > 0 ? firstTitle : "NO NEW ALERTS";

        // Точечное обновление ListModel (сохраняет существующие QML-элементы)
        while (visibleNotifsModel.count > topItems.length) {
            visibleNotifsModel.remove(visibleNotifsModel.count - 1);
        }
        for (let j = 0; j < topItems.length; j++) {
            if (j < visibleNotifsModel.count) {
                visibleNotifsModel.set(j, topItems[j]);
            } else {
                visibleNotifsModel.append(topItems[j]);
            }
        }
    }

    function submitReply(nid, rawText) {
        let clean = (rawText || "").trim();
        if (clean.length === 0) return false;
        if (NotifService.sendInlineReply) {
            NotifService.sendInlineReply(nid, clean);
        }
        root.replyingNotifId = -1;
        dismissItem(nid);
        return true;
    }

    function dismissItem(nid) {
        if (root.replyingNotifId === nid) root.replyingNotifId = -1;
        if (NotifService.dismiss) {
            NotifService.dismiss(nid);
        } else if (NotifService.remove) {
            NotifService.remove(nid);
        }
        syncNotifs(true);
    }

    function clearAllNotifs() {
        root.replyingNotifId = -1;
        if (NotifService.clearAll) {
            NotifService.clearAll();
        } else if (NotifService.history && NotifService.history.clear) {
            NotifService.history.clear();
        }
        visibleNotifsModel.clear();
        root.unreadCount = 0;
        root.latestTitle = "NO NEW ALERTS";
        root.requestBurst("󰂛", "INBOX CLEARED", Theme.accentPrimary, 1800, "");
    }

    function onMiddleAction() {
        clearAllNotifs();
    }

    // Реактивное обновление только по сигналу сервиса (без фонового таймера)
    Connections {
        target: NotifService
        function onLastNotifSeqChanged() { root.syncNotifs(false); }
    }

    Component.onCompleted: syncNotifs(true)

    // =========================================================================
    // КОМПАКТНЫЙ ВИД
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
            text: root.latestTitle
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
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + 8

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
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
                                if (root.categoryFilter === modelData) return;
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

            // Список уведомлений
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: visibleNotifsModel.count === 0 ? 112 : cardsCol.implicitHeight

                Text {
                    visible: visibleNotifsModel.count === 0
                    anchors.centerIn: parent
                    text: "󰂛 INBOX ZERO"
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: Theme.textSecondary
                }

                ColumnLayout {
                    id: cardsCol
                    visible: visibleNotifsModel.count > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    spacing: 4

                    Repeater {
                        model: visibleNotifsModel
                        delegate: Rectangle {
                            id: notifCard
                            property bool isReplying: root.replyingNotifId === model.nid
                            Layout.fillWidth: true
                            Layout.preferredHeight: isReplying ? 56 : 34
                            radius: 7
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: isReplying ? Theme.accentPrimary : (model.urgency === 2 ? "#F43F5E" : Theme.borderDefault)

                            // Правый клик по карточке быстро закрывает уведомление
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.RightButton
                                onClicked: root.dismissItem(model.nid)
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 7; anchors.rightMargin: 6; anchors.topMargin: 3; anchors.bottomMargin: 3
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: model.glyph
                                        font.family: Theme.fontMono; font.pixelSize: 12
                                        color: model.urgency === 2 ? "#F43F5E" : Theme.accentPrimary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text {
                                                text: model.appName.toUpperCase()
                                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                                color: Theme.accentPrimary
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: model.summary
                                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                                color: Theme.textPrimary
                                            }
                                            Text {
                                                visible: model.timeStr.length > 0
                                                text: model.timeStr
                                                font.family: Theme.fontMono; font.pixelSize: 7
                                                color: Theme.textSecondary
                                            }
                                        }

                                        Text {
                                            visible: model.body.length > 0
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: model.body
                                            font.family: Theme.fontMono; font.pixelSize: 7
                                            color: Theme.textSecondary
                                        }
                                    }

                                    // Кнопка REPLY
                                    Rectangle {
                                        visible: model.hasReply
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
                                                root.replyingNotifId = notifCard.isReplying ? -1 : model.nid;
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
                                            onClicked: root.dismissItem(model.nid)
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
                                            onVisibleChanged: if (visible) forceActiveFocus()
                                            Keys.onReturnPressed: {
                                                if (root.submitReply(model.nid, text)) text = "";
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
                                                    if (root.submitReply(model.nid, inlineReplyInput.text)) {
                                                        inlineReplyInput.text = "";
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
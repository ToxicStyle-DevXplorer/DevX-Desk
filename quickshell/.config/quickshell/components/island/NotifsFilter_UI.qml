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
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: replyingNotifId !== -1
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: Theme.uiDur(145)
    readonly property int animSmooth: Theme.uiDur(260)

    // --- Адаптивная высота: 152 базовый -> 176 при быстром ответе ---
    readonly property real expandedHeight: replyingNotifId !== -1 ? 176 : 152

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
                    hasReply: !!item.hasReply,
                    isChat: chat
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
        root.requestBurst("󰂛", "INBOX CLEARED", Theme.uiAccent, 1800, "");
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
        spacing: root.gridGap

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: SystemState.isRecording || SystemState.screenShareActive
            height: 15
            width: recBadge.implicitWidth + 8
            radius: Theme.uiRad(5)
            color: Qt.alpha(Theme.uiDangerSolid, Theme.uiIsDark ? 0.22 : 0.14)
            border.width: 1
            border.color: Theme.uiDangerSolid

            Text {
                id: recBadge
                anchors.centerIn: parent
                text: "REC"
                font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                color: Theme.uiDanger
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(144, implicitWidth)
            elide: Text.ElideRight
            text: root.latestTitle
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: root.unreadCount > 0
            color: root.unreadCount > 0 ? Theme.uiText : Theme.uiTextDim
            Behavior on color { ColorAnimation { duration: root.animFast } }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: opacity > 0.01
            opacity: root.unreadCount > 0 ? 1.0 : 0.0
            height: 15
            width: cntTxt.implicitWidth + 8
            radius: Theme.uiRad(5)
            color: Theme.uiAccent
            Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

            Text {
                id: cntTxt
                anchors.centerIn: parent
                text: String(root.unreadCount)
                font.family: Theme.uiFontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.uiOnAccent
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            // Верхняя панель фильтров и очистки
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: ["ALL", "CHAT", "SYS"]
                    delegate: Rectangle {
                        id: catPill
                        Layout.preferredHeight: 21
                        Layout.preferredWidth: catTxt.implicitWidth + 14
                        radius: Theme.uiRad(7)
                        readonly property bool isSelected: root.categoryFilter === modelData
                        color: isSelected ? Theme.uiAccent : (catHover.hovered ? Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.14 : 0.10) : Theme.uiCard)
                        border.width: 1
                        border.color: (isSelected || catHover.hovered) ? Theme.uiAccent : Theme.uiBorder
                        scale: catMa.pressed ? 0.93 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                        Text {
                            id: catTxt
                            anchors.centerIn: parent
                            text: modelData
                            font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                            color: catPill.isSelected ? Theme.uiOnAccent : Theme.uiText
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        HoverHandler { id: catHover }
                        MouseArea {
                            id: catMa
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
                    font.family: Theme.uiFontMono; font.pixelSize: 8; color: Theme.uiTextDim
                }

                Rectangle {
                    enabled: root.unreadCount > 0
                    visible: opacity > 0.01
                    opacity: root.unreadCount > 0 ? 1.0 : 0.0
                    Layout.preferredHeight: 21
                    Layout.preferredWidth: clrTxt.implicitWidth + 14
                    radius: Theme.uiRad(7)
                    color: clrHover.hovered ? Qt.alpha(Theme.uiDangerSolid, 0.16) : Theme.uiCard
                    border.width: 1
                    border.color: Qt.alpha(Theme.uiDangerSolid, clrHover.hovered ? 0.9 : 0.55)
                    scale: clrMa.pressed ? 0.93 : 1.0

                    Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                    Text {
                        id: clrTxt
                        anchors.centerIn: parent
                        text: "CLEAR ALL"
                        font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.uiDanger
                    }

                    HoverHandler { id: clrHover }
                    MouseArea {
                        id: clrMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.clearAllNotifs()
                    }
                }
            }

            // Список уведомлений
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: visibleNotifsModel.count === 0 ? 114 : cardsCol.implicitHeight

                Text {
                    visible: opacity > 0.01
                    opacity: visibleNotifsModel.count === 0 ? 1.0 : 0.0
                    anchors.centerIn: parent
                    text: "󰂛  INBOX ZERO"
                    font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true
                    color: Theme.uiTextDim
                    Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                }

                ColumnLayout {
                    id: cardsCol
                    enabled: visibleNotifsModel.count > 0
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
                            Layout.preferredHeight: isReplying ? 60 : 36
                            radius: Theme.uiRad(9)
                            color: cardHover.hovered ? Qt.tint(Theme.uiCard, Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.08 : 0.06)) : Theme.uiCard
                            border.width: 1
                            border.color: isReplying ? Theme.uiAccent
                                          : (model.urgency === 2 ? Theme.uiDangerSolid
                                             : (cardHover.hovered ? Qt.alpha(Theme.uiAccent, 0.48) : Theme.uiBorder))
                            scale: cardDismissMa.pressed ? 0.985 : 1.0
                            clip: true

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                            // Чистый вертикальный цветовой маркер категории слева
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 2.5
                                color: model.urgency === 2
                                       ? Theme.uiDangerSolid
                                       : (model.isChat ? Theme.uiAccent : Qt.alpha(Theme.uiTextDim, 0.45))
                            }

                            HoverHandler { id: cardHover }

                            // Правый клик по карточке быстро закрывает уведомление
                            MouseArea {
                                id: cardDismissMa
                                anchors.fill: parent
                                acceptedButtons: Qt.RightButton
                                onClicked: root.dismissItem(model.nid)
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9; anchors.rightMargin: 7; anchors.topMargin: 4; anchors.bottomMargin: 4
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.gridGap

                                    Text {
                                        text: model.glyph
                                        font.family: Theme.uiFontMono; font.pixelSize: 12
                                        color: model.urgency === 2 ? Theme.uiDangerSolid : Theme.uiAccent
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 5
                                            Text {
                                                text: model.appName.toUpperCase()
                                                font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                                                color: model.urgency === 2 ? Theme.uiDanger : Theme.uiAccent
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: model.summary
                                                font.family: Theme.uiFontDisplay; font.pixelSize: 8; font.bold: true
                                                color: Theme.uiText
                                            }
                                            Text {
                                                visible: model.timeStr.length > 0
                                                text: model.timeStr
                                                font.family: Theme.uiFontMono; font.pixelSize: 7
                                                color: Theme.uiTextDim
                                            }
                                        }

                                        Text {
                                            visible: model.body.length > 0
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: model.body
                                            font.family: Theme.uiFontDisplay; font.pixelSize: 8
                                            color: Theme.uiTextDim
                                        }
                                    }

                                    // Кнопка REPLY
                                    Rectangle {
                                        visible: model.hasReply
                                        Layout.preferredHeight: 19
                                        Layout.preferredWidth: 40
                                        radius: Theme.uiRad(6)
                                        color: notifCard.isReplying ? Theme.uiAccent : (replyHover.hovered ? Qt.alpha(Theme.uiAccent, 0.16) : Theme.uiElevated)
                                        border.width: 1
                                        border.color: Theme.uiAccent
                                        scale: replyMa.pressed ? 0.92 : 1.0

                                        Behavior on color { ColorAnimation { duration: root.animFast } }
                                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "REPLY"
                                            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                                            color: notifCard.isReplying ? Theme.uiOnAccent : Theme.uiAccent
                                            Behavior on color { ColorAnimation { duration: root.animFast } }
                                        }

                                        HoverHandler { id: replyHover }
                                        MouseArea {
                                            id: replyMa
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.replyingNotifId = notifCard.isReplying ? -1 : model.nid;
                                            }
                                        }
                                    }

                                    // Закрыть одно уведомление
                                    Rectangle {
                                        Layout.preferredHeight: 19
                                        Layout.preferredWidth: 19
                                        radius: Theme.uiRad(6)
                                        color: closeHover.hovered ? Qt.alpha(Theme.uiDangerSolid, 0.16) : Theme.uiElevated
                                        border.width: 1
                                        border.color: closeHover.hovered ? Theme.uiDangerSolid : Theme.uiBorder
                                        scale: closeMa.pressed ? 0.90 : 1.0

                                        Behavior on color { ColorAnimation { duration: root.animFast } }
                                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                                            color: closeHover.hovered ? Theme.uiDanger : Theme.uiTextDim
                                            Behavior on color { ColorAnimation { duration: root.animFast } }
                                        }

                                        HoverHandler { id: closeHover }
                                        MouseArea {
                                            id: closeMa
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.dismissItem(model.nid)
                                        }
                                    }
                                }

                                // Поле быстрого ответа
                                Rectangle {
                                    enabled: notifCard.isReplying
                                    visible: notifCard.isReplying
                                    opacity: notifCard.isReplying ? 1.0 : 0.0
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: notifCard.isReplying ? 21 : 0
                                    radius: Theme.uiRad(6)
                                    color: Theme.uiElevated
                                    border.width: 1
                                    border.color: inlineReplyInput.activeFocus ? Theme.uiAccent : Theme.uiBorder
                                    clip: true

                                    Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }
                                    Behavior on border.color { ColorAnimation { duration: root.animFast } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 7; anchors.rightMargin: 3
                                        spacing: 4

                                        TextInput {
                                            id: inlineReplyInput
                                            Layout.fillWidth: true
                                            font.family: Theme.uiFontDisplay; font.pixelSize: 8
                                            color: Theme.uiText
                                            selectionColor: Theme.uiAccent
                                            selectedTextColor: Theme.uiOnAccent
                                            clip: true
                                            enabled: notifCard.isReplying
                                            focus: notifCard.isReplying
                                            onVisibleChanged: {
                                                if (visible) forceActiveFocus();
                                                else focus = false;
                                            }
                                            Keys.onReturnPressed: {
                                                if (root.submitReply(model.nid, text)) text = "";
                                            }
                                            Keys.onEscapePressed: root.replyingNotifId = -1

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: inlineReplyInput.text.length === 0
                                                text: "Type reply and press Enter..."
                                                font.family: Theme.uiFontDisplay; font.pixelSize: 8
                                                color: Theme.uiTextDim
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 18
                                            Layout.preferredHeight: 16
                                            radius: Theme.uiRad(5)
                                            color: sendHover.hovered ? Qt.alpha(Theme.uiAccent, 0.18) : "transparent"
                                            scale: sendMa.pressed ? 0.90 : 1.0

                                            Behavior on color { ColorAnimation { duration: root.animFast } }
                                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: "↵"
                                                font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true
                                                color: Theme.uiAccent
                                            }

                                            HoverHandler { id: sendHover }
                                            MouseArea {
                                                id: sendMa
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

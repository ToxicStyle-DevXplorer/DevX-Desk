pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property var sty: Theme.resolveStyle("island")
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
    readonly property int animFast: root.sty.dur(145)
    readonly property int animSmooth: root.sty.dur(260)

    // --- Адаптивная высота: 152 базовый -> 176 при быстром ответе ---
    readonly property real expandedHeight: replyingNotifId !== -1 ? 176 : 152

    // --- Статичная модель категорий ---
    readonly property var categoryTabs: ["ALL", "CHAT", "SYS"]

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

    Component.onDestruction: replyingNotifId = -1

    function appGlyph(name: string): string {
        if (!name) return "󰂚";
        for (let i = 0; i < _glyphRules.length; i++) {
            if (_glyphRules[i].re.test(name)) return _glyphRules[i].glyph;
        }
        return "󰂚";
    }

    function isChatApp(name: string): bool {
        return !!name && _chatRegex.test(name);
    }

    // Синхронизирует ListModel без пересоздания делегатов и без срыва ввода
    function syncNotifs(force: bool): void {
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

        let cnt = hist.count !== undefined ? hist.count : 0;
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
                    nid: item.notifId !== undefined ? item.notifId : (item.id !== undefined ? item.id : i),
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

    function submitReply(nid: int, rawText: string): bool {
        let clean = (rawText || "").trim();
        if (clean.length === 0) return false;
        if (NotifService.sendInlineReply) {
            NotifService.sendInlineReply(nid, clean);
        }
        root.replyingNotifId = -1;
        dismissItem(nid);
        return true;
    }

    function dismissItem(nid: int): void {
        if (root.replyingNotifId === nid) root.replyingNotifId = -1;
        if (typeof NotifService.dismissById === "function") {
            NotifService.dismissById(nid);
        }
        if (NotifService.history) {
            for (let i = NotifService.history.count - 1; i >= 0; i--) {
                const h = NotifService.history.get(i);
                if (h && h.notifId === nid) {
                    NotifService.history.remove(i);
                    break;
                }
            }
        }
        syncNotifs(true);
    }

    function clearAllNotifs(): void {
        root.replyingNotifId = -1;
        if (typeof NotifService.clearHistory === "function") {
            NotifService.clearHistory();
        } else if (NotifService.history && typeof NotifService.history.clear === "function") {
            NotifService.history.clear();
        }
        visibleNotifsModel.clear();
        root.unreadCount = 0;
        root.latestTitle = "NO NEW ALERTS";
        root.requestBurst("󰂛", "INBOX CLEARED", root.sty.accent, 1800, "");
    }

    function onMiddleAction(): void {
        clearAllNotifs();
    }

    // Реактивное обновление только по сигналу сервиса (без фонового таймера)
    Connections {
        target: NotifService
        function onLastNotifSeqChanged(): void { root.syncNotifs(false); }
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
            radius: root.sty.rad(5)
            color: Qt.alpha(root.sty.dangerSolid, root.sty.isDark ? 0.22 : 0.14)
            border.width: 1
            border.color: root.sty.dangerSolid

            Text {
                id: recBadge
                anchors.centerIn: parent
                text: "REC"
                textFormat: Text.PlainText
                font.family: root.sty.fontMono; font.pixelSize: 7; font.bold: true
                color: root.sty.danger
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(144, implicitWidth)
            elide: Text.ElideRight
            text: root.latestTitle
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: root.unreadCount > 0
            color: root.unreadCount > 0 ? root.sty.text : root.sty.textDim
            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: opacity > 0.01
            opacity: root.unreadCount > 0 ? 1.0 : 0.0
            height: 15
            width: cntTxt.implicitWidth + 8
            radius: root.sty.rad(5)
            color: root.sty.accent
            Behavior on opacity { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

            Text {
                id: cntTxt
                anchors.centerIn: parent
                text: String(root.unreadCount)
                textFormat: Text.PlainText
                font.family: root.sty.fontMono
                font.pixelSize: 8
                font.bold: true
                color: root.sty.onAccent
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
                    model: root.categoryTabs
                    delegate: Rectangle {
                        id: catPill
                        required property string modelData
                        Layout.preferredHeight: 21
                        Layout.preferredWidth: catTxt.implicitWidth + 14
                        radius: root.sty.rad(7)
                        readonly property bool isSelected: root.categoryFilter === modelData
                        color: isSelected ? root.sty.accent : (catHover.hovered ? Qt.alpha(root.sty.accent, root.sty.isDark ? 0.14 : 0.10) : root.sty.card)
                        border.width: 1
                        border.color: (isSelected || catHover.hovered) ? root.sty.accent : root.sty.border
                        scale: catMa.pressed ? 0.93 : 1.0

                        Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                        Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                        Text {
                            id: catTxt
                            anchors.centerIn: parent
                            text: catPill.modelData
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true
                            color: catPill.isSelected ? root.sty.onAccent : root.sty.text
                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                        }

                        HoverHandler { id: catHover; enabled: root.isCurrentTab }
                        MouseArea {
                            id: catMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.categoryFilter === catPill.modelData) return;
                                root.replyingNotifId = -1;
                                root.categoryFilter = catPill.modelData;
                                root.syncNotifs(true);
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.unreadCount + " INBOX"
                    textFormat: Text.PlainText
                    font.family: root.sty.fontMono; font.pixelSize: 8; color: root.sty.textDim
                }

                Rectangle {
                    enabled: root.unreadCount > 0
                    visible: opacity > 0.01
                    opacity: root.unreadCount > 0 ? 1.0 : 0.0
                    Layout.preferredHeight: 21
                    Layout.preferredWidth: clrTxt.implicitWidth + 14
                    radius: root.sty.rad(7)
                    color: clrHover.hovered ? Qt.alpha(root.sty.dangerSolid, 0.16) : root.sty.card
                    border.width: 1
                    border.color: Qt.alpha(root.sty.dangerSolid, clrHover.hovered ? 0.9 : 0.55)
                    scale: clrMa.pressed ? 0.93 : 1.0

                    Behavior on opacity { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }
                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                    Text {
                        id: clrTxt
                        anchors.centerIn: parent
                        text: "CLEAR ALL"
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true
                        color: root.sty.danger
                    }

                    HoverHandler { id: clrHover; enabled: root.isCurrentTab && root.unreadCount > 0 }
                    MouseArea {
                        id: clrMa
                        anchors.fill: parent
                        hoverEnabled: false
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
                    textFormat: Text.PlainText
                    font.family: root.sty.fontMono; font.pixelSize: 10; font.bold: true
                    color: root.sty.textDim
                    Behavior on opacity { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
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
                            required property int nid
                            required property string appName
                            required property string glyph
                            required property string summary
                            required property string body
                            required property string timeStr
                            required property int urgency
                            required property bool hasReply
                            required property bool isChat

                            readonly property bool isReplying: root.replyingNotifId === nid
                            Layout.fillWidth: true
                            Layout.preferredHeight: isReplying ? 60 : 36
                            radius: root.sty.rad(9)
                            color: cardHover.hovered ? Qt.tint(root.sty.card, Qt.alpha(root.sty.accent, root.sty.isDark ? 0.08 : 0.06)) : root.sty.card
                            border.width: 1
                            border.color: isReplying ? root.sty.accent
                                          : (urgency === 2 ? root.sty.dangerSolid
                                             : (cardHover.hovered ? Qt.alpha(root.sty.accent, 0.48) : root.sty.border))
                            scale: cardDismissMa.pressed ? 0.985 : 1.0

                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            // Чистый вертикальный цветовой маркер категории слева (без clip: true)
                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 1.5
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                width: 2.5
                                radius: 1.25
                                color: notifCard.urgency === 2
                                       ? root.sty.dangerSolid
                                       : (notifCard.isChat ? root.sty.accent : Qt.alpha(root.sty.textDim, 0.45))
                            }

                            HoverHandler { id: cardHover; enabled: root.isCurrentTab }

                            // Правый клик по карточке быстро закрывает уведомление
                            MouseArea {
                                id: cardDismissMa
                                anchors.fill: parent
                                hoverEnabled: false
                                acceptedButtons: Qt.RightButton
                                onClicked: root.dismissItem(notifCard.nid)
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9; anchors.rightMargin: 7; anchors.topMargin: 4; anchors.bottomMargin: 4
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.gridGap

                                    Text {
                                        text: notifCard.glyph
                                        textFormat: Text.PlainText
                                        font.family: root.sty.fontMono; font.pixelSize: 12
                                        color: notifCard.urgency === 2 ? root.sty.dangerSolid : root.sty.accent
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 5
                                            Text {
                                                text: notifCard.appName.toUpperCase()
                                                textFormat: Text.PlainText
                                                font.family: root.sty.fontMono; font.pixelSize: 7; font.bold: true
                                                color: notifCard.urgency === 2 ? root.sty.danger : root.sty.accent
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: notifCard.summary
                                                textFormat: Text.PlainText
                                                font.family: root.sty.fontDisplay; font.pixelSize: 8; font.bold: true
                                                color: root.sty.text
                                            }
                                            Text {
                                                visible: notifCard.timeStr.length > 0
                                                text: notifCard.timeStr
                                                textFormat: Text.PlainText
                                                font.family: root.sty.fontMono; font.pixelSize: 7
                                                color: root.sty.textDim
                                            }
                                        }

                                        Text {
                                            visible: notifCard.body.length > 0
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: notifCard.body
                                            textFormat: Text.PlainText
                                            font.family: root.sty.fontDisplay; font.pixelSize: 8
                                            color: root.sty.textDim
                                        }
                                    }

                                    // Кнопка REPLY
                                    Rectangle {
                                        visible: notifCard.hasReply
                                        Layout.preferredHeight: 19
                                        Layout.preferredWidth: 40
                                        radius: root.sty.rad(6)
                                        color: notifCard.isReplying ? root.sty.accent : (replyHover.hovered ? Qt.alpha(root.sty.accent, 0.16) : root.sty.elevated)
                                        border.width: 1
                                        border.color: root.sty.accent
                                        scale: replyMa.pressed ? 0.92 : 1.0

                                        Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                        Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "REPLY"
                                            textFormat: Text.PlainText
                                            font.family: root.sty.fontMono; font.pixelSize: 7; font.bold: true
                                            color: notifCard.isReplying ? root.sty.onAccent : root.sty.accent
                                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                        }

                                        HoverHandler { id: replyHover; enabled: root.isCurrentTab && notifCard.hasReply }
                                        MouseArea {
                                            id: replyMa
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.replyingNotifId = notifCard.isReplying ? -1 : notifCard.nid;
                                            }
                                        }
                                    }

                                    // Закрыть одно уведомление
                                    Rectangle {
                                        Layout.preferredHeight: 19
                                        Layout.preferredWidth: 19
                                        radius: root.sty.rad(6)
                                        color: closeHover.hovered ? Qt.alpha(root.sty.dangerSolid, 0.16) : root.sty.elevated
                                        border.width: 1
                                        border.color: closeHover.hovered ? root.sty.dangerSolid : root.sty.border
                                        scale: closeMa.pressed ? 0.90 : 1.0

                                        Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                        Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                        Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "✕"
                                            textFormat: Text.PlainText
                                            font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true
                                            color: closeHover.hovered ? root.sty.danger : root.sty.textDim
                                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                        }

                                        HoverHandler { id: closeHover; enabled: root.isCurrentTab }
                                        MouseArea {
                                            id: closeMa
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.dismissItem(notifCard.nid)
                                        }
                                    }
                                }

                                // Ленивое поле быстрого ответа (создаётся строго при нажатии REPLY)
                                Loader {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: active ? 21 : 0
                                    active: notifCard.isReplying
                                    visible: active
                                    sourceComponent: inlineReplyComp
                                }

                                Component {
                                    id: inlineReplyComp
                                    Rectangle {
                                        radius: root.sty.rad(6)
                                        color: root.sty.elevated
                                        border.width: 1
                                        border.color: inlineReplyInput.activeFocus ? root.sty.accent : root.sty.border
                                        Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 7; anchors.rightMargin: 3
                                            spacing: 4

                                            TextInput {
                                                id: inlineReplyInput
                                                Layout.fillWidth: true
                                                font.family: root.sty.fontDisplay; font.pixelSize: 8
                                                color: root.sty.text
                                                selectionColor: root.sty.accent
                                                selectedTextColor: root.sty.onAccent
                                                clip: true
                                                focus: true
                                                Component.onCompleted: forceActiveFocus()
                                                Keys.onReturnPressed: {
                                                    if (root.submitReply(notifCard.nid, text)) text = "";
                                                }
                                                Keys.onEscapePressed: root.replyingNotifId = -1

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: inlineReplyInput.text.length === 0
                                                    text: "Type reply and press Enter..."
                                                    textFormat: Text.PlainText
                                                    font.family: root.sty.fontDisplay; font.pixelSize: 8
                                                    color: root.sty.textDim
                                                }
                                            }

                                            Rectangle {
                                                Layout.preferredWidth: 18
                                                Layout.preferredHeight: 16
                                                radius: root.sty.rad(5)
                                                color: sendHover.hovered ? Qt.alpha(root.sty.accent, 0.18) : "transparent"
                                                scale: sendMa.pressed ? 0.90 : 1.0

                                                Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                                Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                                                Text {
                                                    anchors.fill: parent
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: "↵"
                                                    textFormat: Text.PlainText
                                                    font.family: root.sty.fontMono; font.pixelSize: 10; font.bold: true
                                                    color: root.sty.accent
                                                }

                                                HoverHandler { id: sendHover; enabled: notifCard.isReplying }
                                                MouseArea {
                                                    id: sendMa
                                                    anchors.fill: parent
                                                    hoverEnabled: false
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.submitReply(notifCard.nid, inlineReplyInput.text)) {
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
}

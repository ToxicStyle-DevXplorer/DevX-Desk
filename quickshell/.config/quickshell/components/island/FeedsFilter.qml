import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "feeds"
    property string icon: SystemState.torrentActiveCount > 0 ? "󰇚" : "󰖟"
    property string label: "FEEDS"
    property bool expanded: false
    property bool hasActiveInput: activeFxCalc !== ""
    readonly property real expandedHeight: activeFxCalc !== "" ? 196 : 162
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

    // --- Защита от повторного спама сетевого обновления ---
    property bool isSyncCooldown: false
    property string lastSyncStr: "--:--"

    // --- Интерактивные состояния ---
    property string activeFxCalc: "" // "", "USD/UZS", "EUR/USD", "BTC", "TON"
    property string _lastFxCalc: ""
    property string fxInputAmount: "100"
    property bool torrentPaused: false
    property int rssIndex: 0
    property int compactPinMode: 0 // 0: auto (torrents/FX), 1: FX only, 2: GitHub + RSS

    onActiveFxCalcChanged: {
        if (activeFxCalc !== "") _lastFxCalc = activeFxCalc;
    }

    // Статичная модель ключей валют
    readonly property var fxDefinitions: [
        { pair: "USD/UZS", key: "fxUsdUzs", prefix: "",  unit: "UZS" },
        { pair: "EUR/USD", key: "fxEurUsd", prefix: "$", unit: "USD" },
        { pair: "BTC",     key: "fxBtcUsd", prefix: "$", unit: "USD" },
        { pair: "TON",     key: "fxTonUsd", prefix: "$", unit: "USD" }
    ]

    readonly property var rssItems: {
        if (Array.isArray(SystemState.rssHeadlines) && SystemState.rssHeadlines.length > 0) {
            return SystemState.rssHeadlines;
        }
        return [{
            title: SystemState.rssHeadline || "No RSS headlines loaded",
            url: SystemState.rssUrl || ""
        }];
    }

    onExpandedChanged: {
        if (!expanded && activeFxCalc !== "") {
            activeFxCalc = "";
        }
    }

    Timer {
        id: syncCooldownTimer
        interval: 4000
        onTriggered: root.isSyncCooldown = false
    }

    function pad2(n) { return (n < 10 ? "0" : "") + n; }

    function parseNumericRate(rawVal) {
        if (rawVal === undefined || rawVal === null) return 0;
        let cleaned = String(rawVal).replace(/[^0-9.\-]/g, "");
        let v = parseFloat(cleaned);
        return isNaN(v) ? 0 : v;
    }

    function formatConverted(pair, amountStr) {
        let amt = parseFloat(String(amountStr).replace(",", ".")) || 0;
        let def = fxDefinitions.find(d => d.pair === pair);
        if (!def) return "0";
        let rate = parseNumericRate(SystemState[def.key]);
        if (rate <= 0) return "--";
        let res = amt * rate;
        if (pair === "USD/UZS") {
            return Math.round(res).toLocaleString() + " UZS";
        }
        return "$" + (res >= 100 ? res.toFixed(2) : res.toFixed(4));
    }

    function copyText(txt, labelText) {
        if (!txt || txt === "--") return;
        Quickshell.execDetached(["wl-copy", String(txt)]);
        root.requestBurst("󰆏", labelText + " COPIED", Theme.accentPrimary, 1600, "");
    }

    function toggleTorrents() {
        root.torrentPaused = !root.torrentPaused;
        let action = root.torrentPaused ? "pause" : "resume";
        // Поддержка qBittorrent WebUI API (localhost:8080) и transmission-remote
        Quickshell.execDetached(["sh", "-c",
            "if command -v transmission-remote >/dev/null 2>&1; then " +
            "  transmission-remote -t all " + (root.torrentPaused ? "--stop" : "--start") + " >/dev/null 2>&1; " +
            "else " +
            "  curl -s -X POST 'http://127.0.0.1:8080/api/v2/torrents/" + action + "' -d 'hashes=all' >/dev/null 2>&1; " +
            "fi"
        ]);
        root.requestBurst(
            root.torrentPaused ? "󰏤" : "󰐊",
            root.torrentPaused ? "TORRENTS PAUSED" : "TORRENTS RESUMED",
            root.torrentPaused ? "#F59E0B" : "#22C55E",
            1800, ""
        );
    }

    function cycleRss(delta) {
        if (rssItems.length <= 1) return;
        rssIndex = (rssIndex + delta + rssItems.length) % rssItems.length;
    }

    function triggerFeedsSync(showOsd) {
        if (root.isSyncCooldown) return;
        root.isSyncCooldown = true;
        syncCooldownTimer.restart();
        let d = new Date();
        root.lastSyncStr = pad2(d.getHours()) + ":" + pad2(d.getMinutes());
        SystemState.refreshFeeds();
        if (showOsd) {
            SystemState.showHwOsd("󰖟", "FEEDS SYNC", "UPDATING FX, TORRENTS & RSS", false);
        }
    }

    function onMiddleAction() {
        triggerFeedsSync(true);
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (АКТИВНЫЕ ТОРРЕНТЫ / КУРСЫ ВАЛЮТ / GITHUB)
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        WheelHandler {
            onWheel: (event) => {
                root.compactPinMode = (root.compactPinMode + (event.angleDelta.y > 0 ? 1 : 2)) % 3;
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.compactPinMode === 2 ? "󰊤" : root.icon
            font.family: Theme.fontMono
            font.pixelSize: 12
            color: (root.compactPinMode !== 2 && SystemState.torrentActiveCount > 0 && !root.torrentPaused)
                   ? "#22C55E" : Theme.accentPrimary
            Behavior on color { ColorAnimation { duration: root.animFast } }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (root.compactPinMode === 2) {
                    return "GH " + SystemState.ghUnreadCount + " • " + (root.rssItems[root.rssIndex]?.title || "");
                }
                if (root.compactPinMode === 0 && SystemState.torrentActiveCount > 0) {
                    return (root.torrentPaused ? "PAUSED" : ("DL " + SystemState.torrentSpeed)) + " • BTC " + SystemState.fxBtcUsd;
                }
                return "USD " + SystemState.fxUsdUzs + " • BTC " + SystemState.fxBtcUsd;
            }
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: Theme.textPrimary
            elide: Text.ElideRight
            maximumLineCount: 1
            width: implicitWidth > 220 ? 220 : implicitWidth
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (КУРСЫ + КОНВЕРТЕР + ТОРРЕНТЫ + GITHUB + RSS ЛЕНТА)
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

            // =================================================================
            // РЯД 1: ВАЛЮТЫ И КРИПТО (ЛКМ: КОНВЕРТЕР, ПКМ: КОПИРОВАТЬ КУРС)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: root.fxDefinitions
                    delegate: Rectangle {
                        id: fxCard
                        property bool isSelected: root.activeFxCalc === modelData.pair
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 8
                        color: isSelected
                               ? Qt.alpha(Theme.accentPrimary, 0.14)
                               : (fxHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.08) : Theme.bgElevated)
                        border.width: 1
                        border.color: isSelected
                                      ? Theme.accentPrimary
                                      : (fxHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.55) : Theme.borderDefault)
                        scale: fxMa.pressed ? 0.94 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 1
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.pair
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: fxCard.isSelected ? Theme.accentPrimary : Theme.textSecondary
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.prefix + (SystemState[modelData.key] || "--")
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.accentPrimary
                            }
                        }

                        HoverHandler { id: fxHover }
                        MouseArea {
                            id: fxMa
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    root.copyText(SystemState[modelData.key], modelData.pair);
                                } else {
                                    root.activeFxCalc = fxCard.isSelected ? "" : modelData.pair;
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ МИНИ-КОНВЕРТЕР ВАЛЮТ (ОТКРЫВАЕТСЯ ПО КЛИКУ НА КАРТОЧКУ)
            // =================================================================
            Rectangle {
                id: fxDrawer
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeFxCalc !== "" ? 30 : 0
                visible: opacity > 0.01
                opacity: root.activeFxCalc !== "" ? 1.0 : 0.0
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary
                clip: true

                Behavior on Layout.preferredHeight { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                readonly property string shownFxCalc: root.activeFxCalc !== "" ? root.activeFxCalc : root._lastFxCalc

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 6
                    spacing: root.gridGap

                    Text {
                        text: fxDrawer.shownFxCalc.split("/")[0] + ":"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.accentPrimary
                    }

                    Rectangle {
                        Layout.preferredWidth: 70
                        Layout.preferredHeight: 20
                        radius: 5
                        color: Theme.bgCard
                        border.width: 1
                        border.color: fxAmtInput.activeFocus ? Theme.accentPrimary : Theme.borderDefault
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }

                        TextInput {
                            id: fxAmtInput
                            anchors.fill: parent
                            anchors.leftMargin: 5; anchors.rightMargin: 5
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: Theme.textPrimary
                            selectionColor: Theme.accentPrimary
                            selectedTextColor: Theme.bgBase
                            text: root.fxInputAmount
                            selectByMouse: true
                            clip: true
                            onTextChanged: root.fxInputAmount = text
                            onVisibleChanged: {
                                if (visible) {
                                    forceActiveFocus();
                                    selectAll();
                                }
                            }
                            Keys.onEscapePressed: root.activeFxCalc = ""
                        }
                    }

                    Text {
                        text: "→"
                        font.family: Theme.fontMono; font.pixelSize: 9
                        color: Theme.textSecondary
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.formatConverted(fxDrawer.shownFxCalc, root.fxInputAmount)
                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                        color: "#22C55E"
                    }

                    Rectangle {
                        Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: 5
                        color: copyResHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgCard
                        border.width: 1
                        border.color: copyResHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                        scale: copyResMa.pressed ? 0.90 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Text { anchors.centerIn: parent; text: "󰆏"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.accentPrimary }
                        HoverHandler { id: copyResHover }
                        MouseArea {
                            id: copyResMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copyText(root.formatConverted(fxDrawer.shownFxCalc, root.fxInputAmount), "RESULT")
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: ТОРРЕНТ-КЛИЕНТ (С ПАУЗОЙ И ПРОГРЕССОМ) + GITHUB
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: SystemState.torrentActiveCount > 0 ? (root.torrentPaused ? "#F59E0B" : "#22C55E") : Theme.borderDefault
                    Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: root.gridGap

                        Text {
                            text: root.torrentPaused ? "󰏤" : "󰇚"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: SystemState.torrentActiveCount > 0 ? (root.torrentPaused ? "#F59E0B" : "#22C55E") : Theme.textSecondary
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: "TORRENTS (" + SystemState.torrentActiveCount + ") • " + (root.torrentPaused ? "PAUSED" : SystemState.torrentSpeed)
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: SystemState.torrentActiveCount > 0 ? (root.torrentPaused ? "#FBBF24" : "#4ADE80") : Theme.textSecondary
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }

                            Text {
                                text: SystemState.torrentSummary
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            // Тонкий индикатор прогресса загрузки
                            Rectangle {
                                visible: SystemState.torrentActiveCount > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 2
                                radius: 1
                                color: Theme.bgCard

                                Rectangle {
                                    width: parent.width * Math.max(0.04, Math.min(1.0, Number(SystemState.torrentProgress) || 0))
                                    height: parent.height
                                    radius: 1
                                    color: root.torrentPaused ? "#F59E0B" : "#22C55E"

                                    Behavior on width { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }

                        // Кнопка быстрой паузы/возобновления торрентов
                        Rectangle {
                            visible: SystemState.torrentActiveCount > 0
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 6
                            readonly property color pauseAccent: root.torrentPaused ? "#22C55E" : "#F59E0B"
                            color: pauseHover.hovered ? Qt.alpha(pauseAccent, 0.16) : Theme.bgCard
                            border.width: 1
                            border.color: pauseHover.hovered ? pauseAccent : Theme.borderDefault
                            scale: pauseMa.pressed ? 0.90 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                            Text {
                                anchors.centerIn: parent
                                text: root.torrentPaused ? "󰐊" : "󰏤"
                                font.family: Theme.fontMono; font.pixelSize: 10
                                color: parent.pauseAccent
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }

                            HoverHandler { id: pauseHover }
                            MouseArea {
                                id: pauseMa
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleTorrents()
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 114
                    Layout.preferredHeight: 44
                    radius: 8
                    color: ghHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.10) : Theme.bgElevated
                    border.width: 1
                    border.color: (SystemState.ghUnreadCount > 0 || ghHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                    scale: ghMa.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: 5

                        Text {
                            text: "󰊤"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: (SystemState.ghUnreadCount > 0 || ghHover.hovered) ? Theme.accentPrimary : Theme.textSecondary
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        Column {
                            spacing: 1
                            Text {
                                text: "GITHUB"
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: Theme.textSecondary
                            }
                            Text {
                                text: SystemState.ghUnreadCount + " UNREAD"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.ghUnreadCount > 0 ? Theme.accentPrimary : Theme.textPrimary
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }
                        }
                    }

                    HoverHandler { id: ghHover }
                    MouseArea {
                        id: ghMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.requestCollapse();
                            Quickshell.execDetached(["xdg-open", "https://github.com/notifications"]);
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 3: ИНТЕРАКТИВНЫЙ RSS-ТИКЕР + КНОПКА СИНХРОНИЗАЦИИ
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: rssBoxHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.45) : Theme.borderDefault
                Behavior on border.color { ColorAnimation { duration: root.animFast } }

                HoverHandler { id: rssBoxHover }
                WheelHandler {
                    onWheel: (event) => root.cycleRss(event.angleDelta.y > 0 ? -1 : 1)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 6
                    spacing: 5

                    Text {
                        text: root.rssItems.length > 1
                              ? ("󰑫 " + (root.rssIndex + 1) + "/" + root.rssItems.length)
                              : "󰑫 RSS"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: "#F59E0B"
                    }

                    Text {
                        id: rssTitleTxt
                        text: (root.rssItems[root.rssIndex] && root.rssItems[root.rssIndex].title) || SystemState.rssHeadline
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: rssTitleMa.containsMouse ? Theme.accentPrimary : Theme.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Behavior on color { ColorAnimation { duration: root.animFast } }

                        MouseArea {
                            id: rssTitleMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let targetUrl = root.rssItems[root.rssIndex]?.url || "";
                                if (targetUrl !== "") {
                                    root.requestCollapse();
                                    Quickshell.execDetached(["xdg-open", targetUrl]);
                                } else {
                                    root.cycleRss(1);
                                }
                            }
                        }
                    }

                    // Стрелки перелистывания новостей, если заголовков несколько
                    Row {
                        visible: root.rssItems.length > 1
                        spacing: 3

                        Rectangle {
                            width: 16; height: 18; radius: 4
                            color: prevHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgCard
                            border.width: 1
                            border.color: prevHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                            scale: prevMa.pressed ? 0.88 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                            Text { anchors.centerIn: parent; text: "‹"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textPrimary }
                            HoverHandler { id: prevHover }
                            MouseArea { id: prevMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleRss(-1) }
                        }

                        Rectangle {
                            width: 16; height: 18; radius: 4
                            color: nextHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgCard
                            border.width: 1
                            border.color: nextHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                            scale: nextMa.pressed ? 0.88 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                            Text { anchors.centerIn: parent; text: "›"; font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textPrimary }
                            HoverHandler { id: nextHover }
                            MouseArea { id: nextMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleRss(1) }
                        }
                    }

                    Text {
                        visible: root.lastSyncStr !== "--:--"
                        text: root.lastSyncStr
                        font.family: Theme.fontMono; font.pixelSize: 7
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: refLbl.implicitWidth + 10
                        radius: 5
                        color: root.isSyncCooldown
                               ? Theme.accentPrimary
                               : (syncHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgCard)
                        border.width: 1
                        border.color: (root.isSyncCooldown || syncHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                        scale: syncMa.pressed ? 0.92 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Text {
                            id: refLbl
                            anchors.centerIn: parent
                            text: root.isSyncCooldown ? "WAIT" : "SYNC"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: root.isSyncCooldown ? Theme.bgBase : Theme.accentPrimary
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        HoverHandler { id: syncHover }
                        MouseArea {
                            id: syncMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.triggerFeedsSync(false)
                        }
                    }
                }
            }
        }
    }
}
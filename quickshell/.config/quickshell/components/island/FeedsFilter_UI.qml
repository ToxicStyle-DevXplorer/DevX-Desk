import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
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
    readonly property int animFast: Theme.uiDur(145)
    readonly property int animSmooth: Theme.uiDur(260)

    // --- Защита от повторного спама сетевого обновления ---
    property bool isSyncCooldown: false
    property string lastSyncStr: "--:--"
    property real logoSpinAngle: 0

    // --- Интерактивные состояния ---
    property string activeFxCalc: "" // "", "USD/UZS", "EUR/USD", "USD/CNY", "BTC"
    property string _lastFxCalc: ""
    property bool fxReversed: false   // true = ввод в CNY / UZS / USD (обратная конвертация)
    property string fxInputAmount: "100"
    property bool torrentPaused: false
    property int rssIndex: 0
    property int _rssSlideDir: 1
    property int compactPinMode: 0 // 0: auto (torrents/FX), 1: FX only, 2: GitHub + RSS

    readonly property bool hasActiveTorrents: SystemState.torrentActiveCount > 0 && !root.torrentPaused
    readonly property color torrentActiveCol: Theme.uiSuccessSolid
    readonly property color torrentPausedCol: Theme.uiWarningSolid
    readonly property color logoAccent: root.hasActiveTorrents
                                      ? root.torrentActiveCol
                                      : (SystemState.torrentActiveCount > 0 && root.torrentPaused ? root.torrentPausedCol : Theme.uiAccent)

    onActiveFxCalcChanged: {
        if (activeFxCalc !== "") _lastFxCalc = activeFxCalc;
    }

    // Статичная модель ключей валют
    readonly property var fxDefinitions: [
        { pair: "USD/UZS", base: "USD", quote: "UZS", key: "fxUsdUzs", prefix: "",  unit: "UZS" },
        { pair: "EUR/USD", base: "EUR", quote: "USD", key: "fxEurUsd", prefix: "$", unit: "USD" },
        { pair: "USD/CNY", base: "USD", quote: "CNY", key: "fxUsdCny", prefix: "¥", unit: "CNY" },
        { pair: "BTC",     base: "BTC", quote: "USD", key: "fxBtcUsd", prefix: "",  unit: "USD" }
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
            fxReversed = false;
        }
    }

    Behavior on logoSpinAngle {
        NumberAnimation { duration: Theme.uiDur(500); easing.type: Easing.OutBack; easing.overshoot: 1.15 }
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

    function getInputCurrencyLabel(pair, reversed) {
        let def = fxDefinitions.find(d => d.pair === pair);
        if (!def) return "AMT";
        return reversed ? def.quote : def.base;
    }

    function formatConverted(pair, amountStr, reversed) {
        let amt = parseFloat(String(amountStr).replace(",", ".")) || 0;
        let def = fxDefinitions.find(d => d.pair === pair);
        if (!def) return "0";
        let rate = parseNumericRate(SystemState[def.key]);
        if (rate <= 0) return "--";

        if (reversed) {
            let inv = amt / rate;
            if (pair === "USD/UZS") {
                return "$" + inv.toFixed(2) + " USD";
            }
            if (pair === "EUR/USD") {
                return "€" + inv.toFixed(2) + " EUR";
            }
            if (pair === "USD/CNY") {
                return "$" + inv.toFixed(2) + " USD";
            }
            return (inv >= 0.01 ? inv.toFixed(5) : inv.toFixed(7)) + " BTC";
        }

        let res = amt * rate;
        if (pair === "USD/UZS") {
            return Math.round(res).toLocaleString() + " UZS";
        }
        if (pair === "USD/CNY") {
            return "¥" + res.toFixed(2) + " CNY";
        }
        return "$" + (res >= 100 ? res.toFixed(2) : res.toFixed(4));
    }

    function copyText(txt, labelText) {
        if (!txt || txt === "--") return;
        Quickshell.execDetached(["wl-copy", String(txt)]);
        root.requestBurst("󰆏", labelText + " COPIED", Theme.uiAccent, 1600, "");
    }

    function toggleTorrents() {
        root.torrentPaused = !root.torrentPaused;
        let action = root.torrentPaused ? "pause" : "resume";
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
            root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol,
            1800, ""
        );
    }

    function cycleRss(delta) {
        if (rssItems.length <= 1) return;
        _rssSlideDir = delta >= 0 ? 1 : -1;
        rssIndex = (rssIndex + delta + rssItems.length) % rssItems.length;
    }

    function triggerFeedsSync(showOsd) {
        if (root.isSyncCooldown) return;
        root.isSyncCooldown = true;
        root.logoSpinAngle += 360;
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
            font.family: Theme.uiFontMono
            font.pixelSize: 12
            color: (root.compactPinMode !== 2 && root.hasActiveTorrents)
                   ? root.torrentActiveCol
                   : ((root.compactPinMode !== 2 && SystemState.torrentActiveCount > 0 && root.torrentPaused)
                      ? root.torrentPausedCol
                      : Theme.uiAccent)
            Behavior on color { ColorAnimation { duration: root.animFast } }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (root.compactPinMode === 2) {
                    return "GH " + SystemState.ghUnreadCount + " · " + (root.rssItems[root.rssIndex]?.title || "");
                }
                if (root.compactPinMode === 0 && SystemState.torrentActiveCount > 0) {
                    return (root.torrentPaused ? "PAUSED" : ("DL " + SystemState.torrentSpeed)) + " · BTC " + SystemState.fxBtcUsd;
                }
                return "USD " + SystemState.fxUsdUzs + " · BTC " + SystemState.fxBtcUsd;
            }
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            color: Theme.uiText
            elide: Text.ElideRight
            maximumLineCount: 1
            width: implicitWidth > 224 ? 224 : implicitWidth
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ЛОГО + КУРСЫ + КОНВЕРТЕР + ТОРРЕНТЫ + GITHUB + RSS)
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
            // РЯД 1: ОРБИТАЛЬНОЕ ЛОГО FEEDS + ВАЛЮТЫ И КРИПТО
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // Фирменное орбитальное лого (44x44) в едином стиле с Media / Pomo
                Item {
                    id: feedsLogoEmblem
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    scale: logoMouse.pressed ? 0.90 : (logoMouse.containsMouse ? 1.05 : 1.0)
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }

                    readonly property real arcRatio: SystemState.torrentActiveCount > 0
                                                   ? Math.max(0.06, Math.min(1.0, Number(SystemState.torrentProgress) || 0.08))
                                                   : ((root.rssIndex + 1) / Math.max(1, root.rssItems.length))

                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.alpha(root.logoAccent, (root.isSyncCooldown || root.hasActiveTorrents) ? 0.14 : 0.04)
                        border.width: 1
                        border.color: root.logoAccent
                        opacity: (root.isSyncCooldown || root.hasActiveTorrents) ? 0.65 : 0.24
                        scale: (root.isSyncCooldown || root.hasActiveTorrents) ? 1.04 : 0.95
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }
                    }

                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            running: root.expanded && feedsLogoEmblem.visible && Theme.uiAllowAnims
                            from: 0; to: 360
                            duration: root.isSyncCooldown ? 2600 : (root.hasActiveTorrents ? 7500 : 18000)
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 6
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 60
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 1.5
                                    width: (logoMouse.containsMouse || root.isSyncCooldown || root.hasActiveTorrents) ? 3.2 : 2.0
                                    height: 1.5
                                    radius: 0.75
                                    color: (logoMouse.containsMouse || root.isSyncCooldown || root.hasActiveTorrents) ? root.logoAccent : Theme.uiMatrixOff
                                    Behavior on width { NumberAnimation { duration: Theme.uiDur(220); easing.type: Theme.uiEaseStd } }
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: 4
                        RotationAnimator on rotation {
                            running: root.expanded && feedsLogoEmblem.visible && Theme.uiAllowAnims
                            from: 360; to: 0
                            duration: root.isSyncCooldown ? 2000 : (root.hasActiveTorrents ? 5400 : 13000)
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 4
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 90 + 45
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    width: 1.5
                                    height: 1.5
                                    radius: 0.75
                                    color: Theme.uiTextDim
                                    opacity: 0.65
                                }
                            }
                        }
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        antialiasing: true

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: Theme.uiMatrixOff
                            fillColor: "transparent"
                            PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
                        }

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: root.logoAccent
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                                startAngle: -90; sweepAngle: Math.max(12, parent.parent.arcRatio * 360)
                            }
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        anchors.centerIn: parent
                        color: Theme.uiCard
                        border.width: 1
                        border.color: (logoMouse.containsMouse || root.isSyncCooldown) ? root.logoAccent : Theme.uiBorder
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                        Canvas {
                            id: feedsLogoCanvas
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            antialiasing: true
                            rotation: root.logoSpinAngle

                            readonly property color accentCol: root.logoAccent
                            readonly property bool activePulse: root.isSyncCooldown || root.hasActiveTorrents
                            readonly property color bgCol: Theme.uiCard
                            readonly property color textCol: Theme.uiText

                            onAccentColChanged: if (root.expanded) requestPaint()
                            onActivePulseChanged: if (root.expanded) requestPaint()
                            onBgColChanged: if (root.expanded) requestPaint()
                            onVisibleChanged: if (visible) requestPaint()

                            onPaint: {
                                let ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);

                                let cx = width / 2;
                                let cy = height / 2;
                                let r = 6.2;

                                ctx.strokeStyle = accentCol;
                                ctx.lineWidth = 1.25;
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                ctx.stroke();

                                ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.65);
                                ctx.lineWidth = 1.0;
                                ctx.beginPath();
                                ctx.moveTo(cx - r, cy);
                                ctx.lineTo(cx + r, cy);
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.ellipse(cx - r * 0.48, cy - r, r * 0.96, r * 2);
                                ctx.stroke();

                                let nx = cx + r * 0.68;
                                let ny = cy - r * 0.68;
                                ctx.fillStyle = bgCol;
                                ctx.beginPath();
                                ctx.arc(nx, ny, 2.4, 0, Math.PI * 2);
                                ctx.fill();

                                ctx.fillStyle = activePulse ? textCol : accentCol;
                                ctx.beginPath();
                                ctx.arc(nx, ny, 1.5, 0, Math.PI * 2);
                                ctx.fill();
                            }
                        }
                    }

                    WheelHandler {
                        onWheel: (event) => root.cycleRss(event.angleDelta.y > 0 ? -1 : 1)
                    }

                    MouseArea {
                        id: logoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.triggerFeedsSync(true)
                    }
                }

                // 4 карточки валют и крипто
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: root.fxDefinitions
                        delegate: Rectangle {
                            id: fxCard
                            property bool isSelected: root.activeFxCalc === modelData.pair
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: Theme.uiRad(10)
                            color: isSelected
                                   ? Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.16 : 0.12)
                                   : (fxHover.hovered ? Qt.tint(Theme.uiCard, Qt.alpha(Theme.uiAccent, 0.08)) : Theme.uiCard)
                            border.width: 1
                            border.color: isSelected
                                          ? Theme.uiAccent
                                          : (fxHover.hovered ? Qt.alpha(Theme.uiAccent, 0.55) : Theme.uiBorder)
                            scale: fxMa.pressed ? 0.94 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 1.5
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.pair
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: fxCard.isSelected ? Theme.uiAccent : Theme.uiTextDim
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.prefix + (SystemState[modelData.key] || "--")
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.uiAccent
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
                                    } else if (fxCard.isSelected) {
                                        root.activeFxCalc = "";
                                        root.fxReversed = false;
                                    } else {
                                        // Для USD/CNY сразу ставим ввод в китайских юанях (CNY -> USD)
                                        root.fxReversed = (modelData.pair === "USD/CNY");
                                        root.activeFxCalc = modelData.pair;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ ДВУСТОРОННИЙ КОНВЕРТЕР ВАЛЮТ (CNY ⇄ USD И ДР.)
            // =================================================================
            Rectangle {
                id: fxDrawer
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeFxCalc !== "" ? 30 : 0
                visible: opacity > 0.01
                opacity: root.activeFxCalc !== "" ? 1.0 : 0.0
                radius: Theme.uiRad(9)
                color: Theme.uiCard
                border.width: 1
                border.color: Theme.uiAccent
                clip: true

                Behavior on Layout.preferredHeight { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                readonly property string shownFxCalc: root.activeFxCalc !== "" ? root.activeFxCalc : root._lastFxCalc

                Timer {
                    id: fxFocusTimer
                    interval: 35
                    onTriggered: {
                        if (root.activeFxCalc !== "") {
                            fxAmtInput.forceActiveFocus();
                            fxAmtInput.selectAll();
                        }
                    }
                }

                Connections {
                    target: root
                    function onActiveFxCalcChanged() {
                        if (root.activeFxCalc !== "") fxFocusTimer.restart();
                    }
                    function onFxReversedChanged() {
                        if (root.activeFxCalc !== "") fxFocusTimer.restart();
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: root.gridGap
                    opacity: root.activeFxCalc !== "" ? 1.0 : 0.0
                    transform: Translate {
                        y: root.activeFxCalc !== "" ? 0 : -4
                        Behavior on y { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                    }
                    Behavior on opacity { NumberAnimation { duration: root.animFast } }

                    // Кликабельная кнопка-бейдж выбора валюты ввода (CNY ⇄ / USD ⇄)
                    Rectangle {
                        Layout.preferredWidth: swapCurrencyLbl.implicitWidth + 10
                        Layout.preferredHeight: 20
                        radius: Theme.uiRad(6)
                        color: swapHover.hovered ? Qt.alpha(Theme.uiAccent, 0.16) : Theme.uiElevated
                        border.width: 1
                        border.color: swapHover.hovered ? Theme.uiAccent : Theme.uiBorder
                        scale: swapMa.pressed ? 0.92 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                        Text {
                            id: swapCurrencyLbl
                            anchors.centerIn: parent
                            text: root.getInputCurrencyLabel(fxDrawer.shownFxCalc, root.fxReversed) + " ⇄"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: Theme.uiAccent
                        }

                        HoverHandler { id: swapHover }
                        MouseArea {
                            id: swapMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.fxReversed = !root.fxReversed
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 74
                        Layout.preferredHeight: 20
                        radius: Theme.uiRad(6)
                        color: Theme.uiElevated
                        border.width: 1
                        border.color: fxAmtInput.activeFocus ? Theme.uiAccent : Theme.uiBorder
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }

                        TextInput {
                            id: fxAmtInput
                            anchors.fill: parent
                            anchors.leftMargin: 5; anchors.rightMargin: 5
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                            color: Theme.uiText
                            selectionColor: Theme.uiAccent
                            selectedTextColor: Theme.uiOnAccent
                            text: root.fxInputAmount
                            selectByMouse: true
                            clip: true
                            inputMethodHints: Qt.ImhFormattedNumbersOnly
                            validator: RegularExpressionValidator { regularExpression: /^[0-9]*[.,]?[0-9]*$/ }
                            onTextChanged: root.fxInputAmount = text
                            Keys.onEscapePressed: {
                                root.activeFxCalc = "";
                                root.fxReversed = false;
                            }
                            Keys.onTabPressed: (event) => {
                                root.fxReversed = !root.fxReversed;
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        text: "→"
                        font.family: Theme.uiFontMono; font.pixelSize: 9
                        color: Theme.uiTextDim
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.formatConverted(fxDrawer.shownFxCalc, root.fxInputAmount, root.fxReversed)
                        font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                        color: Theme.uiSuccess
                    }

                    Rectangle {
                        Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: Theme.uiRad(6)
                        color: copyResHover.hovered ? Qt.alpha(Theme.uiAccent, 0.16) : Theme.uiElevated
                        border.width: 1
                        border.color: copyResHover.hovered ? Theme.uiAccent : Theme.uiBorder
                        scale: copyResMa.pressed ? 0.90 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                        Text { anchors.centerIn: parent; text: "󰆏"; font.family: Theme.uiFontMono; font.pixelSize: 9; color: Theme.uiAccent }
                        HoverHandler { id: copyResHover }
                        MouseArea {
                            id: copyResMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copyText(root.formatConverted(fxDrawer.shownFxCalc, root.fxInputAmount, root.fxReversed), "RESULT")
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
                    radius: Theme.uiRad(10)
                    color: Theme.uiCard
                    border.width: 1
                    border.color: SystemState.torrentActiveCount > 0 ? (root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol) : Theme.uiBorder
                    Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: root.gridGap

                        Text {
                            id: torrentGlyph
                            text: root.torrentPaused ? "󰏤" : "󰇚"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 14
                            color: SystemState.torrentActiveCount > 0 ? (root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol) : Theme.uiTextDim
                            Behavior on color { ColorAnimation { duration: root.animFast } }

                            property real dlOffset: 0
                            transform: Translate { y: torrentGlyph.dlOffset }

                            SequentialAnimation on dlOffset {
                                running: root.expanded && torrentGlyph.visible && root.hasActiveTorrents && Theme.uiAllowAnims
                                loops: Animation.Infinite
                                NumberAnimation { to: 1.6; duration: 650; easing.type: Easing.InOutSine }
                                NumberAnimation { to: -1.0; duration: 650; easing.type: Easing.InOutSine }
                                onRunningChanged: if (!running) torrentGlyph.dlOffset = 0
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: "TORRENTS (" + SystemState.torrentActiveCount + ") · " + (root.torrentPaused ? "PAUSED" : SystemState.torrentSpeed)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: SystemState.torrentActiveCount > 0
                                       ? (root.torrentPaused ? Theme.uiWarning : Theme.uiSuccess)
                                       : Theme.uiTextDim
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }

                            Text {
                                text: SystemState.torrentSummary
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 8
                                color: Theme.uiText
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                visible: SystemState.torrentActiveCount > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 2.5
                                radius: 1.25
                                color: Theme.uiTrackBg

                                Rectangle {
                                    width: parent.width * Math.max(0.04, Math.min(1.0, Number(SystemState.torrentProgress) || 0))
                                    height: parent.height
                                    radius: 1.25
                                    color: root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol

                                    Behavior on width { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }

                        Rectangle {
                            visible: SystemState.torrentActiveCount > 0
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: Theme.uiRad(7)
                            readonly property color pauseAccent: root.torrentPaused ? root.torrentActiveCol : root.torrentPausedCol
                            color: pauseHover.hovered ? Qt.alpha(pauseAccent, 0.16) : Theme.uiElevated
                            border.width: 1
                            border.color: pauseHover.hovered ? pauseAccent : Theme.uiBorder
                            scale: pauseMa.pressed ? 0.90 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                            Text {
                                anchors.centerIn: parent
                                text: root.torrentPaused ? "󰐊" : "󰏤"
                                font.family: Theme.uiFontMono; font.pixelSize: 10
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
                    Layout.preferredWidth: 118
                    Layout.preferredHeight: 44
                    radius: Theme.uiRad(10)
                    color: ghHover.hovered ? Qt.tint(Theme.uiCard, Qt.alpha(Theme.uiAccent, 0.10)) : Theme.uiCard
                    border.width: 1
                    border.color: (SystemState.ghUnreadCount > 0 || ghHover.hovered) ? Theme.uiAccent : Theme.uiBorder
                    scale: ghMa.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: 6

                        Text {
                            text: "󰊤"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 14
                            color: (SystemState.ghUnreadCount > 0 || ghHover.hovered) ? Theme.uiAccent : Theme.uiTextDim
                            scale: ghHover.hovered ? 1.1 : 1.0
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }
                        }

                        Column {
                            spacing: 1
                            Text {
                                text: "GITHUB"
                                font.family: Theme.uiFontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: Theme.uiTextDim
                            }
                            Text {
                                text: SystemState.ghUnreadCount + " UNREAD"
                                font.family: Theme.uiFontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.ghUnreadCount > 0 ? Theme.uiAccent : Theme.uiText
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
                radius: Theme.uiRad(9)
                color: Theme.uiCard
                border.width: 1
                border.color: rssBoxHover.hovered ? Qt.alpha(Theme.uiAccent, 0.45) : Theme.uiBorder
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
                        font.family: Theme.uiFontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.uiWarning
                    }

                    Item {
                        id: rssTitleWrap
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        property real slideX: 0
                        property real textAlpha: 1.0

                        Connections {
                            target: root
                            function onRssIndexChanged() {
                                rssSlideAnim.restart();
                            }
                        }

                        ParallelAnimation {
                            id: rssSlideAnim
                            NumberAnimation {
                                target: rssTitleWrap
                                property: "slideX"
                                from: root._rssSlideDir * 12
                                to: 0
                                duration: Theme.uiDur(210)
                                easing.type: Theme.uiEaseStd
                            }
                            NumberAnimation {
                                target: rssTitleWrap
                                property: "textAlpha"
                                from: 0.2
                                to: 1.0
                                duration: Theme.uiDur(190)
                                easing.type: Easing.OutCubic
                            }
                        }

                        Text {
                            id: rssTitleTxt
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            opacity: rssTitleWrap.textAlpha
                            transform: Translate { x: rssTitleWrap.slideX }
                            text: (root.rssItems[root.rssIndex] && root.rssItems[root.rssIndex].title) || SystemState.rssHeadline
                            font.family: Theme.uiFontDisplay
                            font.pixelSize: 8
                            color: rssTitleMa.containsMouse ? Theme.uiAccent : Theme.uiText
                            elide: Text.ElideRight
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
                    }

                    Row {
                        visible: root.rssItems.length > 1
                        spacing: 3

                        Rectangle {
                            width: 17; height: 18; radius: Theme.uiRad(5)
                            color: prevHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiElevated
                            border.width: 1
                            border.color: prevHover.hovered ? Theme.uiAccent : Theme.uiBorder
                            scale: prevMa.pressed ? 0.88 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                            Text { anchors.centerIn: parent; text: "‹"; font.family: Theme.uiFontMono; font.pixelSize: 9; color: Theme.uiText }
                            HoverHandler { id: prevHover }
                            MouseArea { id: prevMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleRss(-1) }
                        }

                        Rectangle {
                            width: 17; height: 18; radius: Theme.uiRad(5)
                            color: nextHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiElevated
                            border.width: 1
                            border.color: nextHover.hovered ? Theme.uiAccent : Theme.uiBorder
                            scale: nextMa.pressed ? 0.88 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                            Text { anchors.centerIn: parent; text: "›"; font.family: Theme.uiFontMono; font.pixelSize: 9; color: Theme.uiText }
                            HoverHandler { id: nextHover }
                            MouseArea { id: nextMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleRss(1) }
                        }
                    }

                    Text {
                        visible: root.lastSyncStr !== "--:--"
                        text: root.lastSyncStr
                        font.family: Theme.uiFontMono; font.pixelSize: 7
                        color: Theme.uiTextDim
                    }
                    Rectangle {
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: refLbl.implicitWidth + 10
                        radius: Theme.uiRad(6)
                        color: root.isSyncCooldown
                               ? Theme.uiAccent
                               : (syncHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiElevated)
                        border.width: 1
                        border.color: (root.isSyncCooldown || syncHover.hovered) ? Theme.uiAccent : Theme.uiBorder
                        scale: syncMa.pressed ? 0.92 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                        Text {
                            id: refLbl
                            anchors.centerIn: parent
                            text: root.isSyncCooldown ? "WAIT" : "SYNC"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: root.isSyncCooldown ? Theme.uiOnAccent : Theme.uiAccent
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
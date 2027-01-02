pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import "../../theme"
import "../../services"

Item {
    id: root
    property var sty: Theme.resolveStyle("island")
    property string filterId: "feeds"
    property string icon: SystemState.torrentActiveCount > 0 ? "󰇚" : "󰖟"
    property string label: "FEEDS"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: activeFxCalc !== ""
    property bool hasActiveInput: activeFxCalc !== ""
    readonly property real expandedHeight: activeFxCalc !== "" ? 196 : 162
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    readonly property string islandHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/island_helper"

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: root.sty.dur(145)
    readonly property int animSmooth: root.sty.dur(260)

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
    readonly property color torrentActiveCol: root.sty.successSolid
    readonly property color torrentPausedCol: root.sty.warningSolid
    readonly property color logoAccent: root.hasActiveTorrents
                                      ? root.torrentActiveCol
                                      : (SystemState.torrentActiveCount > 0 && root.torrentPaused ? root.torrentPausedCol : root.sty.accent)

    onActiveFxCalcChanged: {
        if (activeFxCalc !== "") _lastFxCalc = activeFxCalc;
    }

    // Статичная модель ключей валют + O(1) словарь поиска
    readonly property var fxDefinitions: [
        { pair: "USD/UZS", base: "USD", quote: "UZS", key: "fxUsdUzs", prefix: "",  unit: "UZS" },
        { pair: "EUR/USD", base: "EUR", quote: "USD", key: "fxEurUsd", prefix: "$", unit: "USD" },
        { pair: "USD/CNY", base: "USD", quote: "CNY", key: "fxUsdCny", prefix: "¥", unit: "CNY" },
        { pair: "BTC",     base: "BTC", quote: "USD", key: "fxBtcUsd", prefix: "",  unit: "USD" }
    ]
    readonly property var fxDefMap: ({
        "USD/UZS": fxDefinitions[0],
        "EUR/USD": fxDefinitions[1],
        "USD/CNY": fxDefinitions[2],
        "BTC":     fxDefinitions[3]
    })

    readonly property var rssItems: {
        const list = SystemState["rssHeadlines"];
        if (Array.isArray(list) && list.length > 0) {
            return list;
        }
        return [{
            title: SystemState.rssHeadline || "No RSS headlines loaded",
            url: SystemState.cfgRssUrl || ""
        }];
    }

    onExpandedChanged: {
        if (!expanded && activeFxCalc !== "") {
            activeFxCalc = "";
            fxReversed = false;
        }
    }

    Component.onDestruction: syncCooldownTimer.stop()

    Behavior on logoSpinAngle {
        enabled: root.sty.allowAnims
        NumberAnimation { duration: root.sty.dur(500); easing.type: Easing.OutBack; easing.overshoot: 1.15 }
    }

    Timer {
        id: syncCooldownTimer
        interval: 4000
        onTriggered: root.isSyncCooldown = false
    }

    function pad2(n: int): string { return (n < 10 ? "0" : "") + n; }

    function parseNumericRate(rawVal): real {
        if (rawVal === undefined || rawVal === null) return 0;
        let cleaned = String(rawVal).replace(/[^0-9.\-]/g, "");
        let v = parseFloat(cleaned);
        return isNaN(v) ? 0 : v;
    }

    function getInputCurrencyLabel(pair: string, reversed: bool): string {
        let def = fxDefMap[pair];
        if (!def) return "AMT";
        return reversed ? def.quote : def.base;
    }

    function formatConverted(pair: string, amountStr: string, reversed: bool): string {
        let amt = parseFloat(String(amountStr).replace(",", ".")) || 0;
        let def = fxDefMap[pair];
        if (!def) return "0";
        let rate = parseNumericRate(SystemState[def.key]);
        if (rate <= 0) return "--";

        if (reversed) {
            let inv = amt / rate;
            if (pair === "USD/UZS") return "$" + inv.toFixed(2) + " USD";
            if (pair === "EUR/USD") return "€" + inv.toFixed(2) + " EUR";
            if (pair === "USD/CNY") return "$" + inv.toFixed(2) + " USD";
            return (inv >= 0.01 ? inv.toFixed(5) : inv.toFixed(7)) + " BTC";
        }

        let res = amt * rate;
        if (pair === "USD/UZS") return Math.round(res).toLocaleString() + " UZS";
        if (pair === "USD/CNY") return "¥" + res.toFixed(2) + " CNY";
        return "$" + (res >= 100 ? res.toFixed(2) : res.toFixed(4));
    }

    function copyText(txt, labelText: string): void {
        if (!txt || txt === "--") return;
        Quickshell.execDetached(["wl-copy", "--", String(txt)]);
        root.requestBurst("󰆏", labelText + " COPIED", root.sty.accent, 1600, "");
    }

    function toggleTorrents(): void {
        root.torrentPaused = !root.torrentPaused;
        Quickshell.execDetached([root.islandHelperPath, "--torrent-toggle", root.torrentPaused ? "pause" : "resume"]);
        root.requestBurst(
            root.torrentPaused ? "󰏤" : "󰐊",
            root.torrentPaused ? "TORRENTS PAUSED" : "TORRENTS RESUMED",
            root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol,
            1800, ""
        );
    }

    function cycleRss(delta: int): void {
        if (rssItems.length <= 1) return;
        _rssSlideDir = delta >= 0 ? 1 : -1;
        rssIndex = (rssIndex + delta + rssItems.length) % rssItems.length;
    }

    function triggerFeedsSync(showOsd: bool): void {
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

    function onMiddleAction(): void {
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
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 12
            color: (root.compactPinMode !== 2 && root.hasActiveTorrents)
                   ? root.torrentActiveCol
                   : ((root.compactPinMode !== 2 && SystemState.torrentActiveCount > 0 && root.torrentPaused)
                      ? root.torrentPausedCol
                      : root.sty.accent)
            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (root.compactPinMode === 2) {
                    let item = root.rssItems[root.rssIndex];
                    return "GH " + SystemState.ghUnreadCount + " · " + (item && item.title ? item.title : "");
                }
                if (root.compactPinMode === 0 && SystemState.torrentActiveCount > 0) {
                    return (root.torrentPaused ? "PAUSED" : ("DL " + SystemState.torrentSpeed)) + " · BTC " + SystemState.fxBtcUsd;
                }
                return "USD " + SystemState.fxUsdUzs + " · BTC " + SystemState.fxBtcUsd;
            }
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.sty.text
            elide: Text.ElideRight
            maximumLineCount: 1
            width: implicitWidth > 224 ? 224 : implicitWidth
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ЛОГО + КУРСЫ + ЛЕНИВЫЙ КОНВЕРТЕР + ТОРРЕНТЫ + GITHUB + RSS)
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
                    scale: logoMouse.pressed ? 0.90 : (logoHover.hovered ? 1.05 : 1.0)
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }

                    readonly property real arcRatio: {
                        if (SystemState.torrentActiveCount > 0) {
                            let p = Number(SystemState["torrentProgress"] !== undefined ? SystemState["torrentProgress"] : 0);
                            return Math.max(0.06, Math.min(1.0, isNaN(p) ? 0.08 : p));
                        }
                        return (root.rssIndex + 1) / Math.max(1, root.rssItems.length);
                    }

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
                        Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
                        Behavior on opacity { enabled: root.sty.allowAnims; NumberAnimation { duration: 220 } }
                        Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animSmooth } }
                    }

                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            running: root.isCurrentTab && feedsLogoEmblem.visible && root.sty.allowAnims
                            from: 0; to: 360
                            duration: root.isSyncCooldown ? 2600 : (root.hasActiveTorrents ? 7500 : 18000)
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 6
                            delegate: Item {
                                required property int index
                                anchors.fill: parent
                                rotation: index * 60
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 1.5
                                    width: 2.4
                                    height: 1.5
                                    radius: 0.75
                                    scale: (logoHover.hovered || root.isSyncCooldown || root.hasActiveTorrents) ? 1.25 : 0.9
                                    color: (logoHover.hovered || root.isSyncCooldown || root.hasActiveTorrents) ? root.logoAccent : root.sty.matrixOff
                                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.sty.dur(220); easing.type: root.sty.easeStd } }
                                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: 4
                        RotationAnimator on rotation {
                            running: root.isCurrentTab && feedsLogoEmblem.visible && root.sty.allowAnims
                            from: 360; to: 0
                            duration: root.isSyncCooldown ? 2000 : (root.hasActiveTorrents ? 5400 : 13000)
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 4
                            delegate: Item {
                                required property int index
                                anchors.fill: parent
                                rotation: index * 90 + 45
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    width: 1.5
                                    height: 1.5
                                    radius: 0.75
                                    color: root.sty.textDim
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
                            strokeColor: root.sty.matrixOff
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
                                startAngle: -90
                                sweepAngle: Math.max(12, (Number(feedsLogoEmblem.arcRatio) || 0.08) * 360)
                            }
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        anchors.centerIn: parent
                        color: root.sty.card
                        border.width: 1
                        border.color: (logoHover.hovered || root.isSyncCooldown) ? root.logoAccent : root.sty.border
                        Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animSmooth } }

                        Canvas {
                            id: feedsLogoCanvas
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            antialiasing: true
                            renderStrategy: Canvas.Cooperative
                            layer.enabled: true
                            layer.smooth: true
                            rotation: root.logoSpinAngle

                            readonly property color accentCol: root.logoAccent
                            readonly property bool activePulse: root.isSyncCooldown || root.hasActiveTorrents
                            readonly property color bgCol: root.sty.card
                            readonly property color textCol: root.sty.text

                            onAccentColChanged: if (root.isCurrentTab && visible) requestPaint()
                            onActivePulseChanged: if (root.isCurrentTab && visible) requestPaint()
                            onBgColChanged: if (root.isCurrentTab && visible) requestPaint()
                            onVisibleChanged: if (visible) requestPaint()

                            onPaint: {
                                if (!visible || width <= 0 || height <= 0) return;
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

                    HoverHandler { id: logoHover; enabled: root.isCurrentTab }
                    WheelHandler {
                        enabled: root.isCurrentTab
                        onWheel: (event) => root.cycleRss(event.angleDelta.y > 0 ? -1 : 1)
                    }
                    MouseArea {
                        id: logoMouse
                        anchors.fill: parent
                        hoverEnabled: false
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
                            required property var modelData
                            readonly property bool isSelected: root.activeFxCalc === modelData.pair
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: root.sty.rad(10)
                            color: isSelected
                                   ? Qt.alpha(root.sty.accent, root.sty.isDark ? 0.16 : 0.12)
                                   : (fxHover.hovered ? Qt.tint(root.sty.card, Qt.alpha(root.sty.accent, 0.08)) : root.sty.card)
                            border.width: 1
                            border.color: isSelected
                                          ? root.sty.accent
                                          : (fxHover.hovered ? Qt.alpha(root.sty.accent, 0.55) : root.sty.border)
                            scale: fxMa.pressed ? 0.94 : 1.0

                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 1.5
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: fxCard.modelData.pair
                                    textFormat: Text.PlainText
                                    font.family: root.sty.fontMono
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: fxCard.isSelected ? root.sty.accent : root.sty.textDim
                                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: fxCard.modelData.prefix + (SystemState[fxCard.modelData.key] || "--")
                                    textFormat: Text.PlainText
                                    font.family: root.sty.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: root.sty.accent
                                }
                            }

                            HoverHandler { id: fxHover; enabled: root.isCurrentTab }
                            MouseArea {
                                id: fxMa
                                anchors.fill: parent
                                hoverEnabled: false
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.RightButton) {
                                        root.copyText(SystemState[fxCard.modelData.key], fxCard.modelData.pair);
                                    } else if (fxCard.isSelected) {
                                        root.activeFxCalc = "";
                                        root.fxReversed = false;
                                    } else {
                                        // Для USD/CNY сразу ставим ввод в китайских юанях (CNY -> USD)
                                        root.fxReversed = (fxCard.modelData.pair === "USD/CNY");
                                        root.activeFxCalc = fxCard.modelData.pair;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // ЛЕНИВЫЙ ВЫДВИЖНОЙ ДВУСТОРОННИЙ КОНВЕРТЕР ВАЛЮТ (CNY ⇄ USD И ДР.)
            // =================================================================
            Loader {
                id: fxDrawerLoader
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 30 : 0
                active: root.isCurrentTab && root.activeFxCalc !== ""
                visible: active
                sourceComponent: fxDrawerComp
            }

            Component {
                id: fxDrawerComp
                Rectangle {
                    id: fxDrawer
                    radius: root.sty.rad(9)
                    color: root.sty.card
                    border.width: 1
                    border.color: root.sty.accent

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

                    Component.onCompleted: fxFocusTimer.restart()
                    Component.onDestruction: fxFocusTimer.stop()

                    Connections {
                        target: root
                        function onActiveFxCalcChanged(): void {
                            if (root.activeFxCalc !== "") fxFocusTimer.restart();
                        }
                        function onFxReversedChanged(): void {
                            if (root.activeFxCalc !== "") fxFocusTimer.restart();
                        }
                        function onFxInputAmountChanged(): void {
                            if (fxAmtInput.text !== root.fxInputAmount) {
                                fxAmtInput.text = root.fxInputAmount;
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: root.gridGap

                        // Кликабельная кнопка-бейдж выбора валюты ввода (CNY ⇄ / USD ⇄)
                        Rectangle {
                            Layout.preferredWidth: swapCurrencyLbl.implicitWidth + 10
                            Layout.preferredHeight: 20
                            radius: root.sty.rad(6)
                            color: swapHover.hovered ? Qt.alpha(root.sty.accent, 0.16) : root.sty.elevated
                            border.width: 1
                            border.color: swapHover.hovered ? root.sty.accent : root.sty.border
                            scale: swapMa.pressed ? 0.92 : 1.0

                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            Text {
                                id: swapCurrencyLbl
                                anchors.centerIn: parent
                                text: root.getInputCurrencyLabel(fxDrawer.shownFxCalc, root.fxReversed) + " ⇄"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: root.sty.accent
                            }

                            HoverHandler { id: swapHover; enabled: root.isCurrentTab }
                            MouseArea {
                                id: swapMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.fxReversed = !root.fxReversed
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 74
                            Layout.preferredHeight: 20
                            radius: root.sty.rad(6)
                            color: root.sty.elevated
                            border.width: 1
                            border.color: fxAmtInput.activeFocus ? root.sty.accent : root.sty.border
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                            TextInput {
                                id: fxAmtInput
                                anchors.fill: parent
                                anchors.leftMargin: 5; anchors.rightMargin: 5
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true
                                color: root.sty.text
                                selectionColor: root.sty.accent
                                selectedTextColor: root.sty.onAccent
                                text: root.fxInputAmount
                                selectByMouse: true
                                clip: true
                                inputMethodHints: Qt.ImhFormattedNumbersOnly
                                validator: RegularExpressionValidator { regularExpression: /^[0-9]*[.,]?[0-9]*$/ }
                                onTextEdited: root.fxInputAmount = text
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
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono; font.pixelSize: 9
                            color: root.sty.textDim
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.formatConverted(fxDrawer.shownFxCalc, root.fxInputAmount, root.fxReversed)
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono; font.pixelSize: 9; font.bold: true
                            color: root.sty.success
                        }

                        Rectangle {
                            Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: root.sty.rad(6)
                            color: copyResHover.hovered ? Qt.alpha(root.sty.accent, 0.16) : root.sty.elevated
                            border.width: 1
                            border.color: copyResHover.hovered ? root.sty.accent : root.sty.border
                            scale: copyResMa.pressed ? 0.90 : 1.0

                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "󰆏"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono; font.pixelSize: 9; color: root.sty.accent
                            }
                            HoverHandler { id: copyResHover; enabled: root.isCurrentTab }
                            MouseArea {
                                id: copyResMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyText(root.formatConverted(fxDrawer.shownFxCalc, root.fxInputAmount, root.fxReversed), "RESULT")
                            }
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
                    radius: root.sty.rad(10)
                    color: root.sty.card
                    border.width: 1
                    border.color: SystemState.torrentActiveCount > 0 ? (root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol) : root.sty.border
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animSmooth } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: root.gridGap

                        Text {
                            id: torrentGlyph
                            text: root.torrentPaused ? "󰏤" : "󰇚"
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono
                            font.pixelSize: 14
                            color: SystemState.torrentActiveCount > 0 ? (root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol) : root.sty.textDim
                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                            property real dlOffset: 0
                            transform: Translate { y: torrentGlyph.dlOffset }

                            SequentialAnimation on dlOffset {
                                running: root.isCurrentTab && torrentGlyph.visible && root.hasActiveTorrents && root.sty.allowAnims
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
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: SystemState.torrentActiveCount > 0
                                       ? (root.torrentPaused ? root.sty.warning : root.sty.success)
                                       : root.sty.textDim
                                Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            }

                            Text {
                                text: SystemState.torrentSummary
                                textFormat: Text.PlainText
                                font.family: root.sty.fontDisplay
                                font.pixelSize: 8
                                color: root.sty.text
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                visible: SystemState.torrentActiveCount > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 2.5
                                radius: 1.25
                                color: root.sty.trackBg

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 1.25
                                    color: root.torrentPaused ? root.torrentPausedCol : root.torrentActiveCol
                                    transform: Scale {
                                        origin.x: 0
                                        xScale: Math.max(0.04, Math.min(1.0, Number(SystemState["torrentProgress"] !== undefined ? SystemState["torrentProgress"] : 0) || 0))
                                        Behavior on xScale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animSmooth; easing.type: root.sty.easeStd } }
                                    }
                                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }

                        Rectangle {
                            id: pauseBtn
                            visible: SystemState.torrentActiveCount > 0
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: root.sty.rad(7)
                            readonly property color pauseAccent: root.torrentPaused ? root.torrentActiveCol : root.torrentPausedCol
                            color: pauseHover.hovered ? Qt.alpha(pauseAccent, 0.16) : root.sty.elevated
                            border.width: 1
                            border.color: pauseHover.hovered ? pauseAccent : root.sty.border
                            scale: pauseMa.pressed ? 0.90 : 1.0

                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: root.torrentPaused ? "󰐊" : "󰏤"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono; font.pixelSize: 10
                                color: pauseBtn.pauseAccent
                                Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            }

                            HoverHandler { id: pauseHover; enabled: root.isCurrentTab && SystemState.torrentActiveCount > 0 }
                            MouseArea {
                                id: pauseMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleTorrents()
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 118
                    Layout.preferredHeight: 44
                    radius: root.sty.rad(10)
                    color: ghHover.hovered ? Qt.tint(root.sty.card, Qt.alpha(root.sty.accent, 0.10)) : root.sty.card
                    border.width: 1
                    border.color: (SystemState.ghUnreadCount > 0 || ghHover.hovered) ? root.sty.accent : root.sty.border
                    scale: ghMa.pressed ? 0.95 : 1.0

                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: 6

                        Text {
                            text: "󰊤"
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono
                            font.pixelSize: 14
                            color: (SystemState.ghUnreadCount > 0 || ghHover.hovered) ? root.sty.accent : root.sty.textDim
                            scale: ghHover.hovered ? 1.1 : 1.0
                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }
                        }

                        Column {
                            spacing: 1
                            Text {
                                text: "GITHUB"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: root.sty.textDim
                            }
                            Text {
                                text: SystemState.ghUnreadCount + " UNREAD"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.ghUnreadCount > 0 ? root.sty.accent : root.sty.text
                                Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            }
                        }
                    }

                    HoverHandler { id: ghHover; enabled: root.isCurrentTab }
                    MouseArea {
                        id: ghMa
                        anchors.fill: parent
                        hoverEnabled: false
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
                radius: root.sty.rad(9)
                color: root.sty.card
                border.width: 1
                border.color: rssBoxHover.hovered ? Qt.alpha(root.sty.accent, 0.45) : root.sty.border
                Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                HoverHandler { id: rssBoxHover; enabled: root.isCurrentTab }
                WheelHandler {
                    enabled: root.isCurrentTab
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
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.sty.warning
                    }

                    Item {
                        id: rssTitleWrap
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        property real slideX: 0.0
                        property real textAlpha: 1.0

                        Connections {
                            target: root
                            function onRssIndexChanged(): void {
                                if (root.sty.allowAnims) {
                                    rssSlideAnim.restart();
                                } else {
                                    rssTitleWrap.slideX = 0.0;
                                    rssTitleWrap.textAlpha = 1.0;
                                }
                            }
                        }

                        ParallelAnimation {
                            id: rssSlideAnim
                            NumberAnimation {
                                target: rssTitleWrap
                                property: "slideX"
                                from: root._rssSlideDir * 12
                                to: 0
                                duration: root.sty.dur(210)
                                easing.type: root.sty.easeStd
                            }
                            NumberAnimation {
                                target: rssTitleWrap
                                property: "textAlpha"
                                from: 0.2
                                to: 1.0
                                duration: root.sty.dur(190)
                                easing.type: Easing.OutCubic
                            }
                        }

                        Text {
                            id: rssTitleTxt
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, rssTitleWrap.width)
                            opacity: Number(rssTitleWrap.textAlpha)
                            transform: Translate { x: Number(rssTitleWrap.slideX) }
                            text: (root.rssItems[root.rssIndex] && root.rssItems[root.rssIndex].title) || SystemState.rssHeadline || ""
                            textFormat: Text.PlainText
                            font.family: root.sty.fontDisplay
                            font.pixelSize: 8
                            color: rssTitleHover.hovered ? root.sty.accent : root.sty.text
                            elide: Text.ElideRight
                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                            HoverHandler { id: rssTitleHover; enabled: root.isCurrentTab }
                            MouseArea {
                                id: rssTitleMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    let cur = root.rssItems[root.rssIndex];
                                    let targetUrl = (cur && cur.url) ? String(cur.url) : "";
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
                            width: 17; height: 18; radius: root.sty.rad(5)
                            color: prevHover.hovered ? Qt.alpha(root.sty.accent, 0.14) : root.sty.elevated
                            border.width: 1
                            border.color: prevHover.hovered ? root.sty.accent : root.sty.border
                            scale: prevMa.pressed ? 0.88 : 1.0

                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "‹"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono; font.pixelSize: 9; color: root.sty.text
                            }
                            HoverHandler { id: prevHover; enabled: root.isCurrentTab }
                            MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleRss(-1) }
                        }

                        Rectangle {
                            width: 17; height: 18; radius: root.sty.rad(5)
                            color: nextHover.hovered ? Qt.alpha(root.sty.accent, 0.14) : root.sty.elevated
                            border.width: 1
                            border.color: nextHover.hovered ? root.sty.accent : root.sty.border
                            scale: nextMa.pressed ? 0.88 : 1.0

                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "›"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono; font.pixelSize: 9; color: root.sty.text
                            }
                            HoverHandler { id: nextHover; enabled: root.isCurrentTab }
                            MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleRss(1) }
                        }
                    }

                    Text {
                        visible: root.lastSyncStr !== "--:--"
                        text: root.lastSyncStr
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono; font.pixelSize: 7
                        color: root.sty.textDim
                    }

                    Rectangle {
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: refLbl.implicitWidth + 10
                        radius: root.sty.rad(6)
                        color: root.isSyncCooldown
                               ? root.sty.accent
                               : (syncHover.hovered ? Qt.alpha(root.sty.accent, 0.14) : root.sty.elevated)
                        border.width: 1
                        border.color: (root.isSyncCooldown || syncHover.hovered) ? root.sty.accent : root.sty.border
                        scale: syncMa.pressed ? 0.92 : 1.0

                        Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                        Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                        Text {
                            id: refLbl
                            anchors.centerIn: parent
                            text: root.isSyncCooldown ? "WAIT" : "SYNC"
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: root.isSyncCooldown ? root.sty.onAccent : root.sty.accent
                            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                        }

                        HoverHandler { id: syncHover; enabled: root.isCurrentTab }
                        MouseArea {
                            id: syncMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.triggerFeedsSync(false)
                        }
                    }
                }
            }
        }
    }
}

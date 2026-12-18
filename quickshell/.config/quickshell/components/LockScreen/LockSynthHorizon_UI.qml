import QtQuick
import QtQuick.Layouts

// =========================================================================
// LOCK STYLE 7: SYNTHWAVE HORIZON GRID (55/45 Sky+Sun / 3D Grid + Reflections)
// =========================================================================
Item {
    id: synthView
    required property var lock
    anchors.fill: parent

    readonly property bool animEnabled: !lock.perfMode && !lock.reduceMotion && lock.durMul > 0
    readonly property color gridAccent: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.accent
    readonly property color sunTop: lock.isDark
                                    ? Qt.lighter(gridAccent, 1.32)
                                    : Qt.darker(gridAccent, 1.02)
    readonly property color sunBottom: lock.isDark
                                       ? Qt.rgba(gridAccent.r * 0.9, gridAccent.g * 0.42, gridAccent.b * 0.82, 1.0)
                                       : Qt.lighter(gridAccent, 1.45)
    readonly property real horizonY: Math.round(height * 0.55)
    readonly property int passLen: lock.auth.buffer.length
    property real warpBoost: 0.0

    function pad2(n) { return n < 10 ? "0" + n : "" + n; }

    NumberAnimation {
        id: warpAnim
        target: synthView
        property: "warpBoost"
        to: 1.0
        duration: Math.max(1, lock.dur(480))
        easing.type: Easing.InExpo
    }

    Connections {
        target: synthView.lock.auth
        function onLeavingChanged() {
            if (synthView.lock.auth.leaving && synthView.animEnabled) warpAnim.restart();
        }
    }

    Connections {
        target: synthView.lock
        function onCavaFrame() { horizonCanvas.requestPaint(); }
        function onTunnelFrame() { if (!synthView.lock.cavaHasAudio) horizonCanvas.requestPaint(); }
        function onGlitchSplitXChanged() { horizonCanvas.requestPaint(); }
        function onFlashChanged() { horizonCanvas.requestPaint(); }
    }

    Item {
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(380)); easing.type: Easing.InCubic } }

        // =================================================================
        // 1. ХОЛСТ: НЕБО (55%), СОЛНЦЕ + CAVA, 3D-СЕТКА (45%) И ОТРАЖЕНИЕ
        // =================================================================
        Canvas {
            id: horizonCanvas
            renderStrategy: Canvas.Cooperative
            anchors.fill: parent
            property color bgCol: lock.cBg
            property color accCol: synthView.gridAccent
            property bool darkMode: lock.isDark
            onBgColChanged: requestPaint()
            onAccColChanged: requestPaint()
            onDarkModeChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);

                var cx = width * 0.5;
                var hy = synthView.horizonY;
                var bg = synthView.lock.cBg;
                var acc = synthView.gridAccent;
                var sTop = synthView.sunTop;
                var sBot = synthView.sunBottom;
                var txt = synthView.lock.cText;
                var phase = synthView.animEnabled ? synthView.lock.tunnelPhase : 0.25;
                var warp = synthView.warpBoost;
                var glitch = synthView.animEnabled ? synthView.lock.glitchSplitX : 0;

                // --- A. НЕБО (верхние 55%) ---
                var skyGrad = ctx.createLinearGradient(0, 0, 0, hy);
                skyGrad.addColorStop(0.0, Qt.rgba(bg.r, bg.g, bg.b, darkMode ? 0.45 : 0.35));
                skyGrad.addColorStop(0.72, Qt.rgba(bg.r, bg.g, bg.b, darkMode ? 0.25 : 0.22));
                skyGrad.addColorStop(1.0, Qt.rgba(acc.r, acc.g, acc.b, darkMode ? 0.22 : 0.18));
                ctx.fillStyle = skyGrad;
                ctx.fillRect(0, 0, width, hy);

                // --- B. КРУПНОЕ СЕГМЕНТИРОВАННОЕ СОЛНЦЕ ---
                var sunR = (182 + synthView.lock.bassEnergy * (synthView.animEnabled ? 12 : 0)) * (1.0 + warp * 0.55);
                var sunCy = hy - sunR * 0.62;

                ctx.save();
                ctx.beginPath();
                ctx.rect(0, 0, width, hy);
                ctx.clip();

                // Мягкий ореол за солнцем
                var halo = ctx.createRadialGradient(cx, sunCy, sunR * 0.4, cx, sunCy, sunR * 1.55);
                halo.addColorStop(0.0, Qt.rgba(acc.r, acc.g, acc.b, darkMode ? 0.32 : 0.24));
                halo.addColorStop(1.0, Qt.rgba(acc.r, acc.g, acc.b, 0.0));
                ctx.fillStyle = halo;
                ctx.fillRect(cx - sunR * 1.6, sunCy - sunR * 1.6, sunR * 3.2, sunR * 3.2);

                // Само солнце с ретро-полосами среза в нижней части
                ctx.save();
                ctx.beginPath();
                ctx.arc(cx + glitch * 0.3, sunCy, sunR, 0, Math.PI * 2);
                ctx.clip();

                var sg = ctx.createLinearGradient(0, sunCy - sunR, 0, sunCy + sunR);
                sg.addColorStop(0.0, sTop);
                sg.addColorStop(1.0, sBot);
                ctx.fillStyle = sg;
                ctx.fillRect(cx - sunR - 40, sunCy - sunR, sunR * 2 + 80, sunR * 2);

                // Спокойные горизонтальные полосы-срезы нижней трети солнца
                ctx.fillStyle = Qt.rgba(bg.r, bg.g, bg.b, darkMode ? 0.82 : 0.72);
                var slices = [0.22, 0.36, 0.49, 0.61, 0.73, 0.84];
                for (var si = 0; si < slices.length; si++) {
                    var sy = sunCy + sunR * slices[si];
                    var sh = 3 + si * 2.2;
                    ctx.fillRect(cx - sunR - 40, sy, sunR * 2 + 80, sh);
                }
                ctx.restore();

                // Симметричный Cava-эквалайзер вдоль горизонта (только когда играет музыка)
                if (synthView.lock.mediaActive) {
                    var bars = synthView.lock.cavaBars;
                    var hasAudio = synthView.lock.cavaHasAudio;
                    var halfN = 24;
                    var spanW = width * 0.46;
                    var step = spanW / halfN;
                    ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, darkMode ? 0.62 : 0.50);
                    for (var bi = 0; bi < halfN; bi++) {
                        var v = hasAudio
                                ? (bars ? (bars[bi] || 0) : 0)
                                : (0.06 + 0.04 * Math.sin(synthView.lock.idlePhase + bi * 0.4));
                        var bh = 4 + v * 92;
                        var bw = Math.max(4, step * 0.55);
                        var ox = 220 + bi * step;
                        if (cx + ox < width - 40) {
                            ctx.fillRect(cx + ox, hy - bh, bw, bh);
                            ctx.fillRect(cx - ox - bw, hy - bh, bw, bh);
                        }
                    }
                }
                ctx.restore();

                // --- C. ЗЕМЛЯ (нижние 45%): ОТРАЖЕНИЕ СОЛНЦА + 3D-СЕТКА ---
                ctx.save();
                ctx.beginPath();
                ctx.rect(0, hy, width, height - hy);
                ctx.clip();

                var floorGrad = ctx.createLinearGradient(0, hy, 0, height);
                floorGrad.addColorStop(0.0, Qt.rgba(bg.r, bg.g, bg.b, darkMode ? 0.82 : 0.76));
                floorGrad.addColorStop(1.0, Qt.rgba(bg.r, bg.g, bg.b, darkMode ? 0.96 : 0.92));
                ctx.fillStyle = floorGrad;
                ctx.fillRect(0, hy, width, height - hy);

                // Мягкое перевёрнутое отражение солнца под горизонтом
                var reflGrad = ctx.createRadialGradient(cx, hy + 28, 12, cx, hy + 110, sunR * 1.15);
                reflGrad.addColorStop(0.0, Qt.rgba(acc.r, acc.g, acc.b, darkMode ? 0.28 : 0.22));
                reflGrad.addColorStop(0.65, Qt.rgba(sBot.r, sBot.g, sBot.b, darkMode ? 0.12 : 0.10));
                reflGrad.addColorStop(1.0, Qt.rgba(acc.r, acc.g, acc.b, 0.0));
                ctx.fillStyle = reflGrad;
                ctx.fillRect(cx - sunR * 1.3, hy, sunR * 2.6, 260);

                // Перспективные лучи (из точки схода)
                var floorH = height - hy;
                ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, darkMode ? 0.42 : 0.36);
                ctx.lineWidth = 1.5;
                var rayCount = 16;
                for (var r = -rayCount; r <= rayCount; r++) {
                    var topX = cx + r * 58;
                    var botX = cx + r * 265;
                    ctx.beginPath();
                    ctx.moveTo(topX, hy);
                    ctx.lineTo(botX, height);
                    ctx.stroke();
                }

                // Бегущие горизонтальные линии перспективы (квадратичный шаг глубины)
                var hLines = 14;
                for (var hi = 0; hi < hLines; hi++) {
                    var t = ((hi + phase) / hLines);
                    var yPos = hy + Math.pow(t, 2.25) * floorH;
                    var alpha = (0.14 + 0.62 * t) * (darkMode ? 1.0 : 0.82);
                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, alpha);
                    ctx.lineWidth = 1.0 + t * 1.4;
                    ctx.beginPath();
                    ctx.moveTo(0, yPos);
                    ctx.lineTo(width, yPos);
                    ctx.stroke();
                }
                ctx.restore();

                // Центральная линия горизонта
                ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.92);
                ctx.lineWidth = 2;
                ctx.beginPath();
                ctx.moveTo(0, hy);
                ctx.lineTo(width, hy);
                ctx.stroke();

                // --- D. VHS-ТРЕКИНГ ПРИ ОШИБКЕ АВТОРИЗАЦИИ ---
                if (synthView.lock.auth.fail || Math.abs(glitch) > 1.0) {
                    var bandAlpha = synthView.lock.auth.fail ? 0.24 : 0.14;
                    ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, bandAlpha);
                    ctx.fillRect(0, hy - 74 + glitch * 0.6, width, 6);
                    ctx.fillRect(0, hy + 88 - glitch * 0.5, width, 9);
                    ctx.fillStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.16);
                    ctx.fillRect(0, hy + 190 + glitch, width, 4);
                }
            }
        }

        // =================================================================
        // 2. КАМКОРДЕРНЫЙ OSD В ВЕРХНИХ УГЛАХ
        // =================================================================
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 42

            // Левый угол: PLAY ▶ / STBY + название трека или аптайм
            Row {
                spacing: 14
                Rectangle {
                    height: 30
                    width: osdStateTxt.implicitWidth + 20
                    color: Qt.alpha(lock.cBg, 0.58)
                    border.width: 1
                    border.color: synthView.gridAccent
                    Text {
                        id: osdStateTxt
                        anchors.centerIn: parent
                        text: lock.mediaActive
                              ? (lock.mediaPlaying ? "PLAY ▶" : "PAUSE ❚❚")
                              : "STBY"
                        color: synthView.gridAccent
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(14)
                        font.bold: true
                        font.letterSpacing: 2
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: lock.mediaActive
                          ? ((lock.mediaArtist !== "" ? (lock.mediaArtist + " — ") : "") + lock.mediaTitle)
                          : ("UP " + lock.uptimeStr + " · " + lock.hostName.toUpperCase())
                    color: lock.cText
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(14)
                    elide: Text.ElideRight
                    width: 480
                }
            }

            Item { Layout.fillWidth: true }

            // Правый угол: кассета батареи, CH-EN, CAPS [!]
            Row {
                spacing: 14

                Rectangle {
                    visible: lock.capsLockOn
                    height: 30
                    width: osdCapsTxt.implicitWidth + 16
                    color: Qt.alpha(lock.cWarning, 0.24)
                    border.width: 1
                    border.color: lock.cWarning
                    Text {
                        id: osdCapsTxt
                        anchors.centerIn: parent
                        text: "CAPS [!]"
                        color: lock.cWarning
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(13)
                        font.bold: true
                    }
                }

                Rectangle {
                    height: 30
                    width: osdChTxt.implicitWidth + 16
                    color: Qt.alpha(lock.cBg, 0.58)
                    border.width: 1
                    border.color: Qt.alpha(lock.cText, 0.35)
                    Text {
                        id: osdChTxt
                        anchors.centerIn: parent
                        text: "CH-" + lock.layout
                        color: lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(13)
                        font.bold: true
                    }
                }

                // Иконка батареи в стиле кассеты
                Rectangle {
                    height: 30
                    width: 108
                    color: Qt.alpha(lock.cBg, 0.58)
                    border.width: 1
                    border.color: (lock.hasBattery && lock.batteryPercent <= 20) ? lock.cDanger : Qt.alpha(lock.cText, 0.35)
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Rectangle {
                            width: 34; height: 14; anchors.verticalCenter: parent.verticalCenter
                            color: "transparent"; border.width: 1; border.color: lock.cText
                            Rectangle {
                                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 2
                                width: Math.max(2, (parent.width - 4) * (lock.hasBattery ? (lock.batteryPercent / 100.0) : 1.0))
                                color: (lock.hasBattery && lock.batteryPercent <= 20) ? lock.cDanger : synthView.gridAccent
                            }
                        }
                        Text {
                            text: lock.hasBattery ? (lock.batteryPercent + "%") : "AC"
                            color: lock.cText
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(13)
                            font.bold: true
                        }
                    }
                }
            }
        }

        // =================================================================
        // 3. ЧАСЫ НА ЧИСТОМ НЕБЕ И ЛИРИКА НАД ГОРИЗОНТОМ (+ ОТРАЖЕНИЕ НИЖЕ)
        // =================================================================
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 126
            spacing: 8
            transform: Translate { x: synthView.animEnabled ? (lock.glitchSplitX * 0.4) : 0 }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                Text {
                    text: synthView.pad2(lock.now.getHours()) + ":" + synthView.pad2(lock.now.getMinutes())
                    color: lock.cText
                    font.family: lock.fontUi
                    font.pixelSize: 138
                    font.weight: Font.Black
                    font.letterSpacing: 4
                }
                Text {
                    anchors.baseline: parent.children[0].baseline
                    text: synthView.pad2(lock.now.getSeconds())
                    color: synthView.gridAccent
                    font.family: lock.fontMono
                    font.pixelSize: 38
                    font.bold: true
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(lock.now, "dddd · dd MMMM yyyy").toUpperCase()
                color: lock.cText
                opacity: 0.78
                font.family: lock.fontMono
                font.pixelSize: lock.fs(15)
                font.letterSpacing: 5
            }
        }

        // Текущая строка лирики прямо над горизонтом (в тишине скрыта — нулевой мусор)
        Text {
            id: horizonLyric
            visible: lock.mediaActive && lock.lyricCurr !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: synthView.horizonY - 78
            width: 1120
            horizontalAlignment: Text.AlignHCenter
            text: lock.lyricCurr
            color: lock.cText
            font.family: lock.fontUi
            font.pixelSize: lock.fs(24)
            font.bold: true
            elide: Text.ElideRight
        }

        // Мягкое перевёрнутое отражение строки лирики под горизонтом (без шейдеров)
        Text {
            visible: horizonLyric.visible
            anchors.horizontalCenter: parent.horizontalCenter
            y: synthView.horizonY + 58
            width: 1120
            horizontalAlignment: Text.AlignHCenter
            text: lock.lyricCurr
            color: synthView.gridAccent
            opacity: lock.isDark ? 0.24 : 0.20
            font.family: lock.fontUi
            font.pixelSize: lock.fs(24)
            font.bold: true
            elide: Text.ElideRight
            transform: Scale { yScale: -0.78; origin.y: 14 }
        }

        // =================================================================
        // 4. ПОЛОСА ГИПЕРПРЫЖКА (ВВОД ПАРОЛЯ ПРЯМО НА ЛИНИИ ГОРИЗОНТА)
        // =================================================================
        Item {
            id: hyperjumpBar
            anchors.horizontalCenter: parent.horizontalCenter
            y: synthView.horizonY - 28
            width: 720
            height: 56
            transform: Translate { x: synthView.animEnabled ? (lock.glitchSplitX * 0.65) : 0 }

            Rectangle {
                anchors.fill: parent
                radius: 4
                color: Qt.alpha(lock.cBg, lock.isDark ? 0.84 : 0.88)
                border.width: lock.auth.fail ? 2 : 1.5
                border.color: synthView.gridAccent
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 12

                // Eye-Line слева: CH-EN
                Text {
                    text: "CH-" + lock.layout
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(12)
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                // Шевроны гиперпрыжка (каждый символ зажигает новый сегмент к точке схода)
                Row {
                    spacing: 5
                    visible: !lock.auth.fail && !lock.auth.busy && synthView.passLen > 0
                    Repeater {
                        model: Math.min(synthView.passLen, 16)
                        delegate: Text {
                            required property int index
                            text: "❯"
                            color: synthView.gridAccent
                            font.family: lock.fontMono
                            font.pixelSize: 22
                            font.bold: true
                            opacity: 0.55 + 0.45 * ((index + 1) / Math.max(1, Math.min(synthView.passLen, 16)))
                        }
                    }
                }

                Text {
                    visible: lock.auth.fail || lock.auth.busy || synthView.passLen === 0
                    text: lock.auth.fail
                          ? "TRACKING ERR // INVALID KEY"
                          : (lock.auth.busy ? "ENGAGING HYPERJUMP..." : "TYPE PASSCODE · ENTER TO JUMP")
                    color: lock.auth.fail ? lock.cDanger : (lock.auth.busy ? synthView.gridAccent : lock.cTextDim)
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(14)
                    font.bold: lock.auth.fail || lock.auth.busy
                    font.letterSpacing: 2
                }

                Item { Layout.fillWidth: true }

                // Eye-Line справа: CAPS [!]
                Text {
                    visible: lock.capsLockOn
                    text: "CAPS [!]"
                    color: lock.cWarning
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(12)
                    font.bold: true
                }
            }
        }

        // =================================================================
        // 5. НИЖНЯЯ ПОЛОСА ПИТАНИЯ
        // =================================================================
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 44
            spacing: 22

            Repeater {
                model: lock.powerActions
                delegate: Item {
                    id: sPwr
                    required property var modelData
                    required property int index
                    readonly property bool isSel: lock.pm === index || sPwrMa.containsMouse
                    width: sPwrTxt.implicitWidth + 32
                    height: 36

                    Rectangle {
                        anchors.fill: parent
                        radius: 4
                        color: Qt.alpha(lock.cBg, sPwr.isSel ? 0.85 : 0.55)
                        border.width: 1
                        border.color: sPwr.isSel ? synthView.gridAccent : Qt.alpha(lock.cTextDim, 0.38)
                    }

                    Rectangle {
                        visible: sPwr.isSel
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 2
                        color: synthView.gridAccent
                    }

                    Text {
                        id: sPwrTxt
                        anchors.centerIn: parent
                        text: sPwr.modelData.t
                        color: sPwr.isSel ? synthView.gridAccent : lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(12)
                        font.bold: sPwr.isSel
                        font.letterSpacing: 2
                    }

                    MouseArea {
                        id: sPwrMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: lock.powerActionRequested(sPwr.modelData.act)
                    }
                }
            }
        }
    }
}

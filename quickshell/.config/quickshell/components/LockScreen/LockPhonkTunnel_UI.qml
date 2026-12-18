import QtQuick
import QtQuick.Layouts

Item {
    id: phonkView
    required property var lock
    anchors.fill: parent

    Connections {
        target: phonkView.lock
        function onCavaFrame() {
            subBassWaveCanvas.requestPaint();
            perimeterEqCanvas.requestPaint();
        }
        function onTunnelFrame() {
            tunnelCanvas.requestPaint();
        }
    }

    // =================================================================
    // ===  СЛОЙ 1: БЕСКОНЕЧНЫЙ ПУЛЬСИРУЮЩИЙ ТУННЕЛЬ (№2) + СЕТКА (№3) ==
    // =================================================================
    Item {
        id: backdropLayer
        anchors.fill: parent
        // При входе (auth.leaving) туннель ускоряется навстречу камере (№14)
        scale: lock.auth.leaving ? 1.45 : 1.0
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        transformOrigin: Item.Center
        Behavior on scale { NumberAnimation { duration: Math.max(1, lock.dur(420)); easing.type: Easing.InExpo } }
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(360)); easing.type: Easing.InQuad } }

        // №2. Бесконечный пульсирующий перспективный туннель (Pulsing Perspective Tunnel)
        Canvas {
            id: tunnelCanvas
            renderStrategy: Canvas.Cooperative
            anchors.fill: parent
            visible: !lock.perfMode
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var cx = width / 2;
                var cy = height / 2;
                var rings = 10;
                var baseCol = lock.flash ? lock.cDanger : lock.accent;

                for (var i = 0; i < rings; i++) {
                    // Непрерывный зум от центра к краям экрана
                    var u = (i + lock.tunnelPhase) / rings;
                    var scaleFactor = Math.pow(u, 1.85);
                    var rw = width * 1.18 * scaleFactor;
                    var rh = height * 1.18 * scaleFactor;
                    if (rw < 12 || rh < 12) continue;

                    // Плавное появление в центре и затухание у краёв экрана
                    var fadeIn = Math.min(1.0, u * 4.5);
                    var fadeOut = 1.0 - Math.pow(u, 2.6);
                    var alpha = fadeIn * fadeOut * (0.14 + 0.28 * lock.bassEnergy + 0.12 * lock.beatPump);

                    ctx.strokeStyle = Qt.rgba(baseCol.r, baseCol.g, baseCol.b, Math.max(0, Math.min(0.65, alpha)));
                    ctx.lineWidth = 1.0 + 2.4 * scaleFactor * (0.6 + lock.bassEnergy);
                    ctx.strokeRect(cx - rw / 2, cy - rh / 2, rw, rh);
                }
            }
        }

        // №3. Инженерная разметка монтажного постера (Editorial Safe-Zone Grid)
        Canvas {
            id: safeZoneGridCanvas
            anchors.fill: parent
            opacity: lock.isDark ? 0.11 : 0.14
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var col = lock.cText;
                ctx.strokeStyle = col;
                ctx.fillStyle = col;
                ctx.lineWidth = 1.0;

                var m = 36;
                var cx = width / 2;
                var cy = height / 2;

                // Рамка отступов по периметру
                ctx.strokeRect(m, m, width - m * 2, height - m * 2);

                // Центральное перекрестие позади часов
                ctx.beginPath();
                ctx.moveTo(cx, m);
                ctx.lineTo(cx, height - m);
                ctx.moveTo(m, cy);
                ctx.lineTo(width - m, cy);
                ctx.stroke();

                // Деления линейки по бокам (шаг 20 px, крупные каждые 100 px)
                for (var y = m + 20; y < height - m; y += 20) {
                    var isMajor = ((y - m) % 100 === 0);
                    var tickLen = isMajor ? 14 : 6;
                    ctx.beginPath();
                    ctx.moveTo(m, y);
                    ctx.lineTo(m + tickLen, y);
                    ctx.moveTo(width - m, y);
                    ctx.lineTo(width - m - tickLen, y);
                    ctx.stroke();
                }

                // Угловые визирные уголки (crop marks)
                var cm = 24;
                var ins = 64;
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                // Top-Left
                ctx.moveTo(ins, ins + cm); ctx.lineTo(ins, ins); ctx.lineTo(ins + cm, ins);
                // Top-Right
                ctx.moveTo(width - ins - cm, ins); ctx.lineTo(width - ins, ins); ctx.lineTo(width - ins, ins + cm);
                // Bottom-Left
                ctx.moveTo(ins, height - ins - cm); ctx.lineTo(ins, height - ins); ctx.lineTo(ins + cm, height - ins);
                // Bottom-Right
                ctx.moveTo(width - ins - cm, height - ins); ctx.lineTo(width - ins, height - ins); ctx.lineTo(width - ins, height - ins - cm);
                ctx.stroke();
            }
        }

        // №11. Симметричная звуковая волна позади контурных цифр (Sub-Bass Wave Backdrop)
        Canvas {
            id: subBassWaveCanvas
            renderStrategy: Canvas.Cooperative
            width: 1120
            height: 560
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -20
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var n = lock.cavaCount;
                var cy = height / 2;
                var stepX = width / (n - 1);
                var waveCol = lock.flash ? lock.cDanger : lock.accent;

                var grad = ctx.createLinearGradient(0, cy - 240, 0, cy + 240);
                grad.addColorStop(0.0, Qt.rgba(waveCol.r, waveCol.g, waveCol.b, 0.04));
                grad.addColorStop(0.5, Qt.rgba(waveCol.r, waveCol.g, waveCol.b, lock.cavaHasAudio ? 0.34 : 0.10));
                grad.addColorStop(1.0, Qt.rgba(waveCol.r, waveCol.g, waveCol.b, 0.04));

                // Верхний контур симметричной волны
                ctx.beginPath();
                ctx.moveTo(0, cy);
                for (var i = 0; i < n; i++) {
                    var distC = Math.abs(i - (n / 2 - 0.5));
                    var fIdx = Math.min(n - 1, Math.floor(distC * 1.8));
                    var v = lock.cavaHasAudio ? (lock.cavaBars[fIdx] || 0) : (0.06 + 0.04 * Math.sin(lock.idlePhase + i * 0.25));
                    var env = 1.0 - Math.pow(distC / (n / 2), 1.6);
                    var amp = (14 + v * 230) * (0.25 + 0.75 * env);
                    var x = i * stepX;
                    ctx.lineTo(x, cy - amp);
                }
                // Нижний зеркальный контур волны
                for (var j = n - 1; j >= 0; j--) {
                    var distC2 = Math.abs(j - (n / 2 - 0.5));
                    var fIdx2 = Math.min(n - 1, Math.floor(distC2 * 1.8));
                    var v2 = lock.cavaHasAudio ? (lock.cavaBars[fIdx2] || 0) : (0.06 + 0.04 * Math.sin(lock.idlePhase + j * 0.25));
                    var env2 = 1.0 - Math.pow(distC2 / (n / 2), 1.6);
                    var amp2 = (14 + v2 * 230) * (0.25 + 0.75 * env2);
                    var x2 = j * stepX;
                    ctx.lineTo(x2, cy + amp2);
                }
                ctx.closePath();
                ctx.fillStyle = grad;
                ctx.fill();

                ctx.strokeStyle = Qt.rgba(waveCol.r, waveCol.g, waveCol.b, 0.55);
                ctx.lineWidth = 1.8;
                ctx.stroke();
            }
        }
    }

    // =================================================================
    // ===  СЛОЙ 2: ЦЕНТРАЛЬНЫЙ 3D-ПОСТЕР (ЧАСЫ + ЦЕНЗУРНАЯ ЛЕНТА)    ===
    // =================================================================
    Item {
        id: poster3DStage
        width: 1920
        height: 1080
        // №5 Camera Pump на басу + №14 Провал в туннель при auth.leaving
        scale: lock.auth.leaving
               ? 1.42
               : ((0.92 + 0.08 * lock.reveal) * (1.0 + 0.055 * lock.beatPump))
        opacity: lock.auth.leaving ? 0.0 : lock.reveal
        transformOrigin: Item.Center

        Behavior on scale {
            enabled: lock.auth.leaving
            NumberAnimation { duration: Math.max(1, lock.dur(380)); easing.type: Easing.InExpo }
        }
        Behavior on opacity {
            enabled: lock.auth.leaving
            NumberAnimation { duration: Math.max(1, lock.dur(320)); easing.type: Easing.InQuad }
        }

        // №4. Настоящий 3D-наклон постера в такт басу и нажатиям клавиш
        transform: [
            Rotation {
                origin.x: 960
                origin.y: 540
                axis { x: 1; y: 0; z: 0 }
                angle: lock.tiltX
            },
            Rotation {
                origin.x: 960
                origin.y: 540
                axis { x: 0; y: 1; z: 0 }
                angle: lock.tiltY
            }
        ]

        // -------------------------------------------------------------
        // №1. МОНОЛИТНЫЕ ВЕРТИКАЛЬНЫЕ ЧАСЫ НА ~70% ВЫСОТЫ ЭКРАНА
        // -------------------------------------------------------------
        Item {
            id: stackedClock
            width: 900
            height: 750
            anchors.horizontalCenter: parent.horizontalCenter
            y: 120

            readonly property string hhStr: Qt.formatTime(lock.now, "hh")
            readonly property string mmStr: Qt.formatTime(lock.now, "mm")
            readonly property int digitPx: lock.fs(355)
            readonly property real rgbSplitX: lock.rgbSplitActive ? 10 : 0

            // Хроматический двойник: КРАСНЫЙ КАНАЛ (№5 Beat Pump & RGB Split)
            Column {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -stackedClock.rgbSplitX - lock.glitchSplitX * 0.45
                spacing: -Math.round(stackedClock.digitPx * 0.22)
                visible: lock.rgbSplitActive && !lock.perfMode
                opacity: 0.62

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: stackedClock.hhStr
                    color: "#ff1744"
                    font.family: lock.fontUi
                    font.pixelSize: stackedClock.digitPx
                    font.weight: Font.Black
                    lineHeight: 0.78
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: stackedClock.mmStr
                    color: "#ff1744"
                    font.family: lock.fontUi
                    font.pixelSize: stackedClock.digitPx
                    font.weight: Font.Black
                    lineHeight: 0.78
                }
            }

            // Хроматический двойник: ЦИАНОВЫЙ КАНАЛ (№5 Beat Pump & RGB Split)
            Column {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: stackedClock.rgbSplitX + lock.glitchSplitX * 0.45
                spacing: -Math.round(stackedClock.digitPx * 0.22)
                visible: lock.rgbSplitActive && !lock.perfMode
                opacity: 0.62

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: stackedClock.hhStr
                    color: "#00e5ff"
                    font.family: lock.fontUi
                    font.pixelSize: stackedClock.digitPx
                    font.weight: Font.Black
                    lineHeight: 0.78
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: stackedClock.mmStr
                    color: "#00e5ff"
                    font.family: lock.fontUi
                    font.pixelSize: stackedClock.digitPx
                    font.weight: Font.Black
                    lineHeight: 0.78
                }
            }

            // НИЖНИЙ СЛОЙ ЦИФР: Сплошная заливка accent со жёстким смещением 10×10 px
            Column {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 10 - lock.glitchSplitX
                anchors.verticalCenterOffset: 10
                spacing: -Math.round(stackedClock.digitPx * 0.22)

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: stackedClock.hhStr
                    color: lock.flash || lock.auth.fail ? lock.cDanger : (lock.dropNegative ? lock.cText : lock.accent)
                    font.family: lock.fontUi
                    font.pixelSize: stackedClock.digitPx
                    font.weight: Font.Black
                    lineHeight: 0.78
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: stackedClock.mmStr
                    color: lock.flash || lock.auth.fail ? lock.cDanger : (lock.dropNegative ? lock.cText : lock.accent)
                    font.family: lock.fontUi
                    font.pixelSize: stackedClock.digitPx
                    font.weight: Font.Black
                    lineHeight: 0.78
                }
            }

            // ВЕРХНИЙ СЛОЙ ЦИФР: Чёткий контур + полупрозрачная заливка (сквозь них видна волна CAVA)
            Item {
                anchors.fill: parent
                x: lock.glitchSplitX

                // Усиление толщины контура (2 px) для гигантского постерного кегля
                Repeater {
                    model: [
                        { dx: -2, dy: 0 },
                        { dx:  2, dy: 0 },
                        { dx:  0, dy: -2 },
                        { dx:  0, dy: 2 }
                    ]
                    delegate: Column {
                        required property var modelData
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: modelData.dx
                        anchors.verticalCenterOffset: modelData.dy
                        spacing: -Math.round(stackedClock.digitPx * 0.22)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: stackedClock.hhStr
                            color: lock.clockOutlineColor
                            font.family: lock.fontUi
                            font.pixelSize: stackedClock.digitPx
                            font.weight: Font.Black
                            lineHeight: 0.78
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: stackedClock.mmStr
                            color: lock.clockOutlineColor
                            font.family: lock.fontUi
                            font.pixelSize: stackedClock.digitPx
                            font.weight: Font.Black
                            lineHeight: 0.78
                        }
                    }
                }

                // TikTok Edit RGB Chromatic Split за гигантскими манга-часами
                Column {
                    visible: !lock.perfMode
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -4 - (censorStrip.slamScale - 1.0) * 24 - (lock.flash ? 8 : 0)
                    spacing: -Math.round(stackedClock.digitPx * 0.22)
                    opacity: 0.34 + Math.min(0.45, Math.abs(censorStrip.slamScale - 1.0) * 1.4) + (lock.flash ? 0.45 : 0.0)
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.hhStr; color: "#ff2a6d"; font.family: lock.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.mmStr; color: "#ff2a6d"; font.family: lock.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                }
                Column {
                    visible: !lock.perfMode
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 4 + (censorStrip.slamScale - 1.0) * 24 + (lock.flash ? 8 : 0)
                    spacing: -Math.round(stackedClock.digitPx * 0.22)
                    opacity: 0.34 + Math.min(0.45, Math.abs(censorStrip.slamScale - 1.0) * 1.4) + (lock.flash ? 0.45 : 0.0)
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.hhStr; color: "#05d9e8"; font.family: lock.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.mmStr; color: "#05d9e8"; font.family: lock.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                }

                // Внутренняя сердцевина цифр (просвечивает звуковую волну позади)
                Column {
                    anchors.centerIn: parent
                    spacing: -Math.round(stackedClock.digitPx * 0.22)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.hhStr
                        color: Qt.alpha(lock.cBg, lock.solid ? 0.85 : 0.24)
                        style: Text.Outline
                        styleColor: lock.clockOutlineColor
                        font.family: lock.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.mmStr
                        color: Qt.alpha(lock.cBg, lock.solid ? 0.85 : 0.24)
                        style: Text.Outline
                        styleColor: lock.clockOutlineColor
                        font.family: lock.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                }
            }
        }

        // -------------------------------------------------------------
        // №7, №8, №9. КОНТРАСТНАЯ «ЦЕНЗУРНАЯ» ЛЕНТА ПОВЕРХ СТЫКА ЧАСОВ
        //             + УДАРНЫЙ ВЛЁТ ЛИРИКИ + БЕГУЩИЕ ТИКЕРЫ КОНТЕКСТА
        // -------------------------------------------------------------
        Item {
            id: lyricPosterBand
            width: parent.width
            height: 146
            anchors.verticalCenter: stackedClock.verticalCenter
            anchors.verticalCenterOffset: 4

            // Верхняя техническая бегущая строка (lyricPrev Ticker №9)
            Rectangle {
                id: topTickerStrip
                width: parent.width
                height: 26
                anchors.bottom: censorStrip.top
                color: Qt.alpha(lock.cBg, 0.88)
                border.width: 1
                border.color: Qt.alpha(lock.cText, 0.22)
                clip: true
                visible: lock.mediaActive

                readonly property string tickerLine: {
                    let p = lock.lyricPrev !== "" ? lock.lyricPrev.toUpperCase() : "STANDBY";
                    let trk = (lock.mediaArtist !== "" ? lock.mediaArtist + " — " : "") + lock.mediaTitle;
                    let chunk = "PREV // " + p + "   >>>   TRACK // " + trk.toUpperCase() + "   ///   ";
                    return chunk + chunk + chunk;
                }

                Text {
                    id: topTickerText
                    anchors.verticalCenter: parent.verticalCenter
                    text: topTickerStrip.tickerLine
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(11)
                    font.bold: true
                    font.letterSpacing: 1.5

                    NumberAnimation on x {
                        from: 0
                        to: -640
                        duration: 9500
                        loops: Animation.Infinite
                        running: topTickerStrip.visible && !lock.reduceMotion
                    }
                }
            }

            // Главная «цензурная» лента во всю ширину постера (Brutalist Lyric Strip №7 + Edit RGB лучи)
            Rectangle {
                id: censorStrip
                width: parent.width
                height: 78
                anchors.centerIn: parent
                color: lock.stripFillColor
                clip: true

                Rectangle {
                    visible: !lock.perfMode
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 2
                    z: 10
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#ff2a6d" }
                        GradientStop { position: 0.5; color: lock.accent }
                        GradientStop { position: 1.0; color: "#05d9e8" }
                    }
                }
                Rectangle {
                    visible: !lock.perfMode
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 2
                    z: 10
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#05d9e8" }
                        GradientStop { position: 0.5; color: "#ffffff" }
                        GradientStop { position: 1.0; color: "#ff2a6d" }
                    }
                }

                // Кинетический текст реплики с чередующимся микро-наклоном -1.8° / +1.8° (№8)
                property real slamScale: 1.0
                property real slamTilt: -1.8
                property int lineParity: 1

                readonly property string bannerHeadline: {
                    if (lock.flash || lock.auth.fail) return "ACCESS DENIED // INVALID PASSCODE";
                    if (lock.mediaActive) {
                        if (lock.lyricCurr !== "") return lock.lyricCurr.toUpperCase();
                        if (lock.mediaTitle !== "") return lock.mediaTitle.toUpperCase();
                    }
                    return Qt.locale("en_US").toString(lock.now, "dddd · d MMMM yyyy").toUpperCase() + " // DEVX OS";
                }

                ParallelAnimation {
                    id: lyricSlamAnim
                    NumberAnimation {
                        target: censorStrip
                        property: "slamScale"
                        from: lock.reduceMotion ? 1.0 : 1.32
                        to: 1.0
                        duration: Math.max(1, lock.dur(240))
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.7
                    }
                }

                Connections {
                    target: root
                    function onLyricCurrChanged() {
                        censorStrip.lineParity = -censorStrip.lineParity;
                        censorStrip.slamTilt = censorStrip.lineParity * 1.8;
                        lyricSlamAnim.restart();
                    }
                }

                Text {
                    anchors.centerIn: parent
                    width: 1760
                    horizontalAlignment: Text.AlignHCenter
                    text: censorStrip.bannerHeadline
                    color: lock.stripTextColor
                    font.family: lock.fontUi
                    font.pixelSize: lock.fs(34)
                    font.weight: Font.Black
                    font.letterSpacing: 2.0
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    scale: censorStrip.slamScale
                    rotation: censorStrip.slamTilt
                }
            }

            // Нижняя техническая бегущая строка (lyricNext Ticker №9)
            Rectangle {
                id: bottomTickerStrip
                width: 1920
                height: 26
                anchors.top: censorStrip.bottom
                color: Qt.alpha(lock.cBg, 0.88)
                border.width: 1
                border.color: Qt.alpha(lock.cText, 0.22)
                clip: true
                visible: lock.mediaActive

                readonly property string tickerLine: {
                    let nxt = lock.lyricNext !== "" ? lock.lyricNext.toUpperCase() : "END OF SEQUENCE";
                    let st = lock.mediaPlaying ? "PLAYING" : "PAUSED";
                    let chunk = "NEXT // " + nxt + "   >>>   STATE // " + st + "   ///   ";
                    return chunk + chunk + chunk;
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: bottomTickerStrip.tickerLine
                    color: lock.accent
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(11)
                    font.bold: true
                    font.letterSpacing: 1.5

                    NumberAnimation on x {
                        from: -640
                        to: 0
                        duration: 9500
                        loops: Animation.Infinite
                        running: bottomTickerStrip.visible && !lock.reduceMotion
                    }
                }
            }
        }
    }

    // =================================================================
    // ===  СЛОЙ 4: 360° ПЕРИМЕТР-ЭКВАЛАЙЗЕР ПО ВСЕМ 4 ГРАНЯМ (№10)     ===
    // =================================================================
    Canvas {
        id: perimeterEqCanvas
        renderStrategy: Canvas.Cooperative
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(280)) } }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            // 48 полос распределены по 12 на каждую грань (верх, низ, лево, право)
            // Басовые частоты (индексы 0..5) привязаны к УГЛАМ, высокие (6..11) — к ЦЕНТРАМ сторон
            var perSide = 12;
            var barCol = lock.flash || lock.auth.fail ? lock.cDanger : (lock.dropNegative ? lock.cText : lock.accent);

            function cornerFreqValue(localIdx) {
                // localIdx: 0..11 -> расстояние от ближайшего угла (0..5)
                var distFromCorner = Math.min(localIdx, perSide - 1 - localIdx);
                var freqIdx = Math.min(lock.cavaCount - 1, distFromCorner * 4);
                if (lock.cavaHasAudio) {
                    return Math.max(0.05, lock.cavaBars[freqIdx] || 0);
                }
                return (lock.reduceMotion || lock.perfMode)
                       ? 0.06
                       : (0.05 + 0.04 * Math.sin(lock.idlePhase + distFromCorner * 0.55));
            }

            // 1. ВЕРХНЯЯ И НИЖНЯЯ ГРАНИ (по 12 полос)
            var hStep = width / perSide;
            var hBarW = Math.min(18, hStep * 0.22);
            for (var i = 0; i < perSide; i++) {
                var val = cornerFreqValue(i);
                var len = 10 + val * 115;
                var xCenter = (i + 0.5) * hStep;

                ctx.fillStyle = Qt.rgba(barCol.r, barCol.g, barCol.b, lock.cavaHasAudio ? 0.85 : 0.30);
                // Сверху вниз
                ctx.fillRect(xCenter - hBarW / 2, 0, hBarW, len);
                // Снизу вверх
                ctx.fillRect(xCenter - hBarW / 2, height - len, hBarW, len);
            }

            // 2. ЛЕВАЯ И ПРАВАЯ ГРАНИ (по 12 полос)
            var vStep = height / perSide;
            var vBarH = Math.min(18, vStep * 0.26);
            for (var j = 0; j < perSide; j++) {
                var valV = cornerFreqValue(j);
                var lenV = 10 + valV * 135;
                var yCenter = (j + 0.5) * vStep;

                ctx.fillStyle = Qt.rgba(barCol.r, barCol.g, barCol.b, lock.cavaHasAudio ? 0.85 : 0.30);
                // Слева направо
                ctx.fillRect(0, yCenter - vBarH / 2, lenV, vBarH);
                // Справа налево
                ctx.fillRect(width - lenV, yCenter - vBarH / 2, lenV, vBarH);
            }
        }
    }

    // =================================================================
    // ===  СЛОЙ 5: УГЛОВЫЕ ТЕХНИЧЕСКИЕ ШТАМПЫ (№12) + ПРИЦЕЛ ПАРОЛЯ (№13)
    // =================================================================
    Item {
        id: hudOverlay
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(260)) } }

        // Единая рамка видоискателей TikTok Edit × Manga по краям экрана блокировки
        Item {
            visible: !lock.perfMode
            anchors.fill: parent
            anchors.margins: 24
            z: 0
            Rectangle { x: 0; y: 0; width: 22; height: 2; color: "#ffffff"; opacity: 0.65 }
            Rectangle { x: 0; y: 0; width: 2; height: 22; color: lock.accent; opacity: 0.85 }
            Rectangle { anchors.right: parent.right; y: 0; width: 22; height: 2; color: "#05d9e8"; opacity: 0.85 }
            Rectangle { anchors.right: parent.right; y: 0; width: 2; height: 22; color: "#ffffff"; opacity: 0.65 }
            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 22; height: 2; color: "#ff2a6d"; opacity: 0.85 }
            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 2; height: 22; color: "#ffffff"; opacity: 0.65 }
            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 22; height: 2; color: lock.accent; opacity: 0.85 }
            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 22; color: "#ffffff"; opacity: 0.65 }
        }

        // ВЕРХНИЙ ЛЕВЫЙ УГОЛ: USR // user@host + аптайм
        Column {
            x: 48
            y: 44
            spacing: 4

            Text {
                text: "USR // " + (Quickshell.env("USER") || "user") + "@" + lock.hostName
                color: lock.cText
                font.family: lock.fontMono
                font.pixelSize: lock.fs(13)
                font.bold: true
            }
            Text {
                text: "UP  // " + lock.uptimeStr.toUpperCase() + "   ·   " + lock.sty.name.toUpperCase()
                color: lock.cTextDim
                font.family: lock.fontMono
                font.pixelSize: lock.fs(11)
                font.bold: true
            }
        }

        // ВЕРХНИЙ ПРАВЫЙ УГОЛ: KEY // EN + тревожный маркер CAPS
        Column {
            anchors.right: parent.right
            anchors.rightMargin: 48
            y: 44
            spacing: 4

            Text {
                anchors.right: parent.right
                text: "KEY // " + lock.layout.toUpperCase()
                color: lock.cText
                font.family: lock.fontMono
                font.pixelSize: lock.fs(13)
                font.bold: true
            }

            Text {
                anchors.right: parent.right
                text: lock.capsLockOn ? "[!] CAPS LOCK ACTIVE" : "CAPS // OFF"
                color: lock.capsLockOn ? lock.cWarning : lock.cTextDim
                font.family: lock.fontMono
                font.pixelSize: lock.fs(11)
                font.bold: true
            }
        }

        // НИЖНИЙ ЛЕВЫЙ УГОЛ: SYS // PWR (переключатель меню питания)
        Column {
            x: 48
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 44
            spacing: 6

            Row {
                spacing: 12
                visible: lock.pm >= 0

                Repeater {
                    model: lock.powerActions
                    delegate: Text {
                        required property var modelData
                        required property int index
                        readonly property bool sel: lock.pm === index || pMa.containsMouse

                        text: (sel ? "[" : " ") + modelData.t + (sel ? "]" : " ")
                        color: sel ? modelData.color : lock.cTextDim
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(12)
                        font.bold: true

                        MouseArea {
                            id: pMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: lock.powerActionRequested(modelData.act)
                        }
                    }
                }
            }

            Text {
                text: lock.pm >= 0 ? "SYS // [← →] SELECT · [ENTER] EXEC · [↓] CLOSE" : "SYS // [↑] POWER CONTROLS"
                color: lock.pm >= 0 ? lock.accent : lock.cTextDim
                font.family: lock.fontMono
                font.pixelSize: lock.fs(11)
                font.bold: true

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        lock.pm = lock.pm >= 0 ? -1 : 0;
                        lock.triggerKeyPulse();
                    }
                }
            }
        }

        // НИЖНИЙ ПРАВЫЙ УГОЛ: PWR // 84% с мини-шкалой заряда
        Column {
            anchors.right: parent.right
            anchors.rightMargin: 48
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 44
            spacing: 6
            visible: lock.hasBattery

            Text {
                anchors.right: parent.right
                text: "PWR // " + lock.batteryPercent + "%"
                color: lock.batteryPercent <= 20 ? lock.cDanger : lock.cText
                font.family: lock.fontMono
                font.pixelSize: lock.fs(13)
                font.bold: true
            }

            Rectangle {
                anchors.right: parent.right
                width: 110
                height: 5
                color: Qt.alpha(lock.cText, 0.16)

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, lock.batteryPercent / 100.0))
                    height: parent.height
                    color: lock.batteryPercent <= 20 ? lock.cDanger : lock.accent
                }
            }
        }

        // -------------------------------------------------------------
        // №13. ОПТИЧЕСКИЙ ПРИЦЕЛ ВВОДА ПАРОЛЯ (Tactical Reticle Input)
        // -------------------------------------------------------------
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 42
            spacing: 10

            Item {
                id: tacticalReticle
                anchors.horizontalCenter: parent.horizontalCenter
                // Динамическое расширение засечек при вводе символов и keyPulse
                readonly property real spread: Math.min(180, lock.auth.buffer.length * 9) + lock.keyPulse * 18
                width: 340 + spread
                height: 46

                readonly property color reticleColor: lock.flash || lock.auth.fail
                                                      ? lock.cDanger
                                                      : (lock.auth.busy || lock.auth.buffer.length > 0
                                                         ? lock.accent
                                                         : lock.cText)

                // Левая угловая скобка [ и боковая засечка
                Canvas {
                    anchors.fill: parent
                    property color col: tacticalReticle.reticleColor
                    onColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = col;
                        ctx.lineWidth = 2.5;

                        var bW = 14;
                        var padX = 24;
                        var topY = 4;
                        var botY = height - 4;
                        var midY = height / 2;

                        // Левая скобка [
                        ctx.beginPath();
                        ctx.moveTo(padX + bW, topY);
                        ctx.lineTo(padX, topY);
                        ctx.lineTo(padX, botY);
                        ctx.lineTo(padX + bW, botY);
                        // Левая боковая засечка -
                        ctx.moveTo(0, midY);
                        ctx.lineTo(padX - 6, midY);
                        ctx.stroke();

                        // Правая скобка ]
                        var rX = width - padX;
                        ctx.beginPath();
                        ctx.moveTo(rX - bW, topY);
                        ctx.lineTo(rX, topY);
                        ctx.lineTo(rX, botY);
                        ctx.lineTo(rX - bW, botY);
                        // Правая боковая засечка -
                        ctx.moveTo(width, midY);
                        ctx.lineTo(rX + 6, midY);
                        ctx.stroke();
                    }
                }

                // Сегменты-точки введённого пароля внутри прицела
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: lock.auth.buffer.length > 0

                    Repeater {
                        model: Math.min(lock.auth.buffer.length, 24)
                        delegate: Rectangle {
                            required property int index
                            readonly property bool isHead: index === Math.min(lock.auth.buffer.length, 24) - 1
                            width: isHead ? 9 + 3 * lock.keyPulse : 7
                            height: isHead ? 9 + 3 * lock.keyPulse : 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: lock.flash || lock.auth.fail
                                   ? lock.cDanger
                                   : (isHead ? lock.cText : lock.accent)
                        }
                    }
                }

                // Подсказка в центре при пустом буфере
                Text {
                    anchors.centerIn: parent
                    visible: lock.auth.buffer.length === 0
                    text: lock.auth.busy ? "AUTHENTICATING..." : "ENTER PASSCODE"
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(12)
                    font.bold: true
                    font.letterSpacing: 2.0
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: lock.auth.buffer.length > 0 && !lock.auth.busy
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: lock.auth.submit()
                }
            }

            // Статусная строка под прицелом
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                font.family: lock.fontMono
                font.pixelSize: lock.fs(11)
                font.bold: true
                color: lock.flash || lock.auth.fail
                       ? lock.cDanger
                       : (lock.auth.leaving || lock.auth.busy ? lock.accent : lock.cTextDim)
                text: lock.auth.leaving
                      ? "UNLOCKED // ENTERING SESSION"
                      : lock.auth.busy
                        ? "VERIFYING CREDENTIALS..."
                        : lock.auth.fail
                          ? ("ERR // " + (lock.auth.errorMsg || "INVALID PASSCODE").toUpperCase())
                          : lock.auth.buffer.length > 0
                            ? ("LEN // " + lock.auth.buffer.length + "   ·   [ENTER] UNLOCK   ·   [ESC] CLEAR")
                            : "TYPE TO UNLOCK"
            }
        }
    }
}

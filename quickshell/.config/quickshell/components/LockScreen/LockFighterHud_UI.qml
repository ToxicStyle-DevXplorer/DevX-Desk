import QtQuick
import QtQuick.Layouts

// =========================================================================
// LOCK STYLE 6: ACE COMBAT FIGHTER HUD (Collimator Pitch Ladder + Target Lock)
// =========================================================================
Item {
    id: hudView
    required property var lock
    anchors.fill: parent

    readonly property bool animEnabled: !lock.perfMode && !lock.reduceMotion && lock.durMul > 0
    readonly property color hudCol: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.accent
    readonly property color lineCol: Qt.alpha(lock.cText, lock.isDark ? 0.86 : 0.88)
    readonly property color dimCol: Qt.alpha(lock.cTextDim, 0.85)
    readonly property int passLen: lock.auth.buffer.length
    readonly property real trackProgress: (lock.mediaDurMs > 0)
                                          ? Math.max(0.0, Math.min(1.0, lock.mediaPosMs / lock.mediaDurMs))
                                          : 0.0
    readonly property real rightTapeRatio: lock.mediaActive ? trackProgress : (lock.batteryPercent / 100.0)
    property bool warnBlink: true

    function pad2(n) { return n < 10 ? "0" + n : "" + n; }

    Timer {
        interval: 260
        repeat: true
        running: lock.auth.fail && hudView.animEnabled
        onTriggered: hudView.warnBlink = !hudView.warnBlink
    }

    Connections {
        target: hudView.lock
        function onCavaFrame() { hudVectorCanvas.requestPaint(); }
        function onTunnelFrame() { if (!hudView.lock.cavaHasAudio) hudVectorCanvas.requestPaint(); }
        function onTiltXChanged() { if (hudView.animEnabled) hudVectorCanvas.requestPaint(); }
        function onTiltYChanged() { if (hudView.animEnabled) hudVectorCanvas.requestPaint(); }
        function onBatteryPercentChanged() { hudVectorCanvas.requestPaint(); }
        function onMediaPosMsChanged() { hudVectorCanvas.requestPaint(); }
    }

    Item {
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        scale: lock.auth.leaving ? 1.10 : (0.97 + 0.03 * lock.reveal)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(280)); easing.type: lock.easeStd } }
        Behavior on scale { NumberAnimation { duration: Math.max(1, lock.dur(360)); easing.type: Easing.OutExpo } }

        // 1. Мягкая радиальная виньетка за центром (читаемость тонких линий на любых обоях)
        Canvas {
            id: contrastVignette
            anchors.fill: parent
            property color bgCol: lock.cBg
            property bool darkMode: lock.isDark
            onBgColChanged: requestPaint()
            onDarkModeChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var cx = width * 0.5;
                var cy = height * 0.48;
                var g = ctx.createRadialGradient(cx, cy, 40, cx, cy, width * 0.46);
                g.addColorStop(0.0, Qt.rgba(bgCol.r, bgCol.g, bgCol.b, darkMode ? 0.44 : 0.48));
                g.addColorStop(0.6, Qt.rgba(bgCol.r, bgCol.g, bgCol.b, darkMode ? 0.22 : 0.24));
                g.addColorStop(1.0, Qt.rgba(bgCol.r, bgCol.g, bgCol.b, 0.0));
                ctx.fillStyle = g;
                ctx.fillRect(0, 0, width, height);
            }
        }

        // 2. ВЕКТОРНЫЙ КОЛЛИМАТОР: ЛЕВАЯ ЛЕНТА AUDIO, ПРАВАЯ ЛЕНТА TRACK/BATT, PITCH LADDER
        Canvas {
            id: hudVectorCanvas
            renderStrategy: Canvas.Cooperative
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var cx = width * 0.5;
                var cy = height * 0.48;
                var acc = hudView.hudCol;
                var txt = hudView.lineCol;
                var dim = hudView.dimCol;
                var bars = hudView.lock.cavaBars;
                var hasAudio = hudView.lock.cavaHasAudio;
                var bass = hudView.lock.bassEnergy;
                var phase = hudView.lock.idlePhase;

                // --- A. Верхняя лента курса (Heading Tape) ---
                var hY = 66;
                ctx.strokeStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.42);
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.moveTo(cx - 320, hY);
                ctx.lineTo(cx + 320, hY);
                ctx.stroke();

                for (var hx = -300; hx <= 300; hx += 30) {
                    var major = (hx % 90 === 0);
                    ctx.beginPath();
                    ctx.moveTo(cx + hx, hY);
                    ctx.lineTo(cx + hx, hY + (major ? 14 : 7));
                    ctx.strokeStyle = major ? Qt.rgba(acc.r, acc.g, acc.b, 0.78) : Qt.rgba(txt.r, txt.g, txt.b, 0.35);
                    ctx.stroke();
                }
                // Центральный маркер курса
                ctx.beginPath();
                ctx.moveTo(cx, hY - 3);
                ctx.lineTo(cx - 7, hY - 13);
                ctx.lineTo(cx + 7, hY - 13);
                ctx.closePath();
                ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.9);
                ctx.fill();

                // --- B. Центральная шкала тангажа (Pitch Ladder — мягкий наклон от tiltX/tiltY) ---
                var rollRad = hudView.animEnabled ? (hudView.lock.tiltX * 0.011) : 0;
                var pitchShift = hudView.animEnabled ? (hudView.lock.tiltY * 4.5) : 0;
                ctx.save();
                ctx.translate(cx, cy + pitchShift);
                ctx.rotate(rollRad);

                ctx.lineWidth = 1.5;
                var steps = [-160, -80, 0, 80, 160];
                for (var si = 0; si < steps.length; si++) {
                    var py = steps[si];
                    var isZero = (py === 0);
                    var gap = isZero ? 255 : 225;
                    var len = isZero ? 120 : 68;
                    ctx.strokeStyle = isZero
                        ? Qt.rgba(acc.r, acc.g, acc.b, 0.55)
                        : Qt.rgba(txt.r, txt.g, txt.b, 0.28);

                    if (!isZero && py > 0) ctx.setLineDash([8, 6]);
                    else ctx.setLineDash([]);

                    // Левое крыло тангажа
                    ctx.beginPath();
                    ctx.moveTo(-gap - len, py);
                    ctx.lineTo(-gap, py);
                    ctx.lineTo(-gap, py + (py < 0 ? 12 : (py > 0 ? -12 : 0)));
                    ctx.stroke();

                    // Правое крыло тангажа
                    ctx.beginPath();
                    ctx.moveTo(gap + len, py);
                    ctx.lineTo(gap, py);
                    ctx.lineTo(gap, py + (py < 0 ? 12 : (py > 0 ? -12 : 0)));
                    ctx.stroke();
                }
                ctx.setLineDash([]);
                ctx.restore();

                // --- C. ЛЕВАЯ ВЕРТИКАЛЬНАЯ ЛЕНТА: ЭНЕРГИЯ ЗВУКА / CAVA ---
                var leftX = 180;
                var tapeTop = 210;
                var tapeH = 540;
                ctx.strokeStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.45);
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.moveTo(leftX, tapeTop);
                ctx.lineTo(leftX, tapeTop + tapeH);
                ctx.stroke();

                var barCount = 24;
                var segStep = tapeH / barCount;
                for (var bi = 0; bi < barCount; bi++) {
                    var by = tapeTop + tapeH - (bi + 0.5) * segStep;
                    var srcIdx = Math.min(47, Math.floor(bi * 48 / barCount));
                    var val = hasAudio
                              ? (bars ? (bars[srcIdx] || 0) : 0)
                              : (0.06 + 0.04 * Math.sin(phase + bi * 0.4));
                    var w = 10 + val * 84;
                    ctx.strokeStyle = val > 0.55
                        ? Qt.rgba(acc.r, acc.g, acc.b, 0.92)
                        : Qt.rgba(txt.r, txt.g, txt.b, 0.36 + val * 0.45);
                    ctx.lineWidth = val > 0.55 ? 2.5 : 1.5;
                    ctx.beginPath();
                    ctx.moveTo(leftX, by);
                    ctx.lineTo(leftX - w, by);
                    ctx.stroke();
                }
                // Стрелка уровня баса
                var bassY = tapeTop + tapeH * (1.0 - Math.min(1.0, bass));
                ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.95);
                ctx.beginPath();
                ctx.moveTo(leftX + 3, bassY);
                ctx.lineTo(leftX + 16, bassY - 6);
                ctx.lineTo(leftX + 16, bassY + 6);
                ctx.closePath();
                ctx.fill();

                // --- D. ПРАВАЯ ВЕРТИКАЛЬНАЯ ЛЕНТА: ПРОГРЕСС ТРЕКА ИЛИ БАТАРЕЯ ---
                var rightX = width - 180;
                ctx.strokeStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.45);
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.moveTo(rightX, tapeTop);
                ctx.lineTo(rightX, tapeTop + tapeH);
                ctx.stroke();

                var ratio = Math.max(0.0, Math.min(1.0, hudView.rightTapeRatio));
                var fillH = tapeH * ratio;
                ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.92);
                ctx.lineWidth = 3;
                ctx.beginPath();
                ctx.moveTo(rightX, tapeTop + tapeH);
                ctx.lineTo(rightX, tapeTop + tapeH - fillH);
                ctx.stroke();

                for (var ti = 0; ti <= 20; ti++) {
                    var ty = tapeTop + (ti / 20) * tapeH;
                    var isMaj = (ti % 5 === 0);
                    ctx.strokeStyle = isMaj ? Qt.rgba(txt.r, txt.g, txt.b, 0.65) : Qt.rgba(dim.r, dim.g, dim.b, 0.35);
                    ctx.lineWidth = 1.5;
                    ctx.beginPath();
                    ctx.moveTo(rightX, ty);
                    ctx.lineTo(rightX + (isMaj ? 24 : 12), ty);
                    ctx.stroke();
                }

                var indY = tapeTop + tapeH - fillH;
                ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.95);
                ctx.beginPath();
                ctx.moveTo(rightX - 3, indY);
                ctx.lineTo(rightX - 16, indY - 6);
                ctx.lineTo(rightX - 16, indY + 6);
                ctx.closePath();
                ctx.fill();

                // Угловые скобки фонаря кабины
                var m = 42;
                var arm = 36;
                ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.45);
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.moveTo(m, m + arm); ctx.lineTo(m, m); ctx.lineTo(m + arm, m);
                ctx.moveTo(width - m - arm, m); ctx.lineTo(width - m, m); ctx.lineTo(width - m, m + arm);
                ctx.moveTo(m, height - m - arm); ctx.lineTo(m, height - m); ctx.lineTo(m + arm, height - m);
                ctx.moveTo(width - m - arm, height - m); ctx.lineTo(width - m, height - m); ctx.lineTo(width - m, height - m - arm);
                ctx.stroke();
            }
        }

        // Подписи левой и правой лент
        Column {
            x: 88
            y: 168
            spacing: 2
            Text {
                text: "AUDIO // ENG"
                color: hudView.hudCol
                font.family: lock.fontMono
                font.pixelSize: lock.fs(12)
                font.bold: true
            }
            Text {
                text: Math.round(lock.bassEnergy * 100) + " dB"
                color: lock.cText
                font.family: lock.fontMono
                font.pixelSize: lock.fs(14)
                font.bold: true
            }
        }

        Column {
            anchors.right: parent.right
            anchors.rightMargin: 88
            y: 168
            spacing: 2
            Text {
                anchors.right: parent.right
                text: lock.mediaActive ? "TRACK // PRG" : "CELL // BATT"
                color: hudView.hudCol
                font.family: lock.fontMono
                font.pixelSize: lock.fs(12)
                font.bold: true
            }
            Text {
                anchors.right: parent.right
                text: Math.round(hudView.rightTapeRatio * 100) + "%"
                color: lock.cText
                font.family: lock.fontMono
                font.pixelSize: lock.fs(14)
                font.bold: true
            }
        }

        // =================================================================
        // 3. ВЕРХНИЙ ЦЕНТРАЛЬНЫЙ БЛОК РАДИОПЕРЕХВАТА (COMMS) / WARNING
        // =================================================================
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 108
            width: 860
            height: 112

            // Предупреждение об ошибке авторизации
            Item {
                anchors.fill: parent
                visible: lock.auth.fail

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 18
                    opacity: (hudView.warnBlink || !hudView.animEnabled) ? 1.0 : 0.35

                    Text { text: "["; color: lock.cDanger; font.family: lock.fontMono; font.pixelSize: 34; font.bold: true }
                    Column {
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "WARNING // AUTH REJECTED"
                            color: lock.cDanger
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(22)
                            font.bold: true
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "INVALID PASSCODE · RE-ACQUIRE TARGET"
                            color: lock.cText
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(12)
                        }
                    }
                    Text { text: "]"; color: lock.cDanger; font.family: lock.fontMono; font.pixelSize: 34; font.bold: true }
                }
            }

            // Субтитры радиоперехвата при музыке
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width
                spacing: 6
                visible: !lock.auth.fail && lock.mediaActive

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "<< " + (lock.mediaArtist !== "" ? lock.mediaArtist.toUpperCase() : "COMMS") + " >>"
                    color: hudView.hudCol
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(13)
                    font.bold: true
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: lock.lyricCurr !== "" ? ("\"" + lock.lyricCurr + "\"") : (lock.mediaTitle || "")
                    color: lock.cText
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(22)
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: lock.lyricNext !== "" ? lock.lyricNext : ""
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(13)
                    elide: Text.ElideRight
                    opacity: 0.72
                }
            }

            // В тишине: чистая строка телеметрии без пустых рамок
            Column {
                anchors.centerIn: parent
                spacing: 4
                visible: !lock.auth.fail && !lock.mediaActive

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "IFF // " + lock.hostName.toUpperCase() + " · " + lock.sty.name.toUpperCase()
                    color: hudView.hudCol
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(13)
                    font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "UP " + lock.uptimeStr + "  ·  KERNEL " + (lock.kernelVer !== "" ? lock.kernelVer : "LINUX")
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(12)
                }
            }
        }

        // =================================================================
        // 4. СТАТИЧНЫЕ ЦЕНТРАЛЬНЫЕ ЧАСЫ (НЕ КАЧАЮТСЯ — ЗАБОТА О ГЛАЗАХ)
        // =================================================================
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 356
            spacing: 8

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                Text {
                    text: hudView.pad2(lock.now.getHours()) + ":" + hudView.pad2(lock.now.getMinutes())
                    color: lock.cText
                    font.family: lock.fontMono
                    font.pixelSize: 126
                    font.bold: true
                }
                Text {
                    anchors.baseline: parent.children[0].baseline
                    text: ":" + hudView.pad2(lock.now.getSeconds())
                    color: hudView.hudCol
                    font.family: lock.fontMono
                    font.pixelSize: 40
                    font.bold: true
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(lock.now, "ddd  dd MMM yyyy").toUpperCase()
                color: lock.cTextDim
                font.family: lock.fontMono
                font.pixelSize: lock.fs(16)
                font.letterSpacing: 4
            }
        }

        // =================================================================
        // 5. ПРИЦЕЛ ЗАХВАТА ЦЕЛИ (TARGET LOCK) + EYE-LINE ИНДИКАТОРЫ
        // =================================================================
        Item {
            id: targetLockZone
            anchors.horizontalCenter: parent.horizontalCenter
            y: 626
            width: 560
            height: 185

            readonly property real boxW: hudView.passLen === 0
                                         ? 440
                                         : Math.max(240, 420 - Math.min(hudView.passLen, 12) * 14)
            readonly property real boxH: hudView.passLen === 0 ? 84 : 74

            // Векторная рамка захвата цели (сжимается при наборе)
            Item {
                id: reticleFrame
                anchors.horizontalCenter: parent.horizontalCenter
                y: 22
                width: targetLockZone.boxW
                height: targetLockZone.boxH
                Behavior on width { enabled: hudView.animEnabled; NumberAnimation { duration: Math.max(1, lock.dur(170)); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                Behavior on height { enabled: hudView.animEnabled; NumberAnimation { duration: Math.max(1, lock.dur(170)); easing.type: Easing.OutCubic } }

                transform: Translate { x: hudView.animEnabled ? (lock.glitchSplitX * 0.5) : 0 }

                Canvas {
                    id: reticleCanvas
                    anchors.fill: parent
                    property int len: hudView.passLen
                    property bool failed: lock.auth.fail
                    property bool busy: lock.auth.busy
                    property color col: hudView.hudCol
                    onLenChanged: requestPaint()
                    onFailedChanged: requestPaint()
                    onBusyChanged: requestPaint()
                    onColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.lineWidth = 1.5;

                        if (len === 0 && !failed && !busy) {
                            ctx.setLineDash([8, 6]);
                            ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.65);
                            ctx.strokeRect(2, 2, width - 4, height - 4);
                            ctx.setLineDash([]);
                        } else {
                            ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.95);
                            var c = 22;
                            ctx.beginPath();
                            ctx.moveTo(2, c); ctx.lineTo(2, 2); ctx.lineTo(c, 2);
                            ctx.moveTo(width - c, 2); ctx.lineTo(width - 2, 2); ctx.lineTo(width - 2, c);
                            ctx.moveTo(2, height - c); ctx.lineTo(2, height - 2); ctx.lineTo(c, height - 2);
                            ctx.moveTo(width - c, height - 2); ctx.lineTo(width - 2, height - 2); ctx.lineTo(width - 2, height - c);
                            ctx.stroke();

                            // Центральный прицельный ромб при захвате
                            var rx = width * 0.5;
                            var ry = height * 0.5;
                            ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.28);
                            ctx.beginPath();
                            ctx.moveTo(rx, 6); ctx.lineTo(rx + 28, ry); ctx.lineTo(rx, height - 6); ctx.lineTo(rx - 28, ry); ctx.closePath();
                            ctx.stroke();
                        }
                    }
                }

                // Сегменты пароля внутри прицела
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: hudView.passLen > 0 && !lock.auth.busy
                    Repeater {
                        model: Math.min(hudView.passLen, 16)
                        delegate: Rectangle {
                            width: 10
                            height: 10
                            rotation: 45
                            color: hudView.hudCol
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: hudView.passLen === 0 || lock.auth.busy
                    text: lock.auth.busy ? "AUTHENTICATING // PAM" : "ENTER PASSCODE"
                    color: lock.auth.busy ? lock.cWarning : lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(14)
                    font.letterSpacing: 3
                }
            }

            // Статус захвата цели над прицелом
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                text: lock.auth.fail
                      ? "TARGET LOST // DENIED"
                      : (lock.auth.busy
                         ? "LOCK VERIFYING..."
                         : (hudView.passLen === 0
                            ? "SEARCHING // STANDBY"
                            : ("LOCKED [" + hudView.pad2(hudView.passLen) + "] // PRESS ENTER")))
                color: hudView.hudCol
                font.family: lock.fontMono
                font.pixelSize: lock.fs(12)
                font.bold: true
                font.letterSpacing: 2
            }

            // Eye-Line Rule: MASTER CAUTION: CAPS и NAV // EN прямо под прицелом
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 118
                spacing: 16

                Rectangle {
                    visible: lock.capsLockOn
                    height: 26
                    width: mcTxt.implicitWidth + 18
                    color: Qt.alpha(lock.cWarning, 0.22)
                    border.width: 1.5
                    border.color: lock.cWarning
                    Text {
                        id: mcTxt
                        anchors.centerIn: parent
                        text: "MASTER CAUTION: CAPS"
                        color: lock.cWarning
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(12)
                        font.bold: true
                    }
                }

                Rectangle {
                    height: 26
                    width: navTxt.implicitWidth + 18
                    color: "transparent"
                    border.width: 1.5
                    border.color: Qt.alpha(hudView.hudCol, 0.7)
                    Text {
                        id: navTxt
                        anchors.centerIn: parent
                        text: "NAV // " + lock.layout
                        color: lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(12)
                        font.bold: true
                    }
                }
            }
        }

        // =================================================================
        // 6. НИЖНЯЯ ВЕКТОРНАЯ ПАНЕЛЬ ПИТАНИЯ
        // =================================================================
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 50
            spacing: 24

            Repeater {
                model: lock.powerActions
                delegate: Item {
                    id: pwrHud
                    required property var modelData
                    required property int index
                    readonly property bool isSel: lock.pm === index || pwrHudMa.containsMouse
                    width: pwrHudTxt.implicitWidth + 32
                    height: 36

                    Rectangle {
                        anchors.fill: parent
                        color: pwrHud.isSel ? Qt.alpha(hudView.hudCol, 0.22) : "transparent"
                        border.width: 1.5
                        border.color: pwrHud.isSel ? hudView.hudCol : Qt.alpha(lock.cTextDim, 0.45)
                        Behavior on border.color { ColorAnimation { duration: Math.max(1, lock.dur(120)) } }
                    }

                    Text {
                        id: pwrHudTxt
                        anchors.centerIn: parent
                        text: (pwrHud.isSel ? "▸ " : "") + pwrHud.modelData.t
                        color: pwrHud.isSel ? lock.cText : lock.cTextDim
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(12)
                        font.bold: pwrHud.isSel
                        font.letterSpacing: 2
                    }

                    MouseArea {
                        id: pwrHudMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: lock.powerActionRequested(pwrHud.modelData.act)
                    }
                }
            }
        }
    }
}

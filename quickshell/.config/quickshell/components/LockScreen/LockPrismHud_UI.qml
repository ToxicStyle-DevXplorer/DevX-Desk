import QtQuick
import QtQuick.Layouts

// =========================================================================
// LOCK STYLE 4: TACTICAL PRISM HUD (Dual-Ring Cava Radar + Telemetry + Lyrics)
// =========================================================================
Item {
    id: prismView
    required property var lock
    anchors.fill: parent

    property real sweepAngle: 0
    readonly property real trackProgress: (lock.mediaDurMs > 0)
                                          ? Math.max(0.0, Math.min(1.0, lock.mediaPosMs / lock.mediaDurMs))
                                          : 0.0

    function fmtMs(ms) {
        let s = Math.max(0, Math.floor((ms || 0) / 1000));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    Connections {
        target: prismView.lock
        function onCavaFrame() {
            hudRadar.requestPaint();
        }
        function onTunnelFrame() {
            prismView.sweepAngle = (prismView.sweepAngle + 0.025 + prismView.lock.bassEnergy * 0.04) % (Math.PI * 2);
            if (!prismView.lock.cavaHasAudio) hudRadar.requestPaint();
        }
    }

    Item {
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        scale: lock.auth.leaving ? 1.12 : (0.95 + 0.05 * lock.reveal)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(300)); easing.type: lock.easeStd } }
        Behavior on scale { NumberAnimation { duration: Math.max(1, lock.dur(380)); easing.type: Easing.OutExpo } }

        // Фоновая тактическая сетка HUD (рисуется один раз)
        Canvas {
            anchors.fill: parent
            property color col: lock.cText
            onColChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.05);
                ctx.lineWidth = 1;
                for (var x = 60; x < width; x += 60) {
                    ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke();
                }
                for (var y = 60; y < height; y += 60) {
                    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke();
                }
            }
        }

        // =================================================================
        // ===  ЦЕНТРАЛЬНЫЙ ДВОЙНОЙ РАДАР CAVA + КОКПИТ-ЧАСЫ              ===
        // =================================================================
        Item {
            id: radarCore
            width: 580
            height: 580
            anchors.horizontalCenter: parent.horizontalCenter
            y: 78

            Canvas {
                id: hudRadar
                renderStrategy: Canvas.Cooperative
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var cx = width / 2;
                    var cy = height / 2;
                    var acc = (prismView.lock.flash || prismView.lock.auth.fail) ? prismView.lock.cDanger : prismView.lock.accent;
                    var txt = prismView.lock.cText;
                    var bars = prismView.lock.cavaBars;
                    var count = Math.min(48, bars ? bars.length : 48);
                    var hasAudio = prismView.lock.cavaHasAudio;
                    var phase = prismView.lock.idlePhase;
                    var bass = prismView.lock.bassEnergy;

                    // 1. Внешнее пунктирное прицельное кольцо
                    ctx.save();
                    ctx.beginPath();
                    ctx.setLineDash([6, 8]);
                    ctx.arc(cx, cy, 268, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.22);
                    ctx.lineWidth = 1.5;
                    ctx.stroke();
                    ctx.restore();

                    // 2. Вращающаяся дуга радара
                    ctx.beginPath();
                    ctx.arc(cx, cy, 256, prismView.sweepAngle, prismView.sweepAngle + Math.PI * 0.42);
                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.72);
                    ctx.lineWidth = 3;
                    ctx.stroke();

                    // 3. Внутренний замкнутый осциллограф-полигон Cava (внутрь + наружу)
                    var innerR = 178 + bass * 8;
                    ctx.beginPath();
                    for (var i = 0; i <= count; i++) {
                        var idx = i % count;
                        var a = (idx / count) * Math.PI * 2 - Math.PI / 2;
                        var v = hasAudio
                                ? (bars[idx] || 0)
                                : (0.09 + 0.06 * Math.sin(phase * 1.5 + idx * 0.4));
                        var rr = innerR + v * 66;
                        var px = cx + Math.cos(a) * rr;
                        var py = cy + Math.sin(a) * rr;
                        if (i === 0) ctx.moveTo(px, py);
                        else ctx.lineTo(px, py);
                    }
                    ctx.closePath();
                    ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.12 + 0.14 * bass);
                    ctx.fill();
                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.92);
                    ctx.lineWidth = 2.4;
                    ctx.stroke();

                    // 4. Радиальные риски-столбики Cava
                    for (var j = 0; j < count; j++) {
                        var ang = (j / count) * Math.PI * 2 - Math.PI / 2;
                        var val = hasAudio
                                  ? (bars[j] || 0)
                                  : (0.06 + 0.04 * Math.cos(phase * 1.2 + j * 0.5));
                        var r0 = innerR - 12;
                        var r1 = innerR - 12 - val * 28;
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(ang) * r0, cy + Math.sin(ang) * r0);
                        ctx.lineTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1);
                        ctx.lineWidth = 2.5;
                        ctx.strokeStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.25 + 0.65 * val);
                        ctx.stroke();
                    }

                    // 5. Внутренний круг-циферблат
                    ctx.beginPath();
                    ctx.arc(cx, cy, 134, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.16);
                    ctx.lineWidth = 1.5;
                    ctx.stroke();
                }
            }

            // Цифровые кокпит-часы строго в центре радара
            Column {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "PRISM // HUD"
                    color: lock.accent
                    font.family: lock.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 3.0
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(lock.now, "HH:mm")
                    color: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.cText
                    font.family: lock.fontMono
                    font.pixelSize: 64
                    font.bold: true
                    font.letterSpacing: 2.0
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(lock.now, "ss  ·  dd.MM.yyyy")
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: 13
                    font.bold: true
                    font.letterSpacing: 1.8
                }
            }
        }

        // =================================================================
        // ===  ЛЕВОЕ КРЫЛО HUD: СИСТЕМНАЯ ТЕЛЕМЕТРИЯ + БАТАРЕЯ           ===
        // =================================================================
        Rectangle {
            x: 68
            y: 168
            width: 390
            height: 360
            radius: 18
            color: Qt.alpha(lock.cSurface, lock.isDark ? 0.64 : 0.84)
            border.width: 1
            border.color: Qt.alpha(lock.accent, 0.34)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "SYS // TELEMETRY"
                        color: lock.accent
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                        font.letterSpacing: 2.0
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: lock.cSuccess
                    }
                }

                // Дуговой индикатор батареи / энергии
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18

                    Canvas {
                        width: 96
                        height: 96
                        property int pct: lock.batteryPercent
                        property color acc: lock.batteryPercent <= 20 ? lock.cDanger : lock.accent
                        property color trk: Qt.alpha(lock.cText, 0.14)
                        onPctChanged: requestPaint()
                        onAccChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            var cx = width / 2, cy = height / 2, r = 38;
                            ctx.lineWidth = 8;
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                            ctx.strokeStyle = trk;
                            ctx.stroke();

                            ctx.beginPath();
                            ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (pct / 100.0));
                            ctx.strokeStyle = acc;
                            ctx.stroke();
                        }

                        Text {
                            anchors.centerIn: parent
                            text: lock.hasBattery ? (lock.batteryPercent + "%") : "AC"
                            color: lock.cText
                            font.family: lock.fontMono
                            font.pixelSize: 16
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: lock.hostName.toUpperCase()
                            color: lock.cText
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(15)
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "UPTIME  " + lock.uptimeStr
                            color: lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(11)
                        }
                        Text {
                            text: "KERNEL  " + (lock.kernelVer || "linux").slice(0, 18)
                            color: lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(11)
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Qt.alpha(lock.cText, 0.12) }

                // Датчики клавиатуры и аудио-энергии
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        Layout.fillWidth: true
                        height: 48
                        radius: 12
                        color: Qt.alpha(lock.cBg, 0.55)
                        border.width: 1
                        border.color: Qt.alpha(lock.cText, 0.10)
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "KEYMAP"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: 9 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: lock.layout || "EN"; color: lock.cText; font.family: lock.fontMono; font.pixelSize: 14; font.bold: true }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 48
                        radius: 12
                        color: lock.capsLockOn ? Qt.alpha(lock.cWarning, 0.20) : Qt.alpha(lock.cBg, 0.55)
                        border.width: 1
                        border.color: lock.capsLockOn ? lock.cWarning : Qt.alpha(lock.cText, 0.10)
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CAPS"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: 9 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: lock.capsLockOn ? "LOCKED" : "OFF"; color: lock.capsLockOn ? lock.cWarning : lock.cText; font.family: lock.fontMono; font.pixelSize: 13; font.bold: true }
                        }
                    }
                }

                // Полоса Bass Energy
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "BASS ENERGY"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: 10 }
                        Item { Layout.fillWidth: true }
                        Text { text: Math.round(lock.bassEnergy * 100) + "%"; color: lock.accent; font.family: lock.fontMono; font.pixelSize: 10; font.bold: true }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: Qt.alpha(lock.cText, 0.12)
                        Rectangle {
                            width: parent.width * Math.min(1.0, lock.bassEnergy)
                            height: parent.height
                            radius: 3
                            color: lock.accent
                        }
                    }
                }
            }
        }

        // =================================================================
        // ===  ПРАВОЕ КРЫЛО HUD: АУДИО-ДЕКА + ПУЛЬТ ПИТАНИЯ              ===
        // =================================================================
        Rectangle {
            x: parent.width - 68 - 390
            y: 168
            width: 390
            height: 360
            radius: 18
            color: Qt.alpha(lock.cSurface, lock.isDark ? 0.64 : 0.84)
            border.width: 1
            border.color: Qt.alpha(lock.accent, 0.34)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "AUDIO // DECK"
                        color: lock.accent
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                        font.letterSpacing: 2.0
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: lock.mediaPlaying ? "LIVE" : "IDLE"
                        color: lock.mediaPlaying ? lock.cSuccess : lock.cTextDim
                        font.family: lock.fontMono
                        font.pixelSize: 10
                        font.bold: true
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        width: 72
                        height: 72
                        radius: 14
                        color: Qt.alpha(lock.accent, 0.18)
                        border.width: 1
                        border.color: Qt.alpha(lock.accent, 0.5)
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: lock.mediaArt || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: source !== "" && status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !lock.mediaArt
                            text: "\uf001"
                            color: lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: 24
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: lock.mediaActive ? (lock.mediaTitle || "Unknown Track") : "No Audio Stream"
                            color: lock.cText
                            font.family: lock.fontUi
                            font.pixelSize: lock.fs(16)
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: lock.mediaArtist || "Start player for Cava & Lyrics"
                            color: lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(11)
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: lock.mediaDurMs > 0
                            text: prismView.fmtMs(lock.mediaPosMs) + " / " + prismView.fmtMs(lock.mediaDurMs)
                            color: lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: 10
                        }
                    }
                }

                // Прогресс-бар трека
                Rectangle {
                    Layout.fillWidth: true
                    height: 5
                    radius: 3
                    color: Qt.alpha(lock.cText, 0.12)
                    Rectangle {
                        width: parent.width * prismView.trackProgress
                        height: parent.height
                        radius: 3
                        color: lock.accent
                        Behavior on width { NumberAnimation { duration: 180 } }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Qt.alpha(lock.cText, 0.12) }

                Text {
                    text: "POWER // OVERRIDE  [↑ ← → ENTER]"
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.4
                }

                // Кнопки питания HUD
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: lock.powerActions
                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            readonly property bool sel: lock.pm === index
                            Layout.fillWidth: true
                            height: 36
                            radius: 10
                            color: sel ? modelData.color : Qt.alpha(lock.cBg, 0.55)
                            border.width: 1
                            border.color: sel ? modelData.color : Qt.alpha(lock.cText, 0.12)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                Text {
                                    text: modelData.icon + "  " + modelData.t
                                    color: sel ? "#ffffff" : lock.cText
                                    font.family: lock.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: sel ? "[ARMED]" : "›"
                                    color: sel ? "#ffffff" : modelData.color
                                    font.family: lock.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: lock.pm = index
                                onExited: if (lock.pm === index) lock.pm = -1
                                onClicked: lock.powerActionRequested(modelData.act)
                            }
                        }
                    }
                }
            }
        }

        // =================================================================
        // ===  НИЖНЯЯ КОНСОЛЬ: СИНХРОНИЗИРОВАННАЯ ЛИРИКА + ТЕРМИНАЛ ВХОДА ==
        // =================================================================
        ColumnLayout {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 44
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1120
            spacing: 18

            // Консоль Lyrics (3 строки)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 168
                radius: 20
                color: Qt.alpha(lock.cSurface, lock.isDark ? 0.64 : 0.84)
                border.width: 1
                border.color: Qt.alpha(lock.accent, 0.30 + 0.30 * lock.bassEnergy)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 32
                    anchors.rightMargin: 32
                    anchors.topMargin: 16
                    anchors.bottomMargin: 16
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: lock.lyricPrev || ""
                        color: Qt.alpha(lock.cTextDim, 0.55)
                        font.family: lock.fontUi
                        font.pixelSize: lock.fs(16)
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: lock.lyricCurr || (lock.mediaActive ? ("♪  " + (lock.mediaTitle || "Playing...")) : "AWAITING LYRICS TELEMETRY...")
                        color: lock.cText
                        font.family: lock.fontUi
                        font.pixelSize: lock.fs(28)
                        font.weight: Font.Black
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: lock.lyricNext || ""
                        color: Qt.alpha(lock.cTextDim, 0.62)
                        font.family: lock.fontUi
                        font.pixelSize: lock.fs(16)
                        elide: Text.ElideRight
                    }
                }
            }

            // Голографический терминал ввода пароля
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 520
                height: 62
                radius: 14
                color: Qt.alpha(lock.cSurface, lock.isDark ? 0.78 : 0.90)
                border.width: 2
                border.color: (lock.flash || lock.auth.fail)
                              ? lock.cDanger
                              : (lock.auth.buffer.length > 0 ? lock.accent : Qt.alpha(lock.cText, 0.20))
                transform: Translate { x: lock.glitchSplitX }

                // Угловые акценты терминала
                Rectangle { width: 14; height: 3; anchors.top: parent.top; anchors.left: parent.left; anchors.margins: -1; color: lock.accent }
                Rectangle { width: 14; height: 3; anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: -1; color: lock.accent }

                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: lock.auth.buffer.length > 0
                    Repeater {
                        model: Math.min(lock.auth.buffer.length, 22)
                        delegate: Rectangle {
                            required property int index
                            readonly property bool isHead: index === Math.min(lock.auth.buffer.length, 22) - 1
                            width: isHead ? 12 + 3 * lock.keyPulse : 8
                            height: 12
                            radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: (lock.flash || lock.auth.fail) ? lock.cDanger : (isHead ? lock.cText : lock.accent)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: lock.auth.buffer.length === 0
                    text: lock.auth.leaving
                          ? "ACCESS GRANTED // UNLOCKING"
                          : lock.auth.busy
                            ? "AUTHENTICATING..."
                            : lock.auth.fail
                              ? ("AUTH FAIL // " + (lock.auth.errorMsg || "DENIED").toUpperCase())
                              : "[ ENTER PASSCODE TO AUTHENTICATE ]"
                    color: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.cTextDim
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
        }
    }
}

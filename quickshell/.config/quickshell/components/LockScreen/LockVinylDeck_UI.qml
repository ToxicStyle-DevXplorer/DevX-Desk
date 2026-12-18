import QtQuick
import QtQuick.Layouts

// =========================================================================
// LOCK STYLE 2: VINYL & LYRIC DECK (Hi-Fi Turntable + Radial Cava + Lyrics)
// =========================================================================
Item {
    id: vinylView
    required property var lock
    anchors.fill: parent

    property real platterAngle: 0
    readonly property real trackProgress: (lock.mediaDurMs > 0)
                                          ? Math.max(0.0, Math.min(1.0, lock.mediaPosMs / lock.mediaDurMs))
                                          : 0.0

    function fmtMs(ms) {
        let s = Math.max(0, Math.floor((ms || 0) / 1000));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function fmtDate(d) {
        const wd = ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"];
        const mo = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        return wd[d.getDay()] + " · " + mo[d.getMonth()] + " " + String(d.getDate()).padStart(2, "0");
    }

    Connections {
        target: vinylView.lock
        function onCavaFrame() {
            radialCava.requestPaint();
        }
        function onTunnelFrame() {
            if (vinylView.lock.mediaPlaying || vinylView.lock.cavaHasAudio) {
                vinylView.platterAngle = (vinylView.platterAngle + 0.55 + vinylView.lock.bassEnergy * 0.45) % 360;
            } else if (!vinylView.lock.reduceMotion && !vinylView.lock.perfMode) {
                vinylView.platterAngle = (vinylView.platterAngle + 0.12) % 360;
            }
            radialCava.requestPaint();
        }
    }

    // Главная сцена с плавным раскрытием и отдалением при разблокировке
    Item {
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        scale: lock.auth.leaving ? 1.06 : (0.96 + 0.04 * lock.reveal)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(320)); easing.type: lock.easeStd } }
        Behavior on scale { NumberAnimation { duration: Math.max(1, lock.dur(380)); easing.type: Easing.OutExpo } }

        // Мягкий винтажный акцентный ореол позади вертушки
        Rectangle {
            width: 720
            height: 720
            radius: 360
            x: 170
            y: 165
            color: Qt.alpha(lock.accent, lock.isDark ? (0.09 + 0.08 * lock.bassEnergy) : (0.11 + 0.07 * lock.bassEnergy))
            scale: 1.0 + 0.05 * lock.beatPump
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutExpo } }
        }

        // Верхняя минималистичная полоса телеметрии
        RowLayout {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 36
            anchors.leftMargin: 54
            anchors.rightMargin: 54
            spacing: 14

            Rectangle {
                height: 36
                width: hostRow.implicitWidth + 28
                radius: 18
                color: Qt.alpha(lock.cSurface, lock.isDark ? 0.72 : 0.86)
                border.width: 1
                border.color: Qt.alpha(lock.cText, 0.12)

                Row {
                    id: hostRow
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: lock.mediaPlaying ? lock.cSuccess : lock.accent
                    }
                    Text {
                        text: "VINYL DECK  //  " + lock.hostName.toUpperCase()
                        color: lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                        font.letterSpacing: 1.4
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Индикатор раскладки + CapsLock + Батарея
            Row {
                spacing: 10

                Rectangle {
                    visible: lock.capsLockOn
                    height: 34
                    width: capsTxt.implicitWidth + 22
                    radius: 17
                    color: Qt.alpha(lock.cWarning, 0.22)
                    border.width: 1
                    border.color: lock.cWarning
                    Text {
                        id: capsTxt
                        anchors.centerIn: parent
                        text: "CAPS ON"
                        color: lock.cWarning
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                    }
                }

                Rectangle {
                    height: 34
                    width: kbTxt.implicitWidth + 24
                    radius: 17
                    color: Qt.alpha(lock.cSurface, lock.isDark ? 0.72 : 0.86)
                    border.width: 1
                    border.color: Qt.alpha(lock.cText, 0.12)
                    Text {
                        id: kbTxt
                        anchors.centerIn: parent
                        text: "\uf11c  " + (lock.layout || "EN")
                        color: lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                    }
                }

                Rectangle {
                    visible: lock.hasBattery
                    height: 34
                    width: batTxt.implicitWidth + 24
                    radius: 17
                    color: Qt.alpha(lock.cSurface, lock.isDark ? 0.72 : 0.86)
                    border.width: 1
                    border.color: Qt.alpha(lock.cText, 0.12)
                    Text {
                        id: batTxt
                        anchors.centerIn: parent
                        text: "\uf240  " + lock.batteryPercent + "%"
                        color: lock.batteryPercent <= 20 ? lock.cDanger : lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                    }
                }
            }
        }

        // =================================================================
        // ===  ОСНОВНАЯ ДВУХКОЛОНОЧНАЯ СЦЕНА: ВЕРТУШКА + ЧАСЫ И ЛИРИКА   ===
        // =================================================================
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -36
            anchors.leftMargin: 96
            anchors.rightMargin: 96
            spacing: 78

            // ЛЕВАЯ ЧАСТЬ: РАДИАЛЬНЫЙ CAVA + ВРАЩАЮЩИЙСЯ ВИНИЛ + ТОНАРМ
            Item {
                id: platterStage
                Layout.preferredWidth: 640
                Layout.preferredHeight: 640

                // 48-полосный радиальный спектр Cava вокруг пластинки
                Canvas {
                    id: radialCava
                    renderStrategy: Canvas.Cooperative
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        var cx = width / 2;
                        var cy = height / 2;
                        var baseR = 236;
                        var bars = vinylView.lock.cavaBars;
                        var count = Math.min(48, bars ? bars.length : 48);
                        var acc = vinylView.lock.flash || vinylView.lock.auth.fail ? vinylView.lock.cDanger : vinylView.lock.accent;
                        var txt = vinylView.lock.cText;
                        var hasAudio = vinylView.lock.cavaHasAudio;
                        var phase = vinylView.lock.idlePhase;

                        for (var i = 0; i < count; i++) {
                            var a = (i / count) * Math.PI * 2 - Math.PI / 2;
                            var val = hasAudio
                                      ? (bars[i] || 0)
                                      : (0.08 + 0.06 * Math.sin(phase * 1.4 + i * 0.42) + 0.04 * Math.cos(phase - i * 0.25));
                            var len = 10 + Math.pow(Math.max(0, val), 1.15) * 76;
                            var x1 = cx + Math.cos(a) * baseR;
                            var y1 = cy + Math.sin(a) * baseR;
                            var x2 = cx + Math.cos(a) * (baseR + len);
                            var y2 = cy + Math.sin(a) * (baseR + len);

                            ctx.beginPath();
                            ctx.moveTo(x1, y1);
                            ctx.lineTo(x2, y2);
                            ctx.lineWidth = 4.5;
                            ctx.lineCap = "round";
                            var hi = val > 0.65;
                            ctx.strokeStyle = hi
                                ? Qt.rgba(acc.r, acc.g, acc.b, 0.95)
                                : Qt.rgba(txt.r, txt.g, txt.b, 0.22 + 0.58 * val);
                            ctx.stroke();
                        }

                        // Тонкое внешнее кольцо-шкала
                        ctx.beginPath();
                        ctx.arc(cx, cy, baseR - 6, 0, Math.PI * 2);
                        ctx.lineWidth = 1.5;
                        ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.35 + 0.35 * vinylView.lock.bassEnergy);
                        ctx.stroke();
                    }
                }

                // Вращающийся виниловый диск
                Item {
                    id: vinylDisc
                    width: 444
                    height: 444
                    anchors.centerIn: parent
                    rotation: vinylView.platterAngle
                    scale: 1.0 + 0.025 * lock.beatPump
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutExpo } }

                    // Пластинка и дорожки (рисуются один раз — 0 нагрузки на CPU)
                    Canvas {
                        anchors.fill: parent
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            var cx = width / 2;
                            var cy = height / 2;
                            var r = width / 2 - 2;

                            // База винила
                            var g = ctx.createRadialGradient(cx, cy, 40, cx, cy, r);
                            g.addColorStop(0.0, "#1d1e24");
                            g.addColorStop(0.45, "#0d0e12");
                            g.addColorStop(1.0, "#17181f");
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                            ctx.fillStyle = g;
                            ctx.fill();

                            // Микродорожки
                            ctx.lineWidth = 1;
                            for (var gr = 98; gr < r - 8; gr += 6) {
                                ctx.beginPath();
                                ctx.arc(cx, cy, gr, 0, Math.PI * 2);
                                ctx.strokeStyle = (gr % 18 === 0) ? "rgba(255,255,255,0.09)" : "rgba(255,255,255,0.035)";
                                ctx.stroke();
                            }

                            // Диагональный световой блик винила
                            ctx.save();
                            ctx.beginPath();
                            ctx.arc(cx, cy, r - 2, 0, Math.PI * 2);
                            ctx.clip();
                            var sheen = ctx.createLinearGradient(0, 0, width, height);
                            sheen.addColorStop(0.0, "rgba(255,255,255,0.0)");
                            sheen.addColorStop(0.46, "rgba(255,255,255,0.0)");
                            sheen.addColorStop(0.50, "rgba(255,255,255,0.12)");
                            sheen.addColorStop(0.54, "rgba(255,255,255,0.0)");
                            sheen.addColorStop(1.0, "rgba(255,255,255,0.0)");
                            ctx.fillStyle = sheen;
                            ctx.fillRect(0, 0, width, height);
                            ctx.restore();
                        }
                    }

                    // Центральный пятак пластинки + обложка альбома
                    Rectangle {
                        width: 176
                        height: 176
                        radius: 88
                        anchors.centerIn: parent
                        color: lock.accent
                        border.width: 4
                        border.color: "#0b0c10"
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: lock.mediaArt || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: source !== "" && status === Image.Ready
                        }

                        // Скруглённая маска поверх обложки (имитация круглого лейбла)
                        Rectangle {
                            anchors.fill: parent
                            radius: 88
                            color: "transparent"
                            border.width: 12
                            border.color: "#111218"
                        }

                        // Если нет обложки — стилизованный моно-лейбл
                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            visible: !lock.mediaArt
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "SIDE A"
                                color: lock.onAccent
                                font.family: lock.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 2.0
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "33 RPM"
                                color: Qt.alpha(lock.onAccent, 0.72)
                                font.family: lock.fontMono
                                font.pixelSize: 10
                            }
                        }

                        // Шпиндель в самом центре
                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            anchors.centerIn: parent
                            color: lock.cBg
                            border.width: 2
                            border.color: "#ffffff"
                        }
                    }
                }

                // Анимированный тонарм (опускается на пластинку при воспроизведении)
                Item {
                    id: toneArm
                    width: 60
                    height: 290
                    x: 522
                    y: 78
                    transformOrigin: Item.Top
                    rotation: lock.mediaPlaying ? 26 : 6
                    Behavior on rotation { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

                    // База шарнира тонарма
                    Rectangle {
                        width: 52
                        height: 52
                        radius: 26
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -26
                        color: lock.cSurface
                        border.width: 2
                        border.color: Qt.alpha(lock.accent, 0.65)
                        Rectangle {
                            width: 16
                            height: 16
                            radius: 8
                            anchors.centerIn: parent
                            color: lock.accent
                        }
                    }

                    // Стержень тонарма
                    Rectangle {
                        width: 6
                        height: 242
                        radius: 3
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 12
                        color: lock.isDark ? "#d4d4dc" : "#444654"
                    }

                    // Картридж / головка звукоснимателя
                    Rectangle {
                        width: 24
                        height: 44
                        radius: 6
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 236
                        rotation: 16
                        color: lock.accent
                        border.width: 1
                        border.color: lock.onAccent
                    }
                }
            }

            // ПРАВАЯ ЧАСТЬ: КРУПНЫЕ ЧАСЫ + ТЕАТР СИНХРОНИЗИРОВАННОЙ ЛИРИКИ
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 24

                // Блок часов и даты
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: vinylView.fmtDate(lock.now)
                        color: lock.accent
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(14)
                        font.bold: true
                        font.letterSpacing: 3.2
                    }

                    Row {
                        spacing: 12
                        Text {
                            text: Qt.formatTime(lock.now, "HH:mm")
                            color: lock.cText
                            font.family: lock.fontUi
                            font.pixelSize: 132
                            font.weight: Font.Black
                            font.letterSpacing: -4
                        }
                        Text {
                            anchors.baseline: parent.children[0].baseline
                            text: ":" + Qt.formatTime(lock.now, "ss")
                            color: Qt.alpha(lock.cTextDim, 0.72)
                            font.family: lock.fontMono
                            font.pixelSize: 40
                            font.bold: true
                        }
                    }
                }

                // Разделитель с живым прогрессом трека
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Text {
                            text: lock.mediaActive ? (lock.mediaPlaying ? "\uf001  NOW SPINNING" : "\uf04c  PAUSED") : "\uf001  STANDBY TURNTABLE"
                            color: lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(11)
                            font.bold: true
                            font.letterSpacing: 1.8
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: lock.mediaDurMs > 0
                            text: vinylView.fmtMs(lock.mediaPosMs) + " / " + vinylView.fmtMs(lock.mediaDurMs)
                            color: lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(11)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: lock.mediaActive
                              ? ((lock.mediaTitle || "Unknown Track") + (lock.mediaArtist ? ("  —  " + lock.mediaArtist) : ""))
                              : "Play music to awaken synced lyrics & radial vinyl spectrum"
                        color: lock.cText
                        font.family: lock.fontUi
                        font.pixelSize: lock.fs(18)
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    // Полоса прогресса трека
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.alpha(lock.cText, 0.14)
                        Rectangle {
                            width: parent.width * (lock.mediaDurMs > 0 ? vinylView.trackProgress : (0.15 + 0.85 * lock.bassEnergy))
                            height: parent.height
                            radius: 2
                            color: lock.accent
                            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
                        }
                    }
                }

                // Сцена синхронизированных Lyrics (3 строки в стиле Apple Music / Hi-Fi Studio)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 278
                    radius: 26
                    color: Qt.alpha(lock.cSurface, lock.isDark ? 0.56 : 0.78)
                    border.width: 1
                    border.color: Qt.alpha(lock.accent, 0.24 + 0.30 * lock.bassEnergy)
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 28
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "LYRICS // SYNC"
                                color: lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(10)
                                font.bold: true
                                font.letterSpacing: 2.2
                            }
                            Item { Layout.fillWidth: true }
                            // Мини-индикатор баса
                            Row {
                                spacing: 3
                                Repeater {
                                    model: 8
                                    Rectangle {
                                        required property int index
                                        width: 4
                                        height: Math.max(4, Math.round(4 + 14 * ((lock.cavaBars[index * 4] || 0))))
                                        radius: 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: lock.accent
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            text: lock.lyricPrev || (lock.mediaActive ? "" : "· · ·")
                            color: Qt.alpha(lock.cTextDim, 0.52)
                            font.family: lock.fontUi
                            font.pixelSize: lock.fs(19)
                            font.weight: Font.Medium
                            wrapMode: Text.WordWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: lock.lyricCurr || (lock.mediaActive ? (lock.mediaTitle || "Listening...") : "Awaiting audio stream...")
                            color: lock.cText
                            font.family: lock.fontUi
                            font.pixelSize: lock.fs(30)
                            font.weight: Font.Black
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            scale: 1.0 + 0.02 * lock.beatPump
                            transformOrigin: Item.Left
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutExpo } }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: lock.lyricNext || ""
                            color: Qt.alpha(lock.cTextDim, 0.62)
                            font.family: lock.fontUi
                            font.pixelSize: lock.fs(19)
                            font.weight: Font.Medium
                            wrapMode: Text.WordWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }

        // =================================================================
        // ===  НИЖНИЙ ДОК: КАПСУЛА ПАРОЛЯ + КНОПКИ ПИТАНИЯ               ===
        // =================================================================
        RowLayout {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 44
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 54
            anchors.rightMargin: 54
            spacing: 20

            // Левый блок: статус-подсказка
            Text {
                Layout.preferredWidth: 320
                text: lock.auth.leaving
                      ? "UNLOCKED // WELCOME BACK"
                      : lock.auth.busy
                        ? "VERIFYING..."
                        : lock.auth.fail
                          ? ("DENIED // " + (lock.auth.errorMsg || "TRY AGAIN").toUpperCase())
                          : "UPTIME " + lock.uptimeStr
                color: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.cTextDim
                font.family: lock.fontMono
                font.pixelSize: lock.fs(11)
                font.bold: true
                font.letterSpacing: 1.2
                elide: Text.ElideRight
            }

            Item { Layout.fillWidth: true }

            // Центральная капсула ввода пароля
            Rectangle {
                id: passCapsule
                width: 440
                height: 58
                radius: 29
                color: Qt.alpha(lock.cSurface, lock.isDark ? 0.78 : 0.90)
                border.width: 2
                border.color: (lock.flash || lock.auth.fail)
                              ? lock.cDanger
                              : (lock.auth.buffer.length > 0 ? lock.accent : Qt.alpha(lock.cText, 0.16))
                transform: Translate { x: lock.glitchSplitX }

                Row {
                    anchors.centerIn: parent
                    spacing: 9
                    visible: lock.auth.buffer.length > 0
                    Repeater {
                        model: Math.min(lock.auth.buffer.length, 20)
                        delegate: Rectangle {
                            required property int index
                            readonly property bool isHead: index === Math.min(lock.auth.buffer.length, 20) - 1
                            width: isHead ? 11 + 3 * lock.keyPulse : 9
                            height: width
                            radius: width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: (lock.flash || lock.auth.fail) ? lock.cDanger : (isHead ? lock.cText : lock.accent)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: lock.auth.buffer.length === 0
                    text: lock.auth.busy ? "AUTHENTICATING..." : "TYPE PASSCODE · ENTER TO UNLOCK"
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(11)
                    font.bold: true
                    font.letterSpacing: 1.8
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: lock.auth.buffer.length > 0 && !lock.auth.busy
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: lock.auth.submit()
                }
            }

            Item { Layout.fillWidth: true }

            // Правый блок: кнопки питания
            Row {
                Layout.preferredWidth: 320
                layoutDirection: Qt.RightToLeft
                spacing: 8

                Repeater {
                    model: lock.powerActions
                    delegate: Rectangle {
                        required property int index
                        required property var modelData
                        readonly property bool sel: lock.pm === index
                        height: 38
                        width: pRow.implicitWidth + 22
                        radius: 19
                        color: sel ? modelData.color : Qt.alpha(lock.cSurface, lock.isDark ? 0.72 : 0.86)
                        border.width: 1
                        border.color: sel ? modelData.color : Qt.alpha(lock.cText, 0.12)

                        Row {
                            id: pRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: modelData.icon
                                color: sel ? "#ffffff" : modelData.color
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(12)
                            }
                            Text {
                                text: modelData.t
                                color: sel ? "#ffffff" : lock.cText
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(10)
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
}

import QtQuick
import QtQuick.Layouts

// =========================================================================
// LOCK STYLE 5: MINIMAL BIOS MATRIX (Clean btop-style TUI + Cava + Lyrics)
// =========================================================================
Item {
    id: biosView
    required property var lock
    anchors.fill: parent

    property int postStage: 0
    property bool cursorBlink: true
    property int spinIdx: 0
    readonly property var spinFrames: ["◐", "◓", "◑", "◒"]

    readonly property bool animEnabled: !lock.perfMode && !lock.reduceMotion && lock.durMul > 0
    readonly property color frameCol: Qt.alpha(lock.cTextDim, lock.isDark ? 0.42 : 0.48)
    readonly property color panelFill: Qt.alpha(lock.cSurface, lock.solid ? 1.0 : (lock.isDark ? 0.78 : 0.88))
    readonly property color activeCol: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.accent

    readonly property real trackProgress: (lock.mediaDurMs > 0)
                                          ? Math.max(0.0, Math.min(1.0, lock.mediaPosMs / lock.mediaDurMs))
                                          : 0.0

    function pad2(n) { return n < 10 ? "0" + n : "" + n; }

    function asciiBar(ratio, widthChars) {
        let clamped = Math.max(0.0, Math.min(1.0, ratio));
        let filled = Math.round(clamped * widthChars);
        let s = "[";
        for (let i = 0; i < widthChars; i++) s += (i < filled ? "█" : "░");
        return s + "]";
    }

    function maskedPass(len) {
        if (len <= 0) return "";
        let vis = Math.min(len, 28);
        let out = "";
        for (let i = 0; i < vis; i++) out += "█";
        if (len > 28) out = "…" + out;
        return out;
    }

    function fmtMs(ms) {
        let s = Math.max(0, Math.floor((ms || 0) / 1000));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    // Мгновенный каскад POST-теста (220 мс, никогда не блокирует ввод)
    Timer {
        id: postTimer
        interval: 65
        repeat: true
        running: biosView.animEnabled && biosView.postStage < 3 && !lock.auth.leaving
        onTriggered: {
            biosView.postStage += 1;
            if (biosView.postStage >= 3) stop();
        }
    }

    Timer {
        interval: 520
        repeat: true
        running: biosView.animEnabled && !lock.auth.leaving && !lock.auth.busy
        onTriggered: biosView.cursorBlink = !biosView.cursorBlink
    }

    Timer {
        interval: 110
        repeat: true
        running: lock.auth.busy && !lock.auth.leaving
        onTriggered: biosView.spinIdx = (biosView.spinIdx + 1) % biosView.spinFrames.length
    }

    Component.onCompleted: {
        postStage = animEnabled ? 0 : 3;
        if (animEnabled) postTimer.restart();
    }

    Connections {
        target: biosView.lock
        function onCavaFrame() {
            if (biosView.lock.mediaActive) biosCavaCanvas.requestPaint();
        }
        function onTunnelFrame() {
            if (biosView.lock.mediaActive && !biosView.lock.cavaHasAudio) biosCavaCanvas.requestPaint();
        }
    }

    Item {
        id: tuiRoot
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : (biosView.animEnabled ? lock.uiAlpha : 1.0)
        scale: lock.auth.leaving ? 0.96 : 1.0
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(220)); easing.type: lock.easeStd } }
        Behavior on scale { NumberAnimation { duration: Math.max(1, lock.dur(260)); easing.type: Easing.OutExpo } }

        ColumnLayout {
            anchors.centerIn: parent
            width: 1480
            height: 860
            spacing: 18

            // =============================================================
            // 1. ВЕРХНЯЯ СТРОКА POST-ТЕСТА И ИДЕНТИФИКАЦИИ ХОСТА
            // =============================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                color: biosView.panelFill
                border.width: 1
                border.color: biosView.frameCol
                opacity: biosView.postStage >= 1 || !biosView.animEnabled ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(120)) } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    spacing: 18

                    Text {
                        text: "┌─ DEVX-BIOS // TTY-LOCK"
                        color: biosView.activeCol
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(15)
                        font.bold: true
                    }

                    Text {
                        text: lock.userName + "@" + lock.hostName
                        color: lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(14)
                    }

                    Item { Layout.fillWidth: true }

                    // POST-статусы проявляются каскадом
                    Row {
                        spacing: 16
                        Text {
                            text: "[SYS OK]"
                            color: lock.cSuccess
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(13)
                            font.bold: true
                            opacity: biosView.postStage >= 1 || !biosView.animEnabled ? 1.0 : 0.15
                            Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(90)) } }
                        }
                        Text {
                            text: lock.mediaActive ? "[AUDIO STREAM]" : "[AUDIO IDLE]"
                            color: lock.mediaActive ? lock.accent : lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(13)
                            font.bold: true
                            opacity: biosView.postStage >= 2 || !biosView.animEnabled ? 1.0 : 0.15
                            Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(90)) } }
                        }
                        Text {
                            text: lock.auth.fail ? "[PAM ERR]" : (lock.auth.busy ? "[PAM BUSY]" : "[PAM READY]")
                            color: lock.auth.fail ? lock.cDanger : (lock.auth.busy ? lock.cWarning : lock.cSuccess)
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(13)
                            font.bold: true
                            opacity: biosView.postStage >= 3 || !biosView.animEnabled ? 1.0 : 0.15
                            Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(90)) } }
                        }
                    }

                    Text {
                        text: "─┐"
                        color: biosView.frameCol
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(15)
                    }
                }
            }

            // =============================================================
            // 2. СРЕДНЯЯ МОДУЛЬНАЯ СЕТКА: RTC CLOCK + STDOUT (LYRICS/SYS)
            // =============================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 18
                opacity: biosView.postStage >= 2 || !biosView.animEnabled ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(140)) } }

                // ЛЕВОЕ ОКНО: ЧАСЫ И КАЛЕНДАРЬ RTC
                Rectangle {
                    Layout.preferredWidth: 620
                    Layout.fillHeight: true
                    color: biosView.panelFill
                    border.width: 1
                    border.color: biosView.frameCol

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 24
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "┌─ [01] RTC // SYSTEM CLOCK"
                                color: lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: Qt.formatDate(lock.now, "ddd").toUpperCase()
                                color: lock.accent
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                                font.bold: true
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 4
                            Text {
                                text: biosView.pad2(lock.now.getHours())
                                color: lock.cText
                                font.family: lock.fontMono
                                font.pixelSize: 112
                                font.bold: true
                            }
                            Text {
                                text: ":"
                                color: biosView.activeCol
                                font.family: lock.fontMono
                                font.pixelSize: 112
                                font.bold: true
                                opacity: (lock.colonBlink || !biosView.animEnabled) ? 1.0 : 0.35
                            }
                            Text {
                                text: biosView.pad2(lock.now.getMinutes())
                                color: lock.cText
                                font.family: lock.fontMono
                                font.pixelSize: 112
                                font.bold: true
                            }
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 16
                            Text {
                                text: Qt.formatDate(lock.now, "yyyy-MM-dd")
                                color: lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(18)
                                font.bold: true
                            }
                            Text {
                                text: "::"
                                color: biosView.frameCol
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(18)
                            }
                            Text {
                                text: "SEC " + biosView.pad2(lock.now.getSeconds())
                                color: lock.accent
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(18)
                                font.bold: true
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Компактная нижняя телеметрия в окне часов
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: biosView.frameCol
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14
                            Text {
                                text: "UPTIME " + lock.uptimeStr
                                color: lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: lock.hasBattery
                                      ? ("BAT " + biosView.asciiBar(lock.batteryPercent / 100.0, 10) + " " + lock.batteryPercent + "%")
                                      : "PWR [██████████] AC"
                                color: (lock.hasBattery && lock.batteryPercent <= 20) ? lock.cDanger : lock.cText
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                            }
                        }
                    }
                }

                // ПРАВОЕ ОКНО: УМНАЯ ПОДМЕНА — LYRICS & CAVA ИЛИ СИСТЕМНАЯ СВОДКА
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: biosView.panelFill
                    border.width: 1
                    border.color: biosView.frameCol

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 24
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: lock.mediaActive ? "┌─ [02] STDOUT // LYRICS & CAVA" : "┌─ [02] SYSINFO // KERNEL SUMMARY"
                                color: lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: lock.mediaActive
                                      ? (biosView.fmtMs(lock.mediaPosMs) + " / " + biosView.fmtMs(lock.mediaDurMs))
                                      : "MODE: QUIET"
                                color: lock.mediaActive ? lock.accent : lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                                font.bold: true
                            }
                        }

                        // РЕЖИМ МУЗЫКИ: ЛИРИКА + БЛОЧНЫЙ CAVA
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 12
                            visible: lock.mediaActive

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Text {
                                    text: lock.mediaPlaying ? "▶" : "❚❚"
                                    color: lock.accent
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(15)
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: (lock.mediaArtist !== "" ? (lock.mediaArtist + " — ") : "") + (lock.mediaTitle !== "" ? lock.mediaTitle : "AUDIO STREAM")
                                    color: lock.cText
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(16)
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "PROGRESS " + biosView.asciiBar(biosView.trackProgress, 34) + " " + Math.round(biosView.trackProgress * 100) + "%"
                                color: lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(12)
                                elide: Text.ElideRight
                            }

                            Item { Layout.fillHeight: true; Layout.maximumHeight: 16 }

                            // Синхронизированная лирика (3 строки)
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: lock.lyricPrev !== "" ? ("  " + lock.lyricPrev) : " "
                                    color: lock.cTextDim
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(15)
                                    elide: Text.ElideRight
                                    opacity: 0.62
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 46
                                    color: Qt.alpha(lock.accent, lock.isDark ? 0.14 : 0.12)
                                    border.width: 1
                                    border.color: Qt.alpha(lock.accent, 0.45)

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        text: "▸ " + (lock.lyricCurr !== "" ? lock.lyricCurr : (lock.mediaTitle || "..."))
                                        color: lock.cText
                                        font.family: lock.fontMono
                                        font.pixelSize: lock.fs(19)
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: lock.lyricNext !== "" ? ("  " + lock.lyricNext) : " "
                                    color: lock.cTextDim
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(15)
                                    elide: Text.ElideRight
                                    opacity: 0.62
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // TUI Блочный Cava-спектрометр
                            Canvas {
                                id: biosCavaCanvas
                                renderStrategy: Canvas.Cooperative
                                Layout.fillWidth: true
                                Layout.preferredHeight: 132
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    var bars = biosView.lock.cavaBars;
                                    var count = 32;
                                    var step = width / count;
                                    var barW = Math.max(6, Math.floor(step - 6));
                                    var rows = 11;
                                    var cellH = Math.floor((height - 6) / rows);
                                    var hasAudio = biosView.lock.cavaHasAudio;
                                    var phase = biosView.lock.idlePhase;
                                    var acc = biosView.activeCol;
                                    var txt = biosView.lock.cText;
                                    var dim = biosView.lock.cTextDim;

                                    for (var i = 0; i < count; i++) {
                                        var srcIdx = Math.min(47, Math.floor(i * 48 / count));
                                        var v = hasAudio
                                                ? (bars ? (bars[srcIdx] || 0) : 0)
                                                : (0.10 + 0.07 * Math.sin(phase * 1.4 + i * 0.45));
                                        var litRows = Math.max(1, Math.min(rows, Math.round(v * rows)));
                                        var x = Math.floor(i * step + 3);
                                        for (var r = 0; r < rows; r++) {
                                            var y = height - (r + 1) * cellH;
                                            if (r < litRows) {
                                                var isPeak = (r >= rows - 2 || r === litRows - 1);
                                                ctx.fillStyle = isPeak
                                                    ? Qt.rgba(acc.r, acc.g, acc.b, 0.95)
                                                    : Qt.rgba(txt.r, txt.g, txt.b, biosView.lock.isDark ? 0.58 : 0.45);
                                            } else {
                                                ctx.fillStyle = Qt.rgba(dim.r, dim.g, dim.b, 0.10);
                                            }
                                            ctx.fillRect(x, y + 2, barW, Math.max(2, cellH - 4));
                                        }
                                    }
                                }
                            }
                        }

                        // РЕЖИМ ТИШИНЫ: СИСТЕМНАЯ СВОДКА (НИКАКИХ ПУСТЫХ ЗАГЛУШЕК)
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 14
                            visible: !lock.mediaActive

                            Item { Layout.fillHeight: true; Layout.maximumHeight: 10 }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 24
                                rowSpacing: 14

                                Text { text: "HOST"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(15) }
                                Text { text: lock.userName + "@" + lock.hostName; color: lock.cText; font.family: lock.fontMono; font.pixelSize: lock.fs(15); font.bold: true }

                                Text { text: "KERNEL"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(15) }
                                Text { text: lock.kernelVer !== "" ? lock.kernelVer : "linux"; color: lock.cText; font.family: lock.fontMono; font.pixelSize: lock.fs(15); font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }

                                Text { text: "UPTIME"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(15) }
                                Text { text: lock.uptimeStr; color: lock.cText; font.family: lock.fontMono; font.pixelSize: lock.fs(15); font.bold: true }

                                Text { text: "POWER"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(15) }
                                Text {
                                    text: lock.hasBattery
                                          ? (biosView.asciiBar(lock.batteryPercent / 100.0, 14) + " " + lock.batteryPercent + "%")
                                          : "[██████████████] AC DIRECT"
                                    color: (lock.hasBattery && lock.batteryPercent <= 20) ? lock.cDanger : lock.accent
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(15)
                                    font.bold: true
                                }

                                Text { text: "SESSION"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(15) }
                                Text { text: "WAYLAND // EXT-SESSION-LOCK"; color: lock.cText; font.family: lock.fontMono; font.pixelSize: lock.fs(15) }

                                Text { text: "PROFILE"; color: lock.cTextDim; font.family: lock.fontMono; font.pixelSize: lock.fs(15) }
                                Text {
                                    text: lock.sty.name.toUpperCase() + " // " + (lock.isDark ? "DARK" : "LIGHT")
                                    color: lock.cText
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(15)
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: biosView.frameCol
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "STATUS: TERMINAL LOCKED · AWAITING PASSCODE INPUT ON STDIN"
                                color: lock.cTextDim
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // =============================================================
            // 3. ОКНО ВВОДА ПАРОЛЯ (STDIN + EYE-LINE ИНДИКАТОРЫ + STDERR)
            // =============================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 132
                color: biosView.panelFill
                border.width: lock.auth.fail ? 2 : 1
                border.color: lock.auth.fail ? lock.cDanger : lock.accent
                opacity: biosView.postStage >= 3 || !biosView.animEnabled ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(140)) } }
                Behavior on border.color { ColorAnimation { duration: Math.max(1, lock.dur(120)) } }

                transform: Translate { x: biosView.animEnabled ? (lock.glitchSplitX * 0.45) : 0 }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    anchors.topMargin: 16
                    anchors.bottomMargin: 14
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "┌─ [03] STDIN // AUTHENTICATION"
                            color: lock.auth.fail ? lock.cDanger : lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(13)
                            font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "[LEN: " + biosView.pad2(lock.auth.buffer.length) + "]"
                            color: lock.auth.buffer.length > 0 ? lock.cText : lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(13)
                            font.bold: true
                        }
                    }

                    // Строка ввода + раскладка и Caps Lock прямо в зоне взгляда
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: lock.userName + "@" + lock.hostName + ":~$"
                            color: lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(20)
                            font.bold: true
                        }

                        Text {
                            text: "auth --unlock"
                            color: lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(20)
                        }

                        Text {
                            text: lock.auth.busy
                                  ? (biosView.spinFrames[biosView.spinIdx] + " VERIFYING PAM...")
                                  : (biosView.maskedPass(lock.auth.buffer.length) + ((biosView.cursorBlink || !biosView.animEnabled) ? "_" : " "))
                            color: lock.auth.fail ? lock.cDanger : (lock.auth.busy ? lock.cWarning : lock.cText)
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(20)
                            font.bold: true
                            Layout.fillWidth: true
                            elide: Text.ElideLeft
                        }

                        // Eye-Line Rule: [CAPS!] и [RU/EN] прямо справа в строке ввода
                        Rectangle {
                            visible: lock.capsLockOn
                            height: 28
                            width: capsTxt.implicitWidth + 16
                            color: Qt.alpha(lock.cWarning, 0.22)
                            border.width: 1
                            border.color: lock.cWarning
                            Text {
                                id: capsTxt
                                anchors.centerIn: parent
                                text: "[CAPS!]"
                                color: lock.cWarning
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                                font.bold: true
                            }
                        }

                        Rectangle {
                            height: 28
                            width: layTxt.implicitWidth + 16
                            color: Qt.alpha(lock.cText, 0.08)
                            border.width: 1
                            border.color: biosView.frameCol
                            Text {
                                id: layTxt
                                anchors.centerIn: parent
                                text: "[" + lock.layout + "]"
                                color: lock.cText
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                                font.bold: true
                            }
                        }
                    }

                    // Зарезервированная строка stderr (нулевой скачок вёрстки)
                    Text {
                        Layout.fillWidth: true
                        text: lock.auth.fail
                              ? ("stderr: PAM_AUTH_ERR (" + (lock.auth.errorMsg !== "" ? lock.auth.errorMsg : "invalid passcode") + ")")
                              : (lock.auth.busy ? "stdout: awaiting pam_authenticate() response..." : "hint: [ENTER] unlock · [ESC] clear · [↑] power menu")
                        color: lock.auth.fail ? lock.cDanger : lock.cTextDim
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(13)
                        font.bold: lock.auth.fail
                        elide: Text.ElideRight
                    }
                }
            }

            // =============================================================
            // 4. НИЖНЯЯ ПОЛОСА ФУНКЦИОНАЛЬНЫХ КЛАВИШ (HTOP / MC STYLE)
            // =============================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                color: biosView.panelFill
                border.width: 1
                border.color: biosView.frameCol

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 12

                    Text {
                        text: lock.pm >= 0 ? "[←/→ SELECT · ENTER RUN · ↓ BACK]" : "[↑ POWER MENU]"
                        color: lock.pm >= 0 ? lock.accent : lock.cTextDim
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(13)
                        font.bold: lock.pm >= 0
                    }

                    Item { Layout.fillWidth: true }

                    Row {
                        spacing: 10
                        Repeater {
                            model: lock.powerActions
                            delegate: Rectangle {
                                id: fnBtn
                                required property var modelData
                                required property int index
                                readonly property bool isActive: lock.pm === index || fnMa.containsMouse
                                height: 32
                                width: fnLabel.implicitWidth + 24
                                color: isActive ? lock.accent : "transparent"
                                border.width: 1
                                border.color: isActive ? lock.accent : biosView.frameCol
                                Behavior on color { ColorAnimation { duration: Math.max(1, lock.dur(110)) } }

                                Text {
                                    id: fnLabel
                                    anchors.centerIn: parent
                                    text: "F" + (fnBtn.index + 1) + " " + fnBtn.modelData.t
                                    color: fnBtn.isActive ? lock.onAccent : lock.cText
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(13)
                                    font.bold: fnBtn.isActive
                                }

                                MouseArea {
                                    id: fnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: lock.powerActionRequested(fnBtn.modelData.act)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

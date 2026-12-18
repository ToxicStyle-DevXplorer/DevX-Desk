import QtQuick
import QtQuick.Layouts

// =========================================================================
// LOCK STYLE 3: EDITORIAL MANGA POSTER (Shibuya Cover + Mirrored Cava + Lyrics)
// =========================================================================
Item {
    id: posterView
    required property var lock
    anchors.fill: parent

    function fmtWeekday(d) {
        const w = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        return w[d.getDay()];
    }

    function fmtMonth(d) {
        const m = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE",
                   "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"];
        return m[d.getMonth()];
    }

    Connections {
        target: posterView.lock
        function onCavaFrame() {
            mirroredCava.requestPaint();
        }
        function onTunnelFrame() {
            if (!posterView.lock.cavaHasAudio && posterView.lock.mediaPlaying) mirroredCava.requestPaint();
        }
    }

    // Главный журнальный лист
    Item {
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        scale: lock.auth.leaving ? 1.05 : (0.97 + 0.03 * lock.reveal)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(300)); easing.type: lock.easeStd } }
        Behavior on scale { NumberAnimation { duration: Math.max(1, lock.dur(360)); easing.type: Easing.OutExpo } }

        // Журнальная рамка и декоративные манга-углы + скринтон
        Canvas {
            anchors.fill: parent
            property color ink: lock.cText
            property color acc: lock.accent
            onInkChanged: requestPaint()
            onAccChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var m = 42;
                ctx.strokeStyle = Qt.rgba(ink.r, ink.g, ink.b, 0.22);
                ctx.lineWidth = 2;
                ctx.strokeRect(m, m, width - m * 2, height - m * 2);

                // Диагональный скринтон в правом верхнем углу обложки
                ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.14);
                for (var x = width - 420; x < width - m; x += 14) {
                    for (var y = m + 8; y < 340; y += 14) {
                        var t = ((x - (width - 420)) / 380) * (1.0 - (y - m) / 300);
                        if (t > 0.12) {
                            ctx.beginPath();
                            ctx.arc(x, y, Math.min(4.2, t * 5.2), 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }
        }

        // Верхняя полоса обложки: VOL // ISSUE + системные штампы
        RowLayout {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 64
            anchors.leftMargin: 76
            anchors.rightMargin: 76
            spacing: 16

            Rectangle {
                height: 36
                width: volTxt.implicitWidth + 24
                color: lock.accent
                Text {
                    id: volTxt
                    anchors.centerIn: parent
                    text: "ISSUE NO. " + String(lock.now.getDate()).padStart(2, "0") + "  //  DEVX EDITORIAL"
                    color: lock.onAccent
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(12)
                    font.bold: true
                    font.letterSpacing: 2.0
                }
            }

            Text {
                text: posterView.fmtWeekday(lock.now) + " · " + posterView.fmtMonth(lock.now) + " " + lock.now.getFullYear()
                color: lock.cText
                font.family: lock.fontMono
                font.pixelSize: lock.fs(13)
                font.bold: true
                font.letterSpacing: 2.6
            }

            Item { Layout.fillWidth: true }

            Text {
                text: lock.hostName.toUpperCase() + "  ·  " + (lock.layout || "EN") + (lock.capsLockOn ? "  ·  [CAPS]" : "") + (lock.hasBattery ? ("  ·  BAT " + lock.batteryPercent + "%") : "")
                color: lock.capsLockOn ? lock.cWarning : lock.cTextDim
                font.family: lock.fontMono
                font.pixelSize: lock.fs(12)
                font.bold: true
                font.letterSpacing: 1.5
            }
        }

        // =================================================================
        // ===  ВЕРХНЯЯ СЕКЦИЯ ПОСТЕРА: МОНУМЕНТАЛЬНЫЕ ЧАСЫ + ПАНЕЛЬ ТРЕКА ==
        // =================================================================
        RowLayout {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 126
            anchors.leftMargin: 76
            anchors.rightMargin: 76
            spacing: 48

            // Монументальные двухуровневые часы с манга-тенью
            Item {
                Layout.preferredWidth: 740
                Layout.preferredHeight: 330

                // Тень со сдвигом (Comic Hard Drop)
                Text {
                    x: 8 + lock.glitchSplitX * 0.5
                    y: 8
                    text: Qt.formatTime(lock.now, "HH:mm")
                    color: Qt.alpha(lock.accent, 0.34)
                    font.family: lock.fontUi
                    font.pixelSize: 238
                    font.weight: Font.Black
                    font.letterSpacing: -10
                }

                // Основные часы
                Text {
                    x: lock.glitchSplitX * 0.3
                    y: 0
                    text: Qt.formatTime(lock.now, "HH:mm")
                    color: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.cText
                    font.family: lock.fontUi
                    font.pixelSize: 238
                    font.weight: Font.Black
                    font.letterSpacing: -10
                }

                // Вертикальный штамп секунд справа от часов
                Rectangle {
                    x: 648
                    y: 44
                    width: 78
                    height: 184
                    color: lock.cSurface
                    border.width: 2
                    border.color: lock.cText

                    Column {
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "SEC"
                            color: lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 2
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatTime(lock.now, "ss")
                            color: lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: 38
                            font.bold: true
                        }
                        Rectangle {
                            width: 44
                            height: 3
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: lock.cText
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: lock.uptimeStr
                            color: lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }
                }
            }

            // Правая манга-карточка: Обложка + Диалоговое окно Lyrics
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 330

                // Твёрдая бумажная тень +6,+6
                Rectangle {
                    x: 6
                    y: 6
                    width: parent.width
                    height: parent.height
                    color: Qt.alpha(lock.cText, lock.isDark ? 0.25 : 0.85)
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(lock.cSurface, lock.isDark ? 0.88 : 0.96)
                    border.width: 2
                    border.color: lock.cText
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 26
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            // Квадратный манга-фрейм обложки
                            Rectangle {
                                width: 64
                                height: 64
                                color: lock.accent
                                border.width: 2
                                border.color: lock.cText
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
                                    color: lock.onAccent
                                    font.family: lock.fontMono
                                    font.pixelSize: 22
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: lock.mediaActive ? (lock.mediaPlaying ? "[ FRAME // LIVE AUDIO ]" : "[ FRAME // PAUSED ]") : "[ FRAME // STANDBY ]"
                                    color: lock.accent
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(10)
                                    font.bold: true
                                    font.letterSpacing: 1.8
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: lock.mediaActive ? (lock.mediaTitle || "Untitled Track") : "No active media session"
                                    color: lock.cText
                                    font.family: lock.fontUi
                                    font.pixelSize: lock.fs(19)
                                    font.weight: Font.Black
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: lock.mediaArtist || ("HOST // " + lock.hostName)
                                    color: lock.cTextDim
                                    font.family: lock.fontMono
                                    font.pixelSize: lock.fs(12)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 2
                            color: Qt.alpha(lock.cText, 0.16)
                        }

                        // 3-строчная манга-лирика
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: lock.lyricPrev || ""
                                color: Qt.alpha(lock.cTextDim, 0.56)
                                font.family: lock.fontUi
                                font.pixelSize: lock.fs(15)
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: lock.lyricCurr || (lock.mediaActive ? "♪  " + (lock.mediaTitle || "Playing...") : "« SILENCE IN THE FRAME »")
                                color: lock.cText
                                font.family: lock.fontUi
                                font.pixelSize: lock.fs(27)
                                font.weight: Font.Black
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: lock.lyricNext || ""
                                color: Qt.alpha(lock.cTextDim, 0.65)
                                font.family: lock.fontUi
                                font.pixelSize: lock.fs(15)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // =================================================================
        // ===  ЦЕНТРАЛЬНЫЙ ПОЗВОНОЧНИК: ЗЕРКАЛЬНЫЙ CAVA-ЭКВАЛАЙЗЕР       ===
        // =================================================================
        Rectangle {
            id: cavaBand
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 76
            anchors.rightMargin: 76
            y: 500
            height: 270
            color: Qt.alpha(lock.cSurface, lock.isDark ? 0.52 : 0.72)
            border.width: 2
            border.color: lock.cText
            clip: true

            Canvas {
                id: mirroredCava
                renderStrategy: Canvas.Cooperative
                anchors.fill: parent
                anchors.margins: 14
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var bars = posterView.lock.cavaBars;
                    var count = Math.min(48, bars ? bars.length : 48);
                    var midY = height / 2;
                    var step = width / count;
                    var barW = Math.max(6, step * 0.62);
                    var acc = (posterView.lock.flash || posterView.lock.auth.fail) ? posterView.lock.cDanger : posterView.lock.accent;
                    var ink = posterView.lock.cText;
                    var hasAudio = posterView.lock.cavaHasAudio;
                    var phase = posterView.lock.idlePhase;

                    // Центральная ось
                    ctx.fillStyle = Qt.rgba(ink.r, ink.g, ink.b, 0.25);
                    ctx.fillRect(0, midY - 1, width, 2);

                    for (var i = 0; i < count; i++) {
                        // Зеркальный индекс: мощный бас в центре, высокие по краям
                        var distFromCenter = Math.abs(i - (count - 1) / 2.0) / (count / 2.0);
                        var srcIdx = Math.min(count - 1, Math.floor(distFromCenter * (count * 0.82)));
                        var raw = hasAudio
                                  ? (bars[srcIdx] || 0)
                                  : (0.10 + 0.08 * Math.sin(phase * 1.6 + i * 0.35) + 0.04 * Math.cos(phase - i * 0.2));
                        var h = Math.max(4, Math.pow(raw, 1.05) * (midY - 10));
                        var x = i * step + (step - barW) / 2;

                        // Верхний столбец (акцентный при пике)
                        var isPeak = raw > 0.55;
                        ctx.fillStyle = isPeak
                            ? Qt.rgba(acc.r, acc.g, acc.b, 0.96)
                            : Qt.rgba(ink.r, ink.g, ink.b, 0.78);
                        ctx.fillRect(x, midY - h, barW, h - 2);

                        // Нижнее зеркальное отражение
                        ctx.fillStyle = isPeak
                            ? Qt.rgba(acc.r, acc.g, acc.b, 0.42)
                            : Qt.rgba(ink.r, ink.g, ink.b, 0.28);
                        ctx.fillRect(x, midY + 2, barW, h * 0.72);
                    }
                }
            }

            // Штамп-подпись внутри эквалайзера
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 12
                height: 22
                width: eqTag.implicitWidth + 14
                color: lock.cText
                Text {
                    id: eqTag
                    anchors.centerIn: parent
                    text: lock.cavaHasAudio ? "CAVA // 48-CH LIVE SPECTRUM" : "CAVA // IDLE WAVEFORM"
                    color: lock.cBg
                    font.family: lock.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.5
                }
            }
        }

        // =================================================================
        // ===  НИЖНЯЯ ПОЛОСА: МАНГА-ПОЛЕ ПАРОЛЯ + КНОПКИ ПИТАНИЯ         ===
        // =================================================================
        RowLayout {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottomMargin: 72
            anchors.leftMargin: 76
            anchors.rightMargin: 76
            spacing: 24

            // Поле пароля в стиле манга-штампа
            Item {
                Layout.preferredWidth: 680
                Layout.preferredHeight: 68
                transform: Translate { x: lock.glitchSplitX }

                Rectangle {
                    x: 5
                    y: 5
                    width: parent.width
                    height: parent.height
                    color: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.accent
                }

                Rectangle {
                    anchors.fill: parent
                    color: lock.cSurface
                    border.width: 2
                    border.color: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.cText

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        spacing: 14

                        Text {
                            text: "KEY //"
                            color: lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(13)
                            font.bold: true
                            font.letterSpacing: 1.6
                        }

                        Row {
                            spacing: 8
                            visible: lock.auth.buffer.length > 0
                            Repeater {
                                model: Math.min(lock.auth.buffer.length, 24)
                                delegate: Rectangle {
                                    required property int index
                                    readonly property bool isHead: index === Math.min(lock.auth.buffer.length, 24) - 1
                                    width: isHead ? 12 + 3 * lock.keyPulse : 10
                                    height: isHead ? 18 : 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: (lock.flash || lock.auth.fail) ? lock.cDanger : (isHead ? lock.accent : lock.cText)
                                }
                            }
                        }

                        Text {
                            visible: lock.auth.buffer.length === 0
                            text: lock.auth.leaving
                                  ? "ACCESS GRANTED"
                                  : lock.auth.busy
                                    ? "VERIFYING CREDENTIALS..."
                                    : lock.auth.fail
                                      ? ("ERROR: " + (lock.auth.errorMsg || "INVALID PASSCODE").toUpperCase())
                                      : "ENTER PASSCODE TO UNLOCK"
                            color: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.cTextDim
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(12)
                            font.bold: true
                            font.letterSpacing: 1.6
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            visible: lock.auth.buffer.length > 0
                            text: "[ENTER]"
                            color: lock.accent
                            font.family: lock.fontMono
                            font.pixelSize: lock.fs(11)
                            font.bold: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: lock.auth.buffer.length > 0 && !lock.auth.busy
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: lock.auth.submit()
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Правые тактильные кнопки питания (Manga Stamp Chips)
            Row {
                spacing: 12
                Repeater {
                    model: lock.powerActions
                    delegate: Rectangle {
                        required property int index
                        required property var modelData
                        readonly property bool sel: lock.pm === index
                        height: 54
                        width: epRow.implicitWidth + 30
                        color: sel ? modelData.color : lock.cSurface
                        border.width: 2
                        border.color: sel ? modelData.color : lock.cText

                        Row {
                            id: epRow
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                text: modelData.icon
                                color: sel ? "#ffffff" : modelData.color
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(13)
                            }
                            Text {
                                text: modelData.t
                                color: sel ? "#ffffff" : lock.cText
                                font.family: lock.fontMono
                                font.pixelSize: lock.fs(11)
                                font.bold: true
                                font.letterSpacing: 1.2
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

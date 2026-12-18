import QtQuick
import QtQuick.Layouts

// =========================================================================
// LOCK STYLE 8: BIOMETRIC CYBER VAULT (3 Concentric Rings + Blast Doors)
// =========================================================================
Item {
    id: vaultView
    required property var lock
    anchors.fill: parent

    readonly property bool animEnabled: !lock.perfMode && !lock.reduceMotion && lock.durMul > 0
    readonly property color vaultAccent: (lock.flash || lock.auth.fail) ? lock.cDanger : lock.accent
    readonly property int passLen: lock.auth.buffer.length

    // Механический угол среднего кольца-ригеля (+15° на каждый символ, -15° на Backspace, 0° на fail)
    property int prevPassLen: 0
    property real boltTargetDeg: 0.0
    property real boltDeg: 0.0
    property real busySpinDeg: 0.0

    function pad2(n) { return n < 10 ? "0" + n : "" + n; }

    // Плавный поворот ригелей с упругим отскоком (в perfMode/reduceMotion — без отскока)
    NumberAnimation {
        id: boltRotAnim
        target: vaultView
        property: "boltDeg"
        duration: Math.max(1, lock.dur(vaultView.animEnabled ? 240 : 60))
        easing.type: vaultView.animEnabled ? Easing.OutBack : Easing.OutQuad
        easing.overshoot: vaultView.animEnabled ? 1.55 : 0.0
    }

    // Противоположное вращение колец при проверке PAM (auth.busy)
    NumberAnimation on busySpinDeg {
        from: 0
        to: 360
        duration: 1800
        loops: Animation.Infinite
        running: lock.auth.busy && !lock.auth.leaving && vaultView.animEnabled
    }

    onPassLenChanged: {
        if (lock.auth.fail) {
            prevPassLen = passLen;
            return;
        }
        let diff = passLen - prevPassLen;
        prevPassLen = passLen;
        if (passLen === 0) {
            boltTargetDeg = 0;
        } else {
            boltTargetDeg += diff * 15;
        }
        boltRotAnim.stop();
        boltRotAnim.to = boltTargetDeg;
        boltRotAnim.start();
    }

    onBoltDegChanged: vaultCanvas.requestPaint()
    onBusySpinDegChanged: vaultCanvas.requestPaint()

    Connections {
        target: vaultView.lock.auth
        function onFailChanged() {
            if (vaultView.lock.auth.fail) {
                vaultView.prevPassLen = 0;
                vaultView.boltTargetDeg = 0;
                boltRotAnim.stop();
                boltRotAnim.to = 0;
                boltRotAnim.start();
                vaultCanvas.requestPaint();
            }
        }
    }

    Connections {
        target: vaultView.lock
        function onCavaFrame() { vaultCanvas.requestPaint(); }
        function onTunnelFrame() { if (vaultView.lock.auth.busy) vaultCanvas.requestPaint(); }
        function onFlashChanged() { vaultCanvas.requestPaint(); }
    }

    // =====================================================================
    // 1. МАССИВНЫЕ СТВОРКИ СЕЙФА (ПРИ AUTH.LEAVING РАЗЪЕЗЖАЮТСЯ ВЛЕВО/ВПРАВО)
    // =====================================================================
    Rectangle {
        id: leftBlastDoor
        width: parent.width * 0.5
        height: parent.height
        x: lock.auth.leaving ? -width : 0
        color: Qt.alpha(lock.cBg, lock.solid ? 1.0 : (lock.isDark ? 0.56 : 0.66))
        Behavior on x { NumberAnimation { duration: Math.max(1, lock.dur(440)); easing.type: Easing.InOutExpo } }

        // Вертикальный стык створки
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 2
            color: Qt.alpha(vaultView.vaultAccent, 0.24)
        }
    }

    Rectangle {
        id: rightBlastDoor
        width: parent.width * 0.5
        height: parent.height
        x: lock.auth.leaving ? parent.width : parent.width * 0.5
        color: Qt.alpha(lock.cBg, lock.solid ? 1.0 : (lock.isDark ? 0.56 : 0.66))
        Behavior on x { NumberAnimation { duration: Math.max(1, lock.dur(440)); easing.type: Easing.InOutExpo } }

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 2
            color: Qt.alpha(vaultView.vaultAccent, 0.24)
        }
    }

    // =====================================================================
    // 2. ЦЕНТРАЛЬНЫЙ МЕХАНИЗМ СЕЙФА (3 КОНЦЕНТРИЧЕСКИХ КОЛЬЦА)
    // =====================================================================
    Item {
        id: vaultCenter
        anchors.fill: parent
        opacity: lock.auth.leaving ? 0.0 : lock.uiAlpha
        scale: lock.auth.leaving ? 1.14 : (0.95 + 0.05 * lock.reveal)
        Behavior on opacity { NumberAnimation { duration: Math.max(1, lock.dur(300)); easing.type: lock.easeStd } }
        Behavior on scale { NumberAnimation { duration: Math.max(1, lock.dur(380)); easing.type: Easing.OutExpo } }

        Item {
            id: mechanismHub
            width: 720
            height: 720
            anchors.horizontalCenter: parent.horizontalCenter
            y: 112
            transform: Translate { x: vaultView.animEnabled ? (lock.glitchSplitX * 0.4) : 0 }

            Canvas {
                id: vaultCanvas
                renderStrategy: Canvas.Cooperative
                anchors.fill: parent
                property color accCol: vaultView.vaultAccent
                property color txtCol: lock.cText
                property color surfCol: lock.cSurface
                property bool darkMode: lock.isDark
                onAccColChanged: requestPaint()
                onTxtColChanged: requestPaint()
                onSurfColChanged: requestPaint()
                onDarkModeChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var cx = width * 0.5;
                    var cy = height * 0.5;
                    var acc = vaultView.vaultAccent;
                    var txt = vaultView.lock.cText;
                    var dim = vaultView.lock.cTextDim;
                    var surf = vaultView.lock.cSurface;
                    var bars = vaultView.lock.cavaBars;
                    var hasAudio = vaultView.lock.cavaHasAudio;
                    var isBusy = vaultView.lock.auth.busy;
                    var spin = vaultView.busySpinDeg * Math.PI / 180.0;
                    var boltRad = (vaultView.boltDeg * Math.PI / 180.0) + (isBusy ? spin : 0);
                    var innerRad = isBusy ? (-spin * 1.35) : (vaultView.boltDeg * -0.35 * Math.PI / 180.0);

                    // --- A. ВНЕШНЕЕ КОЛЬЦО: ГРАДУСНАЯ ШКАЛА + ТОНКИЙ СПЕКТР CAVA ---
                    var outerR = 304;
                    ctx.beginPath();
                    ctx.arc(cx, cy, outerR, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(dim.r, dim.g, dim.b, 0.34);
                    ctx.lineWidth = 1.5;
                    ctx.stroke();

                    // 72 градусные риски
                    for (var d = 0; d < 72; d++) {
                        var ang = (d / 72) * Math.PI * 2 - Math.PI * 0.5;
                        var isMajor = (d % 6 === 0);
                        var r0 = outerR - (isMajor ? 12 : 6);
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(ang) * r0, cy + Math.sin(ang) * r0);
                        ctx.lineTo(cx + Math.cos(ang) * outerR, cy + Math.sin(ang) * outerR);
                        ctx.strokeStyle = isMajor ? Qt.rgba(txt.r, txt.g, txt.b, 0.55) : Qt.rgba(dim.r, dim.g, dim.b, 0.28);
                        ctx.lineWidth = isMajor ? 2 : 1;
                        ctx.stroke();
                    }

                    // Тонкий внешний радиальный спектр Cava (48 лучей наружу)
                    var cavaN = 48;
                    for (var ci = 0; ci < cavaN; ci++) {
                        var ca = (ci / cavaN) * Math.PI * 2 - Math.PI * 0.5;
                        var cv = (vaultView.lock.mediaActive && hasAudio)
                                 ? (bars ? (bars[ci] || 0) : 0)
                                 : (vaultView.lock.mediaActive ? 0.08 : 0.03);
                        var cLen = 4 + cv * 46;
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(ca) * (outerR + 4), cy + Math.sin(ca) * (outerR + 4));
                        ctx.lineTo(cx + Math.cos(ca) * (outerR + 4 + cLen), cy + Math.sin(ca) * (outerR + 4 + cLen));
                        ctx.strokeStyle = cv > 0.35
                            ? Qt.rgba(acc.r, acc.g, acc.b, 0.90)
                            : Qt.rgba(txt.r, txt.g, txt.b, vaultView.lock.mediaActive ? 0.45 : 0.22);
                        ctx.lineWidth = cv > 0.35 ? 2.4 : 1.5;
                        ctx.stroke();
                    }

                    // Ориентиры-маркеры на 12, 3, 6 и 9 часах (физически ощутимое вращение)
                    var cardinals = [0, Math.PI * 0.5, Math.PI, Math.PI * 1.5];
                    for (var k = 0; k < 4; k++) {
                        var ka = cardinals[k] - Math.PI * 0.5;
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(ka) * (outerR - 22), cy + Math.sin(ka) * (outerR - 22));
                        ctx.lineTo(cx + Math.cos(ka) * (outerR + 8), cy + Math.sin(ka) * (outerR + 8));
                        ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.95);
                        ctx.lineWidth = 3.5;
                        ctx.stroke();
                    }

                    // --- B. СРЕДНЕЕ КОЛЬЦО: МАССИВНЫЕ СЕГМЕНТЫ-РИГЕЛИ (+15° НА КЛАВИШУ) ---
                    var boltR = 238;
                    ctx.save();
                    ctx.translate(cx, cy);
                    ctx.rotate(boltRad);

                    var boltCount = 8;
                    var segArc = (Math.PI * 2) / boltCount;
                    for (var b = 0; b < boltCount; b++) {
                        var a0 = b * segArc + 0.08;
                        var a1 = (b + 1) * segArc - 0.08;
                        var isLitBolt = vaultView.lock.auth.fail || (vaultView.passLen > 0 && (b < (vaultView.passLen % boltCount || boltCount)));
                        ctx.beginPath();
                        ctx.arc(0, 0, boltR, a0, a1);
                        ctx.strokeStyle = isLitBolt
                            ? Qt.rgba(acc.r, acc.g, acc.b, vaultView.lock.isDark ? 0.88 : 0.82)
                            : Qt.rgba(txt.r, txt.g, txt.b, vaultView.lock.isDark ? 0.22 : 0.26);
                        ctx.lineWidth = 22;
                        ctx.stroke();

                        // Внутренний паз ригеля
                        ctx.beginPath();
                        ctx.arc(0, 0, boltR - 18, a0 + 0.06, a1 - 0.06);
                        ctx.strokeStyle = Qt.rgba(dim.r, dim.g, dim.b, 0.42);
                        ctx.lineWidth = 2;
                        ctx.stroke();
                    }
                    ctx.restore();

                    // --- C. ВНУТРЕННЕЕ КОЛЬЦО ШИФРА И МАТОВОЕ ЯДРО ЧАСОВ ---
                    var innerR = 178;
                    ctx.beginPath();
                    ctx.arc(cx, cy, innerR, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.rgba(surf.r, surf.g, surf.b, darkMode ? 0.88 : 0.94);
                    ctx.fill();
                    ctx.lineWidth = 2;
                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.55);
                    ctx.stroke();

                    // Вращающееся внутреннее кольцо сверки шифра (при auth.busy крутится навстречу)
                    ctx.save();
                    ctx.translate(cx, cy);
                    ctx.rotate(innerRad);
                    ctx.setLineDash([18, 12]);
                    ctx.beginPath();
                    ctx.arc(0, 0, innerR + 10, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, isBusy ? 0.95 : 0.35);
                    ctx.lineWidth = isBusy ? 3 : 1.5;
                    ctx.stroke();
                    ctx.setLineDash([]);
                    ctx.restore();
                }
            }

            // Eye-Line LED сверху обода (12 часов): CAPS LOCK
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                height: 26
                width: topLedRow.implicitWidth + 20
                radius: 13
                color: lock.capsLockOn ? Qt.alpha(lock.cWarning, 0.24) : Qt.alpha(lock.cSurface, 0.88)
                border.width: 1.5
                border.color: lock.capsLockOn ? lock.cWarning : Qt.alpha(lock.cTextDim, 0.35)

                Row {
                    id: topLedRow
                    anchors.centerIn: parent
                    spacing: 7
                    Rectangle {
                        width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter
                        color: lock.capsLockOn ? lock.cWarning : (lock.auth.fail ? lock.cDanger : lock.cSuccess)
                    }
                    Text {
                        text: lock.capsLockOn ? "CAPS LOCK ON" : "VAULT SEALED"
                        color: lock.capsLockOn ? lock.cWarning : lock.cTextDim
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                        font.letterSpacing: 1.5
                    }
                }
            }

            // Eye-Line LED снизу обода (6 часов): РАСКЛАДКА + УГОЛ РИГЕЛЯ
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                height: 26
                width: botLedRow.implicitWidth + 22
                radius: 13
                color: Qt.alpha(lock.cSurface, 0.88)
                border.width: 1.5
                border.color: Qt.alpha(vaultView.vaultAccent, 0.55)

                Row {
                    id: botLedRow
                    anchors.centerIn: parent
                    spacing: 10
                    Text {
                        text: "KEY // " + lock.layout
                        color: lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                    }
                    Text {
                        text: "•"
                        color: lock.cTextDim
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                    }
                    Text {
                        text: (Math.round(vaultView.boltDeg) % 360) + "°"
                        color: vaultView.vaultAccent
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(11)
                        font.bold: true
                    }
                }
            }

            // ВНУТРЕННЕЕ ЯДРО: ЧИСТЫЕ ЧАСЫ + ИНДИКАТОР КОДОВОГО ЗАМКА
            Column {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(lock.now, "ddd dd MMM").toUpperCase()
                    color: lock.cTextDim
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(13)
                    font.letterSpacing: 3
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: vaultView.pad2(lock.now.getHours()) + ":" + vaultView.pad2(lock.now.getMinutes())
                    color: lock.cText
                    font.family: lock.fontMono
                    font.pixelSize: 82
                    font.bold: true
                }

                // Светодиодная полоса набранных пинов
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    height: 16
                    Repeater {
                        model: Math.max(6, Math.min(12, vaultView.passLen))
                        delegate: Rectangle {
                            required property int index
                            readonly property bool filled: index < vaultView.passLen
                            width: filled ? 12 : 8
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: lock.auth.fail
                                   ? lock.cDanger
                                   : (filled ? vaultView.vaultAccent : Qt.alpha(lock.cTextDim, 0.28))
                            Behavior on width { enabled: vaultView.animEnabled; NumberAnimation { duration: Math.max(1, lock.dur(120)) } }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: lock.auth.fail
                          ? "LOCKDOWN // DENIED"
                          : (lock.auth.busy
                             ? "VERIFYING CIPHER..."
                             : (vaultView.passLen > 0
                                ? ("CODE [" + vaultView.pad2(vaultView.passLen) + "] · ENTER")
                                : "DIAL PASSCODE"))
                    color: lock.auth.fail ? lock.cDanger : (lock.auth.busy ? lock.cWarning : vaultView.vaultAccent)
                    font.family: lock.fontMono
                    font.pixelSize: lock.fs(12)
                    font.bold: true
                    font.letterSpacing: 2
                }
            }
        }

        // =================================================================
        // 3. СТРОКА ЛИРИКИ ИЛИ СИСТЕМНОЙ ТЕЛЕМЕТРИИ ПОД СЕЙФОМ (БЕЗ МУСОРА)
        // =================================================================
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 862
            spacing: 4
            width: 1080

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: lock.mediaActive
                      ? (lock.lyricCurr !== "" ? lock.lyricCurr : (lock.mediaTitle || "AUDIO ACTIVE"))
                      : (lock.hostName.toUpperCase() + "  ·  UP " + lock.uptimeStr + (lock.hasBattery ? ("  ·  BAT " + lock.batteryPercent + "%") : "  ·  AC"))
                color: lock.mediaActive ? lock.cText : lock.cTextDim
                font.family: lock.mediaActive ? lock.fontUi : lock.fontMono
                font.pixelSize: lock.fs(lock.mediaActive ? 20 : 13)
                font.bold: lock.mediaActive
                elide: Text.ElideRight
            }

            Text {
                visible: lock.mediaActive && (lock.mediaArtist !== "" || lock.mediaTitle !== "")
                anchors.horizontalCenter: parent.horizontalCenter
                text: (lock.mediaPlaying ? "▶ " : "❚❚ ") + (lock.mediaArtist !== "" ? (lock.mediaArtist + " — ") : "") + lock.mediaTitle
                color: lock.cTextDim
                font.family: lock.fontMono
                font.pixelSize: lock.fs(12)
                elide: Text.ElideRight
            }
        }

        // =================================================================
        // 4. КОМПАКТНОЕ МЕХАНИЧЕСКОЕ МЕНЮ ПИТАНИЯ ВНИЗУ
        // =================================================================
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 44
            spacing: 18

            Repeater {
                model: lock.powerActions
                delegate: Rectangle {
                    id: vPwr
                    required property var modelData
                    required property int index
                    readonly property bool isSel: lock.pm === index || vPwrMa.containsMouse
                    height: 36
                    width: vPwrTxt.implicitWidth + 32
                    radius: 18
                    color: isSel ? vaultView.vaultAccent : Qt.alpha(lock.cSurface, 0.72)
                    border.width: 1
                    border.color: isSel ? vaultView.vaultAccent : Qt.alpha(lock.cTextDim, 0.32)
                    Behavior on color { ColorAnimation { duration: Math.max(1, lock.dur(120)) } }

                    Text {
                        id: vPwrTxt
                        anchors.centerIn: parent
                        text: vPwr.modelData.t
                        color: vPwr.isSel ? lock.onAccent : lock.cText
                        font.family: lock.fontMono
                        font.pixelSize: lock.fs(12)
                        font.bold: vPwr.isSel
                        font.letterSpacing: 1.5
                    }

                    MouseArea {
                        id: vPwrMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: lock.powerActionRequested(vPwr.modelData.act)
                    }
                }
            }
        }
    }
}

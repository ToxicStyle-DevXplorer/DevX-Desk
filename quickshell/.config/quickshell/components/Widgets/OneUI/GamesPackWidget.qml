pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root
    property string variant: "ttt_ai"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    readonly property bool is1x1: variant === "dice_1x1"
    implicitWidth: is1x1 ? 86 : 180
    implicitHeight: is1x1 ? 86 : 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f7f8fa")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color accent: styleMode === "auto" ? sysAcc : "#3b82f6"
    readonly property color onAcc: isBright(accent) ? "#111318" : "#ffffff"

    property var board: previewMode ? ["", "X", "", "", "O", "", "", "", ""] : ["", "", "", "", "", "", "", "", ""]
    property string turn: "X"
    property string tttStatus: previewMode ? "TAP TO PLAY" : ("TURN: " + turn)

    function checkWin(b) {
        var lines = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
        for (var i = 0; i < lines.length; i++) {
            var a = lines[i][0], c = lines[i][1], d = lines[i][2]
            if (b[a] !== "" && b[a] === b[c] && b[a] === b[d]) return b[a]
        }
        return b.indexOf("") === -1 ? "DRAW" : ""
    }

    function resetBoard(nextTurn) {
        board = ["", "", "", "", "", "", "", "", ""]
        turn = nextTurn || "X"
        tttStatus = "TURN: " + turn
    }

    function tapCell(idx) {
        if (previewMode) return
        if (tttStatus.indexOf("WIN") !== -1 || tttStatus === "DRAW") {
            resetBoard("X")
            return
        }
        if (board[idx] !== "") return
        var b = board.slice()
        b[idx] = turn
        var w = checkWin(b)
        if (w !== "") {
            board = b
            tttStatus = (w === "DRAW") ? "DRAW" : (w + " WINS!")
            return
        }
        if (variant === "ttt_ai") {
            var aiMark = (turn === "X") ? "O" : "X"
            var empty = []
            for (var i = 0; i < 9; i++) if (b[i] === "") empty.push(i)
            if (empty.length > 0) {
                var pick = empty[Math.floor(Math.random() * empty.length)]
                b[pick] = aiMark
                var w2 = checkWin(b)
                board = b
                tttStatus = w2 !== "" ? (w2 === "DRAW" ? "DRAW" : w2 + " WINS!") : ("TURN: " + turn)
                return
            }
        } else {
            turn = (turn === "X") ? "O" : "X"
            tttStatus = "TURN: " + turn
        }
        board = b
    }

    property real bottleAngle: 0
    property string tdLabel: "Truth"
    property int diceVal: 5

    Loader {
        anchors.fill: parent
        sourceComponent: {
            switch (root.variant) {
            case "ttt_ai":
            case "ttt_2p": return compTtt
            case "dino": return compDino
            case "truth_dare": return compTruthDare
            case "dice_2x2":
            case "dice_1x1": return compDice
            default: return compTtt
            }
        }
    }

    // 1. TIC TAC TOE (AI & 2P)
    Component {
        id: compTtt
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 8
                GridLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; columns: 3; rowSpacing: 4; columnSpacing: 4
                    Repeater {
                        model: 9
                        delegate: Rectangle {
                            required property int index
                            readonly property string val: root.board[index]
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 7
                            color: val === "X" ? root.accent : (val === "O" ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45) : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.22))
                            Text {
                                anchors.centerIn: parent; textFormat: Text.PlainText; text: parent.val; color: "#ffffff"; font.pixelSize: 18; font.weight: Font.Black
                            }
                            MouseArea { anchors.fill: parent; onClicked: root.tapCell(parent.index) }
                        }
                    }
                }
                Item {
                    Layout.fillWidth: true; Layout.preferredHeight: 16
                    Text {
                        anchors.centerIn: parent; textFormat: Text.PlainText
                        text: root.tttStatus; color: root.fgPrimary; font.pixelSize: 10; font.weight: Font.Black
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.previewMode) return
                            var isEmpty = root.board.join("") === ""
                            if (isEmpty) root.resetBoard(root.turn === "X" ? "O" : "X")
                            else root.resetBoard("X")
                        }
                    }
                }
            }
        }
    }

    // 2. DINO GAME — FrameAnimation at native 60-144 FPS
    Component {
        id: compDino
        Rectangle {
            id: dinoRoot
            radius: 26; color: root.styleMode === "auto" ? Qt.darker(root.accent, 2.0) : "#64748b"
            property bool playing: false
            property real dinoY: 0
            property real dinoVel: 0
            property real cactusX: 170
            property int score: 0

            FrameAnimation {
                running: dinoRoot.playing && !root.previewMode
                onTriggered: {
                    var dt = Math.min(0.05, frameTime) * 35.7
                    dinoRoot.dinoY += dinoRoot.dinoVel * dt
                    dinoRoot.dinoVel -= 1.15 * dt
                    if (dinoRoot.dinoY <= 0) { dinoRoot.dinoY = 0; dinoRoot.dinoVel = 0 }
                    dinoRoot.cactusX -= 4.2 * dt
                    if (dinoRoot.cactusX < -16) { dinoRoot.cactusX = 185; dinoRoot.score += 1 }
                    if (dinoRoot.cactusX > 22 && dinoRoot.cactusX < 46 && dinoRoot.dinoY < 20) {
                        dinoRoot.playing = false
                    }
                    dinoCanvas.requestPaint()
                }
            }

            Canvas {
                id: dinoCanvas
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    ctx.strokeStyle = "#cbd5e1"; ctx.lineWidth = 2
                    ctx.beginPath(); ctx.moveTo(12, 134); ctx.lineTo(width - 12, 134); ctx.stroke()
                    ctx.fillStyle = "#ffffff"; ctx.font = "bold 11px sans-serif"; ctx.textAlign = "right"
                    ctx.fillText(dinoRoot.playing ? ("" + dinoRoot.score) : (dinoRoot.score > 0 ? "SCORE " + dinoRoot.score : "TAP"), width - 16, 26)
                    var dy = 104 - dinoRoot.dinoY
                    ctx.fillStyle = "#ffffff"
                    ctx.fillRect(28, dy, 16, 24)
                    ctx.fillRect(34, dy - 8, 16, 12)
                    ctx.fillStyle = "#64748b"
                    ctx.fillRect(42, dy - 5, 3, 3)
                    ctx.fillStyle = "#334155"
                    ctx.fillRect(dinoRoot.cactusX, 108, 8, 26)
                    ctx.fillRect(dinoRoot.cactusX - 5, 114, 5, 10)
                    ctx.fillRect(dinoRoot.cactusX + 8, 112, 5, 10)
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (root.previewMode) return
                    if (!dinoRoot.playing) {
                        dinoRoot.score = 0; dinoRoot.cactusX = 175; dinoRoot.dinoY = 0; dinoRoot.dinoVel = 12; dinoRoot.playing = true
                    } else if (dinoRoot.dinoY <= 1) {
                        dinoRoot.dinoVel = 12
                    }
                }
            }
        }
    }

    // 3. TRUTH & DARE
    Component {
        id: compTruthDare
        Rectangle {
            radius: width / 2; color: root.styleMode === "auto" ? root.accent : "#2563eb"
            Text {
                anchors.top: parent.top; anchors.topMargin: 16; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText
                text: root.tdLabel; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.Black
            }
            Rectangle {
                anchors.centerIn: parent; width: 96; height: 96; radius: 48; color: "transparent"
                border.color: Qt.rgba(1, 1, 1, 0.22); border.width: 2
            }
            Item {
                anchors.centerIn: parent; width: 28; height: 76
                rotation: root.bottleAngle
                Behavior on rotation { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top; width: 10; height: 22; radius: 4; color: Qt.rgba(1, 1, 1, 0.85) }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 18; width: 24; height: 52; radius: 10; color: Qt.rgba(1, 1, 1, 0.85) }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (root.previewMode) return
                    root.bottleAngle += 720 + Math.floor(Math.random() * 360)
                    root.tdLabel = (Math.floor(root.bottleAngle / 180) % 2 === 0) ? "Truth" : "Dare"
                }
            }
        }
    }

    // 4. DICE 2x2 & 1x1
    Component {
        id: compDice
        Rectangle {
            radius: root.is1x1 ? 22 : 30
            color: root.styleMode === "auto" ? (root.variant === "dice_2x2" ? Qt.darker(root.accent, 1.15) : root.accent) : (root.variant === "dice_2x2" ? "#f43f5e" : "#3b82f6")
            Rectangle {
                anchors.centerIn: parent
                width: root.is1x1 ? 58 : 96; height: width; radius: root.is1x1 ? 14 : 22
                color: root.variant === "dice_2x2" ? "#ffffff" : "transparent"
                Canvas {
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    property int v: root.diceVal
                    onVChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                        ctx.fillStyle = root.variant === "dice_2x2" ? "#111318" : "#ffffff"
                        var r = width * 0.10
                        var pts = {
                            1: [[0.5, 0.5]],
                            2: [[0.28, 0.28], [0.72, 0.72]],
                            3: [[0.28, 0.28], [0.5, 0.5], [0.72, 0.72]],
                            4: [[0.28, 0.28], [0.72, 0.28], [0.28, 0.72], [0.72, 0.72]],
                            5: [[0.28, 0.28], [0.72, 0.28], [0.5, 0.5], [0.28, 0.72], [0.72, 0.72]],
                            6: [[0.28, 0.25], [0.72, 0.25], [0.28, 0.5], [0.72, 0.5], [0.28, 0.75], [0.72, 0.75]]
                        }[v] || [[0.5, 0.5]]
                        for (var i = 0; i < pts.length; i++) {
                            ctx.beginPath(); ctx.arc(pts[i][0] * width, pts[i][1] * height, r, 0, Math.PI * 2); ctx.fill()
                        }
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: if (!root.previewMode) root.diceVal = 1 + Math.floor(Math.random() * 6)
            }
        }
    }
}

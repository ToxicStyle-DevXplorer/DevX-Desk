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

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.55 }
    readonly property color sysCard: Qt.rgba(Theme.bgElevated.r, Theme.bgElevated.g, Theme.bgElevated.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 1.0)
    readonly property color sysAcc: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f7f8fa")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color accent: styleMode === "auto" ? sysAcc : "#3b82f6"
    readonly property color onAcc: isBright(accent) ? "#111318" : "#ffffff"

    // Tic Tac Toe state
    property var board: previewMode ? ["", "X", "", "", "O", "", "", "", ""] : ["", "", "", "", "", "", "", "", ""]
    property string turn: "X"
    property string tttStatus: previewMode ? "TAP TO PLAY" : ("TURN: " + turn)

    function checkWin(b) {
        var lines = [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]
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

    // Truth & Dare state
    property real bottleAngle: 0
    property string tdLabel: "Truth"

    // Dice state
    property int diceVal: 5

    // Dino state
    property bool dinoPlaying: false
    property real dinoY: 0
    property real dinoVel: 0
    property real cactusX: 170
    property int dinoScore: 0

    Timer {
        interval: 28
        running: root.variant === "dino" && root.dinoPlaying
        repeat: true
        onTriggered: {
            root.dinoY += root.dinoVel
            root.dinoVel -= 1.15
            if (root.dinoY <= 0) { root.dinoY = 0; root.dinoVel = 0 }
            root.cactusX -= 4.2
            if (root.cactusX < -16) { root.cactusX = 185; root.dinoScore += 1 }
            if (root.cactusX > 22 && root.cactusX < 46 && root.dinoY < 20) {
                root.dinoPlaying = false
            }
            dinoCanvas.requestPaint()
        }
    }

    // 1. TIC TAC TOE (AI & 2P)
    Rectangle {
        visible: root.variant === "ttt_ai" || root.variant === "ttt_2p"
        anchors.fill: parent; radius: 26; color: root.bgCard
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
                            anchors.centerIn: parent; text: val; color: "#ffffff"; font.pixelSize: 18; font.weight: Font.Black
                        }
                        MouseArea { anchors.fill: parent; onClicked: root.tapCell(index) }
                    }
                }
            }
            Item {
                Layout.fillWidth: true; Layout.preferredHeight: 16
                Text {
                    anchors.centerIn: parent
                    text: root.tttStatus; color: root.fgPrimary; font.pixelSize: 10; font.weight: Font.Black
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        var isEmpty = root.board.join("") === ""
                        if (isEmpty) {
                            root.resetBoard(root.turn === "X" ? "O" : "X")
                        } else {
                            root.resetBoard("X")
                        }
                    }
                }
            }
        }
    }

    // 2. DINO GAME
    Rectangle {
        visible: root.variant === "dino"
        anchors.fill: parent; radius: 26; color: root.styleMode === "auto" ? Qt.darker(root.accent, 2.0) : "#64748b"
        Canvas {
            id: dinoCanvas
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                ctx.strokeStyle = "#cbd5e1"; ctx.lineWidth = 2
                ctx.beginPath(); ctx.moveTo(12, 134); ctx.lineTo(width - 12, 134); ctx.stroke()
                ctx.fillStyle = "#ffffff"; ctx.font = "bold 11px sans-serif"; ctx.textAlign = "right"
                ctx.fillText(root.dinoPlaying ? ("" + root.dinoScore) : (root.dinoScore > 0 ? "SCORE " + root.dinoScore : "TAP"), width - 16, 26)
                var dy = 104 - root.dinoY
                ctx.fillStyle = "#ffffff"
                ctx.fillRect(28, dy, 16, 24)
                ctx.fillRect(34, dy - 8, 16, 12)
                ctx.fillStyle = "#64748b"
                ctx.fillRect(42, dy - 5, 3, 3)
                ctx.fillStyle = "#334155"
                ctx.fillRect(root.cactusX, 108, 8, 26)
                ctx.fillRect(root.cactusX - 5, 114, 5, 10)
                ctx.fillRect(root.cactusX + 8, 112, 5, 10)
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (!root.dinoPlaying) {
                    root.dinoScore = 0; root.cactusX = 175; root.dinoY = 0; root.dinoVel = 12; root.dinoPlaying = true
                } else if (root.dinoY <= 1) {
                    root.dinoVel = 12
                }
            }
        }
    }

    // 3. TRUTH & DARE
    Rectangle {
        visible: root.variant === "truth_dare"
        anchors.fill: parent; radius: width / 2; color: root.styleMode === "auto" ? root.accent : "#2563eb"
        Text {
            anchors.top: parent.top; anchors.topMargin: 16; anchors.horizontalCenter: parent.horizontalCenter
            text: root.tdLabel; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.Black
        }
        Rectangle {
            anchors.centerIn: parent; width: 96; height: 96; radius: 48; color: "transparent"
            border.color: Qt.rgba(1,1,1,0.22); border.width: 2
        }
        Item {
            id: bottleItem
            anchors.centerIn: parent; width: 28; height: 76
            rotation: root.bottleAngle
            Behavior on rotation { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top; width: 10; height: 22; radius: 4; color: Qt.rgba(1,1,1,0.85) }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 18; width: 24; height: 52; radius: 10; color: Qt.rgba(1,1,1,0.85) }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.bottleAngle += 720 + Math.floor(Math.random() * 360)
                root.tdLabel = (Math.floor(root.bottleAngle / 180) % 2 === 0) ? "Truth" : "Dare"
            }
        }
    }

    // 4. DICE 2x2 & 1x1
    Rectangle {
        visible: root.variant === "dice_2x2" || root.variant === "dice_1x1"
        anchors.fill: parent; radius: root.is1x1 ? 22 : 30
        color: root.styleMode === "auto" ? (root.variant === "dice_2x2" ? Qt.darker(root.accent, 1.15) : root.accent) : (root.variant === "dice_2x2" ? "#f43f5e" : "#3b82f6")
        Rectangle {
            anchors.centerIn: parent
            width: root.is1x1 ? 58 : 96; height: width; radius: root.is1x1 ? 14 : 22
            color: root.variant === "dice_2x2" ? "#ffffff" : "transparent"
            Canvas {
                anchors.fill: parent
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
                    }[root.diceVal] || [[0.5, 0.5]]
                    for (var i = 0; i < pts.length; i++) {
                        ctx.beginPath(); ctx.arc(pts[i][0] * width, pts[i][1] * height, r, 0, Math.PI * 2); ctx.fill()
                    }
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.diceVal = 1 + Math.floor(Math.random() * 6)
        }
    }
}

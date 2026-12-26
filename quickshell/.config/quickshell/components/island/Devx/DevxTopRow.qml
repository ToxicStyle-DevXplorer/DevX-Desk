pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../../theme"

RowLayout {
    id: devxTop
    required property var devxRoot
    readonly property var sty: devxRoot.sty
    Layout.fillWidth: true
    spacing: devxRoot.gridGap

    readonly property var gitNodes: [
        { nx: 6.2, ny: 4.2 },
        { nx: 6.2, ny: 13.8 },
        { nx: 12.2, ny: 5.7 }
    ]

    // Фирменное орбитальное лого DEVX (44x44)
    Item {
        id: devxLogoEmblem
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: logoMouse.pressed ? 0.90 : (logoHover.hovered ? 1.05 : 1.0)
        Behavior on scale { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: devxTop.devxRoot.animFast; easing.type: Easing.OutBack } }

        readonly property real arcRatio: Math.max(0.08, Math.min(1.0, devxTop.devxRoot.todayCommits / 8.0))

        // Мягкий внешний контур состояния
        Rectangle {
            anchors.centerIn: parent
            width: 44
            height: 44
            radius: 22
            color: Qt.alpha(devxTop.devxRoot.logoAccent, (devxTop.devxRoot.hasCritAlert || devxTop.devxRoot.hasWarnState) ? 0.14 : 0.04)
            border.width: 1
            border.color: devxTop.devxRoot.logoAccent
            opacity: (devxTop.devxRoot.hasCritAlert || devxTop.devxRoot.hasWarnState) ? 0.65 : 0.24
            scale: (devxTop.devxRoot.hasCritAlert || devxTop.devxRoot.hasWarnState) ? 1.04 : 0.95
            Behavior on scale { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
            Behavior on opacity { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: 220 } }
            Behavior on border.color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animSmooth } }
        }

        // Внешняя орбита с 6 маркерами
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: devxTop.devxRoot.isTabVisible && devxTop.sty.allowAnims
                from: 0; to: 360
                duration: devxTop.devxRoot.isPushing ? 2400 : (devxTop.devxRoot.hasWarnState || devxTop.devxRoot.hasCritAlert ? 8500 : 18000)
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: 2.6
                        height: 1.5
                        radius: 0.75
                        scale: (logoHover.hovered || devxTop.devxRoot.hasWarnState || devxTop.devxRoot.hasCritAlert) ? 1.2 : 0.8
                        color: (logoHover.hovered || devxTop.devxRoot.hasWarnState || devxTop.devxRoot.hasCritAlert) ? devxTop.devxRoot.logoAccent : devxTop.sty.matrixOff
                        Behavior on scale { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: devxTop.devxRoot.isTabVisible && devxTop.sty.allowAnims
                from: 360; to: 0
                duration: devxTop.devxRoot.isPushing ? 1900 : (devxTop.devxRoot.hasWarnState || devxTop.devxRoot.hasCritAlert ? 6200 : 13000)
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: devxTop.sty.textDim
                        opacity: 0.65
                    }
                }
            }
        }

        // Векторная дуга дневной активности коммитов
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: devxTop.sty.matrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: devxTop.devxRoot.logoAccent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: Math.max(16, (Number(devxLogoEmblem.arcRatio) || 0.08) * 360)
                }
            }
        }

        // Центральная капсула с аппаратной векторной эмблемой Git Branch Graph
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: devxTop.sty.card
            border.width: 1
            border.color: (logoHover.hovered || devxTop.devxRoot.hasWarnState || devxTop.devxRoot.hasCritAlert) ? devxTop.devxRoot.logoAccent : devxTop.sty.border
            Behavior on border.color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animSmooth } }

            Item {
                anchors.centerIn: parent
                width: 18
                height: 18
                rotation: devxTop.devxRoot.logoSpinAngle

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true

                    ShapePath {
                        strokeWidth: 1.4
                        strokeColor: devxTop.devxRoot.logoAccent
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        startX: 6.2; startY: 4.2
                        PathLine { x: 6.2; y: 13.8 }
                    }

                    ShapePath {
                        strokeWidth: 1.25
                        strokeColor: Qt.alpha(devxTop.devxRoot.logoAccent, 0.72)
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        startX: 6.2; startY: 12.3
                        PathCubic {
                            control1X: 6.2; control1Y: 10.4
                            control2X: 12.2; control2Y: 11.0
                            x: 12.2; y: 5.7
                        }
                    }
                }

                Repeater {
                    model: devxTop.gitNodes
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        x: modelData.nx - 2.1
                        y: modelData.ny - 2.1
                        width: 4.2
                        height: 4.2
                        radius: 2.1
                        color: devxTop.sty.card

                        Rectangle {
                            anchors.centerIn: parent
                            width: 2.7
                            height: 2.7
                            radius: 1.35
                            color: (parent.index === 2 && devxTop.devxRoot.dirtyFilesCount > 0) ? devxTop.sty.text : devxTop.devxRoot.logoAccent
                        }
                    }
                }
            }
        }

        HoverHandler { id: logoHover; enabled: devxTop.devxRoot.isTabVisible }
        WheelHandler {
            enabled: devxTop.devxRoot.isTabVisible
            onWheel: (event) => devxTop.devxRoot.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
        }
        MouseArea {
            id: logoMouse
            anchors.fill: parent
            hoverEnabled: false
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    devxTop.devxRoot.cycleRepo(1);
                } else {
                    devxTop.devxRoot.logoSpinAngle += 360;
                    devxTop.devxRoot.triggerLocalPoll(true);
                    devxTop.devxRoot.triggerCiPoll();
                }
            }
        }
    }

    // Селектор репозитория и ветки
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 42
        radius: devxTop.sty.rad(8)
        color: repoHover.hovered ? Qt.alpha(devxTop.sty.accent, 0.08) : devxTop.sty.card
        border.width: 1
        border.color: devxTop.devxRoot.dirtyFilesCount > 0 ? devxTop.sty.warningSolid : (repoHover.hovered ? devxTop.sty.accent : devxTop.sty.border)
        scale: repoMa.pressed ? 0.97 : 1.0
        clip: true

        Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
        Behavior on border.color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
        Behavior on scale { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: devxTop.devxRoot.animFast; easing.type: Easing.OutQuint } }

        Item {
            id: repoInfoWrap
            anchors.fill: parent
            property real slideX: 0
            property real textAlpha: 1.0
            opacity: textAlpha
            transform: Translate { x: repoInfoWrap.slideX }

            Connections {
                target: devxTop.devxRoot
                function onActiveRepoIdxChanged(): void {
                    if (devxTop.sty.allowAnims) repoSwitchAnim.restart();
                    else { repoInfoWrap.slideX = 0; repoInfoWrap.textAlpha = 1.0; }
                }
            }

            ParallelAnimation {
                id: repoSwitchAnim
                NumberAnimation { target: repoInfoWrap; property: "slideX"; from: devxTop.devxRoot._repoSlideDir * 10; to: 0; duration: 220; easing.type: Easing.OutQuint }
                NumberAnimation { target: repoInfoWrap; property: "textAlpha"; from: 0.2; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            }

            RowLayout {
                id: repoInfoRow
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 8
                spacing: devxTop.devxRoot.gridGap

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    spacing: 5
                    Text {
                        text: "󰉋 " + devxTop.devxRoot.currentRepoName
                        textFormat: Text.PlainText
                        font.family: devxTop.sty.fontMono; font.pixelSize: 9; font.bold: true
                        color: devxTop.sty.accent
                    }
                    Text {
                        text: "󰘬 " + devxTop.devxRoot.gitBranch
                        textFormat: Text.PlainText
                        font.family: devxTop.sty.fontMono; font.pixelSize: 8; font.bold: true
                        color: devxTop.sty.text
                    }
                    Text {
                        visible: devxTop.devxRoot.dirtyFilesCount > 0 || devxTop.devxRoot.aheadCount > 0 || devxTop.devxRoot.behindCount > 0
                        text: (devxTop.devxRoot.dirtyFilesCount > 0 ? ("*" + devxTop.devxRoot.dirtyFilesCount) : "")
                              + (devxTop.devxRoot.aheadCount > 0 ? (" ↑" + devxTop.devxRoot.aheadCount) : "")
                              + (devxTop.devxRoot.behindCount > 0 ? (" ↓" + devxTop.devxRoot.behindCount) : "")
                        textFormat: Text.PlainText
                        font.family: devxTop.sty.fontMono; font.pixelSize: 8; font.bold: true
                        color: devxTop.sty.warning
                    }
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: devxTop.devxRoot.lastGitError !== "" ? ("ERR: " + devxTop.devxRoot.lastGitError) : devxTop.devxRoot.lastCommitMsg
                    textFormat: Text.PlainText
                    font.family: devxTop.sty.fontMono; font.pixelSize: 7
                    color: devxTop.devxRoot.lastGitError !== "" ? devxTop.sty.danger : devxTop.sty.textDim
                    Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
                }
            }

            Rectangle {
                id: ciBadge
                visible: opacity > 0.01
                opacity: devxTop.devxRoot.ciStatus !== "none" ? 1.0 : 0.0
                Layout.preferredHeight: 16
                Layout.preferredWidth: ciTxt.implicitWidth + 8
                radius: devxTop.sty.rad(4)
                readonly property color ciCol: devxTop.devxRoot.ciStatus === "success" ? devxTop.sty.success : (devxTop.devxRoot.ciStatus === "failure" ? devxTop.sty.danger : devxTop.sty.warning)
                color: Qt.alpha(ciCol, 0.2)
                border.width: 1; border.color: ciCol

                Behavior on opacity { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: devxTop.devxRoot.animFast; easing.type: Easing.OutCubic } }
                Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animSmooth } }
                Behavior on border.color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animSmooth } }

                Text {
                    id: ciTxt
                    anchors.centerIn: parent
                    text: devxTop.devxRoot.ciStatus === "success" ? "CI OK" : (devxTop.devxRoot.ciStatus === "failure" ? "CI FAIL" : "CI RUN")
                    textFormat: Text.PlainText
                    font.family: devxTop.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: ciBadge.ciCol
                    Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animSmooth } }
                }
            }
            }
        }

        WheelHandler {
            enabled: devxTop.devxRoot.isTabVisible
            onWheel: (event) => devxTop.devxRoot.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
        }
        HoverHandler { id: repoHover; enabled: devxTop.devxRoot.isTabVisible }
        MouseArea {
            id: repoMa
            anchors.fill: parent
            hoverEnabled: false
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    devxTop.devxRoot.cycleRepo(1);
                } else if (mouse.modifiers & Qt.ShiftModifier) {
                    devxTop.devxRoot.openRepoOnGithub(devxTop.devxRoot.currentRepoPath);
                } else {
                    devxTop.devxRoot.openRepoTerminal(devxTop.devxRoot.currentRepoPath);
                }
            }
        }
    }

    Rectangle {
        Layout.preferredWidth: 36
        Layout.preferredHeight: 42
        radius: devxTop.sty.rad(8)
        color: ghHover.hovered ? Qt.alpha(devxTop.sty.accent, 0.14) : devxTop.sty.card
        border.width: 1
        border.color: ghHover.hovered ? devxTop.sty.accent : devxTop.sty.border
        scale: ghMa.pressed ? 0.92 : 1.0

        Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
        Behavior on border.color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
        Behavior on scale { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: devxTop.devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "󰊤"
            textFormat: Text.PlainText
            font.family: devxTop.sty.fontMono; font.pixelSize: 14
            color: ghHover.hovered ? devxTop.sty.accent : devxTop.sty.text
            scale: ghHover.hovered ? 1.1 : 1.0
            Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
            Behavior on scale { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: devxTop.devxRoot.animFast; easing.type: Easing.OutBack } }
        }

        HoverHandler { id: ghHover; enabled: devxTop.devxRoot.isTabVisible }
        MouseArea { id: ghMa; anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: devxTop.devxRoot.openRepoOnGithub(devxTop.devxRoot.currentRepoPath) }
    }

    // ЛКМ: Commit & Push | ПКМ: Git Pull --rebase
    Rectangle {
        Layout.preferredWidth: 64
        Layout.preferredHeight: 42
        radius: devxTop.sty.rad(8)
        color: devxTop.devxRoot.isPushing ? devxTop.sty.card : devxTop.sty.accent
        border.width: 1
        border.color: (!devxTop.devxRoot.isPushing && syncHover.hovered) ? "#FFFFFF" : devxTop.sty.accent
        opacity: (!devxTop.devxRoot.isPushing && syncHover.hovered) ? 0.92 : 1.0
        scale: syncMa.pressed ? 0.93 : 1.0

        Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
        Behavior on border.color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
        Behavior on opacity { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: devxTop.devxRoot.animFast } }
        Behavior on scale { enabled: devxTop.sty.allowAnims; NumberAnimation { duration: devxTop.devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: devxTop.devxRoot.isPushing ? "SYNC..." : (devxTop.devxRoot.behindCount > 0 && devxTop.devxRoot.dirtyFilesCount === 0 && devxTop.devxRoot.aheadCount === 0 ? "󰓦 PULL" : "󰓦 PUSH")
            textFormat: Text.PlainText
            font.family: devxTop.sty.fontMono; font.pixelSize: 9; font.bold: true
            color: devxTop.devxRoot.isPushing ? devxTop.sty.accent : devxTop.sty.onAccent
            Behavior on color { enabled: devxTop.sty.allowAnims; ColorAnimation { duration: devxTop.devxRoot.animFast } }
        }

        HoverHandler { id: syncHover; enabled: devxTop.devxRoot.isTabVisible }
        MouseArea {
            id: syncMa
            anchors.fill: parent
            hoverEnabled: false
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) devxTop.devxRoot.pullRebaseRepo();
                else devxTop.devxRoot.syncCommitAndPush();
            }
        }
    }
}

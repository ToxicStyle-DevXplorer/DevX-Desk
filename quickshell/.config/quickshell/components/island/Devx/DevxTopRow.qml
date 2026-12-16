import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

RowLayout {
    required property var devxRoot
    Layout.fillWidth: true
    spacing: devxRoot.gridGap

    // Фирменное орбитальное лого DEVX (44x44) в едином стиле
    Item {
        id: devxLogoEmblem
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: logoMouse.pressed ? 0.90 : (logoMouse.containsMouse ? 1.05 : 1.0)
        Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutBack } }

        readonly property real arcRatio: Math.max(0.08, Math.min(1.0, devxRoot.todayCommits / 8.0))

        // Мягкий внешний контур состояния
        Rectangle {
            anchors.centerIn: parent
            width: 44
            height: 44
            radius: 22
            color: Qt.alpha(devxRoot.logoAccent, (devxRoot.hasCritAlert || devxRoot.hasWarnState) ? 0.14 : 0.04)
            border.width: 1
            border.color: devxRoot.logoAccent
            opacity: (devxRoot.hasCritAlert || devxRoot.hasWarnState) ? 0.65 : 0.24
            scale: (devxRoot.hasCritAlert || devxRoot.hasWarnState) ? 1.04 : 0.95
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on border.color { ColorAnimation { duration: devxRoot.animSmooth } }
        }

        // Внешняя орбита с 6 маркерами
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: (devxRoot.isTabVisible) && Theme.uiAllowAnims
                from: 0; to: 360
                duration: devxRoot.isPushing ? 2400 : (devxRoot.hasWarnState || devxRoot.hasCritAlert ? 8500 : 18000)
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: (logoMouse.containsMouse || devxRoot.hasWarnState || devxRoot.hasCritAlert) ? 3.2 : 2.0
                        height: 1.5
                        radius: 0.75
                        color: (logoMouse.containsMouse || devxRoot.hasWarnState || devxRoot.hasCritAlert) ? devxRoot.logoAccent : Theme.uiMatrixOff
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: (devxRoot.isTabVisible) && Theme.uiAllowAnims
                from: 360; to: 0
                duration: devxRoot.isPushing ? 1900 : (devxRoot.hasWarnState || devxRoot.hasCritAlert ? 6200 : 13000)
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: Theme.uiTextDim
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
                strokeColor: Theme.uiMatrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: devxRoot.logoAccent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: Math.max(16, parent.parent.arcRatio * 360)
                }
            }
        }

        // Центральная капсула с аппаратной векторной эмблемой Git Branch Graph
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: Theme.uiCard
            border.width: 1
            border.color: (logoMouse.containsMouse || devxRoot.hasWarnState || devxRoot.hasCritAlert) ? devxRoot.logoAccent : Theme.uiBorder
            Behavior on border.color { ColorAnimation { duration: devxRoot.animSmooth } }

            Item {
                anchors.centerIn: parent
                width: 18
                height: 18
                rotation: devxRoot.logoSpinAngle

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true

                    // Основной ствол ветки (main)
                    ShapePath {
                        strokeWidth: 1.4
                        strokeColor: devxRoot.logoAccent
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        startX: 6.2; startY: 4.2
                        PathLine { x: 6.2; y: 13.8 }
                    }

                    // Ответвление feature-ветки
                    ShapePath {
                        strokeWidth: 1.25
                        strokeColor: Qt.rgba(devxRoot.logoAccent.r, devxRoot.logoAccent.g, devxRoot.logoAccent.b, 0.72)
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

                // Три узла коммитов
                Repeater {
                    model: [
                        { nx: 6.2, ny: 4.2 },
                        { nx: 6.2, ny: 13.8 },
                        { nx: 12.2, ny: 5.7 }
                    ]
                    delegate: Rectangle {
                        x: modelData.nx - 2.1
                        y: modelData.ny - 2.1
                        width: 4.2
                        height: 4.2
                        radius: 2.1
                        color: Theme.uiCard

                        Rectangle {
                            anchors.centerIn: parent
                            width: 2.7
                            height: 2.7
                            radius: 1.35
                            color: (index === 2 && devxRoot.dirtyFilesCount > 0) ? Theme.uiText : devxRoot.logoAccent
                        }
                    }
                }
            }
        }

        WheelHandler {
            onWheel: (event) => devxRoot.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
        }

        MouseArea {
            id: logoMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    devxRoot.cycleRepo(1);
                } else {
                    devxRoot.logoSpinAngle += 360;
                    devxRoot.triggerLocalPoll(true);
                    devxRoot.triggerCiPoll();
                }
            }
        }
    }

    // Селектор репозитория и ветки
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 42
        radius: Theme.uiRad(8)
        color: repoHover.hovered ? Qt.alpha(Theme.uiAccent, 0.08) : Theme.uiCard
        border.width: 1
        border.color: devxRoot.dirtyFilesCount > 0 ? "#F59E0B" : (repoHover.hovered ? Theme.uiAccent : Theme.uiBorder)
        scale: repoMa.pressed ? 0.97 : 1.0
        clip: true

        Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

        RowLayout {
            id: repoInfoRow
            anchors.fill: parent
            anchors.leftMargin: 8; anchors.rightMargin: 8
            spacing: devxRoot.gridGap

            property real slideX: 0
            property real textAlpha: 1.0
            opacity: textAlpha
            transform: Translate { x: repoInfoRow.slideX }

            Connections {
                target: devxRoot
                function onActiveRepoIdxChanged() {
                    repoSwitchAnim.restart();
                }
            }

            ParallelAnimation {
                id: repoSwitchAnim
                NumberAnimation { target: repoInfoRow; property: "slideX"; from: devxRoot._repoSlideDir * 10; to: 0; duration: 220; easing.type: Easing.OutQuint }
                NumberAnimation { target: repoInfoRow; property: "textAlpha"; from: 0.2; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    spacing: 5
                    Text {
                        text: "󰉋 " + devxRoot.currentRepoName
                        font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                        color: Theme.uiAccent
                    }
                    Text {
                        text: "󰘬 " + devxRoot.gitBranch
                        font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.uiText
                    }
                    Text {
                        visible: devxRoot.dirtyFilesCount > 0 || devxRoot.aheadCount > 0 || devxRoot.behindCount > 0
                        text: (devxRoot.dirtyFilesCount > 0 ? ("*" + devxRoot.dirtyFilesCount) : "")
                              + (devxRoot.aheadCount > 0 ? (" ↑" + devxRoot.aheadCount) : "")
                              + (devxRoot.behindCount > 0 ? (" ↓" + devxRoot.behindCount) : "")
                        font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                        color: "#F59E0B"
                    }
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: devxRoot.lastGitError !== "" ? ("ERR: " + devxRoot.lastGitError) : devxRoot.lastCommitMsg
                    font.family: Theme.uiFontMono; font.pixelSize: 7
                    color: devxRoot.lastGitError !== "" ? "#FCA5A5" : Theme.uiTextDim
                    Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
                }
            }

            Rectangle {
                visible: opacity > 0.01
                opacity: devxRoot.ciStatus !== "none" ? 1.0 : 0.0
                height: 16; width: ciTxt.implicitWidth + 8; radius: Theme.uiRad(4)
                property color ciCol: devxRoot.ciStatus === "success" ? "#22C55E" : (devxRoot.ciStatus === "failure" ? "#F43F5E" : "#F59E0B")
                color: Qt.alpha(ciCol, 0.2)
                border.width: 1; border.color: ciCol

                Behavior on opacity { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: devxRoot.animSmooth } }
                Behavior on border.color { ColorAnimation { duration: devxRoot.animSmooth } }

                Text {
                    id: ciTxt
                    anchors.centerIn: parent
                    text: devxRoot.ciStatus === "success" ? "CI OK" : (devxRoot.ciStatus === "failure" ? "CI FAIL" : "CI RUN")
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: parent.ciCol
                    Behavior on color { ColorAnimation { duration: devxRoot.animSmooth } }
                }
            }
        }

        WheelHandler {
            onWheel: (event) => devxRoot.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
        }
        HoverHandler { id: repoHover }
        MouseArea {
            id: repoMa
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    devxRoot.cycleRepo(1);
                } else if (mouse.modifiers & Qt.ShiftModifier) {
                    devxRoot.openRepoOnGithub(devxRoot.currentRepoPath);
                } else {
                    devxRoot.openRepoTerminal(devxRoot.currentRepoPath);
                }
            }
        }
    }

    Rectangle {
        Layout.preferredWidth: 36
        Layout.preferredHeight: 42
        radius: Theme.uiRad(8)
        color: ghHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard
        border.width: 1
        border.color: ghHover.hovered ? Theme.uiAccent : Theme.uiBorder
        scale: ghMa.pressed ? 0.92 : 1.0

        Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: "󰊤"
            font.family: Theme.uiFontMono; font.pixelSize: 14
            color: ghHover.hovered ? Theme.uiAccent : Theme.uiText
            scale: ghHover.hovered ? 1.1 : 1.0
            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutBack } }
        }

        HoverHandler { id: ghHover }
        MouseArea { id: ghMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: devxRoot.openRepoOnGithub(devxRoot.currentRepoPath) }
    }

    // ЛКМ: Commit & Push | ПКМ: Git Pull --rebase
    Rectangle {
        Layout.preferredWidth: 64
        Layout.preferredHeight: 42
        radius: Theme.uiRad(8)
        color: devxRoot.isPushing ? Theme.uiCard : Theme.uiAccent
        border.width: 1
        border.color: (!devxRoot.isPushing && syncHover.hovered) ? "#FFFFFF" : Theme.uiAccent
        opacity: (!devxRoot.isPushing && syncHover.hovered) ? 0.92 : 1.0
        scale: syncMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on opacity { NumberAnimation { duration: devxRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: devxRoot.isPushing ? "SYNC..." : (devxRoot.behindCount > 0 && devxRoot.dirtyFilesCount === 0 && devxRoot.aheadCount === 0 ? "󰓦 PULL" : "󰓦 PUSH")
            font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
            color: devxRoot.isPushing ? Theme.uiAccent : Theme.uiOnAccent
            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        }

        HoverHandler { id: syncHover }
        MouseArea {
            id: syncMa
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) devxRoot.pullRebaseRepo();
                else devxRoot.syncCommitAndPush();
            }
        }
    }
}

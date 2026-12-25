pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: heroCutInCard
    required property var host
    property var mainScopeRef: null
    property var mainStageRef: null

    readonly property bool curtainOpen: mainScopeRef ? mainScopeRef.curtainOpen : true
    readonly property var beatWeights: [0.52, 0.96, 0.68, 1.0, 0.62, 0.84]

    Layout.preferredWidth: Math.max(320, Math.min(480, Math.round((mainStageRef ? mainStageRef.width : 1200) * 0.34)))
    Layout.fillHeight: true
    radius: host.rad26
    color: host.cCardBg
    border.width: 1.5
    border.color: host.cAccent45
    clip: true

    opacity: (curtainOpen ? 1.0 : 0.0) * (1.0 - host.exitProgress)
    transform: Translate {
        x: (heroCutInCard.curtainOpen ? 0 : 44) + Math.round(120 * heroCutInCard.host.exitProgress)
        Behavior on x {
            enabled: heroCutInCard.host.fxHeavy && !heroCutInCard.host.exiting
            NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
        }
    }
    Behavior on opacity { enabled: heroCutInCard.host.fxHeavy && !heroCutInCard.host.exiting; NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }

    MouseArea { anchors.fill: parent; hoverEnabled: false }

    // 2. ГИГАНТСКИЙ ФОНОВЫЙ ИНДЕКС (GPU Translate)
    Text {
        id: giantIndexBg
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -22
        text: heroCutInCard.host.activeCount > 0 ? heroCutInCard.host.pad2(heroCutInCard.host.activeIndex + 1) : "00"
        textFormat: Text.PlainText
        font.family: heroCutInCard.host.fontMono
        font.pixelSize: 144
        font.bold: true
        color: heroCutInCard.host.cText
        opacity: 0.065
        z: 1
        transform: Translate {
            y: heroCutInCard.host.fxHeavy ? Math.round(heroCutInCard.host.indexRollY) : 0
        }
    }

    // 1. ДИАГОНАЛЬНЫЙ СЛЭШ (GPU Translate)
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -42
        width: parent.width
        height: 150
        rotation: -18
        z: 2

        Rectangle {
            id: slashRibbon
            width: Math.round(heroCutInCard.width * 1.85)
            height: 150
            anchors.centerIn: parent
            color: heroCutInCard.host.cAccent16
            transform: Translate {
                x: heroCutInCard.host.fxHeavy
                   ? Math.round((1.0 - heroCutInCard.host.slashProgress) * -170 * heroCutInCard.host.navDir)
                   : 0
            }

            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 2; color: heroCutInCard.host.cAccent }
            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 2; color: heroCutInCard.host.cAccent }
        }
    }

    // ОСНОВНОЙ КОНТЕНТ HERO CUT-IN CARD
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 12
        z: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: Math.round(heroBadgeTxt.implicitWidth + 16)
                Layout.preferredHeight: 25
                radius: heroCutInCard.host.rad12
                color: heroCutInCard.host.cBase78
                border.width: 1
                border.color: heroCutInCard.host.cAccent50

                Text {
                    id: heroBadgeTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: {
                        const idxStr = heroCutInCard.host.activeCount > 0 ? heroCutInCard.host.pad2(heroCutInCard.host.activeIndex + 1) : "00";
                        if (heroCutInCard.host.isCharmTab) {
                            return heroCutInCard.host.tabNames[heroCutInCard.host.activeTab].toUpperCase() + " // " + idxStr;
                        }
                        const kind = (heroCutInCard.host.curApp && heroCutInCard.host.curApp.terminal) ? "TERMINAL" : "GUI APP";
                        return kind + " // " + idxStr;
                    }
                    textFormat: Text.PlainText
                    font.family: heroCutInCard.host.fontMono
                    font.pixelSize: heroCutInCard.host.fs10
                    font.bold: true
                    color: heroCutInCard.host.cAccent
                }
            }

            Item { Layout.fillWidth: true }

            // 3. ЖИВОЙ 6-ПОЛОСНЫЙ BEAT-VISUALIZER (6 узлов вместо 12, общий массив весов)
            Row {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: 22
                spacing: 3

                Repeater {
                    model: 6
                    Rectangle {
                        id: beatBar
                        required property int index
                        readonly property real harmonic: heroCutInCard.beatWeights[(index + heroCutInCard.host.beatSeed) % 6]
                        anchors.bottom: parent.bottom
                        width: 3
                        height: heroCutInCard.host.fxHeavy ? Math.round(4 + heroCutInCard.host.beatEnergy * 18 * harmonic) : 4
                        radius: 1.5
                        color: (heroCutInCard.host.fxHeavy && heroCutInCard.host.beatEnergy > 0.08 && (index === 1 || index === 3))
                               ? heroCutInCard.host.cAccent
                               : heroCutInCard.host.cAccent78
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // ЦЕНТРАЛЬНАЯ ИКОНКА 108x108 (ИЛИ CHARM ПРЕВЬЮ)
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: heroCutInCard.host.isCharmTab ? (parent.width - 16) : 108
            Layout.preferredHeight: 108
            scale: heroCutInCard.host.iconPopScale

            Item {
                anchors.centerIn: parent
                width: 108
                height: 108
                visible: !heroCutInCard.host.isCharmTab && heroCutInCard.host.curApp !== null

                Image {
                    id: heroAppIcon
                    anchors.fill: parent
                    asynchronous: true
                    cache: true
                    source: (heroCutInCard.host.curApp && heroCutInCard.host.curApp._iconSrc) ? heroCutInCard.host.curApp._iconSrc : ""
                    sourceSize: Qt.size(108, 108)
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    anchors.centerIn: parent
                    visible: heroAppIcon.status !== Image.Ready
                    text: (heroCutInCard.host.curApp && heroCutInCard.host.curApp.terminal) ? "\uf120" : "\uf135"
                    textFormat: Text.PlainText
                    font.family: heroCutInCard.host.fontMono
                    font.pixelSize: heroCutInCard.host.fs68
                    color: heroCutInCard.host.cAccent
                }
            }

            Text {
                anchors.fill: parent
                visible: heroCutInCard.host.isCharmTab && heroCutInCard.host.curCharm !== null
                text: heroCutInCard.host.curCharm ? heroCutInCard.host.curCharm[0] : ""
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.Fit
                minimumPixelSize: 14
                font.family: heroCutInCard.host.fontMono
                font.pixelSize: 84
                color: heroCutInCard.host.cText
            }
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: {
                if (heroCutInCard.host.isCharmTab) {
                    return heroCutInCard.host.curCharm ? heroCutInCard.host.tabNames[heroCutInCard.host.activeTab].toUpperCase() + " CHARM" : "NO SELECTION";
                }
                return heroCutInCard.host.curApp ? heroCutInCard.host.curApp.name : "NO SELECTION";
            }
            textFormat: Text.PlainText
            font.family: heroCutInCard.host.fontUi
            font.pixelSize: heroCutInCard.host.fs18
            font.bold: true
            color: heroCutInCard.host.cText
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: {
                if (heroCutInCard.host.isCharmTab) {
                    return (heroCutInCard.host.curCharm && heroCutInCard.host.curCharm[1] !== "") ? heroCutInCard.host.curCharm[1] : "Ready to copy to clipboard";
                }
                return (heroCutInCard.host.curApp && heroCutInCard.host.curApp.comment !== "") ? heroCutInCard.host.curApp.comment : "No description provided";
            }
            textFormat: Text.PlainText
            font.family: heroCutInCard.host.fontUi
            font.pixelSize: heroCutInCard.host.fs12
            color: heroCutInCard.host.cSubtext
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }

        Item { Layout.fillHeight: true }

        // КОМПАКТНАЯ СТРОКА $ EXEC С GPU-MARQUEE
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: heroCutInCard.host.rad11
            color: heroCutInCard.host.cBase72
            border.width: 1
            border.color: heroCutInCard.host.cBorder75

            Item {
                id: execMarqueeBox
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                clip: true

                property real scrollX: 0.0
                readonly property real overflowPx: Math.max(0, execMarqueeTxt.implicitWidth - width)
                readonly property string fullCmd: {
                    if (heroCutInCard.host.isCharmTab) {
                        return heroCutInCard.host.curCharm ? ("$ wl-copy \"" + heroCutInCard.host.curCharm[0] + "\"") : "$ wl-copy";
                    }
                    return "$ " + (heroCutInCard.host.curApp ? heroCutInCard.host.curApp.exec : "");
                }

                onFullCmdChanged: restartMq()
                onWidthChanged: restartMq()

                Connections {
                    target: heroCutInCard.host
                    function onExitingChanged() { if (heroCutInCard.host.exiting) execMqAnim.stop(); }
                    function onFxHeavyChanged() { execMarqueeBox.restartMq(); }
                }

                function restartMq(): void {
                    execMqAnim.stop();
                    scrollX = 0.0;
                    if (!heroCutInCard.host.exiting && (heroCutInCard.host.curApp !== null || heroCutInCard.host.curCharm !== null) && heroCutInCard.host.fxHeavy && overflowPx > 2) {
                        execMqAnim.restart();
                    }
                }

                SequentialAnimation {
                    id: execMqAnim
                    loops: Animation.Infinite
                    PauseAnimation { duration: 450 }
                    NumberAnimation {
                        target: execMarqueeBox
                        property: "scrollX"
                        from: 0
                        to: -execMarqueeBox.overflowPx
                        duration: Math.max(700, Math.round(execMarqueeBox.overflowPx * 24))
                        easing.type: Easing.InOutSine
                    }
                    PauseAnimation { duration: 550 }
                    NumberAnimation {
                        target: execMarqueeBox
                        property: "scrollX"
                        to: 0
                        duration: Math.max(500, Math.round(execMarqueeBox.overflowPx * 18))
                        easing.type: Easing.InOutSine
                    }
                }

                Text {
                    id: execMarqueeTxt
                    anchors.verticalCenter: parent.verticalCenter
                    text: execMarqueeBox.fullCmd
                    textFormat: Text.PlainText
                    font.family: heroCutInCard.host.fontMono
                    font.pixelSize: heroCutInCard.host.fs11
                    color: heroCutInCard.host.cSubtext
                    transform: Translate {
                        x: execMarqueeBox.overflowPx > 2 ? Math.round(execMarqueeBox.scrollX) : 0
                    }
                }
            }
        }

        // ИНТЕРАКТИВНАЯ КНОПКА ДЕЙСТВИЯ ВНИЗУ КАРТОЧКИ (42px)
        Rectangle {
            id: heroActionBtn
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: heroCutInCard.host.rad14
            readonly property bool hasTarget: heroCutInCard.host.isCharmTab ? (heroCutInCard.host.curCharm !== null) : (heroCutInCard.host.curApp !== null)
            color: hasTarget ? heroCutInCard.host.cAccent : heroCutInCard.host.cElev60
            opacity: hasTarget ? 1.0 : 0.45
            scale: heroBtnM.pressed && hasTarget ? 0.96 : ((heroCutInCard.host.hoverFx && heroBtnM.containsMouse && hasTarget) ? 1.02 : 1.0)

            Behavior on scale {
                enabled: heroCutInCard.host.fxHeavy
                NumberAnimation {
                    duration: heroBtnM.pressed ? 60 : heroCutInCard.host.dur(140)
                    easing.type: heroBtnM.pressed ? Easing.OutQuad : heroCutInCard.host.easeEmph
                    easing.overshoot: heroCutInCard.host.overshoot
                }
            }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: heroCutInCard.host.isCharmTab ? "\u21b5 COPY TO CLIPBOARD" : "\u21b5 LAUNCH APP"
                textFormat: Text.PlainText
                font.family: heroCutInCard.host.fontMono
                font.pixelSize: heroCutInCard.host.fs11
                font.bold: true
                color: heroActionBtn.hasTarget ? heroCutInCard.host.cOnAccent : heroCutInCard.host.cSubtext
            }

            MouseArea {
                id: heroBtnM
                anchors.fill: parent
                enabled: heroActionBtn.hasTarget
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (heroCutInCard.host.isCharmTab) {
                        if (heroCutInCard.host.curCharm) heroCutInCard.host.copyCharm(heroCutInCard.host.curCharm);
                    } else {
                        if (heroCutInCard.host.curApp) heroCutInCard.host.launchApp(heroCutInCard.host.curApp);
                    }
                }
            }
        }
    }
}

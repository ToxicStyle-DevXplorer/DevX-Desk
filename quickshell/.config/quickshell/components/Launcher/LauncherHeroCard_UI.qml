// =========================================================================
// [UI] DEVX LAUNCHER — RIGHT HERO CUT-IN PREVIEW CARD
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"
import "charms.js" as Charms

                Rectangle {
    required property var host
    readonly property var root: host
    property var mainScopeRef: null
    property var mainStageRef: null
    readonly property var mainScope: mainScopeRef
    readonly property var mainStage: mainStageRef
                    id: heroCutInCard
                    Layout.preferredWidth: Math.max(320, Math.min(480, Math.round(mainStage.width * 0.34)))
                    Layout.fillHeight: true
                    radius: root.r(26)
                    color: Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: 1.5
                    border.color: Qt.alpha(root.cAccent, 0.45)
                    clip: true

                    // Three-Point Curtain Slam (x: +44 -> 0, OutBack) + Warp Cut Exit (x: +120, opacity: 0)
                    opacity: (mainScope.curtainOpen ? 1.0 : 0.0) * (1.0 - root.exitProgress)
                    transform: Translate {
                        x: (mainScope.curtainOpen ? 0 : 44) + Math.round(120 * root.exitProgress)
                        Behavior on x {
                            enabled: root.fxHeavy && !root.exiting
                            NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                        }
                    }
                    Behavior on opacity {
                        enabled: root.fxHeavy && !root.exiting
                        NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                    }

                    // Поглощаем фоновые клики внутри карточки
                    MouseArea { anchors.fill: parent }

                    // 2. ГИГАНТСКИЙ ФОНОВЫЙ ИНДЕКС (01..49)
                    Text {
                        id: giantIndexBg
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: Math.round(-22 + root.indexRollY)
                        text: root.activeCount > 0 ? root.pad2(root.activeIndex + 1) : "00"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 144
                        font.bold: true
                        color: root.cText
                        opacity: 0.065
                        z: 1
                    }

                    // 1. ДИАГОНАЛЬНЫЙ СЛЭШ (ANIME CUT-IN SLASH) ЗА ЦЕНТРАЛЬНОЙ ИКОНКОЙ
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
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.round((parent.width - width) / 2 + (root.fxHeavy ? (1.0 - root.slashProgress) * -170 * root.navDir : 0))
                            color: Qt.alpha(root.cAccent, 0.16)

                            // Верхняя неоновая кромка 2px
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 2
                                color: root.cAccent
                            }

                            // Нижняя неоновая кромка 2px
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 2
                                color: root.cAccent
                            }
                        }
                    }

                    // ОСНОВНОЙ КОНТЕНТ HERO CUT-IN CARD
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 22
                        spacing: 12
                        z: 10

                        // ШАПКА КАРТОЧКИ: БЕЙДЖ + ЖИВОЙ 6-ПОЛОСНЫЙ BEAT-VISUALIZER
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                width: Math.round(heroBadgeTxt.implicitWidth + 16)
                                height: 25
                                radius: root.r(12)
                                color: Qt.alpha(root.cBgBase, 0.78)
                                border.width: 1
                                border.color: Qt.alpha(root.cAccent, 0.5)

                                Text {
                                    id: heroBadgeTxt
                                    anchors.centerIn: parent
                                    text: {
                                        const idxStr = root.activeCount > 0 ? root.pad2(root.activeIndex + 1) : "00";
                                        if (root.isCharmTab) {
                                            return root.tabNames[root.activeTab].toUpperCase() + " // " + idxStr;
                                        }
                                        const kind = (root.curApp && root.curApp.terminal) ? "TERMINAL" : "GUI APP";
                                        return kind + " // " + idxStr;
                                    }
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: root.cAccent
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // 3. ЖИВОЙ 6-ПОЛОСНЫЙ BEAT-VISUALIZER
                            Row {
                                Layout.alignment: Qt.AlignVCenter
                                height: 22
                                spacing: 3

                                Repeater {
                                    model: 6
                                    Item {
                                        required property int index
                                        width: 3
                                        height: 22

                                        readonly property var baseWeights: [0.52, 0.96, 0.68, 1.0, 0.62, 0.84]
                                        readonly property real harmonic: {
                                            const shift = ((index + root.beatSeed) % 6);
                                            return baseWeights[shift];
                                        }
                                        readonly property real barH: root.fxHeavy
                                                                   ? Math.round(4 + root.beatEnergy * 18 * harmonic)
                                                                   : 4

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: 3
                                            height: parent.barH
                                            radius: 1.5
                                            color: (root.fxHeavy && root.beatEnergy > 0.08 && (parent.index === 1 || parent.index === 3))
                                                   ? root.cAccent
                                                   : Qt.alpha(root.cAccent, 0.78)
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // ЦЕНТРАЛЬНАЯ ИКОНКА 108x108 (ИЛИ CHARM ПРЕВЬЮ)
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: root.isCharmTab ? (parent.width - 16) : 108
                            Layout.preferredHeight: 108
                            scale: root.iconPopScale

                            // Режим приложений: 108x108 иконка
                            Item {
                                anchors.centerIn: parent
                                width: 108
                                height: 108
                                visible: !root.isCharmTab && root.curApp !== null

                                Image {
                                    id: heroAppIcon
                                    anchors.fill: parent
                                    asynchronous: true
                                    source: {
                                        const ic = (root.curApp && root.curApp.icon) ? root.curApp.icon : "";
                                        if (!ic) return "";
                                        if (ic.startsWith("/")) return "file://" + ic;
                                        return "image://icon/" + ic;
                                    }
                                    sourceSize: Qt.size(108, 108)
                                    fillMode: Image.PreserveAspectFit
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: heroAppIcon.status !== Image.Ready
                                    text: (root.curApp && root.curApp.terminal) ? "\uf120" : "\uf135"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(68)
                                    color: root.cAccent
                                }
                            }

                            // Режим чармов: крупный глиф / каомодзи
                            Text {
                                anchors.fill: parent
                                visible: root.isCharmTab && root.curCharm !== null
                                text: root.curCharm ? root.curCharm[0] : ""
                                textFormat: Text.PlainText
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 14
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 84
                                color: root.cText
                            }
                        }

                        // НАЗВАНИЕ И ОПИСАНИЕ ЭЛЕМЕНТА
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: {
                                if (root.isCharmTab) {
                                    return root.curCharm ? root.tabNames[root.activeTab].toUpperCase() + " CHARM" : "NO SELECTION";
                                }
                                return root.curApp ? root.curApp.name : "NO SELECTION";
                            }
                            font.family: root.fontUi
                            font.pixelSize: root.fs(18)
                            font.bold: true
                            color: root.cText
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: {
                                if (root.isCharmTab) {
                                    return (root.curCharm && root.curCharm[1] !== "") ? root.curCharm[1] : "Ready to copy to clipboard";
                                }
                                return (root.curApp && root.curApp.comment !== "") ? root.curApp.comment : "No description provided";
                            }
                            font.family: root.fontUi
                            font.pixelSize: root.fs(12)
                            color: root.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }

                        // КОМПАКТНАЯ СТРОКА $ EXEC С БЕГУЩЕЙ ПРОКРУТКОЙ
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: root.r(11)
                            color: Qt.alpha(root.cBgBase, 0.72)
                            border.width: 1
                            border.color: Qt.alpha(root.cBorder, 0.75)

                            Item {
                                id: execMarqueeBox
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                clip: true

                                property real scrollX: 0.0
                                readonly property real overflowPx: Math.max(0, execMarqueeTxt.implicitWidth - width)
                                readonly property string fullCmd: {
                                    if (root.isCharmTab) {
                                        return root.curCharm ? ("$ wl-copy \"" + root.curCharm[0] + "\"") : "$ wl-copy";
                                    }
                                    return "$ " + (root.curApp ? root.curApp.exec : "");
                                }

                                onFullCmdChanged: restartMq()
                                onWidthChanged: restartMq()

                                function restartMq() {
                                    execMqAnim.stop();
                                    scrollX = 0.0;
                                    if ((root.curApp !== null || root.curCharm !== null) && root.fxHeavy && overflowPx > 2) {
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
                                    x: execMarqueeBox.overflowPx > 2 ? Math.round(execMarqueeBox.scrollX) : 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: execMarqueeBox.fullCmd
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    color: root.cSubtext
                                }
                            }
                        }

                        // 4. ИНТЕРАКТИВНАЯ КНОПКА ДЕЙСТВИЯ ВНИЗУ КАРТОЧКИ (42px)
                        Rectangle {
                            id: heroActionBtn
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: root.r(14)
                            readonly property bool hasTarget: root.isCharmTab ? (root.curCharm !== null) : (root.curApp !== null)
                            color: hasTarget ? root.cAccent : Qt.alpha(root.cBgElevated, 0.6)
                            opacity: hasTarget ? 1.0 : 0.45
                            scale: heroBtnM.pressed && hasTarget ? 0.96 : ((root.hoverFx && heroBtnM.containsMouse && hasTarget) ? 1.02 : 1.0)

                            Behavior on scale {
                                NumberAnimation {
                                    duration: heroBtnM.pressed ? 60 : root.dur(140)
                                    easing.type: heroBtnM.pressed ? Easing.OutQuad : root.easeEmph
                                    easing.overshoot: root.overshoot
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: root.isCharmTab ? "\u21b5 COPY TO CLIPBOARD" : "\u21b5 LAUNCH APP"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                font.bold: true
                                color: heroActionBtn.hasTarget ? root.onAccent : root.cSubtext
                            }

                            MouseArea {
                                id: heroBtnM
                                anchors.fill: parent
                                enabled: heroActionBtn.hasTarget
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.isCharmTab) {
                                        if (root.curCharm) root.copyCharm(root.curCharm);
                                    } else {
                                        if (root.curApp) root.launchApp(root.curApp);
                                    }
                                }
                            }
                        }
                    }
                }


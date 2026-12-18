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
    property var mainScopeRef: null
    property var mainStageRef: null
                    id: heroCutInCard
                    Layout.preferredWidth: Math.max(320, Math.min(480, Math.round(mainStageRef.width * 0.34)))
                    Layout.fillHeight: true
                    radius: host.r(26)
                    color: Qt.alpha(host.cBgCard, host.glassCardAlpha)
                    border.width: 1.5
                    border.color: Qt.alpha(host.cAccent, 0.45)
                    clip: true

                    // Three-Point Curtain Slam (x: +44 -> 0, OutBack) + Warp Cut Exit (x: +120, opacity: 0)
                    opacity: (mainScopeRef.curtainOpen ? 1.0 : 0.0) * (1.0 - host.exitProgress)
                    transform: Translate {
                        x: (mainScopeRef.curtainOpen ? 0 : 44) + Math.round(120 * host.exitProgress)
                        Behavior on x {
                            enabled: host.fxHeavy && !host.exiting
                            NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                        }
                    }
                    Behavior on opacity {
                        enabled: host.fxHeavy && !host.exiting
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
                        anchors.verticalCenterOffset: Math.round(-22 + host.indexRollY)
                        text: host.activeCount > 0 ? host.pad2(host.activeIndex + 1) : "00"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 144
                        font.bold: true
                        color: host.cText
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
                            x: Math.round((parent.width - width) / 2 + (host.fxHeavy ? (1.0 - host.slashProgress) * -170 * host.navDir : 0))
                            color: Qt.alpha(host.cAccent, 0.16)

                            // Верхняя неоновая кромка 2px
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 2
                                color: host.cAccent
                            }

                            // Нижняя неоновая кромка 2px
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 2
                                color: host.cAccent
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
                                radius: host.r(12)
                                color: Qt.alpha(host.cBgBase, 0.78)
                                border.width: 1
                                border.color: Qt.alpha(host.cAccent, 0.5)

                                Text {
                                    id: heroBadgeTxt
                                    anchors.centerIn: parent
                                    text: {
                                        const idxStr = host.activeCount > 0 ? host.pad2(host.activeIndex + 1) : "00";
                                        if (host.isCharmTab) {
                                            return host.tabNames[host.activeTab].toUpperCase() + " // " + idxStr;
                                        }
                                        const kind = (host.curApp && host.curApp.terminal) ? "TERMINAL" : "GUI APP";
                                        return kind + " // " + idxStr;
                                    }
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(10)
                                    font.bold: true
                                    color: host.cAccent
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
                                            const shift = ((index + host.beatSeed) % 6);
                                            return baseWeights[shift];
                                        }
                                        readonly property real barH: host.fxHeavy
                                                                   ? Math.round(4 + host.beatEnergy * 18 * harmonic)
                                                                   : 4

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: 3
                                            height: parent.barH
                                            radius: 1.5
                                            color: (host.fxHeavy && host.beatEnergy > 0.08 && (parent.index === 1 || parent.index === 3))
                                                   ? host.cAccent
                                                   : Qt.alpha(host.cAccent, 0.78)
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // ЦЕНТРАЛЬНАЯ ИКОНКА 108x108 (ИЛИ CHARM ПРЕВЬЮ)
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: host.isCharmTab ? (parent.width - 16) : 108
                            Layout.preferredHeight: 108
                            scale: host.iconPopScale

                            // Режим приложений: 108x108 иконка
                            Item {
                                anchors.centerIn: parent
                                width: 108
                                height: 108
                                visible: !host.isCharmTab && host.curApp !== null

                                Image {
                                    id: heroAppIcon
                                    anchors.fill: parent
                                    asynchronous: true
                                    source: {
                                        const ic = (host.curApp && host.curApp.icon) ? host.curApp.icon : "";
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
                                    text: (host.curApp && host.curApp.terminal) ? "\uf120" : "\uf135"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(68)
                                    color: host.cAccent
                                }
                            }

                            // Режим чармов: крупный глиф / каомодзи
                            Text {
                                anchors.fill: parent
                                visible: host.isCharmTab && host.curCharm !== null
                                text: host.curCharm ? host.curCharm[0] : ""
                                textFormat: Text.PlainText
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 14
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 84
                                color: host.cText
                            }
                        }

                        // НАЗВАНИЕ И ОПИСАНИЕ ЭЛЕМЕНТА
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: {
                                if (host.isCharmTab) {
                                    return host.curCharm ? host.tabNames[host.activeTab].toUpperCase() + " CHARM" : "NO SELECTION";
                                }
                                return host.curApp ? host.curApp.name : "NO SELECTION";
                            }
                            font.family: host.fontUi
                            font.pixelSize: host.fs(18)
                            font.bold: true
                            color: host.cText
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: {
                                if (host.isCharmTab) {
                                    return (host.curCharm && host.curCharm[1] !== "") ? host.curCharm[1] : "Ready to copy to clipboard";
                                }
                                return (host.curApp && host.curApp.comment !== "") ? host.curApp.comment : "No description provided";
                            }
                            font.family: host.fontUi
                            font.pixelSize: host.fs(12)
                            color: host.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }

                        // КОМПАКТНАЯ СТРОКА $ EXEC С БЕГУЩЕЙ ПРОКРУТКОЙ
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: host.r(11)
                            color: Qt.alpha(host.cBgBase, 0.72)
                            border.width: 1
                            border.color: Qt.alpha(host.cBorder, 0.75)

                            Item {
                                id: execMarqueeBox
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                clip: true

                                property real scrollX: 0.0
                                readonly property real overflowPx: Math.max(0, execMarqueeTxt.implicitWidth - width)
                                readonly property string fullCmd: {
                                    if (host.isCharmTab) {
                                        return host.curCharm ? ("$ wl-copy \"" + host.curCharm[0] + "\"") : "$ wl-copy";
                                    }
                                    return "$ " + (host.curApp ? host.curApp.exec : "");
                                }

                                onFullCmdChanged: restartMq()
                                onWidthChanged: restartMq()

                                function restartMq() {
                                    execMqAnim.stop();
                                    scrollX = 0.0;
                                    if ((host.curApp !== null || host.curCharm !== null) && host.fxHeavy && overflowPx > 2) {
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
                                    font.pixelSize: host.fs(11)
                                    color: host.cSubtext
                                }
                            }
                        }

                        // 4. ИНТЕРАКТИВНАЯ КНОПКА ДЕЙСТВИЯ ВНИЗУ КАРТОЧКИ (42px)
                        Rectangle {
                            id: heroActionBtn
                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            radius: host.r(14)
                            readonly property bool hasTarget: host.isCharmTab ? (host.curCharm !== null) : (host.curApp !== null)
                            color: hasTarget ? host.cAccent : Qt.alpha(host.cBgElevated, 0.6)
                            opacity: hasTarget ? 1.0 : 0.45
                            scale: heroBtnM.pressed && hasTarget ? 0.96 : ((host.hoverFx && heroBtnM.containsMouse && hasTarget) ? 1.02 : 1.0)

                            Behavior on scale {
                                NumberAnimation {
                                    duration: heroBtnM.pressed ? 60 : host.dur(140)
                                    easing.type: heroBtnM.pressed ? Easing.OutQuad : host.easeEmph
                                    easing.overshoot: host.overshoot
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: host.isCharmTab ? "\u21b5 COPY TO CLIPBOARD" : "\u21b5 LAUNCH APP"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(11)
                                font.bold: true
                                color: heroActionBtn.hasTarget ? host.onAccent : host.cSubtext
                            }

                            MouseArea {
                                id: heroBtnM
                                anchors.fill: parent
                                enabled: heroActionBtn.hasTarget
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (host.isCharmTab) {
                                        if (host.curCharm) host.copyCharm(host.curCharm);
                                    } else {
                                        if (host.curApp) host.launchApp(host.curApp);
                                    }
                                }
                            }
                        }
                    }
                }


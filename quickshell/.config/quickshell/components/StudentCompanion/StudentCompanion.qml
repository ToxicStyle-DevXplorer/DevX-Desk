// =========================================================================
// [Core] DEVX STUDENT COMPANION OVERLAY (Super + D)
// Monochrome Ink Cut shonen spread inside Quickshell PanelWindow.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: win

    WlrLayershell.namespace: "devx-student-companion"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: StudentService.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: StudentService.visible || openProg > 0.01

    readonly property color bgBase: "#0E0E0F"
    readonly property color bgInk: "#050505"
    readonly property color bgCard: "#121214"
    readonly property color bgElevated: "#18181B"
    readonly property color paperWhite: "#F2F2F0"
    readonly property color borderDefault: "#F2F2F0"
    readonly property color borderActive: "#FFFFFF"
    readonly property color borderMuted: "#3A3A3E"
    readonly property color textPrimary: "#F2F2F0"
    readonly property color textSecondary: "#A3A3A8"
    readonly property color matrixOff: "#232326"

    readonly property real designW: 960
    readonly property real designH: 640
    readonly property real fitScale: Math.min(1.0, Math.min((width - 36) / designW, (height - 36) / designH))

    property real openProg: StudentService.visible ? 1.0 : 0.0
    Behavior on openProg {
        NumberAnimation {
            duration: StudentService.reduceMotion ? 0 : 180
            easing.type: Easing.OutCubic
        }
    }

    property bool debugPanelOpen: true
    property int activeTab: 0
    property int speedSeed: 0
    property string debugClassId: ""
    property bool debugClassMenuOpen: false

    readonly property string selectedDebugClassId: {
        if (win.debugClassId && StudentService.findClass(win.debugClassId)) return win.debugClassId;
        if (StudentService.scheduleList.length > 0) return StudentService.scheduleList[0].id;
        return "";
    }

    readonly property string selectedDebugClassLabel: {
        const cls = StudentService.findClass(win.selectedDebugClassId);
        return cls ? cls.subject : "Нет пар";
    }

    readonly property bool endMomentActive: StudentService.bannerVisible
                                            && StudentService.bannerTitle === "Пара закончилась"
                                            && StudentService.statusState !== "in_class"

    readonly property int tensionLevel: {
        if (win.endMomentActive) return 3;
        if (StudentService.statusState !== "in_class") return 0;
        if (StudentService.countdownSeconds <= 300) return 3;
        if (StudentService.countdownSeconds <= 600) return 2;
        if (StudentService.countdownSeconds <= 900) return 1;
        return 0;
    }

    readonly property string tensionBadgeText: {
        if (win.endMomentActive) return "END";
        if (win.tensionLevel === 3) return "T-05 // ФИНАЛ";
        if (win.tensionLevel === 2) return "T-10";
        if (win.tensionLevel === 1) return "T-15";
        return "";
    }

    readonly property real finalProgressFrac: {
        if (win.endMomentActive) return 1.0;
        if (win.tensionLevel >= 2) return Math.max(0.0, Math.min(1.0, 1.0 - (StudentService.countdownSeconds / 600.0)));
        return 0.0;
    }

    readonly property string dndCornerStamp: {
        if (!StudentService.dndActive) return "";
        return StudentService.dryRunDnd ? "DND // DRY-RUN" : "DND // INK LOCK";
    }

    readonly property string dndShortText: {
        if (StudentService.dryRunDnd) return StudentService.dndActive ? "DND [DRY] ON" : "DND [DRY] OFF";
        return StudentService.dndActive ? "DND ON" : "DND OFF";
    }

    Connections {
        target: StudentService
        function onClockTextChanged() {
            if (win.visible && win.tensionLevel === 3 && !StudentService.reduceMotion) {
                win.speedSeed = (win.speedSeed + 1) % 97;
            }
        }
        function onVisibleChanged() {
            if (StudentService.visible) {
                keyCatcher.forceActiveFocus();
            }
        }
    }

    // Subtle backdrop click closes overlay
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.58 * win.openProg)
        MouseArea {
            anchors.fill: parent
            onClicked: StudentService.close()
        }
    }

    Item {
        id: keyCatcher
        anchors.centerIn: parent
        width: Math.round(win.designW * win.fitScale)
        height: Math.round(win.designH * win.fitScale)
        focus: true
        Keys.onEscapePressed: StudentService.close()

        // Main sharp Monochrome Ink Cut frame
        Rectangle {
            id: mainFrame
            width: win.designW
            height: win.designH
            anchors.centerIn: parent
            scale: win.fitScale * (StudentService.reduceMotion ? 1.0 : (0.96 + 0.04 * win.openProg))
            opacity: win.openProg
            color: win.bgBase
            radius: 0
            border.width: StudentService.dndActive ? 3 : 2
            border.color: StudentService.dndActive ? win.borderActive : win.borderDefault
            clip: true

            // Swallow clicks inside the window frame
            MouseArea { anchors.fill: parent }

            // Static corner halftone screentone (suppressed under DND ink wedges)
            StudentInkFx_UI {
                anchors.fill: parent
                z: 0
                mode: "screentone"
                corner: "allCorners"
                inkColor: win.paperWhite
                baseOpacity: 0.18
                step: 8
                spreadFactor: 0.34
                suppressed: StudentService.dndActive
            }

            // Static DND black corner wedges with white diagonal edge
            StudentInkFx_UI {
                anchors.fill: parent
                z: 20
                mode: "dndWedges"
                inkColor: win.paperWhite
                wedgeLeg: 44
                suppressed: !StudentService.dndActive
            }

            // Editorial crop brackets (hidden under DND wedges)
            Item {
                anchors.fill: parent
                anchors.margins: 6
                z: 22
                visible: !StudentService.dndActive
                Rectangle { x: 0; y: 0; width: 12; height: 2; color: win.borderActive }
                Rectangle { x: 0; y: 0; width: 2; height: 12; color: win.borderActive }
                Rectangle { anchors.right: parent.right; y: 0; width: 12; height: 2; color: win.borderActive }
                Rectangle { anchors.right: parent.right; y: 0; width: 2; height: 12; color: win.borderActive }
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 12; height: 2; color: win.borderActive }
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 2; height: 12; color: win.borderActive }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 12; height: 2; color: win.borderActive }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 12; color: win.borderActive }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 10
                anchors.bottomMargin: 8
                spacing: 8
                z: 5

                // --- Top Bar ---
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: 0
                    color: win.bgCard
                    border.width: 2
                    border.color: win.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 7

                        Text {
                            text: "STUDENT // COMPANION"
                            color: win.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            font.letterSpacing: 1.1
                        }

                        Rectangle {
                            radius: 0
                            color: StudentService.debugMode ? win.paperWhite : win.bgBase
                            border.width: 2
                            border.color: StudentService.debugMode ? win.borderActive : win.borderMuted
                            implicitWidth: clockTxt.implicitWidth + 12
                            implicitHeight: 24
                            Text {
                                id: clockTxt
                                anchors.centerIn: parent
                                text: StudentService.clockText + (StudentService.debugMode ? " [SIM]" : "")
                                color: StudentService.debugMode ? win.bgBase : win.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Rectangle {
                            radius: 0
                            color: StudentService.dndActive ? win.paperWhite : win.bgBase
                            border.width: StudentService.dndActive ? 2 : 1
                            border.color: StudentService.dndActive ? win.borderActive : win.borderMuted
                            implicitWidth: dndTxt.implicitWidth + 10
                            implicitHeight: 24
                            Text {
                                id: dndTxt
                                anchors.centerIn: parent
                                text: win.dndShortText
                                color: StudentService.dndActive ? win.bgBase : win.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 0.5
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Flat square switches: AUTO | DRY | FX
                        RowLayout {
                            spacing: 4
                            Text { text: "AUTO"; color: win.textSecondary; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 18
                                radius: 0
                                color: StudentService.autoDnd ? win.paperWhite : win.matrixOff
                                border.width: 2
                                border.color: win.borderDefault
                                Rectangle {
                                    x: StudentService.autoDnd ? parent.width - width - 2 : 2
                                    y: 2
                                    width: 12
                                    height: 14
                                    color: StudentService.autoDnd ? win.bgBase : win.textSecondary
                                    Behavior on x { NumberAnimation { duration: 70 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudentService.setAutoDnd(!StudentService.autoDnd)
                                }
                            }
                        }

                        RowLayout {
                            spacing: 4
                            Text { text: "DRY"; color: win.textSecondary; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 18
                                radius: 0
                                color: StudentService.dryRunDnd ? win.paperWhite : win.matrixOff
                                border.width: 2
                                border.color: win.borderDefault
                                Rectangle {
                                    x: StudentService.dryRunDnd ? parent.width - width - 2 : 2
                                    y: 2
                                    width: 12
                                    height: 14
                                    color: StudentService.dryRunDnd ? win.bgBase : win.textSecondary
                                    Behavior on x { NumberAnimation { duration: 70 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudentService.setDryRunDnd(!StudentService.dryRunDnd)
                                }
                            }
                        }

                        RowLayout {
                            spacing: 4
                            Text { text: "FX"; color: win.textSecondary; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                            Rectangle {
                                readonly property bool fxOn: !StudentService.reduceMotion
                                implicitWidth: 34
                                implicitHeight: 18
                                radius: 0
                                color: fxOn ? win.paperWhite : win.matrixOff
                                border.width: 2
                                border.color: win.borderDefault
                                Rectangle {
                                    x: parent.fxOn ? parent.width - width - 2 : 2
                                    y: 2
                                    width: 12
                                    height: 14
                                    color: parent.fxOn ? win.bgBase : win.textSecondary
                                    Behavior on x { NumberAnimation { duration: 70 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudentService.setFxEnabled(StudentService.fxOverrideOff)
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: testLbl.implicitWidth + 16
                            implicitHeight: 26
                            radius: 0
                            color: win.debugPanelOpen ? win.paperWhite : (testMouse.containsMouse ? win.bgElevated : win.bgBase)
                            border.width: 2
                            border.color: win.borderDefault
                            Behavior on color { ColorAnimation { duration: 70 } }
                            Text {
                                id: testLbl
                                anchors.centerIn: parent
                                text: win.debugPanelOpen ? "ТЕСТ ▾" : "ТЕСТ ▸"
                                color: win.debugPanelOpen ? win.bgBase : win.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                            MouseArea {
                                id: testMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.debugPanelOpen = !win.debugPanelOpen
                            }
                        }

                        Rectangle {
                            implicitWidth: 28
                            implicitHeight: 26
                            radius: 0
                            color: closeMouse.containsMouse ? win.paperWhite : win.bgBase
                            border.width: 2
                            border.color: win.borderDefault
                            Behavior on color { ColorAnimation { duration: 60 } }
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: closeMouse.containsMouse ? win.bgBase : win.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 14
                                font.bold: true
                            }
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: StudentService.close()
                            }
                        }
                    }
                }

                // --- Hero Class Card with Shuchusen Speedlines ---
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 82
                    radius: 0
                    color: win.bgCard
                    border.width: win.tensionLevel >= 3 ? 3 : 2
                    border.color: win.tensionLevel >= 2 ? win.borderActive : win.borderDefault
                    clip: true

                    StudentInkFx_UI {
                        anchors.fill: parent
                        mode: "screentone"
                        corner: "topRight"
                        inkColor: win.paperWhite
                        baseOpacity: 0.14
                        step: 8
                        spreadFactor: 0.45
                        suppressed: win.tensionLevel >= 3
                    }

                    StudentInkFx_UI {
                        anchors.fill: parent
                        z: 2
                        mode: "speedlines"
                        inkColor: win.paperWhite
                        level: win.tensionLevel
                        safeMarginX: Math.min(180, Math.round(parent.width * 0.16))
                        safeMarginY: 16
                        tickSeed: win.speedSeed
                    }

                    Rectangle {
                        visible: win.tensionLevel >= 2
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 4
                        color: win.matrixOff
                        z: 4
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * win.finalProgressFrac)
                            color: win.paperWhite
                        }
                    }

                    Rectangle {
                        visible: win.tensionBadgeText !== ""
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 10
                        anchors.topMargin: 6
                        radius: 0
                        color: win.tensionLevel >= 3 ? win.paperWhite : win.bgBase
                        border.width: win.tensionLevel >= 3 ? 2 : 1
                        border.color: win.borderActive
                        implicitWidth: tLbl.implicitWidth + 12
                        implicitHeight: 18
                        z: 6
                        Text {
                            id: tLbl
                            anchors.centerIn: parent
                            text: win.tensionBadgeText
                            color: win.tensionLevel >= 3 ? win.bgBase : win.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 1.0
                        }
                    }

                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: 28
                        anchors.rightMargin: 28
                        anchors.topMargin: 8
                        anchors.bottomMargin: 8
                        z: 5

                        RowLayout {
                            anchors.fill: parent
                            spacing: 14

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8
                                    Rectangle {
                                        radius: 0
                                        color: StudentService.statusState === "in_class" ? win.paperWhite : "transparent"
                                        border.width: 2
                                        border.color: win.borderDefault
                                        implicitWidth: heroTag.implicitWidth + 12
                                        implicitHeight: 19
                                        Text {
                                            id: heroTag
                                            anchors.centerIn: parent
                                            text: StudentService.statusLabel.toUpperCase()
                                            color: StudentService.statusState === "in_class" ? win.bgBase : win.textPrimary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 0.9
                                        }
                                    }

                                    Text {
                                        visible: StudentService.activeTimeRange !== ""
                                        text: StudentService.activeTimeRange
                                        color: win.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }

                                    Text {
                                        visible: StudentService.dndActive
                                        text: "// " + win.dndCornerStamp
                                        color: win.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }

                                Text {
                                    text: StudentService.activeSubject
                                    color: win.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 18
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: StudentService.activeRoom + (StudentService.activeTeacher !== "" ? " // " + StudentService.activeTeacher : "")
                                    color: win.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            ColumnLayout {
                                Layout.alignment: Qt.AlignBottom | Qt.AlignRight
                                spacing: 0
                                Text {
                                    Layout.alignment: Qt.AlignRight
                                    text: StudentService.statusState === "in_class" ? "ОСТАЛОСЬ" : (StudentService.statusState === "upcoming" ? "ДО НАЧАЛА" : "СТАТУС")
                                    color: win.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.letterSpacing: 1.0
                                }
                                Text {
                                    Layout.alignment: Qt.AlignRight
                                    text: StudentService.countdownText
                                    color: win.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 28
                                    font.bold: true
                                    font.letterSpacing: 1.5
                                }
                            }
                        }
                    }
                }

                // --- Live Alert Banner ---
                Rectangle {
                    visible: StudentService.bannerVisible
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 0
                    color: StudentService.bannerUrgency === "critical" ? win.paperWhite : win.bgElevated
                    border.width: 2
                    border.color: win.borderActive

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        spacing: 8

                        Text {
                            text: "[" + (StudentService.bannerUrgency === "critical" ? "!" : "i") + "] " + StudentService.bannerTitle.toUpperCase()
                            color: StudentService.bannerUrgency === "critical" ? win.bgBase : win.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 0.7
                        }

                        Text {
                            text: StudentService.bannerBody
                            color: StudentService.bannerUrgency === "critical" ? win.bgInk : win.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            implicitWidth: 24
                            implicitHeight: 22
                            color: "transparent"
                            border.width: disMouse.containsMouse ? 1 : 0
                            border.color: StudentService.bannerUrgency === "critical" ? win.bgBase : win.borderDefault
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: StudentService.bannerUrgency === "critical" ? win.bgBase : win.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                font.bold: true
                            }
                            MouseArea {
                                id: disMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: StudentService.dismissBanner()
                            }
                        }
                    }
                }

                // --- Collapsible Time Debug Strip ---
                Rectangle {
                    visible: win.debugPanelOpen
                    Layout.fillWidth: true
                    implicitHeight: dbgCol.implicitHeight + 12
                    radius: 0
                    color: win.bgCard
                    border.width: 2
                    border.color: win.borderDefault
                    z: 15

                    ColumnLayout {
                        id: dbgCol
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                implicitWidth: 78
                                implicitHeight: 22
                                color: !StudentService.debugMode ? win.paperWhite : win.bgBase
                                border.width: !StudentService.debugMode ? 2 : 1
                                border.color: win.borderDefault
                                Text {
                                    anchors.centerIn: parent
                                    text: "РЕАЛЬНОЕ"
                                    color: !StudentService.debugMode ? win.bgBase : win.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudentService.setDebugMode(false)
                                }
                            }

                            Rectangle {
                                implicitWidth: 84
                                implicitHeight: 22
                                color: StudentService.debugMode ? win.paperWhite : win.bgBase
                                border.width: StudentService.debugMode ? 2 : 1
                                border.color: win.borderDefault
                                Text {
                                    anchors.centerIn: parent
                                    text: "СИМУЛЯЦИЯ"
                                    color: StudentService.debugMode ? win.bgBase : win.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudentService.setDebugMode(true)
                                }
                            }

                            Text { text: "ЦЕЛЬ:"; color: win.textSecondary; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 22
                                color: win.bgBase
                                border.width: 1
                                border.color: win.debugClassMenuOpen ? win.borderActive : win.borderMuted

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    Text {
                                        text: win.selectedDebugClassLabel
                                        color: win.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text { text: win.debugClassMenuOpen ? "▴" : "▾"; color: win.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10 }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.debugClassMenuOpen = !win.debugClassMenuOpen
                                }

                                Rectangle {
                                    visible: win.debugClassMenuOpen
                                    anchors.top: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: Math.min(130, StudentService.scheduleList.length * 24 + 4)
                                    color: win.bgBase
                                    border.width: 2
                                    border.color: win.borderActive
                                    z: 45

                                    ListView {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        clip: true
                                        model: StudentService.scheduleList
                                        delegate: Rectangle {
                                            id: dbgOpt
                                            required property var modelData
                                            width: ListView.view.width
                                            height: 24
                                            color: dbgOptM.containsMouse ? win.paperWhite : win.bgBase
                                            Text {
                                                anchors.fill: parent
                                                anchors.leftMargin: 6
                                                anchors.rightMargin: 6
                                                verticalAlignment: Text.AlignVCenter
                                                text: dbgOpt.modelData.subject || ""
                                                color: dbgOptM.containsMouse ? win.bgBase : win.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                            MouseArea {
                                                id: dbgOptM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    win.debugClassId = dbgOpt.modelData.id;
                                                    win.debugClassMenuOpen = false;
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                implicitWidth: rstAlertLbl.implicitWidth + 12
                                implicitHeight: 22
                                color: rstAlertM.containsMouse ? win.paperWhite : win.bgBase
                                border.width: 1
                                border.color: win.borderMuted
                                Text {
                                    id: rstAlertLbl
                                    anchors.centerIn: parent
                                    text: "СБРОС АЛЕРТОВ"
                                    color: rstAlertM.containsMouse ? win.bgBase : win.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                                MouseArea {
                                    id: rstAlertM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudentService.resetAlertDedup()
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                model: [
                                    { key: "before_start_16", label: "-16 мин до начала" },
                                    { key: "before_start_5", label: "-5 мин до начала" },
                                    { key: "class_start", label: "Начало пары" },
                                    { key: "before_end_15", label: "15 мин до конца" },
                                    { key: "before_end_10", label: "10 мин до конца" },
                                    { key: "before_end_5", label: "5 мин до конца" },
                                    { key: "class_end", label: "Конец пары" }
                                ]
                                delegate: Rectangle {
                                    id: jumpBtn
                                    required property var modelData
                                    implicitWidth: jumpTxt.implicitWidth + 14
                                    implicitHeight: 22
                                    color: jumpM.containsMouse ? win.paperWhite : win.bgBase
                                    border.width: 1
                                    border.color: jumpM.containsMouse ? win.borderActive : win.borderDefault
                                    Behavior on color { ColorAnimation { duration: 60 } }
                                    Text {
                                        id: jumpTxt
                                        anchors.centerIn: parent
                                        text: jumpBtn.modelData.label
                                        color: jumpM.containsMouse ? win.bgBase : win.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                    MouseArea {
                                        id: jumpM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: StudentService.jumpToPreset(win.selectedDebugClassId, jumpBtn.modelData.key)
                                    }
                                }
                            }
                        }
                    }
                }

                // --- Main Two-Column Editorial Spread ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            Repeater {
                                model: [
                                    "CH.01 РАСПИСАНИЕ",
                                    "CH.02 КОНСПЕКТЫ",
                                    "CH.03 ЖУРНАЛ (" + StudentService.alertLog.length + ")"
                                ]
                                delegate: Rectangle {
                                    id: tabBtn
                                    required property string modelData
                                    required property int index
                                    readonly property bool sel: win.activeTab === tabBtn.index
                                    implicitWidth: tabTxt.implicitWidth + 20
                                    implicitHeight: 28
                                    color: tabBtn.sel ? win.paperWhite : (tabM.containsMouse ? win.bgElevated : win.bgBase)
                                    border.width: 2
                                    border.color: tabBtn.sel ? win.borderActive : win.borderDefault
                                    Behavior on color { ColorAnimation { duration: 70 } }
                                    Text {
                                        id: tabTxt
                                        anchors.centerIn: parent
                                        text: tabBtn.modelData
                                        color: tabBtn.sel ? win.bgBase : win.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                    }
                                    MouseArea {
                                        id: tabM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.activeTab = tabBtn.index
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        StackLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            currentIndex: win.activeTab

                            StudentSchedule_UI {}

                            StudentNotes_UI {}

                            Rectangle {
                                color: win.bgCard
                                radius: 0
                                border.width: 2
                                border.color: win.borderDefault
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 7

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "ALERT // DND LOG"
                                            color: win.textPrimary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 12
                                            font.bold: true
                                            font.letterSpacing: 1.0
                                            Layout.fillWidth: true
                                        }
                                        Rectangle {
                                            implicitWidth: 74
                                            implicitHeight: 24
                                            color: clrLogM.containsMouse ? win.paperWhite : win.bgBase
                                            border.width: 1
                                            border.color: win.borderMuted
                                            Text {
                                                anchors.centerIn: parent
                                                text: "ОЧИСТИТЬ"
                                                color: clrLogM.containsMouse ? win.bgBase : win.textSecondary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                font.bold: true
                                            }
                                            MouseArea {
                                                id: clrLogM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: StudentService.clearAlertLog()
                                            }
                                        }
                                    }

                                    ListView {
                                        id: logList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        spacing: 5
                                        model: StudentService.alertLog

                                        delegate: Rectangle {
                                            id: logRow
                                            required property var modelData
                                            readonly property bool isCrit: logRow.modelData.urgency === "critical"
                                            width: logList.width
                                            implicitHeight: logCol.implicitHeight + 10
                                            color: logRow.isCrit ? win.bgElevated : win.bgBase
                                            border.width: logRow.isCrit ? 2 : 1
                                            border.color: logRow.isCrit ? win.borderActive : win.borderMuted

                                            Rectangle {
                                                visible: logRow.isCrit
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: 4
                                                color: win.paperWhite
                                            }

                                            ColumnLayout {
                                                id: logCol
                                                anchors.fill: parent
                                                anchors.leftMargin: logRow.isCrit ? 10 : 6
                                                anchors.rightMargin: 6
                                                anchors.topMargin: 5
                                                anchors.bottomMargin: 5
                                                spacing: 2

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6
                                                    Text { text: logRow.modelData.time || ""; color: win.textSecondary; font.family: Theme.fontMono; font.pixelSize: 9 }
                                                    Text {
                                                        text: logRow.modelData.title || ""
                                                        color: win.textPrimary
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                                Text {
                                                    text: logRow.modelData.body || ""
                                                    color: win.textSecondary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 10
                                                    wrapMode: Text.WrapAnywhere
                                                    Layout.fillWidth: true
                                                }
                                            }
                                        }

                                        Text {
                                            visible: logList.count === 0
                                            anchors.centerIn: parent
                                            text: "EMPTY // ПОПРОБУЙТЕ «ТЕСТ ВРЕМЕНИ»"
                                            color: win.textSecondary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Right column: Hourglass + compact feed
                    ColumnLayout {
                        Layout.preferredWidth: 268
                        Layout.fillHeight: true
                        spacing: 8

                        StudentHourglass_UI {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 396
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: win.bgCard
                            border.width: 2
                            border.color: win.borderDefault
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 4

                                Text {
                                    text: "FEED // LATEST"
                                    color: win.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 1.0
                                }
                                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: win.borderMuted }

                                ListView {
                                    id: miniLog
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    spacing: 3
                                    model: StudentService.alertLog.slice(0, 4)

                                    delegate: RowLayout {
                                        id: miniRow
                                        required property var modelData
                                        width: miniLog.width
                                        spacing: 5
                                        Text { text: miniRow.modelData.time || ""; color: win.textSecondary; font.family: Theme.fontMono; font.pixelSize: 9 }
                                        Text {
                                            text: miniRow.modelData.title || ""
                                            color: win.textPrimary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: miniRow.modelData.urgency === "critical"
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Text {
                                        visible: miniLog.count === 0
                                        anchors.centerIn: parent
                                        text: "NO EVENTS"
                                        color: win.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                }
                            }
                        }
                    }
                }

                // --- Editorial Footer ---
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "VOL.01 // STUDENT INK CUT"
                        color: win.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.letterSpacing: 1.2
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: StudentService.dndActive
                        text: win.dndCornerStamp
                        color: win.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 1.0
                    }

                    Text {
                        text: "BACKEND: NOTIFSERVICE // FX: " + (StudentService.reduceMotion ? "OFF" : "ON")
                        color: win.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.letterSpacing: 0.8
                    }
                }
            }
        }
    }
}

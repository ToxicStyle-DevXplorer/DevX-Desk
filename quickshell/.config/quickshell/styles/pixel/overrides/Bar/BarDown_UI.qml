pragma ComponentBehavior: Bound
import QtQuick
import "../../../../services"

Item {
    id: bottomIsland
    required property var barWindow
    readonly property var ui: barWindow.ui

    readonly property bool osdMode: SystemState.osdVisible
    readonly property bool layoutOsd: osdMode && SystemState.osdType === "layout"
    readonly property bool isOverheated: SystemState.cpuTemp >= 85
    readonly property string batStatusLower: String(SystemState.batteryStatus || "").toLowerCase()
    readonly property bool isLowBattery: SystemState.hasBattery
                                         && SystemState.batteryPercent <= 15
                                         && batStatusLower !== "charging"
                                         && batStatusLower !== "full"
    readonly property bool hasNotifService: typeof NotifService !== "undefined"
    readonly property int notifCount: (hasNotifService
                                       && NotifService.history
                                       && typeof NotifService.history.count === "number")
        ? NotifService.history.count
        : 0
    readonly property bool dndActive: hasNotifService && NotifService.dndEnabled === true
    readonly property bool containsPointer: plaqueHover.hovered
    readonly property bool isVisibleOnScreen: barWindow.shown || osdMode

    property string clipMiniStatus: ""

    function triggerClipNotice(label: string): void {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
    }

    function toggleCc(): void {
        if (typeof SystemState.toggleControlCenter === "function") {
            SystemState.toggleControlCenter();
        } else {
            SystemState.controlCenterOpen = !SystemState.controlCenterOpen;
        }
    }

    function openCcNotifs(): void {
        if (typeof SystemState.openControlCenterTab === "function") {
            SystemState.openControlCenterTab("notifs");
        } else {
            toggleCc();
        }
    }

    Component.onDestruction: {
        clipStatusTimer.stop();
    }

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: bottomIsland.clipMiniStatus = ""
    }

    // =========================================================================
    // КАСТОМНЫЕ 1px ПИКСЕЛЬ-АРТ СПРАЙТЫ
    // =========================================================================
    readonly property var sprSpeakerOn: [
        "......OO.....",
        ".....OMO..O..",
        "....OMMO...O.",
        ".OOOMMMO.O..O",
        ".ORMMMMO..O.O",
        ".OMMMMMO..O.O",
        ".OMMMMMO..O.O",
        ".ODDDMMO.O..O",
        ".OOODMMO...O.",
        ".....ODO..O..",
        "......OO....."
    ]

    readonly property var sprSpeakerMute: [
        "......OO......",
        ".....OMO......",
        "....OMMO......",
        ".OOOMMMO.O...O",
        ".ORMMMMO..O.O.",
        ".OMMMMMO...O..",
        ".OMMMMMO..O.O.",
        ".ODDDMMO.O...O",
        ".OOODMMO......",
        ".....ODO......",
        "......OO......"
    ]

    readonly property var sprBellDnd: [
        ".....OOO...S.",
        "....ORMMO.S..",
        "...ORMMMMOS..",
        "...OMMMMOSO..",
        "...OMMMOSMO..",
        "...OMMOSMMO..",
        "..OMMOSMMMO..",
        "..OMOSMMMMO..",
        ".ODOSDDDDDDO.",
        ".OOSOOOOOOOO.",
        "..S..ODO.....",
        ".S....O......",
        "............."
    ]

    readonly property var sprWifi: [
        "...IIIIIIIII...",
        ".IIISSSSSSSIII.",
        "II...........II",
        "....IIIIIII....",
        "..IIISSSSSIII..",
        "...............",
        ".....IIIII.....",
        "....ISSSSSI....",
        "......III......",
        "......ISI......",
        "......III......"
    ]

    readonly property var sprBluetooth: [
        "...OO....",
        "...OBO...",
        "...OBBO..",
        "O..OB.BO.",
        ".O.OB..BO",
        "..OOB.BO.",
        "...OBBO..",
        "..OOB.BO.",
        ".O.OB..BO",
        "O..OB.BO.",
        "...OBBO..",
        "...OBO...",
        "...OO...."
    ]

    readonly property var sprBolt: [
        "......OOOO.",
        ".....OGGLO.",
        "....OGGLO..",
        "...OGGLO...",
        "..OGGLOOOO.",
        ".OGGGGGGLO.",
        ".ODDDGGLO..",
        "....OGGLO..",
        "...OGGDO...",
        "..OGGDO....",
        ".OGGDO.....",
        ".ODDO......",
        ".OOO......."
    ]

    readonly property var sprLeaf: [
        ".......OOO.",
        ".....OOMLO.",
        "....OMLLMO.",
        "...OMLVMMO.",
        "..OMLVMMDO.",
        ".OMLVMMDSO.",
        ".OMVMMDSO..",
        ".OMVMDSO...",
        ".OVMDDO....",
        ".OVOOO.....",
        "OV.........",
        "O.........."
    ]

    readonly property var sprScale: [
        ".....OOO.....",
        "..OOOOGGOOO..",
        ".OGGGGGGGGGO.",
        ".O.O..G..O.O.",
        "O..O..G..O..O",
        "OOOO..G..OOOO",
        "ODDO..G..ODDO",
        ".OO...G...OO.",
        "......G......",
        "....OOGOO....",
        "...OGGGGGO...",
        "...OOOOOOO..."
    ]

    readonly property var sprPicture: [
        "OOOOOOOOOOOOOOO",
        "OLLLLLLLLLLLLGO",
        "OGSSSSSSSSSSSGO",
        "OGSSYYSSSSSSSGO",
        "OGSSYYSSSTSSSGO",
        "OGSSSSSSTTTTSGO",
        "OGSSTTTTPTPTTGO",
        "OGTTTPTTPPPPPGO",
        "OGGGGGGGGGGGGGO",
        "ODDDDDDDDDDDDDO",
        "OOOOOOOOOOOOOOO"
    ]

    readonly property var sprLink: [
        ".OOOOO..OOOOO",
        "OLLLLLOOLMMMO",
        "O.O..OO.O..OO",
        "O.O.OOOOO..OO",
        "O.O..OO.O..OO",
        "ODDDDDDODDDDO",
        ".OOOOO..OOOOO"
    ]

    readonly property var sprScroll: [
        ".OOOOOOOOO.",
        "OLLLLLLLLOO",
        "OLMMMMMMLDO",
        "OLMIIIIMLDO",
        "OLMMMMMMLDO",
        "OLMIIIIMLDO",
        "OLMMMMMMLDO",
        "OLMIIMMLMDO",
        "OLMMMMMMLDO",
        "ODDDDDDDDDO",
        ".OOOOOOOOO."
    ]

    readonly property var sprQuill: [
        "........OOOO",
        "......OOMMLO",
        ".....OMLLMLO",
        "....OMMLMMDO",
        "...OMMVMMDO.",
        "...OMVMDDDO.",
        "..OMVMDDO...",
        "..OVMDOO....",
        ".OVDOO......",
        ".OVO........",
        "OVO.........",
        "OO.........."
    ]

    readonly property var sprLock: [
        "..OOOOO..",
        ".O.SSS.O.",
        ".O.....O.",
        "OOOOOOOOO",
        "OLLGGGLDO",
        "OGGGDGGDO",
        "OGGGOGGDO",
        "OGGGOGGDO",
        "OGGGGGGDO",
        "ODDDDDDDO",
        "OOOOOOOOO"
    ]

    readonly property var sprMic: [
        "..OOOOO..",
        "..OLLLO..",
        "..OMMMO..",
        "O.OMMMO.O",
        "O.ODDDO.O",
        "O..OOO..O",
        ".OOOOOOO.",
        "...O.O...",
        "...OOO...",
        "..OOOOO..",
        "........."
    ]

    readonly property var sprCam: [
        "OOOOOOOO.....",
        "OLLMMMOO...OO",
        "OMMMMMOO..OMO",
        "OMMOOOMOOOMMO",
        "OMMOMOMOOOMMO",
        "OMMOOOMOOOMMO",
        "ODDDDDDO..ODO",
        "ODDDDDDO...OO",
        "OOOOOOOO....."
    ]

    readonly property var sprCaps: [
        "....O....",
        "...OLO...",
        "..OGGGO..",
        ".OGGGGGO.",
        "OOGGGGGOO",
        "..OGDGO..",
        "..OGDGO..",
        "..ODDDO..",
        "..OOOOO.."
    ]

    readonly property var sprOsdSun: [
        "......O......",
        ".O....L....O.",
        "..L..OOO..L..",
        "....OGGGO....",
        "...OGGRGGO...",
        "...OGGGGGO...",
        "OL.OGGGGGO.LO",
        "...OGGGGGO...",
        "...OMMMMDO...",
        "....ODDDO....",
        "..L..OOO..L..",
        ".O....L....O.",
        "......O......"
    ]

    readonly property var sprOsdKb: [
        "OOOOOOOOOOOOOOO",
        "OLLMMMMMMMMMMDO",
        "OM.O.O.O.O.O.DO",
        "OMMMMMMMMMMMMDO",
        "OM.O.O.O.O.O.DO",
        "OMMMMMMMMMMMMDO",
        "OM..OOOOOOO..DO",
        "ODDDDDDDDDDDDDO",
        "OOOOOOOOOOOOOOO"
    ]

    // Объёмная багровая сургучная печать 22x22
    function drawWaxSeal(ctx: var, cw: real, ch: real): void {
        ctx.reset();
        ctx.imageSmoothingEnabled = false;
        const u = bottomIsland.ui;
        const sz = 22;
        const ox = Math.floor((cw - sz) / 2);
        const oy = Math.floor((ch - sz) / 2);
        const cx = 10.5;
        const cy = 10.5;
        const innerWax = u.isDark ? "#87211d" : "#8c201d";

        for (let y = 0; y < sz; y++) {
            for (let x = 0; x < sz; x++) {
                const d = Math.hypot(x - cx, y - cy);
                if (d > 10.6) continue;
                let col = u.pxOutline;
                if (d <= 9.4) {
                    if (d > 7.2) {
                        const diag = x + y;
                        col = diag < 17 ? u.pxRedLight : (diag > 25 ? u.pxRedDark : u.pxRedBadge);
                    } else if (d > 6.2) {
                        const diag = x + y;
                        col = diag < 20 ? u.pxRedDark : u.pxRedLight;
                    } else {
                        col = innerWax;
                    }
                }
                ctx.fillStyle = col;
                ctx.fillRect(ox + x, oy + y, 1, 1);
            }
        }
        ctx.fillStyle = "#f28f85";
        ctx.fillRect(ox + 6, oy + 3, 2, 1);
        ctx.fillRect(ox + 5, oy + 4, 1, 1);
        ctx.fillRect(ox + 4, oy + 6, 1, 1);
    }

    function drawPixelIcon(ctx: var, cw: real, ch: real, kind: string, active: bool): void {
        ctx.reset();
        ctx.imageSmoothingEnabled = false;
        const u = bottomIsland.ui;
        let spr = null;
        let pal = null;

        if (kind === "speakerOn") {
            spr = sprSpeakerOn;
            pal = { "O": u.pxOutline, "R": u.pxRedLight, "M": u.pxRedBadge, "D": u.pxRedDark };
        } else if (kind === "speakerMute") {
            spr = sprSpeakerMute;
            pal = { "O": u.pxOutline, "R": u.pxRedLight, "M": u.pxRedBadge, "D": u.pxRedDark };
        } else if (kind === "bellDnd") {
            spr = sprBellDnd;
            pal = { "O": u.pxOutline, "R": u.pxRedLight, "M": u.pxRedBadge, "D": u.pxRedDark, "S": "#f28f85" };
        } else if (kind === "wifi") {
            spr = sprWifi;
            pal = active
                  ? { "I": u.pxInk, "S": u.pxInkDim }
                  : { "I": u.pxInkDim, "S": u.pxParchmentShade };
        } else if (kind === "bt") {
            spr = sprBluetooth;
            pal = active
                  ? { "O": u.pxBlueBt, "B": u.pxBlueSky }
                  : { "O": u.pxInkDim, "B": u.pxParchmentShade };
        } else if (kind === "bolt") {
            spr = sprBolt;
            pal = { "O": u.pxOutline, "L": u.pxGoldRim, "G": u.pxGoldLight, "D": u.pxGoldDark };
        } else if (kind === "leaf") {
            spr = sprLeaf;
            pal = { "O": u.pxOutline, "L": u.pxLeafLight, "M": u.pxLeafGreen, "S": u.pxMoss, "D": u.pxLeafDark, "V": u.pxBranch };
        } else if (kind === "scale") {
            spr = sprScale;
            pal = { "O": u.pxOutline, "G": u.pxBorderGold, "D": u.pxGoldShadow };
        } else if (kind === "picture") {
            spr = sprPicture;
            pal = {
                "O": u.pxOutline, "L": u.pxGoldRim, "G": u.pxBorderGold, "D": u.pxGoldShadow,
                "S": u.pxBlueSky, "Y": u.pxGoldLight, "T": u.pxLeafGreen, "P": u.pxLeafDark
            };
        } else if (kind === "link") {
            spr = sprLink;
            pal = { "O": u.pxOutline, "L": u.pxGoldLight, "M": u.pxAmber, "D": u.pxGoldShadow };
        } else if (kind === "scroll") {
            spr = sprScroll;
            pal = {
                "O": u.pxOutline, "L": u.pxParchmentLight, "M": u.pxParchment,
                "D": u.pxBorderGold, "I": u.pxInkDim
            };
        } else if (kind === "quill") {
            spr = sprQuill;
            pal = {
                "O": u.pxOutline, "L": u.pxLeafLight, "M": u.pxLeafGreen,
                "D": u.pxLeafDark, "V": u.pxBranch
            };
        } else if (kind === "lock") {
            spr = sprLock;
            pal = { "O": u.pxOutline, "S": u.pxBlueBt, "L": u.pxGoldRim, "G": u.pxBorderGold, "D": u.pxGoldShadow };
        } else if (kind === "mic") {
            spr = sprMic;
            pal = { "O": u.pxOutline, "L": u.pxGoldLight, "M": u.pxOrangeBadge, "D": u.pxRedDark };
        } else if (kind === "cam") {
            spr = sprCam;
            pal = { "O": u.pxOutline, "L": u.pxGoldLight, "M": u.pxOrangeBadge, "D": u.pxRedDark };
        } else if (kind === "caps") {
            spr = sprCaps;
            pal = { "O": u.pxOutline, "L": u.pxGoldRim, "G": u.pxGoldBg, "D": u.pxGoldDark };
        } else if (kind === "osdSun") {
            spr = sprOsdSun;
            pal = { "O": u.pxOutline, "L": u.pxGoldRim, "R": "#fffbe0", "G": u.pxGoldLight, "M": u.pxGoldBg, "D": u.pxGoldDark };
        } else if (kind === "osdKb") {
            spr = sprOsdKb;
            pal = { "O": u.pxOutline, "L": u.pxParchmentLight, "M": u.pxParchmentShade, "D": u.pxBorderGold };
        }

        if (!spr || !pal) return;
        const sw = spr[0].length;
        const sh = spr.length;
        const ox = Math.floor((cw - sw) / 2);
        const oy = Math.floor((ch - sh) / 2);
        u.drawSprite(ctx, spr, ox, oy, pal, false, false, 1);

        if (kind === "wifi" && !active) {
            for (let i = 0; i < 9; i++) {
                ctx.fillStyle = u.pxOutline;
                ctx.fillRect(ox + 3 + i, oy + 1 + i, 2, 1);
                ctx.fillStyle = u.pxRedLight;
                ctx.fillRect(ox + 3 + i, oy + 1 + i, 1, 1);
            }
        }
    }

    anchors.right: parent.right
    anchors.rightMargin: Math.max(0, barWindow.barMargin - 4)
    y: isVisibleOnScreen ? 0 : barWindow.hiddenY
    width: Math.max(150, contentRow.implicitWidth + 60)
    height: barWindow.plaqueCanvasH

    Behavior on y {
        enabled: !bottomIsland.ui.perfMode
        NumberAnimation { duration: bottomIsland.ui.uiDur(210); easing.type: bottomIsland.ui.uiEaseStd }
    }
    Behavior on width {
        enabled: !bottomIsland.ui.perfMode
        NumberAnimation { duration: bottomIsland.ui.uiDur(180); easing.type: bottomIsland.ui.uiEaseStd }
    }

    SequentialAnimation on opacity {
        running: bottomIsland.isVisibleOnScreen && (bottomIsland.isOverheated || bottomIsland.isLowBattery) && !bottomIsland.ui.perfMode
        loops: Animation.Infinite
        onRunningChanged: if (!running) bottomIsland.opacity = 1.0
        NumberAnimation { to: 0.78; duration: 520; easing.type: Easing.InOutQuad }
        NumberAnimation { to: 1.00; duration: 520; easing.type: Easing.InOutQuad }
    }

    Canvas {
        id: plaqueBg
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        readonly property bool darkFlag: bottomIsland.ui.isDark
        onDarkFlagChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: bottomIsland.ui.paintOrnatePlaque(getContext("2d"), width, height, "right")
    }

    Item {
        id: plaqueBodyZone
        x: bottomIsland.barWindow.plaquePadX
        y: bottomIsland.barWindow.plaqueBodyY
        width: Math.max(40, parent.width - bottomIsland.barWindow.plaquePadX * 2)
        height: bottomIsland.barWindow.plaqueBodyH

        HoverHandler { id: plaqueHover }

        WheelHandler {
            target: plaqueBodyZone
            acceptedModifiers: Qt.NoModifier | Qt.ShiftModifier
            onWheel: function(event) {
                const step = (event.angleDelta.y > 0) ? 5 : -5;
                if (event.modifiers & Qt.ShiftModifier) {
                    const curB = SystemState.brightness;
                    if ((step > 0 && curB >= 100) || (step < 0 && curB <= 0)) {
                        SystemState.showOsd("brightness");
                        return;
                    }
                    SystemState.setBrightnessPercent(Math.max(0, Math.min(100, curB + step)));
                    SystemState.showOsd("brightness");
                } else {
                    const curV = SystemState.volume;
                    if ((step > 0 && curV >= 100) || (step < 0 && curV <= 0)) {
                        SystemState.showOsd("volume");
                        return;
                    }
                    SystemState.setVolumePercent(Math.max(0, Math.min(100, curV + step)));
                    SystemState.showOsd("volume");
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            z: 2
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            pressAndHoldInterval: 500

            property bool held: false

            onPressed: held = false
            onCanceled: held = false

            onPressAndHold: function(mouse) {
                if (mouse.button !== Qt.LeftButton || mouse.modifiers !== Qt.NoModifier) return;
                held = true;
                if (bottomIsland.hasNotifService && typeof NotifService.toggleDnd === "function") {
                    NotifService.toggleDnd();
                }
            }

            onClicked: function(mouse) {
                if (held) { held = false; return; }
                const ctrl = (mouse.modifiers & Qt.ControlModifier) !== 0;
                const shift = (mouse.modifiers & Qt.ShiftModifier) !== 0;

                if (ctrl && shift && mouse.button === Qt.MiddleButton) { bottomIsland.barWindow.wipeClipboard(); return; }
                if (ctrl && !shift && mouse.button === Qt.LeftButton) { bottomIsland.barWindow.copySystemSnapshot(); return; }
                if (shift && !ctrl && mouse.button === Qt.LeftButton) { bottomIsland.barWindow.searchPrimary(); return; }
                if (shift && !ctrl && mouse.button === Qt.MiddleButton) { bottomIsland.barWindow.copyAccentHex(); return; }
                if (shift && !ctrl && mouse.button === Qt.RightButton) { bottomIsland.barWindow.appendClipInbox(); return; }

                // ЛКМ — вызов/скрытие Control Center, ПКМ — Dashboard, СКМ — Mute
                if (mouse.button === Qt.LeftButton) bottomIsland.toggleCc();
                else if (mouse.button === Qt.MiddleButton) SystemState.toggleMute();
                else if (mouse.button === Qt.RightButton) SystemState.toggleDashboard();
            }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 7
            z: 10

            // --- ЗАПИСЬ ЭКРАНА ---
            Item {
                anchors.verticalCenter: parent.verticalCenter
                visible: SystemState.isRecording
                width: recInnerRow.implicitWidth
                height: 20

                Row {
                    id: recInnerRow
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        id: recDot
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8
                        height: 8
                        radius: 4
                        color: bottomIsland.ui.pxRedBadge
                        border.width: 1
                        border.color: bottomIsland.ui.pxOutline

                        SequentialAnimation on opacity {
                            running: SystemState.isRecording && bottomIsland.isVisibleOnScreen && !bottomIsland.ui.perfMode
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) recDot.opacity = 1.0
                            NumberAnimation { to: 0.30; duration: 520 }
                            NumberAnimation { to: 1.00; duration: 520 }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: SystemState.formatTimeSec(SystemState.recordingSeconds)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: bottomIsland.ui.uiFontMono
                        font.pixelSize: bottomIsland.ui.fs9
                        font.bold: true
                        color: bottomIsland.ui.pxRedBadge
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.toggleScreenRecord()
                }
            }

            // --- OSD: РАСКЛАДКА ---
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: bottomIsland.layoutOsd

                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 17
                    height: 11
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "osdKb", true)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SystemState.layout
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs12
                    font.bold: true
                    color: bottomIsland.ui.pxInk
                }
            }

            // --- OSD: ГОРИЗОНТАЛЬНЫЙ ПИКСЕЛЬНЫЙ ПОЛЗУНОК ГРОМКОСТИ / ЯРКОСТИ ---
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                visible: bottomIsland.osdMode && !bottomIsland.layoutOsd

                Canvas {
                    id: osdIconCanvas
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 15
                    renderStrategy: Canvas.Cooperative
                    readonly property string iconKind: SystemState.osdType === "volume"
                                                       ? ((SystemState.muted || SystemState.volume === 0) ? "speakerMute" : "speakerOn")
                                                       : "osdSun"
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onIconKindChanged: if (visible) requestPaint()
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, osdIconCanvas.iconKind, true)
                }

                Rectangle {
                    id: osdTrack
                    anchors.verticalCenter: parent.verticalCenter
                    width: 96
                    height: 12
                    color: bottomIsland.ui.pxOutline

                    readonly property real pct: Math.max(0, Math.min(100,
                        SystemState.osdType === "volume"
                        ? (SystemState.muted ? 0 : SystemState.volume)
                        : SystemState.brightness))

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        color: bottomIsland.ui.pxParchmentShade
                        border.width: 1
                        border.color: bottomIsland.ui.pxBorderOuter

                        Rectangle {
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 1 }
                            width: Math.max(0, Math.round((parent.width - 2) * osdTrack.pct / 100.0))
                            color: SystemState.osdType === "volume" ? bottomIsland.ui.pxEmerald : bottomIsland.ui.pxGoldBg

                            Rectangle {
                                anchors { top: parent.top; left: parent.left; right: parent.right }
                                height: 2
                                color: SystemState.osdType === "volume" ? bottomIsland.ui.pxEmeraldLight : bottomIsland.ui.pxGoldLight
                            }
                            Rectangle {
                                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                                height: 1
                                color: SystemState.osdType === "volume" ? bottomIsland.ui.pxEmeraldDark : bottomIsland.ui.pxGoldDark
                            }
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SystemState.osdType === "volume"
                          ? (SystemState.muted ? "MUTE" : SystemState.volume + "%")
                          : (SystemState.brightness + "%")
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs10
                    font.bold: true
                    color: bottomIsland.ui.pxInk
                }
            }

            // --- ОСНОВНОЙ РЯД СТАТУСОВ ---
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                visible: !bottomIsland.osdMode

                // 1. Багровая сургучная печать уведомлений (4 / 9+)
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    visible: bottomIsland.notifCount > 0
                    scale: waxMouse.pressed ? 0.92 : 1.0

                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: bottomIsland.ui.isDark
                        onDarkFlagChanged: if (visible) requestPaint()
                        onVisibleChanged: if (visible) requestPaint()
                        Component.onCompleted: if (visible) requestPaint()
                        onPaint: bottomIsland.drawWaxSeal(getContext("2d"), width, height)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: bottomIsland.notifCount > 9 ? "9+" : String(bottomIsland.notifCount)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: bottomIsland.ui.uiFontMono
                        font.pixelSize: bottomIsland.notifCount > 9 ? bottomIsland.ui.fs8 : bottomIsland.ui.fs10
                        font.bold: true
                        color: "#fff9ec"
                    }

                    MouseArea {
                        id: waxMouse
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.MiddleButton) {
                                if (bottomIsland.hasNotifService && typeof NotifService.clearHistory === "function") {
                                    NotifService.clearHistory();
                                }
                            } else if (mouse.button === Qt.RightButton) {
                                if (SystemState.controlCenterOpen) {
                                    SystemState.controlCenterOpen = false;
                                } else {
                                    bottomIsland.openCcNotifs();
                                }
                            } else if (mouse.button === Qt.LeftButton) {
                                bottomIsland.openCcNotifs();
                            }
                        }
                    }
                }

                // 2. Перечёркнутый колокольчик DND
                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: bottomIsland.dndActive
                    width: 15
                    height: 15
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "bellDnd", true)
                }

                // 3. Багровый динамик Mute
                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SystemState.muted
                    width: 16
                    height: 13
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "speakerMute", true)
                }

                // 4. Wi-Fi
                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 17
                    height: 13
                    renderStrategy: Canvas.Cooperative
                    readonly property bool wifiOn: SystemState.wifiEnabled
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onWifiOnChanged: if (visible) requestPaint()
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "wifi", wifiOn)
                }

                // 5. Bluetooth
                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 11
                    height: 15
                    opacity: SystemState.btEnabled ? 1.0 : 0.48
                    renderStrategy: Canvas.Cooperative
                    readonly property bool btOn: SystemState.btEnabled
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onBtOnChanged: if (visible) requestPaint()
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "bt", btOn)
                }

                // 6. Профиль питания
                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 15
                    height: 15
                    renderStrategy: Canvas.Cooperative
                    readonly property string pKind: SystemState.powerProfile === "performance" ? "bolt"
                                                  : (SystemState.powerProfile === "power-saver" ? "leaf" : "scale")
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onPKindChanged: if (visible) requestPaint()
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, pKind, true)
                }

                // 7. Буфер обмена
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: bottomIsland.barWindow.clipType !== "empty" || bottomIsland.clipMiniStatus !== ""
                    width: bottomIsland.clipMiniStatus !== "" ? (clipBadge.implicitWidth + 2) : 17
                    height: 16

                    Canvas {
                        visible: bottomIsland.clipMiniStatus === ""
                        anchors.centerIn: parent
                        width: 17
                        height: 13
                        renderStrategy: Canvas.Cooperative
                        readonly property string cKind: bottomIsland.barWindow.clipType === "image" ? "picture"
                                                      : (bottomIsland.barWindow.clipType === "link" ? "link" : "scroll")
                        readonly property bool darkFlag: bottomIsland.ui.isDark
                        onCKindChanged: if (visible) requestPaint()
                        onDarkFlagChanged: if (visible) requestPaint()
                        onVisibleChanged: if (visible) requestPaint()
                        Component.onCompleted: if (visible) requestPaint()
                        onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, cKind, true)
                    }

                    Rectangle {
                        id: clipBadge
                        visible: bottomIsland.clipMiniStatus !== ""
                        anchors.centerIn: parent
                        implicitWidth: clipBadgeTxt.implicitWidth + 6
                        height: 15
                        color: bottomIsland.ui.pxGoldBg
                        border.width: 1
                        border.color: bottomIsland.ui.pxOutline

                        Text {
                            id: clipBadgeTxt
                            anchors.centerIn: parent
                            text: bottomIsland.clipMiniStatus
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: bottomIsland.ui.uiFontMono
                            font.pixelSize: bottomIsland.ui.fs8
                            font.bold: true
                            color: bottomIsland.ui.pxOutline
                        }
                    }
                }

                // 8. VPN / Mic / Cam / CapsLock / Git-перо
                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SystemState.vpnActive
                    width: 11
                    height: 13
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "lock", true)
                }

                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SystemState.micActive
                    width: 11
                    height: 13
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "mic", true)
                }

                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SystemState.camActive
                    width: 15
                    height: 11
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "cam", true)
                }

                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SystemState.capsLockOn
                    width: 11
                    height: 11
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "caps", true)
                }

                Canvas {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SystemState.gitDirty
                    width: 14
                    height: 14
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: bottomIsland.ui.isDark
                    onDarkFlagChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: if (visible) requestPaint()
                    onPaint: bottomIsland.drawPixelIcon(getContext("2d"), width, height, "quill", true)
                }

                // 9. Глянцевая пиксельная батарейка с латунной клеммой
                Item {
                    id: batGauge
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SystemState.hasBattery
                    width: 24
                    height: 13

                    property int chargePhase: 0
                    readonly property bool isCharging: bottomIsland.batStatusLower === "charging"
                    readonly property bool isLow: SystemState.batteryPercent <= 20
                                                  && !isCharging
                                                  && bottomIsland.batStatusLower !== "full"
                    readonly property int effPct: isCharging
                        ? Math.min(100, Math.max(18, SystemState.batteryPercent + chargePhase * 8))
                        : Math.max(0, Math.min(100, SystemState.batteryPercent))

                    Timer {
                        interval: 450
                        running: batGauge.isCharging && bottomIsland.isVisibleOnScreen && !bottomIsland.osdMode && !bottomIsland.ui.perfMode
                        repeat: true
                        onTriggered: batGauge.chargePhase = (batGauge.chargePhase + 1) % 4
                    }

                    Rectangle {
                        x: 0; y: 0; width: 21; height: 13
                        color: bottomIsland.ui.pxOutline

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            color: bottomIsland.ui.pxParchmentLight
                            border.width: 1
                            border.color: bottomIsland.ui.pxBorderOuter

                            Rectangle {
                                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 2 }
                                width: Math.max(batGauge.effPct > 0 ? 2 : 0, Math.round((parent.width - 4) * batGauge.effPct / 100.0))
                                color: batGauge.isLow ? bottomIsland.ui.pxRedBadge : bottomIsland.ui.pxEmerald

                                Rectangle {
                                    anchors { top: parent.top; left: parent.left; right: parent.right }
                                    height: 2
                                    color: batGauge.isLow ? bottomIsland.ui.pxRedLight : bottomIsland.ui.pxEmeraldLight
                                }
                                Rectangle {
                                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                                    height: 1
                                    color: batGauge.isLow ? bottomIsland.ui.pxRedDark : bottomIsland.ui.pxEmeraldDark
                                }
                            }
                        }
                    }

                    Rectangle {
                        x: 21; y: 3; width: 3; height: 7
                        color: bottomIsland.ui.pxOutline
                        Rectangle {
                            x: 0; y: 1; width: 2; height: 5
                            color: bottomIsland.ui.pxGoldMid
                            Rectangle { x: 0; y: 0; width: 2; height: 2; color: bottomIsland.ui.pxGoldRim }
                        }
                    }
                }

                // 10. Процент заряда / раскладка в тёплом золотом сиянии
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(20, tailTxt.implicitWidth + 8)
                    height: 22

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 6
                        height: 22
                        radius: 11
                        color: bottomIsland.isLowBattery ? bottomIsland.ui.pxRedLight : bottomIsland.ui.pxLanternGlow
                        opacity: bottomIsland.isLowBattery ? 0.24 : 0.16
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 1
                        height: 17
                        radius: 8.5
                        color: bottomIsland.isLowBattery ? bottomIsland.ui.pxRedLight : bottomIsland.ui.pxLanternGlow
                        opacity: bottomIsland.isLowBattery ? 0.36 : 0.28
                    }

                    Text {
                        id: tailTxt
                        anchors.centerIn: parent
                        text: SystemState.hasBattery ? String(SystemState.batteryPercent) : SystemState.layout
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: bottomIsland.ui.uiFontMono
                        font.pixelSize: bottomIsland.ui.fs11
                        font.bold: true
                        color: bottomIsland.isLowBattery ? bottomIsland.ui.pxRedBadge : bottomIsland.ui.pxInk
                    }
                }
            }
        }
    }
}
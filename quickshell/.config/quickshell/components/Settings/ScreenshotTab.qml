import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"

Item {
    id: page
    required property var ui
    implicitHeight: mainCol.implicitHeight + 16

    property string defaultMode: "region"
    property bool followSystemStyle: true
    property bool followSystemMotion: true
    property real backdropDim: 0.48
    property bool showCrosshair: true
    property bool showLoupe: true
    property bool showDimensionBadge: true
    property bool showShortcutHints: true
    property string dockPosition: "bottom"
    property bool captureFlash: true
    property bool copyToClipboard: true
    property bool saveToFile: true
    property bool includeCursor: false
    property bool playShutterSound: true
    property bool showNotification: true

    // Живые токены напрямую из Settings (мгновенно реагируют на все 12 стилей ОС, Light/Dark, Material You, радиусы и прозрачность)
    readonly property bool isDark: ui ? ui.isDark : Theme.uiIsDark
    readonly property bool isLight: !isDark
    readonly property bool isManga: ui ? ui.isManga : Theme.uiIsManga
    readonly property string fontSansName: ui ? ui.fontUi : Theme.uiFontDisplay
    readonly property color accent: ui ? ui.accent : Theme.uiAccent
    readonly property color onAccentColor: ui ? ui.onAccent : Theme.uiOnAccent
    readonly property color bgCard: ui ? ui.cardColor : Theme.uiCard
    readonly property color bgBase: ui ? (ui.isManga ? Qt.alpha(ui.cBg, ui.solid ? 1.0 : Math.max(0.16, ui.panelAlpha * 0.72)) : ui.glass(ui.cBg, 0.62)) : Theme.uiBg
    readonly property color fg: ui ? ui.cText : Theme.uiText
    readonly property color fgMuted: ui ? ui.cTextDim : Theme.uiTextDim
    readonly property color borderCard: ui ? (ui.isManga ? ui.inkBorder : ui.glass(ui.cText, 0.08)) : Theme.uiBorder
    readonly property int cardBorderW: ui ? (ui.isManga ? 1 : ui.cardBorderW) : 1
    readonly property color accentSoft: Qt.alpha(accent, isLight ? 0.16 : 0.18)
    readonly property color hardShadow: ui ? ui.hardShadow : Qt.rgba(0, 0, 0, 0.12)
    readonly property color hardShadowActive: ui ? ui.hardShadowActive : Qt.alpha(accent, 0.35)

    readonly property string switchKind: ui ? ui.switchKind : Theme.uiSwitchStyle
    readonly property string iconKind: ui ? ui.iconKind : Theme.uiIconStyle
    readonly property string selKind: ui ? ui.selKind : Theme.uiSelStyle
    readonly property bool hoverFx: ui ? ui.hoverFx : Theme.uiAllowAnims

    function r(n) { return ui ? ui.r(n) : Math.round(n); }
    function fs(n) { return ui ? ui.fs(n) : Math.round(n); }
    function dur(ms) { return ui ? ui.dur(ms) : ms; }
    function glass(c, a) { return ui ? ui.glass(c, a) : Qt.alpha(c, a); }

    readonly property int cardRadius: isManga ? r(20) : r(26)
    readonly property int tileRadius: r(16)
    readonly property int btnRadius: switchKind === "fluent" ? r(8) : (isManga ? r(12) : r(17))
    readonly property int iconBoxRadius: iconKind === "circle" ? 15
                                       : (iconKind === "squircle" ? r(10)
                                       : (iconKind === "square" ? r(5)
                                       : (iconKind === "manga" ? r(8) : 0)))

    readonly property string cfgFilePath: Quickshell.env("HOME") + "/.config/quickshell/screenshot.json"

    Process {
        id: loaderProc
        command: ["cat", page.cfgFilePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let c = JSON.parse(text);
                    if (c.defaultMode !== undefined) page.defaultMode = String(c.defaultMode);
                    if (c.followSystemStyle !== undefined) page.followSystemStyle = Boolean(c.followSystemStyle);
                    if (c.followSystemMotion !== undefined) page.followSystemMotion = Boolean(c.followSystemMotion);
                    if (c.backdropDim !== undefined) page.backdropDim = Number(c.backdropDim);
                    if (c.showCrosshair !== undefined) page.showCrosshair = Boolean(c.showCrosshair);
                    if (c.showLoupe !== undefined) page.showLoupe = Boolean(c.showLoupe);
                    if (c.showDimensionBadge !== undefined) page.showDimensionBadge = Boolean(c.showDimensionBadge);
                    if (c.showShortcutHints !== undefined) page.showShortcutHints = Boolean(c.showShortcutHints);
                    if (c.dockPosition !== undefined) page.dockPosition = String(c.dockPosition);
                    if (c.captureFlash !== undefined) page.captureFlash = Boolean(c.captureFlash);
                    if (c.copyToClipboard !== undefined) page.copyToClipboard = Boolean(c.copyToClipboard);
                    if (c.saveToFile !== undefined) page.saveToFile = Boolean(c.saveToFile);
                    if (c.includeCursor !== undefined) page.includeCursor = Boolean(c.includeCursor);
                    if (c.playShutterSound !== undefined) page.playShutterSound = Boolean(c.playShutterSound);
                    if (c.showNotification !== undefined) page.showNotification = Boolean(c.showNotification);
                } catch (e) {}
            }
        }
    }

    Process { id: saverProc }
    Process { id: launchShotProc }

    function saveSettings() {
        let payload = JSON.stringify({
            defaultMode: page.defaultMode,
            followSystemStyle: page.followSystemStyle,
            followSystemMotion: page.followSystemMotion,
            backdropDim: Math.round(page.backdropDim * 100) / 100,
            showCrosshair: page.showCrosshair,
            showLoupe: page.showLoupe,
            showDimensionBadge: page.showDimensionBadge,
            showShortcutHints: page.showShortcutHints,
            dockPosition: page.dockPosition,
            captureFlash: page.captureFlash,
            copyToClipboard: page.copyToClipboard,
            saveToFile: page.saveToFile,
            includeCursor: page.includeCursor,
            playShutterSound: page.playShutterSound,
            showNotification: page.showNotification
        }, null, 2);

        saverProc.command = [
            "python3", "-c",
            "import os, sys, pathlib; p = pathlib.Path(os.path.realpath(sys.argv[1])); p.parent.mkdir(parents=True, exist_ok=True); p.write_text(sys.argv[2], encoding='utf-8')",
            page.cfgFilePath,
            payload
        ];
        saverProc.running = true;
    }

    function resetDefaults() {
        page.defaultMode = "region";
        page.followSystemStyle = true;
        page.followSystemMotion = true;
        page.backdropDim = 0.48;
        page.showCrosshair = true;
        page.showLoupe = true;
        page.showDimensionBadge = true;
        page.showShortcutHints = true;
        page.dockPosition = "bottom";
        page.captureFlash = true;
        page.copyToClipboard = true;
        page.saveToFile = true;
        page.includeCursor = false;
        page.playShutterSound = true;
        page.showNotification = true;
        saveSettings();
    }

    function triggerTestCapture() {
        saveSettings();
        launchShotProc.command = [
            "sh", "-c",
            "sleep 0.25 && QT_SCALE_FACTOR=1 \"$HOME/.config/scripts/devx-screenshot.sh\""
        ];
        launchShotProc.running = true;
    }

    // Адаптивный переключатель (1:1 с SToggle из Settings: Material 3 / One UI / iOS / Fluent / Manga)
    component SettingsToggle: Item {
        id: tg
        property bool checked: false
        signal toggled(bool value)

        readonly property string kind: page.switchKind
        readonly property bool manga: kind === "manga"
        implicitWidth: kind === "fluent" ? 42 : (kind === "ios" ? 50 : 52)
        implicitHeight: kind === "fluent" ? 22 : 30

        Rectangle {
            visible: tg.manga
            x: 1.5; y: 1.5
            width: parent.width; height: parent.height
            radius: 6
            color: tg.checked ? page.hardShadowActive : page.hardShadow
        }

        Rectangle {
            anchors.fill: parent
            radius: tg.manga ? 6 : height / 2
            color: tg.checked ? page.accent
                 : (tg.manga ? page.bgCard
                    : (tg.kind === "fluent" ? page.glass(page.fg, tgM.containsMouse ? 0.14 : 0.09)
                       : page.glass(page.fg, tgM.containsMouse ? 0.22 : 0.16)))
            border.width: tg.manga ? 1 : ((!tg.checked && tg.kind === "fluent") ? 1 : 0)
            border.color: tg.manga ? (tg.checked ? Qt.alpha(page.accent, 0.65) : Qt.alpha(page.fg, 0.25)) : page.glass(page.fg, 0.42)
            Behavior on color { ColorAnimation { duration: page.dur(180) } }
        }

        Rectangle {
            readonly property real d: tg.manga ? (tg.height - 8)
                                    : (tg.kind === "m3" ? (tg.checked ? 22 : (tgM.pressed ? 24 : 16))
                                       : (tg.kind === "fluent" ? (tgM.containsMouse ? 14 : 12) : tg.height - 6))
            width: tg.manga ? (tgM.pressed ? d + 3 : d) : ((tg.kind === "ios" || tg.kind === "oneui") && tgM.pressed ? d + 5 : d)
            height: d
            radius: tg.manga ? 4 : d / 2
            anchors.verticalCenter: parent.verticalCenter
            x: tg.checked ? tg.width - width - (tg.height - d) / 2 : (tg.height - d) / 2
            color: tg.manga ? (tg.checked ? page.onAccentColor : Qt.alpha(page.fg, 0.78))
                 : (tg.checked ? (tg.kind === "ios" ? "#ffffff" : page.onAccentColor)
                    : ((tg.kind === "ios" || tg.kind === "oneui") ? (page.isDark ? "#e6e8ec" : "#ffffff") : page.glass(page.fg, 0.72)))
            Behavior on x { NumberAnimation { duration: page.dur(240); easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: page.dur(150) } }
            Behavior on height { NumberAnimation { duration: page.dur(150) } }
            Behavior on color { ColorAnimation { duration: page.dur(150) } }

            Rectangle {
                visible: tg.manga
                width: 1.5; height: Math.round(parent.height * 0.48)
                anchors.centerIn: parent
                color: tg.checked ? page.accent : page.bgCard
                opacity: 0.75
            }
        }

        MouseArea {
            id: tgM
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tg.toggled(!tg.checked)
        }
    }

    ColumnLayout {
        id: mainCol
        width: parent.width
        spacing: 14

        // КАРТОЧКА 1: PREVIEW
        Item {
            Layout.fillWidth: true
            implicitHeight: previewCol.implicitHeight + 32

            Rectangle { visible: page.isManga; x: 2; y: 2; width: parent.width; height: parent.height; radius: page.cardRadius; color: page.hardShadow }
            Rectangle {
                anchors.fill: parent
                radius: page.cardRadius
                color: page.bgCard
                border.width: page.cardBorderW
                border.color: page.borderCard
                clip: true

                ColumnLayout {
                    id: previewCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            width: 30; height: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "⌖"; font { family: Theme.fontMono; pixelSize: page.fs(14); bold: true } color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Preview"; font { family: page.fontSansName; pixelSize: page.fs(14); bold: true } color: page.fg }
                            Text { text: page.defaultMode.toUpperCase() + " · Dim " + Math.round(page.backdropDim * 100) + "% · Live synced"; font { family: page.fontSansName; pixelSize: page.fs(11) } color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

            RowLayout {
                Layout.fillWidth: true
                spacing: 18

                Rectangle {
                    Layout.preferredWidth: 336
                    Layout.minimumWidth: 260
                    Layout.preferredHeight: 156
                    radius: page.tileRadius
                    color: "#161B26"
                    border.width: 1
                    border.color: page.borderCard
                    clip: true

                    Rectangle {
                        x: 18; y: 16; width: 170; height: 96; radius: Math.max(4, Math.round(page.tileRadius * 0.5))
                        color: "#222A3A"
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
                    }
                    Rectangle {
                        x: 130; y: 34; width: 210; height: 100; radius: Math.max(4, Math.round(page.tileRadius * 0.5))
                        color: "#2A3447"
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0.02, 0.03, 0.06, page.backdropDim)
                    }

                    Rectangle {
                        id: miniSel
                        x: 78; y: 26; width: 176; height: 82
                        color: "#33415C"
                        border.width: 2
                        border.color: page.accent

                        Rectangle {
                            visible: page.showDimensionBadge
                            x: 0; y: -20
                            width: 68; height: 16; radius: page.r(5)
                            color: page.bgCard
                            border.width: 1; border.color: page.borderCard
                            Text {
                                anchors.centerIn: parent
                                text: "1280 × 720"
                                font { family: Theme.fontMono; pixelSize: 8; bold: true }
                                color: page.fg
                            }
                        }

                        Repeater {
                            model: [
                                { rx: 0, ry: 0 }, { rx: 1, ry: 0 },
                                { rx: 1, ry: 1 }, { rx: 0, ry: 1 }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: 7; height: 7; radius: 3.5
                                x: miniSel.width * modelData.rx - 3.5
                                y: miniSel.height * modelData.ry - 3.5
                                color: "#FFFFFF"
                                border.width: 1.5; border.color: page.accent
                            }
                        }
                    }

                    Rectangle {
                        visible: page.showCrosshair
                        x: 254; y: 0; width: 1; height: parent.height
                        color: Qt.rgba(1, 1, 1, 0.32)
                    }
                    Rectangle {
                        visible: page.showCrosshair
                        x: 0; y: 108; width: parent.width; height: 1
                        color: Qt.rgba(1, 1, 1, 0.32)
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: page.dockPosition === "bottom" ? parent.bottom : undefined
                        anchors.top: page.dockPosition === "top" ? parent.top : undefined
                        anchors.bottomMargin: 8
                        anchors.topMargin: 8
                        width: 184; height: 24; radius: page.r(10)
                        color: page.bgCard
                        border.width: 1; border.color: page.borderCard

                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                width: 44; height: 16; radius: page.r(6)
                                color: page.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: page.defaultMode
                                    font { family: page.fontSansName; pixelSize: 8; bold: true }
                                    color: page.onAccentColor
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "1280×720"
                                font { family: Theme.fontMono; pixelSize: 8 }
                                color: page.fgMuted
                            }
                            Rectangle {
                                width: 42; height: 16; radius: page.r(8)
                                color: page.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: "Capture"
                                    font { family: page.fontSansName; pixelSize: 8; bold: true }
                                    color: page.onAccentColor
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 220
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: "Crosshair"
                            font { family: page.fontSansName; pixelSize: page.fs(12) }
                            color: page.fgMuted
                        }
                        SettingsToggle {
                            checked: page.showCrosshair
                            onToggled: (v) => { page.showCrosshair = v; page.saveSettings(); }
                        }

                        Text {
                            text: "Loupe"
                            font { family: page.fontSansName; pixelSize: page.fs(12) }
                            color: page.fgMuted
                        }
                        SettingsToggle {
                            checked: page.showLoupe
                            onToggled: (v) => { page.showLoupe = v; page.saveSettings(); }
                        }
                    }

                    // OS-адаптивный слайдер затемнения (1:1 с SSlider из Settings)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Item {
                            id: dimSlider
                            Layout.fillWidth: true
                            height: 28
                            readonly property bool m3: page.switchKind === "m3"
                            readonly property bool manga: page.switchKind === "manga"
                            readonly property real pos: Math.max(0.0, Math.min(1.0, page.backdropDim / 0.85))

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: dimSlider.manga ? 8 : (dimSlider.m3 ? 14 : 4)
                                radius: dimSlider.manga ? 5 : height / 2
                                color: dimSlider.manga ? page.bgCard : page.glass(page.fg, 0.14)
                                border.width: dimSlider.manga ? 1 : 0
                                border.color: Qt.alpha(page.fg, 0.25)
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(height, dimSlider.pos * dimSlider.width)
                                height: dimSlider.manga ? 8 : (dimSlider.m3 ? 14 : 4)
                                radius: dimSlider.manga ? 5 : height / 2
                                color: page.accent
                                border.width: dimSlider.manga ? 1 : 0
                                border.color: Qt.alpha(page.accent, 0.65)
                            }

                            Rectangle {
                                readonly property real d: dimSlider.manga ? 10 : (dimSlider.m3 ? 4 : (dimMa.pressed ? 20 : 16))
                                width: d
                                height: dimSlider.manga ? 22 : (dimSlider.m3 ? 26 : d)
                                radius: dimSlider.manga ? 5 : (dimSlider.m3 ? 2 : d / 2)
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(dimSlider.width - width, dimSlider.pos * dimSlider.width - width / 2))
                                color: dimSlider.manga ? page.bgCard : (dimSlider.m3 ? page.accent : "#ffffff")
                                border.width: dimSlider.manga ? 1 : (dimSlider.m3 ? 0 : 4)
                                border.color: dimSlider.manga ? Qt.alpha(page.fg, 0.35) : page.accent
                            }

                            MouseArea {
                                id: dimMa
                                anchors.fill: parent
                                preventStealing: true
                                cursorShape: Qt.PointingHandCursor
                                function updateVal(mx) {
                                    let ratio = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
                                    page.backdropDim = Math.round(ratio * 0.85 * 100) / 100;
                                }
                                onPressed: (m) => updateVal(m.x)
                                onPositionChanged: (m) => { if (pressed) updateVal(m.x); }
                                onReleased: page.saveSettings()
                            }
                        }

                        Text {
                            Layout.preferredWidth: 38
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(page.backdropDim * 100) + "%"
                            font { family: page.fontSansName; pixelSize: page.fs(12); bold: true }
                            color: page.fgMuted
                        }
                    }

                    RowLayout {
                        spacing: 10

                        Rectangle {
                            height: 36
                            width: testTxt.implicitWidth + 28
                            radius: page.btnRadius
                            color: testMa.containsMouse ? Qt.lighter(page.accent, 1.08) : page.accent
                            border.width: page.isManga ? 1 : 0
                            border.color: Qt.alpha(page.accent, 0.65)
                            Text {
                                id: testTxt
                                anchors.centerIn: parent
                                text: "Test capture"
                                font { family: page.fontSansName; pixelSize: page.fs(12); bold: true }
                                color: page.onAccentColor
                            }
                            MouseArea {
                                id: testMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.triggerTestCapture()
                            }
                        }

                        Rectangle {
                            height: 36
                            width: rstTxt.implicitWidth + 24
                            radius: page.btnRadius
                            color: rstMa.containsMouse ? Qt.alpha(page.accent, 0.24) : (page.isManga ? page.bgCard : page.accentSoft)
                            border.width: page.isManga ? 1 : 0
                            border.color: page.borderCard
                            Text {
                                id: rstTxt
                                anchors.centerIn: parent
                                text: "Reset"
                                font { family: page.fontSansName; pixelSize: page.fs(12); bold: true }
                                color: page.isManga ? page.fg : page.accent
                            }
                            MouseArea {
                                id: rstMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.resetDefaults()
                            }
                        }
                    }
                }
            }
                }
            }
        }

        // КАРТОЧКА 2: DEFAULT CAPTURE MODE
        Item {
            Layout.fillWidth: true
            implicitHeight: modeCardCol.implicitHeight + 32

            Rectangle { visible: page.isManga; x: 2; y: 2; width: parent.width; height: parent.height; radius: page.cardRadius; color: page.hardShadow }
            Rectangle {
                anchors.fill: parent
                radius: page.cardRadius
                color: page.bgCard
                border.width: page.cardBorderW
                border.color: page.borderCard
                clip: true

                ColumnLayout {
                    id: modeCardCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            width: 30; height: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "✂"; font { family: Theme.fontMono; pixelSize: page.fs(14); bold: true } color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Default capture mode"; font { family: page.fontSansName; pixelSize: page.fs(14); bold: true } color: page.fg }
                            Text { text: "Initial selection tool when opening Screenshot"; font { family: page.fontSansName; pixelSize: page.fs(11) } color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 12
                rowSpacing: 12

                Repeater {
                    model: [
                        { id: "region", title: "Region", sub: "Custom area & handles" },
                        { id: "window", title: "Window", sub: "Snap to Hyprland window" },
                        { id: "screen", title: "Screen", sub: "Entire active monitor" },
                        { id: "color",  title: "Color",  sub: "9×9 loupe & HEX copy" }
                    ]
                    delegate: Rectangle {
                        id: modeTile
                        required property var modelData
                        readonly property bool selected: page.defaultMode === modelData.id
                        Layout.fillWidth: true
                        Layout.preferredHeight: 84
                        radius: page.tileRadius
                        color: selected
                               ? (page.selKind === "fill" ? page.accent : page.accentSoft)
                               : (modeMa.containsMouse ? page.glass(page.fg, 0.06) : page.bgBase)
                        border.width: selected ? (page.selKind === "outline" || page.isManga ? 2 : 1.5) : page.cardBorderW
                        border.color: selected ? page.accent : page.borderCard
                        Behavior on color { ColorAnimation { duration: page.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: page.dur(140) } }

                        // Fluent / Manga индикаторная полоска слева при выборе
                        Rectangle {
                            visible: modeTile.selected && (page.selKind === "indicator" || page.selKind === "manga")
                            width: 3
                            height: parent.height * 0.48
                            radius: 1.5
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: page.selKind === "fill" ? page.onAccentColor : page.accent
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: modeTile.modelData.title
                                    font { family: page.fontSansName; pixelSize: page.fs(13); bold: true }
                                    color: (modeTile.selected && page.selKind === "fill") ? page.onAccentColor : page.fg
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    visible: modeTile.selected
                                    width: 18; height: 18; radius: 9
                                    color: page.selKind === "fill" ? page.onAccentColor : page.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font { family: Theme.fontMono; pixelSize: 10; bold: true }
                                        color: page.selKind === "fill" ? page.accent : page.onAccentColor
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Text {
                                Layout.fillWidth: true
                                text: modeTile.modelData.sub
                                font { family: page.fontSansName; pixelSize: page.fs(10) }
                                color: (modeTile.selected && page.selKind === "fill") ? Qt.alpha(page.onAccentColor, 0.82) : page.fgMuted
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: modeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                page.defaultMode = modeTile.modelData.id;
                                page.saveSettings();
                            }
                        }
                    }
                }
            }
                }
            }
        }

        // КАРТОЧКА 3: INTERFACE & HUD
        Item {
            Layout.fillWidth: true
            implicitHeight: hudCol.implicitHeight + 32

            Rectangle { visible: page.isManga; x: 2; y: 2; width: parent.width; height: parent.height; radius: page.cardRadius; color: page.hardShadow }
            Rectangle {
                anchors.fill: parent
                radius: page.cardRadius
                color: page.bgCard
                border.width: page.cardBorderW
                border.color: page.borderCard
                clip: true

                ColumnLayout {
                    id: hudCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            width: 30; height: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "◈"; font { family: Theme.fontMono; pixelSize: page.fs(14); bold: true } color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Interface & HUD"; font { family: page.fontSansName; pixelSize: page.fs(14); bold: true } color: page.fg }
                            Text { text: "Sync visual style with Appearance & Motion settings"; font { family: page.fontSansName; pixelSize: page.fs(11) } color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

            Repeater {
                model: [
                    { key: "followSystemStyle", title: "Follow System Style", sub: "Inherit radii, card surfaces and palette from Appearance", val: page.followSystemStyle },
                    { key: "followSystemMotion", title: "Follow System Motion", sub: "Use speed scale and spring physics from Motion", val: page.followSystemMotion },
                    { key: "showCrosshair", title: "Precision crosshair", sub: "Full-screen dashed alignment guides while selecting", val: page.showCrosshair },
                    { key: "showLoupe", title: "Pixel magnifier loupe", sub: "9×9 zoom grid with live HEX readout near cursor", val: page.showLoupe },
                    { key: "showDimensionBadge", title: "Dimension & window badge", sub: "Floating W × H and window class pill above selection", val: page.showDimensionBadge },
                    { key: "showShortcutHints", title: "Keyboard shortcut hints", sub: "Show 1–4 key badges on mode switcher pills", val: page.showShortcutHints }
                ]
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: modelData.title
                            font { family: page.fontSansName; pixelSize: page.fs(13); bold: true }
                            color: page.fg
                        }
                        Text {
                            text: modelData.sub
                            font { family: page.fontSansName; pixelSize: page.fs(11) }
                            color: page.fgMuted
                        }
                    }

                    SettingsToggle {
                        checked: modelData.val
                        onToggled: (v) => {
                            page[modelData.key] = v;
                            page.saveSettings();
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "Floating dock position"
                        font { family: page.fontSansName; pixelSize: page.fs(13); bold: true }
                        color: page.fg
                    }
                    Text {
                        text: "Placement of the main Screenshot control bar"
                        font { family: page.fontSansName; pixelSize: page.fs(11) }
                        color: page.fgMuted
                    }
                }

                Row {
                    spacing: 8
                    Repeater {
                        model: [
                            { id: "bottom", label: "Bottom" },
                            { id: "top",    label: "Top"    }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: page.dockPosition === modelData.id
                            height: 32
                            width: posTxt.implicitWidth + 24
                            radius: page.btnRadius
                            color: active ? page.accent : page.bgBase
                            border.width: active ? 0 : (page.isManga ? 1 : page.cardBorderW)
                            border.color: page.borderCard
                            Behavior on color { ColorAnimation { duration: page.dur(140) } }

                            Text {
                                id: posTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                font { family: page.fontSansName; pixelSize: page.fs(12); bold: active }
                                color: active ? page.onAccentColor : page.fg
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    page.dockPosition = modelData.id;
                                    page.saveSettings();
                                }
                            }
                        }
                    }
                }
            }
                }
            }
        }

        // КАРТОЧКА 4: OUTPUT & FEEDBACK
        Item {
            Layout.fillWidth: true
            implicitHeight: outCol.implicitHeight + 32

            Rectangle { visible: page.isManga; x: 2; y: 2; width: parent.width; height: parent.height; radius: page.cardRadius; color: page.hardShadow }
            Rectangle {
                anchors.fill: parent
                radius: page.cardRadius
                color: page.bgCard
                border.width: page.cardBorderW
                border.color: page.borderCard
                clip: true

                ColumnLayout {
                    id: outCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            width: 30; height: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "✓"; font { family: Theme.fontMono; pixelSize: page.fs(14); bold: true } color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Output & feedback"; font { family: page.fontSansName; pixelSize: page.fs(14); bold: true } color: page.fg }
                            Text { text: "Clipboard, file saving and capture feedback"; font { family: page.fontSansName; pixelSize: page.fs(11) } color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

            Repeater {
                model: [
                    { key: "copyToClipboard", title: "Copy to clipboard", sub: "Automatically copy captured image or HEX code via wl-copy", val: page.copyToClipboard },
                    { key: "saveToFile", title: "Save PNG to Pictures", sub: "Store screenshots in ~/Pictures/Screenshots", val: page.saveToFile },
                    { key: "includeCursor", title: "Include mouse cursor", sub: "Render pointer cursor inside captured screenshots", val: page.includeCursor },
                    { key: "captureFlash", title: "Shutter flash animation", sub: "Brief camera flash overlay when capturing", val: page.captureFlash },
                    { key: "playShutterSound", title: "Shutter sound", sub: "Play audio feedback on successful capture", val: page.playShutterSound },
                    { key: "showNotification", title: "Desktop notification", sub: "Show preview toast after saving a screenshot", val: page.showNotification }
                ]
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: modelData.title
                            font { family: page.fontSansName; pixelSize: page.fs(13); bold: true }
                            color: page.fg
                        }
                        Text {
                            text: modelData.sub
                            font { family: page.fontSansName; pixelSize: page.fs(11) }
                            color: page.fgMuted
                        }
                    }

                    SettingsToggle {
                        checked: modelData.val
                        onToggled: (v) => {
                            page[modelData.key] = v;
                            page.saveSettings();
                        }
                    }
                }
            }
                }
            }
        }
    }
}

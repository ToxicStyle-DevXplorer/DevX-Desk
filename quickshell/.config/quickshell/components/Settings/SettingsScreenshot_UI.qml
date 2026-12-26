pragma ComponentBehavior: Bound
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

    readonly property bool isDark: ui ? ui.isDark : Theme.uiIsDark
    readonly property bool isLight: !isDark
    readonly property bool isManga: ui ? ui.isManga : Theme.uiIsManga
    readonly property bool animOn: ui ? (!ui.perfMode && ui.durMul > 0) : Theme.uiAllowAnims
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

    readonly property string switchKind: ui ? ui.switchKind : Theme.uiSwitchStyle
    readonly property string iconKind: ui ? ui.iconKind : Theme.uiIconStyle
    readonly property string selKind: ui ? ui.selKind : Theme.uiSelStyle

    function r(n: real): int { return ui ? ui.r(n) : Math.round(n); }
    function fs(n: real): int { return ui ? ui.fs(n) : Math.round(n); }
    function dur(ms: int): int { return ui ? ui.dur(ms) : ms; }
    function glass(c: color, a: real): color { return ui ? ui.glass(c, a) : Qt.alpha(c, a); }

    readonly property int cardRadius: isManga ? r(20) : r(26)
    readonly property int tileRadius: r(16)
    readonly property int btnRadius: switchKind === "fluent" ? r(8) : (isManga ? r(12) : r(17))
    readonly property int iconBoxRadius: iconKind === "circle" ? 15
                                       : (iconKind === "squircle" ? r(10)
                                       : (iconKind === "square" ? r(5)
                                       : (iconKind === "manga" ? r(8) : 0)))

    // Static models (never recreated on toggle!)
    readonly property var miniHandles: [
        { "rx": 0, "ry": 0 }, { "rx": 1, "ry": 0 },
        { "rx": 1, "ry": 1 }, { "rx": 0, "ry": 1 }
    ]
    readonly property var captureModes: [
        { "id": "region", "title": "Region", "sub": "Custom area & handles"    },
        { "id": "window", "title": "Window", "sub": "Snap to Hyprland window"  },
        { "id": "screen", "title": "Screen", "sub": "Entire active monitor"    },
        { "id": "color",  "title": "Color",  "sub": "9×9 loupe & HEX copy"     }
    ]
    readonly property var hudToggles: [
        { "key": "followSystemStyle",  "title": "Follow System Style",       "sub": "Inherit radii, card surfaces and palette from Appearance" },
        { "key": "followSystemMotion", "title": "Follow System Motion",      "sub": "Use speed scale and spring physics from Motion"           },
        { "key": "showCrosshair",      "title": "Precision crosshair",       "sub": "Full-screen dashed alignment guides while selecting"      },
        { "key": "showLoupe",          "title": "Pixel magnifier loupe",     "sub": "9×9 zoom grid with live HEX readout near cursor"          },
        { "key": "showDimensionBadge", "title": "Dimension & window badge",  "sub": "Floating W × H and window class pill above selection"     },
        { "key": "showShortcutHints",  "title": "Keyboard shortcut hints",   "sub": "Show 1–4 key badges on mode switcher pills"               }
    ]
    readonly property var dockPositions: [
        { "id": "bottom", "label": "Bottom" },
        { "id": "top",    "label": "Top"    }
    ]
    readonly property var outputToggles: [
        { "key": "copyToClipboard",  "title": "Copy to clipboard",      "sub": "Automatically copy captured image or HEX code via wl-copy" },
        { "key": "saveToFile",       "title": "Save PNG to Pictures",   "sub": "Store screenshots in ~/Pictures/Screenshots"               },
        { "key": "includeCursor",    "title": "Include mouse cursor",   "sub": "Render pointer cursor inside captured screenshots"         },
        { "key": "captureFlash",     "title": "Shutter flash animation","sub": "Brief camera flash overlay when capturing"                 },
        { "key": "playShutterSound", "title": "Shutter sound",          "sub": "Play audio feedback on successful capture"                 },
        { "key": "showNotification", "title": "Desktop notification",   "sub": "Show preview toast after saving a screenshot"              }
    ]

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string cfgFilePath: homeDir + "/.config/quickshell/screenshot.json"
    readonly property string helperBin: homeDir + "/.config/quickshell/scripts/settings_helper"

    // Native FileView instead of `cat` Process
    FileView {
        id: shotCfgView
        path: page.cfgFilePath
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let c = JSON.parse((text() || "").trim() || "{}");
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

    Process { id: saverProc }
    Process { id: launchShotProc }

    function saveSettings(): void {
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
        }, null, 2) + "\n";

        if (saverProc.running) saverProc.running = false;
        saverProc.stdinEnabled = true;
        saverProc.command = [page.helperBin, "--save-file-stdin", page.cfgFilePath];
        saverProc.running = true;
        saverProc.write(payload);
        saverProc.stdinEnabled = false;
    }

    function resetDefaults(): void {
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

    function triggerTestCapture(): void {
        saveSettings();
        launchShotProc.command = [
            "sh", "-c",
            "sleep 0.25 && QT_SCALE_FACTOR=1 \"$HOME/.config/scripts/devx-screenshot.sh\""
        ];
        launchShotProc.running = true;
    }

    ColumnLayout {
        id: mainCol
        width: parent.width
        spacing: 14

        // CARD 1: PREVIEW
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
                clip: page.isManga

                ColumnLayout {
                    id: previewCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "⌖"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: page.fs(14); font.bold: true; color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Preview"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(14); font.bold: true; color: page.fg }
                            Text { text: page.defaultMode.toUpperCase() + " · Dim " + Math.round(page.backdropDim * 100) + "% · Live synced"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(11); color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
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
                                color: "#222A3A"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
                            }
                            Rectangle {
                                x: 130; y: 34; width: 210; height: 100; radius: Math.max(4, Math.round(page.tileRadius * 0.5))
                                color: "#2A3447"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0.02, 0.03, 0.06, page.backdropDim)
                            }

                            Rectangle {
                                id: miniSel
                                x: 78; y: 26; width: 176; height: 82
                                color: "#33415C"; border.width: 2; border.color: page.accent

                                Rectangle {
                                    visible: page.showDimensionBadge
                                    x: 0; y: -20; width: 68; height: 16; radius: page.r(5)
                                    color: page.bgCard; border.width: 1; border.color: page.borderCard
                                    Text { anchors.centerIn: parent; text: "1280 × 720"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: page.fg }
                                }

                                Repeater {
                                    model: page.miniHandles
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 7; height: 7; radius: 3.5
                                        x: miniSel.width * modelData.rx - 3.5
                                        y: miniSel.height * modelData.ry - 3.5
                                        color: "#FFFFFF"; border.width: 1.5; border.color: page.accent
                                    }
                                }
                            }

                            Rectangle { visible: page.showCrosshair; x: 254; y: 0; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, 0.32) }
                            Rectangle { visible: page.showCrosshair; x: 0; y: 108; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.32) }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: page.dockPosition === "bottom" ? parent.bottom : undefined
                                anchors.top: page.dockPosition === "top" ? parent.top : undefined
                                anchors.bottomMargin: 8; anchors.topMargin: 8
                                width: 184; height: 24; radius: page.r(10)
                                color: page.bgCard; border.width: 1; border.color: page.borderCard

                                Row {
                                    anchors.centerIn: parent; spacing: 6
                                    Rectangle {
                                        width: 44; height: 16; radius: page.r(6); color: page.accent
                                        Text { anchors.centerIn: parent; text: page.defaultMode; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: 8; font.bold: true; color: page.onAccentColor }
                                    }
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: "1280×720"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: 8; color: page.fgMuted }
                                    Rectangle {
                                        width: 42; height: 16; radius: page.r(8); color: page.accent
                                        Text { anchors.centerIn: parent; text: "Capture"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: 8; font.bold: true; color: page.onAccentColor }
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 220
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Text { text: "Crosshair"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(12); color: page.fgMuted }
                                SettingsKit_UI.SToggle { ui: page.ui; checked: page.showCrosshair; onToggled: (v) => { page.showCrosshair = v; page.saveSettings(); } }
                                Text { text: "Loupe"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(12); color: page.fgMuted }
                                SettingsKit_UI.SToggle { ui: page.ui; checked: page.showLoupe; onToggled: (v) => { page.showLoupe = v; page.saveSettings(); } }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Item {
                                    id: dimSlider
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    readonly property bool m3: page.switchKind === "m3"
                                    readonly property bool manga: page.switchKind === "manga"
                                    readonly property real pos: Math.max(0.0, Math.min(1.0, page.backdropDim / 0.85))

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter; width: parent.width
                                        height: dimSlider.manga ? 8 : (dimSlider.m3 ? 14 : 4)
                                        radius: dimSlider.manga ? 5 : height / 2
                                        color: dimSlider.manga ? page.bgCard : page.glass(page.fg, 0.14)
                                        border.width: dimSlider.manga ? 1 : 0; border.color: Qt.alpha(page.fg, 0.25)
                                    }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.max(height, dimSlider.pos * dimSlider.width)
                                        height: dimSlider.manga ? 8 : (dimSlider.m3 ? 14 : 4)
                                        radius: dimSlider.manga ? 5 : height / 2
                                        color: page.accent
                                        border.width: dimSlider.manga ? 1 : 0; border.color: Qt.alpha(page.accent, 0.65)
                                    }
                                    Rectangle {
                                        id: dimThumb
                                        readonly property real d: dimSlider.manga ? 10 : (dimSlider.m3 ? 4 : (dimMa.pressed ? 20 : 16))
                                        x: 0; width: d
                                        height: dimSlider.manga ? 22 : (dimSlider.m3 ? 26 : d)
                                        radius: dimSlider.manga ? 5 : (dimSlider.m3 ? 2 : d / 2)
                                        anchors.verticalCenter: parent.verticalCenter
                                        transform: Translate { x: Math.round(Math.max(0, Math.min(dimSlider.width - dimThumb.width, dimSlider.pos * dimSlider.width - dimThumb.width / 2))) }
                                        color: dimSlider.manga ? page.bgCard : (dimSlider.m3 ? page.accent : "#ffffff")
                                        border.width: dimSlider.manga ? 1 : (dimSlider.m3 ? 0 : 4)
                                        border.color: dimSlider.manga ? Qt.alpha(page.fg, 0.35) : page.accent
                                    }
                                    MouseArea {
                                        id: dimMa
                                        anchors.fill: parent; hoverEnabled: false; preventStealing: true; cursorShape: Qt.PointingHandCursor
                                        function updateVal(mx: real): void {
                                            let ratio = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
                                            page.backdropDim = Math.round(ratio * 0.85 * 100) / 100;
                                        }
                                        onPressed: (m) => updateVal(m.x)
                                        onPositionChanged: (m) => { if (pressed) updateVal(m.x); }
                                        onReleased: page.saveSettings()
                                    }
                                }
                                Text {
                                    Layout.preferredWidth: 38; horizontalAlignment: Text.AlignRight
                                    text: Math.round(page.backdropDim * 100) + "%"
                                    textFormat: Text.PlainText
                                    font.family: page.fontSansName; font.pixelSize: page.fs(12); font.bold: true
                                    color: page.fgMuted
                                }
                            }

                            RowLayout {
                                spacing: 10
                                Rectangle {
                                    Layout.preferredHeight: 36; Layout.preferredWidth: testTxt.implicitWidth + 28
                                    radius: page.btnRadius
                                    color: testMa.containsMouse ? Qt.lighter(page.accent, 1.08) : page.accent
                                    border.width: page.isManga ? 1 : 0; border.color: Qt.alpha(page.accent, 0.65)
                                    Text { id: testTxt; anchors.centerIn: parent; text: "Test capture"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(12); font.bold: true; color: page.onAccentColor }
                                    MouseArea { id: testMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.triggerTestCapture() }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 36; Layout.preferredWidth: Math.ceil(vsRow.implicitWidth) + 24
                                    radius: page.btnRadius
                                    color: vsMa.containsMouse ? Qt.alpha(page.accent, 0.24) : (page.isManga ? page.bgCard : page.accentSoft)
                                    border.width: 1; border.color: vsMa.containsMouse ? page.accent : page.borderCard
                                    Row {
                                        id: vsRow
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf1fc"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: page.fs(12); color: page.accent }
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Visual Style"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(12); font.bold: true; color: page.fg }
                                    }
                                    MouseArea { id: vsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Theme.openComponentStyle("screenshot", "Screenshot") }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 36; Layout.preferredWidth: rstTxt.implicitWidth + 24
                                    radius: page.btnRadius
                                    color: rstMa.containsMouse ? Qt.alpha(page.accent, 0.24) : (page.isManga ? page.bgCard : page.accentSoft)
                                    border.width: page.isManga ? 1 : 0; border.color: page.borderCard
                                    Text { id: rstTxt; anchors.centerIn: parent; text: "Reset"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(12); font.bold: true; color: page.isManga ? page.fg : page.accent }
                                    MouseArea { id: rstMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.resetDefaults() }
                                }
                            }
                        }
                    }
                }
            }
        }

        // CARD 2: DEFAULT CAPTURE MODE
        Item {
            Layout.fillWidth: true
            implicitHeight: modeCardCol.implicitHeight + 32

            Rectangle { visible: page.isManga; x: 2; y: 2; width: parent.width; height: parent.height; radius: page.cardRadius; color: page.hardShadow }
            Rectangle {
                anchors.fill: parent; radius: page.cardRadius; color: page.bgCard
                border.width: page.cardBorderW; border.color: page.borderCard; clip: page.isManga

                ColumnLayout {
                    id: modeCardCol
                    anchors.fill: parent; anchors.margins: 16; spacing: 14

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "✂"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: page.fs(14); font.bold: true; color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Default capture mode"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(14); font.bold: true; color: page.fg }
                            Text { text: "Initial selection tool when opening Screenshot"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(11); color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true; columns: 4; columnSpacing: 12; rowSpacing: 12

                        Repeater {
                            model: page.captureModes
                            delegate: Rectangle {
                                id: modeTile
                                required property var modelData
                                readonly property bool selected: page.defaultMode === modelData.id
                                Layout.fillWidth: true; Layout.preferredHeight: 84; radius: page.tileRadius
                                color: selected ? (page.selKind === "fill" ? page.accent : page.accentSoft)
                                     : (modeMa.containsMouse ? page.glass(page.fg, 0.06) : page.bgBase)
                                border.width: selected ? (page.selKind === "outline" || page.isManga ? 2 : 1.5) : page.cardBorderW
                                border.color: selected ? page.accent : page.borderCard
                                Behavior on color { enabled: page.animOn; ColorAnimation { duration: page.dur(140) } }
                                Behavior on border.color { enabled: page.animOn; ColorAnimation { duration: page.dur(140) } }

                                Rectangle {
                                    visible: modeTile.selected && (page.selKind === "indicator" || page.selKind === "manga")
                                    width: 3; height: parent.height * 0.48; radius: 1.5
                                    anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter
                                    color: page.selKind === "fill" ? page.onAccentColor : page.accent
                                }

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: modeTile.modelData.title; textFormat: Text.PlainText
                                            font.family: page.fontSansName; font.pixelSize: page.fs(13); font.bold: true
                                            color: (modeTile.selected && page.selKind === "fill") ? page.onAccentColor : page.fg
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            visible: modeTile.selected
                                            Layout.preferredWidth: 18; Layout.preferredHeight: 18; radius: 9
                                            color: page.selKind === "fill" ? page.onAccentColor : page.accent
                                            Text { anchors.centerIn: parent; text: "✓"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: page.selKind === "fill" ? page.accent : page.onAccentColor }
                                        }
                                    }
                                    Item { Layout.fillHeight: true }
                                    Text {
                                        Layout.fillWidth: true; text: modeTile.modelData.sub; textFormat: Text.PlainText
                                        font.family: page.fontSansName; font.pixelSize: page.fs(10)
                                        color: (modeTile.selected && page.selKind === "fill") ? Qt.alpha(page.onAccentColor, 0.82) : page.fgMuted
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: modeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { page.defaultMode = modeTile.modelData.id; page.saveSettings(); }
                                }
                            }
                        }
                    }
                }
            }
        }

        // CARD 3: INTERFACE & HUD (static model — zero delegate recreation!)
        Item {
            Layout.fillWidth: true
            implicitHeight: hudCol.implicitHeight + 32

            Rectangle { visible: page.isManga; x: 2; y: 2; width: parent.width; height: parent.height; radius: page.cardRadius; color: page.hardShadow }
            Rectangle {
                anchors.fill: parent; radius: page.cardRadius; color: page.bgCard
                border.width: page.cardBorderW; border.color: page.borderCard; clip: page.isManga

                ColumnLayout {
                    id: hudCol
                    anchors.fill: parent; anchors.margins: 16; spacing: 14

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "◈"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: page.fs(14); font.bold: true; color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Interface & HUD"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(14); font.bold: true; color: page.fg }
                            Text { text: "Sync visual style with Appearance & Motion settings"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(11); color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

                    Repeater {
                        model: page.hudToggles
                        delegate: RowLayout {
                            id: hudRow
                            required property var modelData
                            Layout.fillWidth: true; spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Text { text: hudRow.modelData.title; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(13); font.bold: true; color: page.fg }
                                Text { text: hudRow.modelData.sub; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(11); color: page.fgMuted }
                            }

                            SettingsKit_UI.SToggle {
                                ui: page.ui
                                checked: Boolean(page[hudRow.modelData.key])
                                onToggled: (v) => { page[hudRow.modelData.key] = v; page.saveSettings(); }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Floating dock position"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(13); font.bold: true; color: page.fg }
                            Text { text: "Placement of the main Screenshot control bar"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(11); color: page.fgMuted }
                        }
                        Row {
                            spacing: 8
                            Repeater {
                                model: page.dockPositions
                                delegate: Rectangle {
                                    id: posBtn
                                    required property var modelData
                                    readonly property bool active: page.dockPosition === modelData.id
                                    height: 32; width: posTxt.implicitWidth + 24; radius: page.btnRadius
                                    color: active ? page.accent : page.bgBase
                                    border.width: active ? 0 : (page.isManga ? 1 : page.cardBorderW)
                                    border.color: page.borderCard
                                    Behavior on color { enabled: page.animOn; ColorAnimation { duration: page.dur(140) } }

                                    Text { id: posTxt; anchors.centerIn: parent; text: posBtn.modelData.label; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(12); font.bold: posBtn.active; color: posBtn.active ? page.onAccentColor : page.fg }
                                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { page.dockPosition = posBtn.modelData.id; page.saveSettings(); } }
                                }
                            }
                        }
                    }
                }
            }
        }

        // CARD 4: OUTPUT & FEEDBACK (static model — zero delegate recreation!)
        Item {
            Layout.fillWidth: true
            implicitHeight: outCol.implicitHeight + 32

            Rectangle { visible: page.isManga; x: 2; y: 2; width: parent.width; height: parent.height; radius: page.cardRadius; color: page.hardShadow }
            Rectangle {
                anchors.fill: parent; radius: page.cardRadius; color: page.bgCard
                border.width: page.cardBorderW; border.color: page.borderCard; clip: page.isManga

                ColumnLayout {
                    id: outCol
                    anchors.fill: parent; anchors.margins: 16; spacing: 14

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: page.iconBoxRadius
                            color: page.iconKind === "plain" ? "transparent" : page.accentSoft
                            border.width: page.iconKind === "manga" ? 1 : 0; border.color: Qt.alpha(page.accent, 0.45)
                            Text { anchors.centerIn: parent; text: "✓"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: page.fs(14); font.bold: true; color: page.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Output & feedback"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(14); font.bold: true; color: page.fg }
                            Text { text: "Clipboard, file saving and capture feedback"; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(11); color: page.fgMuted; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

                    Repeater {
                        model: page.outputToggles
                        delegate: RowLayout {
                            id: outRow
                            required property var modelData
                            Layout.fillWidth: true; spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Text { text: outRow.modelData.title; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(13); font.bold: true; color: page.fg }
                                Text { text: outRow.modelData.sub; textFormat: Text.PlainText; font.family: page.fontSansName; font.pixelSize: page.fs(11); color: page.fgMuted }
                            }

                            SettingsKit_UI.SToggle {
                                ui: page.ui
                                checked: Boolean(page[outRow.modelData.key])
                                onToggled: (v) => { page[outRow.modelData.key] = v; page.saveSettings(); }
                            }
                        }
                    }
                }
            }
        }
    }
}

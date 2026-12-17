import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"

Item {
    id: page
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

    function tVal(prop, fallback) {
        return (Theme && Theme[prop] !== undefined) ? Theme[prop] : fallback;
    }

    property string uiStylePreset: "oneui"
    property string uiColorMode: "light"
    property int uiAutoDarkFrom: 19
    property int uiAutoDarkTo: 7
    property string uiAccentMode: "custom"
    property color uiCustomAccent: "#b6e740"
    property bool uiDynamicColor: false
    property real uiRadiusOverride: -1

    readonly property bool isLight: {
        if (uiColorMode === "light") return true;
        if (uiColorMode === "dark") return false;
        let h = (new Date()).getHours();
        return (uiAutoDarkFrom > uiAutoDarkTo)
            ? !(h >= uiAutoDarkFrom || h < uiAutoDarkTo)
            : !(h >= uiAutoDarkFrom && h < uiAutoDarkTo);
    }

    readonly property color presetAccentColor: {
        switch (uiStylePreset) {
        case "oneui":    return "#3B82F6";
        case "ios":      return "#007AFF";
        case "nothing":  return "#D71921";
        case "material": return "#6750A4";
        case "fluent":   return "#0078D4";
        case "macos":    return "#0A84FF";
        case "gnome":    return "#3584E4";
        case "kde":      return "#3DAEE9";
        case "lite":     return "#22C55E";
        default:         return Theme.accentPrimary;
        }
    }

    readonly property string fontSansName: "Sans"
    readonly property color accent: uiAccentMode === "custom" ? uiCustomAccent : (uiAccentMode === "style" ? presetAccentColor : Theme.accentPrimary)
    readonly property color bgCard: {
        let base = isLight ? Qt.rgba(1.0, 1.0, 1.0, 1.0) : Qt.rgba(0.08, 0.09, 0.12, 1.0);
        return uiDynamicColor ? Qt.tint(base, Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.05 : 0.08)) : base;
    }
    readonly property color bgBase: {
        let sub = isLight ? Qt.rgba(0.945, 0.953, 0.968, 1.0) : Qt.rgba(0.12, 0.14, 0.19, 1.0);
        return uiDynamicColor ? Qt.tint(sub, Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.07 : 0.10)) : sub;
    }
    readonly property color borderCard: isLight ? Qt.rgba(0.06, 0.08, 0.12, 0.11) : Qt.rgba(1.0, 1.0, 1.0, 0.11)
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.22 : 0.16)
    readonly property color fg: isLight ? "#111318" : "#F3F4F6"
    readonly property color fgMuted: isLight ? "#5F6674" : "#9CA3AF"
    readonly property bool accentIsLight: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.58
    readonly property color onAccentColor: accentIsLight ? "#111318" : "#FFFFFF"
    readonly property int baseCardRadius: uiStylePreset === "oneui" ? 22 : (uiStylePreset === "ios" || uiStylePreset === "material" ? 24 : 18)
    readonly property int cardRadius: uiRadiusOverride === 0 ? 0 : (uiRadiusOverride > 4 ? Math.round(uiRadiusOverride) : (uiRadiusOverride > 0 ? Math.round(baseCardRadius * uiRadiusOverride) : baseCardRadius))
    readonly property int tileRadius: Math.max(6, Math.round(cardRadius * 0.68))

    FileView {
        id: uiStyleWatcher
        path: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let u = JSON.parse(text());
                if (u.stylePreset !== undefined) page.uiStylePreset = String(u.stylePreset);
                if (u.colorMode !== undefined) page.uiColorMode = String(u.colorMode);
                if (u.autoDarkFrom !== undefined) page.uiAutoDarkFrom = Number(u.autoDarkFrom);
                if (u.autoDarkTo !== undefined) page.uiAutoDarkTo = Number(u.autoDarkTo);
                if (u.accentMode !== undefined) page.uiAccentMode = String(u.accentMode);
                if (u.customAccent !== undefined) page.uiCustomAccent = u.customAccent;
                if (u.dynamicColor !== undefined) page.uiDynamicColor = Boolean(u.dynamicColor);
                if (u.radiusOverride !== undefined) page.uiRadiusOverride = Number(u.radiusOverride);
            } catch (e) {}
        }
    }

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

    component SettingsToggle: Rectangle {
        property bool checked: false
        signal toggled(bool value)

        width: 48
        height: 26
        radius: 13
        color: checked ? page.accent : page.bgBase
        border.width: 1
        border.color: checked ? page.accent : page.borderCard
        Behavior on color { ColorAnimation { duration: 150 } }

        Rectangle {
            width: 18
            height: 18
            radius: 9
            anchors.verticalCenter: parent.verticalCenter
            x: checked ? parent.width - width - 4 : 4
            color: checked ? page.onAccentColor : page.fgMuted
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.toggled(!parent.checked)
        }
    }

    ColumnLayout {
        id: mainCol
        width: parent.width
        spacing: 16

        // КАРТОЧКА 1: PREVIEW
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: previewCol.implicitHeight + 32
            radius: page.cardRadius
            color: page.bgCard
            border.width: 1
            border.color: page.borderCard

            ColumnLayout {
                id: previewCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 30; height: 30; radius: 9
                        color: page.accentSoft
                        Text {
                            anchors.centerIn: parent
                            text: "⌖"
                            font { family: Theme.fontMono; pixelSize: 15; bold: true }
                            color: page.accent
                        }
                    }

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Preview"
                            font { family: page.fontSansName; pixelSize: 14; bold: true }
                            color: page.fg
                        }
                        Text {
                            text: page.defaultMode.toUpperCase() + " · Dim " + Math.round(page.backdropDim * 100) + "% · Live synced"
                            font { family: page.fontSansName; pixelSize: 11 }
                            color: page.fgMuted
                        }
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
                            x: 18; y: 16; width: 170; height: 96; radius: 8
                            color: "#222A3A"
                            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
                        }
                        Rectangle {
                            x: 130; y: 34; width: 210; height: 100; radius: 8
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
                                width: 68; height: 16; radius: 5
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
                            width: 184; height: 24; radius: 10
                            color: page.bgCard
                            border.width: 1; border.color: page.borderCard

                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle {
                                    width: 44; height: 16; radius: 6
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
                                    width: 42; height: 16; radius: 8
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
                        Layout.preferredWidth: 230
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: "Crosshair"
                                font { family: page.fontSansName; pixelSize: 12 }
                                color: page.fgMuted
                            }
                            SettingsToggle {
                                checked: page.showCrosshair
                                onToggled: (v) => { page.showCrosshair = v; page.saveSettings(); }
                            }

                            Text {
                                text: "Loupe"
                                font { family: page.fontSansName; pixelSize: 12 }
                                color: page.fgMuted
                            }
                            SettingsToggle {
                                checked: page.showLoupe
                                onToggled: (v) => { page.showLoupe = v; page.saveSettings(); }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Item {
                                id: dimSlider
                                Layout.fillWidth: true
                                height: 24

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 10
                                    radius: 5
                                    color: page.bgBase
                                    border.width: 1
                                    border.color: page.borderCard

                                    Rectangle {
                                        width: Math.max(10, parent.width * (page.backdropDim / 0.85))
                                        height: parent.height
                                        radius: 5
                                        color: page.accent
                                    }
                                }

                                Rectangle {
                                    width: 6
                                    height: 22
                                    radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * (page.backdropDim / 0.85)))
                                    color: page.fgMuted
                                }

                                MouseArea {
                                    anchors.fill: parent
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
                                Layout.preferredWidth: 36
                                horizontalAlignment: Text.AlignRight
                                text: Math.round(page.backdropDim * 100) + "%"
                                font { family: page.fontSansName; pixelSize: 12; bold: true }
                                color: page.fgMuted
                            }
                        }

                        RowLayout {
                            spacing: 10

                            Rectangle {
                                height: 34
                                width: testTxt.implicitWidth + 28
                                radius: 17
                                color: testMa.containsMouse ? Qt.lighter(page.accent, 1.12) : page.accent
                                Text {
                                    id: testTxt
                                    anchors.centerIn: parent
                                    text: "Test capture"
                                    font { family: page.fontSansName; pixelSize: 12; bold: true }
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
                                height: 34
                                width: rstTxt.implicitWidth + 24
                                radius: 17
                                color: rstMa.containsMouse ? Qt.rgba(page.accent.r, page.accent.g, page.accent.b, 0.24) : page.accentSoft
                                Text {
                                    id: rstTxt
                                    anchors.centerIn: parent
                                    text: "Reset"
                                    font { family: page.fontSansName; pixelSize: 12; bold: true }
                                    color: page.accent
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

        // КАРТОЧКА 2: DEFAULT CAPTURE MODE
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: modeCardCol.implicitHeight + 32
            radius: page.cardRadius
            color: page.bgCard
            border.width: 1
            border.color: page.borderCard

            ColumnLayout {
                id: modeCardCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                RowLayout {
                    spacing: 10
                    Rectangle {
                        width: 30; height: 30; radius: 9
                        color: page.accentSoft
                        Text {
                            anchors.centerIn: parent
                            text: "✂"
                            font { family: Theme.fontMono; pixelSize: 14; bold: true }
                            color: page.accent
                        }
                    }
                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Default capture mode"
                            font { family: page.fontSansName; pixelSize: 14; bold: true }
                            color: page.fg
                        }
                        Text {
                            text: "Initial selection tool when opening Screenshot"
                            font { family: page.fontSansName; pixelSize: 11 }
                            color: page.fgMuted
                        }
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
                            required property var modelData
                            readonly property bool selected: page.defaultMode === modelData.id
                            Layout.fillWidth: true
                            Layout.preferredHeight: 84
                            radius: page.tileRadius
                            color: selected ? page.accentSoft : page.bgBase
                            border.width: selected ? 2 : 1
                            border.color: selected ? page.accent : page.borderCard

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: modelData.title
                                        font { family: page.fontSansName; pixelSize: 13; bold: true }
                                        color: page.fg
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        visible: selected
                                        width: 18; height: 18; radius: 9
                                        color: page.accent
                                        Text {
                                            anchors.centerIn: parent
                                            text: "✓"
                                            font { family: Theme.fontMono; pixelSize: 10; bold: true }
                                            color: page.onAccentColor
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.sub
                                    font { family: page.fontSansName; pixelSize: 10 }
                                    color: page.fgMuted
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    page.defaultMode = modelData.id;
                                    page.saveSettings();
                                }
                            }
                        }
                    }
                }
            }
        }

        // КАРТОЧКА 3: INTERFACE & HUD
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: hudCol.implicitHeight + 32
            radius: page.cardRadius
            color: page.bgCard
            border.width: 1
            border.color: page.borderCard

            ColumnLayout {
                id: hudCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                RowLayout {
                    spacing: 10
                    Rectangle {
                        width: 30; height: 30; radius: 9
                        color: page.accentSoft
                        Text {
                            anchors.centerIn: parent
                            text: "◈"
                            font { family: Theme.fontMono; pixelSize: 14; bold: true }
                            color: page.accent
                        }
                    }
                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Interface & HUD"
                            font { family: page.fontSansName; pixelSize: 14; bold: true }
                            color: page.fg
                        }
                        Text {
                            text: "Sync visual style with Appearance & Motion settings"
                            font { family: page.fontSansName; pixelSize: 11 }
                            color: page.fgMuted
                        }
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
                                font { family: page.fontSansName; pixelSize: 13; bold: true }
                                color: page.fg
                            }
                            Text {
                                text: modelData.sub
                                font { family: page.fontSansName; pixelSize: 11 }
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
                            font { family: page.fontSansName; pixelSize: 13; bold: true }
                            color: page.fg
                        }
                        Text {
                            text: "Placement of the main Screenshot control bar"
                            font { family: page.fontSansName; pixelSize: 11 }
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
                                height: 30
                                width: posTxt.implicitWidth + 24
                                radius: 15
                                color: active ? page.accent : page.bgBase
                                border.width: 1
                                border.color: active ? page.accent : page.borderCard

                                Text {
                                    id: posTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font { family: page.fontSansName; pixelSize: 12; bold: active }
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

        // КАРТОЧКА 4: OUTPUT & FEEDBACK
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: outCol.implicitHeight + 32
            radius: page.cardRadius
            color: page.bgCard
            border.width: 1
            border.color: page.borderCard

            ColumnLayout {
                id: outCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                RowLayout {
                    spacing: 10
                    Rectangle {
                        width: 30; height: 30; radius: 9
                        color: page.accentSoft
                        Text {
                            anchors.centerIn: parent
                            text: "✓"
                            font { family: Theme.fontMono; pixelSize: 14; bold: true }
                            color: page.accent
                        }
                    }
                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Output & feedback"
                            font { family: page.fontSansName; pixelSize: 14; bold: true }
                            color: page.fg
                        }
                        Text {
                            text: "Clipboard, file saving and capture feedback"
                            font { family: page.fontSansName; pixelSize: 11 }
                            color: page.fgMuted
                        }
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
                                font { family: page.fontSansName; pixelSize: 13; bold: true }
                                color: page.fg
                            }
                            Text {
                                text: modelData.sub
                                font { family: page.fontSansName; pixelSize: 11 }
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

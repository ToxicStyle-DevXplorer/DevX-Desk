// =========================================================================
// [UI] DEVX COMPONENT STYLE OVERLAY — Per-Component Visual Style Editor
// 60-144 FPS: lazy tabs, targeted Theme updates, transient FBO layer,
// hover/click-only motion preview, 200ms debounced disk flush on close.
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../../theme"

PanelWindow {
    id: win

    readonly property string moduleId: Theme.styleEditorModuleId
    readonly property string moduleTitle: Theme.styleEditorTitle !== "" ? Theme.styleEditorTitle : moduleId

    property var rawOv: Theme.rawOverrideFor(moduleId)
    property var st: Theme.resolveStyle(moduleId)
    readonly property bool ovEnabled: rawOv !== null && rawOv.enabled === true
    readonly property var effOv: ovEnabled ? rawOv : null

    property int activeTab: 0
    property real windowOpacity: 0.0
    property bool windowAnimating: false
    property string previewAnimId: ""
    property bool isMaximized: false

    onModuleIdChanged: {
        rawOv = Theme.rawOverrideFor(moduleId);
        st = Theme.resolveStyle(moduleId);
        previewAnimId = "";
        activeTab = 0;
        contentFlick.contentY = 0;
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === win.moduleId) {
                win.rawOv = Theme.rawOverrideFor(win.moduleId);
                win.st = Theme.resolveStyle(win.moduleId);
            }
        }
        function onStyleEditorOpenChanged(): void {
            if (Theme.styleEditorOpen) win.runOpenAnim();
            else win.runCloseAnim();
        }
    }

    // Текущие эффективные значения редактируемого компонента (при выключенном override — реальная глобальная тема)
    readonly property string curStylePreset: (effOv && typeof effOv.stylePreset === "string") ? effOv.stylePreset : Theme.uiStylePreset
    readonly property string curColorMode: (effOv && typeof effOv.colorMode === "string") ? effOv.colorMode : Theme.uiColorMode
    readonly property int curAutoDarkFrom: (effOv && typeof effOv.autoDarkFrom === "number") ? effOv.autoDarkFrom : Theme.uiAutoDarkFrom
    readonly property int curAutoDarkTo: (effOv && typeof effOv.autoDarkTo === "number") ? effOv.autoDarkTo : Theme.uiAutoDarkTo
    readonly property string curAccentMode: (effOv && typeof effOv.accentMode === "string") ? effOv.accentMode : Theme.uiAccentMode
    readonly property color curCustomAccent: (effOv && typeof effOv.customAccent === "string" && effOv.customAccent.length > 0)
                                             ? Qt.color(effOv.customAccent) : Theme.uiCustomAccent
    readonly property bool curDynamicColor: (effOv && typeof effOv.dynamicColor === "boolean") ? effOv.dynamicColor : Theme.uiDynamicColor
    readonly property real curRadiusOverride: (effOv && typeof effOv.radiusOverride === "number") ? effOv.radiusOverride : Theme.uiRadiusOverride
    readonly property real curOpacityOverride: (effOv && typeof effOv.opacityOverride === "number") ? effOv.opacityOverride : Theme.uiOpacityOverride
    readonly property real curFontScale: (effOv && typeof effOv.fontScale === "number") ? effOv.fontScale : Theme.uiFontScale
    readonly property string curAnimProfile: (effOv && typeof effOv.animProfile === "string") ? effOv.animProfile : Theme.uiAnimProfile
    readonly property real curAnimSpeed: (effOv && typeof effOv.animSpeed === "number") ? effOv.animSpeed : Theme.uiAnimSpeed
    readonly property real curOvershootMul: (effOv && typeof effOv.overshootMul === "number") ? effOv.overshootMul : Theme.uiOvershootMul

    // Статические модели (0 пересоздания делегатов при кликах)
    readonly property var colorModes: [
        { "id": "light", "t": "Light" },
        { "id": "dark",  "t": "Dark" },
        { "id": "auto",  "t": "Auto" }
    ]
    readonly property var accentSources: [
        { "id": "preset", "t": "Style" },
        { "id": "system", "t": "Theme" },
        { "id": "custom", "t": "Custom" }
    ]
    readonly property var allAnimProfiles: [
        { "id": "auto", "name": "Auto", "sub": "Follow the system style", "mul": 1.0, "std": Easing.OutCubic, "emph": Easing.OutBack, "ov": 1.0 }
    ].concat(Theme._animProfiles)
    readonly property var speedPresets: [0, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0]

    // Адаптер токенов для SettingsKit_UI и SScrollBar
    QtObject {
        id: uiKit
        readonly property var sty: Theme._presetMap[win.st.styleId] || Theme.allStylePresets[0]
        readonly property var mot: Theme._animMap[Theme.uiReduceMotion ? "minimal" : (win.curAnimProfile === "auto" ? sty.anim : win.curAnimProfile)] || Theme._animProfiles[0]
        readonly property bool isDark: win.st.isDark
        readonly property bool isManga: win.st.isManga
        readonly property bool perfMode: Theme.uiPerfMode
        readonly property bool solidSurfaces: win.st.solid
        readonly property color cBg: win.st.bg
        readonly property color cSurface: win.st.card
        readonly property color cText: win.st.text
        readonly property color cTextDim: win.st.textDim
        readonly property color accent: win.st.accent
        readonly property color onAccent: win.st.onAccent
        readonly property color cardColor: isManga ? win.st.card : Qt.alpha(win.st.card, isDark ? 0.78 : 0.90)
        readonly property int cardBorderW: sty.border !== undefined ? sty.border : 1
        readonly property color inkBorder: isManga ? Qt.alpha(cText, 0.16) : Qt.alpha(cText, 0.08)
        readonly property color inkBorderActive: isManga ? Qt.alpha(accent, 0.55) : accent
        readonly property color hardShadow: Qt.rgba(0, 0, 0, isDark ? 0.45 : 0.10)
        readonly property color hardShadowActive: Qt.alpha(accent, isDark ? 0.34 : 0.20)
        readonly property string fontUi: win.st.fontDisplay
        readonly property string iconKind: sty.icon || "manga"
        readonly property string selKind: sty.sel || "manga"
        readonly property string switchKind: sty.sw || "manga"
        readonly property real durMul: win.st.durMul
        readonly property int easeEmph: win.st.easeEmph
        readonly property real overshoot: win.st.overshoot
        readonly property bool hoverFx: Theme.uiAnimHover && win.st.allowAnims && !Theme.uiPerfMode && !Theme.uiReduceMotion
        readonly property real densK: 0.95

        function r(base) { return win.st.rad(base); }
        function fs(px) { return win.st.fs(px); }
        function dur(ms) { return win.st.dur(ms); }
        function glass(col, a) { return Qt.alpha(col, a); }
        function onColor(c) { return Theme._onColor(c); }
        function pad2(v) { return v < 10 ? ("0" + v) : String(v); }
    }

    function runOpenAnim(): void {
        closeAnim.stop();
        win.activeTab = 0;
        contentFlick.contentY = 0;
        if (Theme.uiPerfMode || Theme.uiReduceMotion || !win.st.allowAnims) {
            win.windowAnimating = false;
            win.windowOpacity = 1.0;
            return;
        }
        win.windowAnimating = true;
        openAnim.restart();
    }

    function runCloseAnim(): void {
        openAnim.stop();
        previewStopTimer.stop();
        win.previewAnimId = "";
        Theme.flushComponentOverrideSave();
        if (Theme.uiPerfMode || Theme.uiReduceMotion || !win.st.allowAnims) {
            win.windowAnimating = false;
            win.windowOpacity = 0.0;
            return;
        }
        win.windowAnimating = true;
        closeAnim.restart();
    }

    NumberAnimation {
        id: openAnim
        target: win
        property: "windowOpacity"
        to: 1.0
        duration: Math.max(120, Math.min(240, win.st.dur(210)))
        easing.type: Easing.OutCubic
        onFinished: win.windowAnimating = false
    }

    NumberAnimation {
        id: closeAnim
        target: win
        property: "windowOpacity"
        to: 0.0
        duration: Math.max(90, Math.min(180, win.st.dur(150)))
        easing.type: Easing.InCubic
        onFinished: win.windowAnimating = false
    }

    Timer {
        id: previewStopTimer
        interval: 1700
        repeat: false
        onTriggered: win.previewAnimId = ""
    }

    Component.onCompleted: {
        if (Theme.styleEditorOpen) runOpenAnim();
    }

    Component.onDestruction: {
        openAnim.stop();
        closeAnim.stop();
        previewStopTimer.stop();
        Theme.flushComponentOverrideSave();
    }

    function currentDraftObj() {
        return {
            enabled: true,
            stylePreset: win.curStylePreset,
            colorMode: win.curColorMode,
            autoDarkFrom: win.curAutoDarkFrom,
            autoDarkTo: win.curAutoDarkTo,
            accentMode: win.curAccentMode,
            customAccent: win.curCustomAccent.toString(),
            dynamicColor: win.curDynamicColor,
            radiusOverride: win.curRadiusOverride,
            opacityOverride: win.curOpacityOverride,
            fontScale: win.curFontScale,
            animProfile: win.curAnimProfile,
            animSpeed: win.curAnimSpeed,
            overshootMul: win.curOvershootMul
        };
    }

    function applyPatch(patch) {
        if (!win.moduleId) return;
        const full = currentDraftObj();
        const ks = Object.keys(patch);
        for (let i = 0; i < ks.length; i++) {
            const k = ks[i];
            full[k] = (k === "customAccent") ? String(patch[k]) : patch[k];
        }
        full.enabled = true;
        Theme.saveComponentOverride(win.moduleId, full);
    }

    function applyPresetChoice(presetId) {
        const p = Theme._presetMap[presetId] || Theme._stylePresets[0];
        applyPatch({
            stylePreset: p.id,
            accentMode: p.id === "system" ? "system" : "preset",
            dynamicColor: Boolean(p.dyn),
            radiusOverride: -1,
            opacityOverride: -1
        });
    }

    function setEnabledFlag(en) {
        if (!win.moduleId) return;
        const full = currentDraftObj();
        full.enabled = Boolean(en);
        Theme.saveComponentOverride(win.moduleId, full);
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: Theme.styleEditorOpen || windowOpacity > 0.01

    WlrLayershell.namespace: "devx-component-style"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Theme.styleEditorOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    Shortcut {
        sequence: "Escape"
        onActivated: Theme.closeComponentStyle()
    }

    // Полупрозрачная подложка — клик мимо окна закрывает редактор
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, win.st.isDark ? 0.42 : 0.24)
        opacity: win.windowOpacity

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: Theme.closeComponentStyle()
        }
    }

    // Основная плавающая панель (transient FBO layer строго во время анимации открытия/закрытия)
    Rectangle {
        id: panelCard
        anchors.centerIn: parent
        width: Math.round(win.isMaximized ? Math.max(640, win.width - 36) : Math.min(1040, Math.max(620, win.width - 56)))
        height: Math.round(win.isMaximized ? Math.max(480, win.height - 44) : Math.min(820, Math.max(520, win.height - 64)))
        radius: uiKit.r(24)
        color: Qt.alpha(uiKit.cBg, win.st.alpha)
        border.width: 1
        border.color: uiKit.isManga ? uiKit.inkBorder : Qt.alpha(uiKit.cText, 0.14)
        opacity: win.windowOpacity
        scale: 0.96 + 0.04 * win.windowOpacity
        layer.enabled: win.windowAnimating
        clip: true

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // ШАПКА
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: uiKit.r(10)
                    color: Qt.alpha(uiKit.accent, 0.16)
                    border.width: 1
                    border.color: Qt.alpha(uiKit.accent, 0.45)

                    Text {
                        anchors.centerIn: parent
                        text: "\uf1fc"
                        textFormat: Text.PlainText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 15
                        color: uiKit.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: "Visual Style // " + win.moduleTitle
                        textFormat: Text.PlainText
                        color: uiKit.cText
                        font.family: uiKit.fontUi
                        font.pixelSize: uiKit.fs(16)
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Персональный стиль только для этого компонента (" + win.moduleId + ")"
                        textFormat: Text.PlainText
                        color: uiKit.cTextDim
                        font.family: uiKit.fontUi
                        font.pixelSize: uiKit.fs(11)
                        elide: Text.ElideRight
                    }
                }

                Row {
                    spacing: 8
                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Свой стиль"
                        textFormat: Text.PlainText
                        color: win.ovEnabled ? uiKit.accent : uiKit.cTextDim
                        font.family: uiKit.fontUi
                        font.pixelSize: uiKit.fs(12)
                        font.bold: win.ovEnabled
                    }

                    SettingsKit_UI.SToggle {
                        anchors.verticalCenter: parent.verticalCenter
                        ui: uiKit
                        checked: win.ovEnabled
                        onToggled: (v) => win.setEnabledFlag(v)
                    }
                }

                SettingsKit_UI.SButton {
                    ui: uiKit
                    primary: false
                    text: "Сбросить"
                    enabled: win.rawOv !== null
                    onClicked: Theme.resetComponentOverride(win.moduleId)
                }

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: uiKit.r(10)
                    color: closeHover.hovered ? Qt.alpha(uiKit.cText, 0.12) : Qt.alpha(uiKit.cText, 0.05)
                    border.width: 1
                    border.color: closeHover.hovered ? Qt.alpha(uiKit.cText, 0.25) : uiKit.inkBorder

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        textFormat: Text.PlainText
                        color: uiKit.cText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 16
                        font.bold: true
                    }

                    HoverHandler { id: closeHover }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Theme.closeComponentStyle()
                    }
                }
            }

            // 2 ЧИСТЫЕ ВКЛАДКИ: Style & Color | Motion
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // 2 ЧИСТЫЕ ВКЛАДКИ НА GPU iOS-КАПСУЛЕ: Style & Color | Motion
                Rectangle {
                    id: styleTabsTrack
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: 272
                    radius: uiKit.r(10)
                    color: Qt.alpha(uiKit.cText, 0.05)
                    border.width: 1
                    border.color: uiKit.inkBorder
                    readonly property real segW: (width - 6) / 2

                    Rectangle {
                        x: 3; y: 3
                        width: Math.round(styleTabsTrack.segW)
                        height: styleTabsTrack.height - 6
                        radius: Math.max(6, uiKit.r(8))
                        color: uiKit.accent
                        transform: Translate {
                            x: Math.round(win.activeTab * styleTabsTrack.segW)
                            Behavior on x {
                                enabled: uiKit.hoverFx
                                NumberAnimation { duration: uiKit.dur(220); easing.type: Easing.OutBack; easing.overshoot: 0.85 }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 0

                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            scale: (uiKit.hoverFx && stTab0Ma.pressed) ? 0.94 : 1.0
                            Behavior on scale { enabled: uiKit.hoverFx; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                            Text {
                                anchors.centerIn: parent
                                text: "\uf1fc  Style & Color"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: uiKit.fontUi
                                font.pixelSize: uiKit.fs(11)
                                font.bold: win.activeTab === 0
                                color: win.activeTab === 0 ? uiKit.onAccent : uiKit.cText
                            }
                            MouseArea {
                                id: stTab0Ma
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { win.activeTab = 0; contentFlick.contentY = 0; }
                            }
                        }

                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            scale: (uiKit.hoverFx && stTab1Ma.pressed) ? 0.94 : 1.0
                            Behavior on scale { enabled: uiKit.hoverFx; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                            Text {
                                anchors.centerIn: parent
                                text: "\uf0e7  Motion"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: uiKit.fontUi
                                font.pixelSize: uiKit.fs(11)
                                font.bold: win.activeTab === 1
                                color: win.activeTab === 1 ? uiKit.onAccent : uiKit.cText
                            }
                            MouseArea {
                                id: stTab1Ma
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { win.activeTab = 1; contentFlick.contentY = 0; }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: win.ovEnabled ? "OVERRIDE ACTIVE" : "USING GLOBAL THEME"
                    textFormat: Text.PlainText
                    color: win.ovEnabled ? uiKit.accent : uiKit.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Qt.alpha(uiKit.cText, 0.09)
            }

            // СКРОЛЛИРУЕМЫЙ КОНТЕНТ С ЛЕНИВЫМИ ВКЛАДКАМИ (pixelAligned)
            Flickable {
                id: contentFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: bodyHost.implicitHeight + 16
                clip: true
                pixelAligned: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: SScrollBar { ui: uiKit }

                Item {
                    id: bodyHost
                    width: Math.max(200, contentFlick.width - 22)
                    implicitHeight: win.activeTab === 0
                                    ? (styleTabLoader.item ? styleTabLoader.item.implicitHeight : 0)
                                    : (motionTabLoader.item ? motionTabLoader.item.implicitHeight : 0)

                    // ЛЕНИВАЯ ВКЛАДКА 0: Style & Color (0 узлов, когда открыт Motion)
                    Loader {
                        id: styleTabLoader
                        width: parent.width
                        active: win.activeTab === 0
                        visible: active
                        sourceComponent: styleColorTabComp
                    }

                    // ЛЕНИВАЯ ВКЛАДКА 1: Motion (0 узлов и 0 анимаций, когда открыт Style & Color)
                    Loader {
                        id: motionTabLoader
                        width: parent.width
                        active: win.activeTab === 1
                        visible: active
                        sourceComponent: motionTabComp
                    }
                }
            }
        }
    }

    // =========================================================================
    // ВКЛАДКА 0: SYSTEM STYLE + COLOR + FINE-TUNING
    // =========================================================================
    Component {
        id: styleColorTabComp

        ColumnLayout {
            id: styleCol
            width: bodyHost.width
            spacing: 12

            // КАРТОЧКА 1: SYSTEM STYLE (12 пресетов ОС, без clip и Canvas)
            SettingsKit_UI.SCard {
                ui: uiKit
                title: "System style"
                subtitle: "Переключает палитру, скругления, шрифты и характер только для " + win.moduleTitle
                icon: "\uf1fc"
                stamp: "[ LOCAL // PRESETS ]"

                GridLayout {
                    Layout.fillWidth: true
                    columns: Math.max(2, Math.floor((styleCol.width - 32) / 172))
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                        model: Theme.allStylePresets
                        delegate: Rectangle {
                            id: stTile
                            required property var modelData
                            readonly property bool isSel: win.curStylePreset === modelData.id
                            readonly property var tp: uiKit.isDark ? modelData.dark : modelData.light
                            readonly property color tAccent: modelData.accent !== "" ? Qt.color(modelData.accent) : Theme.accentPrimary

                            Layout.fillWidth: true
                            Layout.preferredHeight: 112
                            radius: Math.round(18 * modelData.r)
                            color: tp.bg
                            border.width: isSel ? 2 : 1
                            border.color: isSel ? uiKit.accent : Qt.alpha(uiKit.cText, 0.14)
                            scale: stM.pressed ? 0.96 : ((stHover.hovered && uiKit.hoverFx) ? 1.02 : 1.0)
                            Behavior on scale {
                                enabled: uiKit.hoverFx
                                NumberAnimation { duration: uiKit.dur(180); easing.type: uiKit.easeEmph; easing.overshoot: uiKit.overshoot }
                            }

                            Rectangle {
                                x: 8; y: 8; width: parent.width - 16; height: 44
                                radius: Math.round(12 * stTile.modelData.r)
                                color: stTile.tp.surface
                                border.width: stTile.modelData.id === "system" ? 1 : 0
                                border.color: Qt.alpha(stTile.tp.text, 0.14)

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    spacing: 7

                                    Rectangle {
                                        width: 18; height: 18
                                        anchors.verticalCenter: parent.verticalCenter
                                        radius: stTile.modelData.icon === "circle" ? 9 : (stTile.modelData.icon === "squircle" ? 6 : (stTile.modelData.icon === "square" ? 3 : (stTile.modelData.icon === "manga" ? 5 : 0)))
                                        color: stTile.modelData.icon === "plain" ? "transparent" : stTile.tAccent
                                        border.width: stTile.modelData.icon === "plain" ? 1.5 : 0
                                        border.color: stTile.tAccent
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 3
                                        Rectangle { width: 46; height: 5; radius: 2.5; color: stTile.tp.text; opacity: 0.85 }
                                        Rectangle { width: 30; height: 4; radius: 2; color: stTile.tp.dim; opacity: 0.7 }
                                    }
                                }

                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: stTile.modelData.sw === "fluent" ? 22 : 26
                                    height: stTile.modelData.sw === "fluent" ? 11 : 14
                                    radius: stTile.modelData.sw === "manga" ? 3 : height / 2
                                    color: stTile.tAccent

                                    Rectangle {
                                        width: parent.height - 4; height: width
                                        radius: stTile.modelData.sw === "manga" ? 2 : width / 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        anchors.rightMargin: 2
                                        color: "#ffffff"
                                    }
                                }
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 10
                                anchors.rightMargin: 32
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: stTile.modelData.name
                                    textFormat: Text.PlainText
                                    color: stTile.tp.text
                                    font.family: stTile.modelData.font
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: stTile.modelData.sub
                                    textFormat: Text.PlainText
                                    color: stTile.tp.dim
                                    font.family: stTile.modelData.font
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                visible: Boolean(stTile.modelData.isPack)
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 6
                                height: 15
                                width: ovPackTxt.implicitWidth + 8
                                radius: Math.max(3, Math.round(5 * stTile.modelData.r))
                                color: stTile.tAccent

                                Text {
                                    id: ovPackTxt
                                    anchors.centerIn: parent
                                    text: "PACK"
                                    textFormat: Text.PlainText
                                    color: Theme._onColor(stTile.tAccent)
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                visible: stTile.isSel
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                width: 20; height: 20; radius: 10
                                color: uiKit.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00c"
                                    textFormat: Text.PlainText
                                    color: uiKit.onAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 9
                                }
                            }

                            HoverHandler { id: stHover }
                            MouseArea {
                                id: stM
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.applyPresetChoice(stTile.modelData.id)
                            }
                        }
                    }
                }
            }

            // КАРТОЧКА 2: COLOR
            SettingsKit_UI.SCard {
                ui: uiKit
                title: "Color"
                subtitle: "Theme mode, accent color and Material You dynamic color"
                icon: "\uf53f"
                stamp: "[ LOCAL // PALETTE ]"

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Theme mode"
                    subtitle: win.curColorMode === "auto"
                              ? ("Dark from " + uiKit.pad2(win.curAutoDarkFrom) + ":00 to " + uiKit.pad2(win.curAutoDarkTo) + ":00")
                              : (uiKit.isDark ? "Dark surface" : "Light surface (high-contrast accent)")

                    Repeater {
                        model: win.colorModes
                        delegate: SettingsKit_UI.SChip {
                            required property var modelData
                            ui: uiKit
                            text: modelData.t
                            selected: win.curColorMode === modelData.id
                            onClicked: win.applyPatch({ colorMode: modelData.id })
                        }
                    }
                }

                SettingsKit_UI.SRow {
                    visible: win.curColorMode === "auto"
                    ui: uiKit
                    title: "Dark hours"
                    subtitle: "Автоматическое переключение по времени суток"

                    SettingsKit_UI.SStepper {
                        ui: uiKit; value: win.curAutoDarkFrom; from: 0; to: 23; suffix: ":00"
                        onEdited: (v) => win.applyPatch({ autoDarkFrom: v })
                    }
                    SettingsKit_UI.SText { ui: uiKit; text: "→"; dim: true }
                    SettingsKit_UI.SStepper {
                        ui: uiKit; value: win.curAutoDarkTo; from: 0; to: 23; suffix: ":00"
                        onEdited: (v) => win.applyPatch({ autoDarkTo: v })
                    }
                }

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Accent source"

                    Repeater {
                        model: win.accentSources
                        delegate: SettingsKit_UI.SChip {
                            required property var modelData
                            ui: uiKit
                            text: modelData.t
                            selected: win.curAccentMode === modelData.id
                            onClicked: win.applyPatch({ accentMode: modelData.id })
                        }
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: Theme.uiAccentSwatches
                        delegate: Rectangle {
                            id: swTile
                            required property string modelData
                            readonly property bool isSel: win.curAccentMode === "custom" && Qt.colorEqual(win.curCustomAccent, modelData)

                            width: 32; height: 32
                            radius: (uiKit.iconKind === "square" || uiKit.iconKind === "manga") ? 8 : 16
                            color: modelData
                            border.width: isSel ? 2.5 : (uiKit.isManga ? 1 : 0)
                            border.color: isSel ? uiKit.cText : uiKit.inkBorder
                            scale: (swHover.hovered && uiKit.hoverFx) ? 1.12 : 1.0
                            Behavior on scale {
                                enabled: uiKit.hoverFx
                                NumberAnimation { duration: uiKit.dur(160); easing.type: uiKit.easeEmph; easing.overshoot: uiKit.overshoot }
                            }

                            Text {
                                visible: swTile.isSel
                                anchors.centerIn: parent
                                text: "\uf00c"
                                textFormat: Text.PlainText
                                color: uiKit.onColor(swTile.modelData)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                            }

                            HoverHandler { id: swHover }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.applyPatch({ customAccent: swTile.modelData, accentMode: "custom" })
                            }
                        }
                    }
                }

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Custom hue"
                    subtitle: "Drag across the rainbow · " + win.curCustomAccent.toString()

                    Rectangle {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        radius: 12
                        color: win.curCustomAccent
                        border.width: 2
                        border.color: Qt.alpha(uiKit.cText, 0.3)
                    }
                }

                Rectangle {
                    id: hueBar
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    radius: uiKit.r(11)
                    border.width: uiKit.isManga ? 1 : 0
                    border.color: uiKit.inkBorder

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.00; color: "#ff0000" }
                        GradientStop { position: 0.17; color: "#ffff00" }
                        GradientStop { position: 0.33; color: "#00ff00" }
                        GradientStop { position: 0.50; color: "#00ffff" }
                        GradientStop { position: 0.67; color: "#0000ff" }
                        GradientStop { position: 0.83; color: "#ff00ff" }
                        GradientStop { position: 1.00; color: "#ff0000" }
                    }

                    Rectangle {
                        id: hueMarker
                        x: 0
                        width: 8; height: 28; radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        transform: Translate { x: Math.round(Math.max(0, win.curCustomAccent.hslHue) * Math.max(0, hueBar.width - hueMarker.width)) }
                        color: "#ffffff"
                        border.width: 1.5
                        border.color: "#18181b"
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        preventStealing: true
                        cursorShape: Qt.PointingHandCursor
                        function pick(mx) {
                            const h = Math.max(0, Math.min(0.999, mx / Math.max(1, width)));
                            const col = Qt.hsla(h, 0.78, 0.58, 1.0);
                            win.applyPatch({ customAccent: col.toString(), accentMode: "custom" });
                        }
                        onPressed: (m) => pick(m.x)
                        onPositionChanged: (m) => { if (pressed) pick(m.x); }
                        onReleased: Theme.flushComponentOverrideSave()
                    }
                }

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Dynamic color (Material You)"
                    subtitle: "Tint backgrounds and cards with the accent hue"

                    SettingsKit_UI.SToggle {
                        ui: uiKit
                        checked: win.curDynamicColor
                        onToggled: (v) => win.applyPatch({ dynamicColor: v })
                    }
                }
            }

            // КАРТОЧКА 3: FINE-TUNING
            SettingsKit_UI.SCard {
                ui: uiKit
                title: "Fine-tuning"
                subtitle: "Точная настройка скруглений, прозрачности и размера текста"
                icon: "\uf1de"
                stamp: "[ LOCAL // TUNING ]"

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Corner roundness"
                    subtitle: win.curRadiusOverride < 0
                              ? ("From style · " + uiKit.sty.r.toFixed(2) + "x")
                              : (win.curRadiusOverride.toFixed(2) + "x")

                    SettingsKit_UI.SButton {
                        ui: uiKit
                        visible: win.curRadiusOverride >= 0
                        primary: false
                        text: "Reset"
                        onClicked: win.applyPatch({ radiusOverride: -1 })
                    }
                }

                SettingsKit_UI.SSlider {
                    ui: uiKit
                    from: 0; to: 2; stepSize: 0.05
                    value: win.st.rMul
                    onMoved: (v) => win.applyPatch({ radiusOverride: Math.round(v * 100) / 100 })
                }

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Window transparency"
                    subtitle: win.st.solid
                              ? "Off — solid surfaces / performance mode"
                              : (Math.round((1 - win.st.alpha) * 100) + "% see-through")

                    SettingsKit_UI.SButton {
                        ui: uiKit
                        visible: win.curOpacityOverride >= 0
                        primary: false
                        text: "Reset"
                        onClicked: win.applyPatch({ opacityOverride: -1 })
                    }
                }

                SettingsKit_UI.SSlider {
                    ui: uiKit
                    enabled: !win.st.solid
                    opacity: enabled ? 1.0 : 0.4
                    from: 0.12; to: 1.0; stepSize: 0.01
                    value: win.st.alpha
                    onMoved: (v) => win.applyPatch({ opacityOverride: Math.round(v * 100) / 100 })
                }

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Text size"
                    subtitle: Math.round(win.curFontScale * 100) + "%"
                }

                SettingsKit_UI.SSlider {
                    ui: uiKit
                    from: 0.8; to: 1.35; stepSize: 0.05
                    value: win.curFontScale
                    onMoved: (v) => win.applyPatch({ fontScale: Math.round(v * 100) / 100 })
                }
            }
        }
    }

    // =========================================================================
    // ВКЛАДКА 1: MOTION (лениво создаётся только при активной вкладке Motion)
    // =========================================================================
    Component {
        id: motionTabComp

        ColumnLayout {
            id: motionCol
            width: bodyHost.width
            spacing: 12

            SettingsKit_UI.SCard {
                ui: uiKit
                title: "Animation style"
                subtitle: Theme.uiReduceMotion
                          ? "Reduce motion is on — using Minimal"
                          : (win.curAnimProfile === "auto"
                             ? ("Auto — follows " + uiKit.sty.name + ": " + uiKit.mot.name)
                             : (uiKit.mot.name + " · " + uiKit.mot.sub))
                icon: "\uf0e7"
                stamp: "[ LOCAL // MOTION ]"

                GridLayout {
                    Layout.fillWidth: true
                    columns: Math.max(2, Math.floor((motionCol.width - 32) / 185))
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                        model: win.allAnimProfiles
                        delegate: Rectangle {
                            id: apTile
                            required property var modelData
                            readonly property bool isSel: win.curAnimProfile === modelData.id
                            readonly property var prof: modelData.id === "auto"
                                                        ? (Theme._animMap[uiKit.sty.anim] || Theme._animProfiles[0])
                                                        : modelData
                            readonly property bool animatePreview: (apHover.hovered || win.previewAnimId === modelData.id)
                                                                   && Theme.styleEditorOpen
                                                                   && win.activeTab === 1
                                                                   && !Theme.uiPerfMode
                                                                   && !Theme.uiReduceMotion
                                                                   && prof.mul > 0

                            Layout.fillWidth: true
                            Layout.preferredHeight: 84
                            radius: uiKit.r(16)
                            color: isSel
                                   ? Qt.alpha(uiKit.accent, 0.14)
                                   : (apHover.hovered ? Qt.alpha(uiKit.cText, 0.06) : Qt.alpha(uiKit.cBg, 0.55))
                            border.width: isSel ? 1.5 : 1
                            border.color: isSel ? uiKit.inkBorderActive : uiKit.inkBorder
                            Behavior on color {
                                enabled: uiKit.hoverFx
                                ColorAnimation { duration: uiKit.dur(140) }
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: apTile.modelData.name
                                    textFormat: Text.PlainText
                                    color: apTile.isSel ? uiKit.accent : uiKit.cText
                                    font.family: uiKit.fontUi
                                    font.pixelSize: uiKit.fs(12)
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: apTile.modelData.sub
                                    textFormat: Text.PlainText
                                    color: uiKit.cTextDim
                                    font.family: uiKit.fontUi
                                    font.pixelSize: uiKit.fs(10)
                                    elide: Text.ElideRight
                                }
                            }

                            Item {
                                id: lane
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 10
                                height: 14

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 2; radius: 1
                                    color: Qt.alpha(uiKit.cText, 0.14)
                                }

                                Rectangle {
                                    id: ball
                                    x: 0
                                    width: 14; height: 14; radius: 7
                                    color: uiKit.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                    transform: Translate { id: ballTr; x: 0 }
                                }

                                // Шарик анимируется СТРОГО при наведении или клике (0 фоновых анимаций на остальных 13 карточках)
                                SequentialAnimation {
                                    running: apTile.animatePreview
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) ballTr.x = 0

                                    NumberAnimation {
                                        target: ballTr; property: "x"
                                        from: 0; to: Math.max(0, lane.width - ball.width)
                                        duration: Math.max(1, Math.round(560 * apTile.prof.mul * Math.max(0.25, win.curAnimSpeed)))
                                        easing.type: apTile.prof.emph
                                        easing.overshoot: apTile.prof.ov * win.curOvershootMul
                                    }
                                    PauseAnimation { duration: 420 }
                                    NumberAnimation {
                                        target: ballTr; property: "x"
                                        to: 0
                                        duration: Math.max(1, Math.round(420 * apTile.prof.mul * Math.max(0.25, win.curAnimSpeed)))
                                        easing.type: apTile.prof.std
                                    }
                                    PauseAnimation { duration: 320 }
                                }
                            }

                            HoverHandler { id: apHover }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.applyPatch({ animProfile: apTile.modelData.id });
                                    win.previewAnimId = apTile.modelData.id;
                                    previewStopTimer.restart();
                                }
                            }
                        }
                    }
                }
            }

            SettingsKit_UI.SCard {
                ui: uiKit
                title: "Speed & Bounce"
                subtitle: win.st.durMul <= 0.01
                          ? "Animations are off"
                          : ("Duration scale " + win.curAnimSpeed.toFixed(2) + "x · effective " + win.st.durMul.toFixed(2) + "x")
                icon: "\uf017"
                stamp: "[ LOCAL // TIMING ]"

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: win.speedPresets
                        delegate: SettingsKit_UI.SChip {
                            required property real modelData
                            ui: uiKit
                            text: modelData === 0 ? "Off" : (modelData + "x")
                            selected: Math.abs(win.curAnimSpeed - modelData) < 0.01
                            onClicked: win.applyPatch({ animSpeed: modelData })
                        }
                    }
                }

                SettingsKit_UI.SSlider {
                    ui: uiKit
                    from: 0; to: 3; stepSize: 0.05
                    value: win.curAnimSpeed
                    onMoved: (v) => win.applyPatch({ animSpeed: Math.round(v * 100) / 100 })
                }

                SettingsKit_UI.SRow {
                    ui: uiKit
                    title: "Bounce strength"
                    subtitle: "Spring overshoot " + win.st.overshoot.toFixed(2)
                }

                SettingsKit_UI.SSlider {
                    ui: uiKit
                    from: 0; to: 2.5; stepSize: 0.05
                    value: win.curOvershootMul
                    onMoved: (v) => win.applyPatch({ overshootMul: Math.round(v * 100) / 100 })
                }
            }
        }
    }
}

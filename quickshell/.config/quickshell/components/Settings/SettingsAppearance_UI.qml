// =========================================================================
// [UI] DEVX SETTINGS — TAB 4: APPEARANCE, 12 OS STYLES & LOCKSCREEN THEMES
// Live preview, OS style gallery, LockScreen concepts, colors & micro-filters
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../theme"

Flickable {
    id: appFlick
    required property var host
    readonly property var previewRows: ["wifi", "bt", "bat"]
    readonly property var colorModes: [ { "id": "light", "t": "Light", "i": "" }, { "id": "dark", "t": "Dark", "i": "" }, { "id": "auto", "t": "Auto", "i": "" } ]
    readonly property var accentSources: [ { "id": "preset", "t": "Style" }, { "id": "system", "t": "Theme" }, { "id": "custom", "t": "Custom" } ]
    readonly property var densities: [ { "id": "compact", "t": "Compact" }, { "id": "normal", "t": "Normal" }, { "id": "comfy", "t": "Comfy" } ]
    readonly property var winSizes: [ { "v": 0.85, "t": "S" }, { "v": 1.0, "t": "M" }, { "v": 1.15, "t": "L" }, { "v": 1.3, "t": "XL" } ]
    readonly property var iconShapes: [ { "id": "preset", "t": "Auto" }, { "id": "circle", "t": "Circle" }, { "id": "squircle", "t": "Squircle" }, { "id": "square", "t": "Square" }, { "id": "plain", "t": "Plain" }, { "id": "manga", "t": "Manga Pop" } ]
    readonly property var selStyles: [ { "id": "preset", "t": "Auto" }, { "id": "tint", "t": "Tint (One UI)" }, { "id": "fill", "t": "Pill (M3 / iOS)" }, { "id": "indicator", "t": "Bar (Fluent)" }, { "id": "outline", "t": "Outline (Nothing)" }, { "id": "manga", "t": "Manga Pop" } ]
    readonly property var switchStyles: [ { "id": "preset", "t": "Auto" }, { "id": "m3", "t": "Material 3" }, { "id": "oneui", "t": "One UI" }, { "id": "ios", "t": "iOS" }, { "id": "fluent", "t": "Fluent" }, { "id": "manga", "t": "Manga Pop" } ]
    readonly property var fontPresets: ["", "Silkscreen", "Pixelify Sans", "Doto", "Space Grotesk", "Space Mono", "JetBrainsMono Nerd Font", "Inter", "Roboto", "Google Sans", "Noto Sans", "Ubuntu"]
    readonly property var devxBundledFonts: ({ "Silkscreen": true, "Pixelify Sans": true, "Doto": true, "Space Grotesk": true, "Space Mono": true })
    readonly property var specimenSizes: [18, 28, 40, 52]
    readonly property var specimenSamples: [
        { "id": "google", "label": "Google", "text": "Whereas disregard and contempt for human rights have resulted" },
        { "id": "ru", "label": "Кириллица", "text": "Съешь же ещё этих мягких французских булок, да выпей чаю" },
        { "id": "code", "label": "0-9 / Code", "text": "const fps = 144; // 0123456789 !@#%^&*()_+-=[]{}|;:'\"<>,.?" }
    ]
    anchors.fill: parent
    anchors.rightMargin: -12
    contentHeight: appCol.implicitHeight + 16
    clip: true
    pixelAligned: true
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: SScrollBar { ui: host }

                            ColumnLayout {

                                id: appCol

                                width: appFlick.width - 28

                                spacing: 12



                                // --- Живое превью текущего стиля ---

                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "Preview"

                                    subtitle: host.sty.name + " · " + host.mot.name + " motion · " + (host.isDark ? "Dark" : "Light")

                                    icon: "\uf06e"

                                    stamp: "[ FRAME // PREVIEW ]"



                                    Item {

                                        id: prevBox

                                        Layout.fillWidth: true

                                        Layout.preferredHeight: 152



                                        property int prevSel: 0

                                        property bool prevWifi: true

                                        property bool prevBt: true

                                        property int prevBat: 84



                                        function runPrimary() {

                                            if (prevSel === 0) prevWifi = !prevWifi

                                            else if (prevSel === 1) prevBt = !prevBt

                                            else prevBat = prevBat >= 100 ? 20 : Math.min(100, prevBat + 15)

                                        }



                                        function resetPreview() {

                                            prevWifi = true

                                            prevBt = true

                                            prevBat = 84

                                            prevSel = 0

                                        }



                                        Rectangle {

                                            id: prevList

                                            anchors.left: parent.left

                                            anchors.right: prevControls.left

                                            anchors.rightMargin: 16

                                            anchors.verticalCenter: parent.verticalCenter

                                            height: prevCol.implicitHeight + 12

                                            radius: host.r(18)

                                            color: host.glass(host.cBg, 0.55)

                                            border.width: 1

                                            border.color: host.isManga ? host.inkBorder : host.glass(host.cText, 0.08)



                                            ColumnLayout {

                                                id: prevCol

                                                anchors.fill: parent

                                                anchors.margins: 6

                                                spacing: 2



                                                Repeater {
                                                    model: appFlick.previewRows
                                                    delegate: Rectangle {
                                                        id: prevRowItem
                                                        required property string modelData
                                                        required property int index
                                                        readonly property string rTitle: modelData === "wifi" ? "Wi-Fi" : (modelData === "bt" ? "Bluetooth" : "Battery")
                                                        readonly property string rSub: modelData === "wifi"
                                                            ? (prevBox.prevWifi ? "Home_5G · Connected" : "Off")
                                                            : (modelData === "bt"
                                                               ? (prevBox.prevBt ? "2 devices" : "Off")
                                                               : (prevBox.prevBat + "% · " + Math.max(1, Math.round(prevBox.prevBat * 7 / 100)) + " h left"))
                                                        readonly property string rIco: modelData === "wifi" ? "\uf1eb" : (modelData === "bt" ? "\uf293" : "\uf240")
                                                        readonly property color rBg: modelData === "wifi"
                                                            ? (prevBox.prevWifi ? host.accent : host.glass(host.cText, 0.12))
                                                            : (modelData === "bt"
                                                               ? (prevBox.prevBt ? "#8b5cf6" : host.glass(host.cText, 0.12))
                                                               : (prevBox.prevBat <= 20 ? "#ef4444" : (prevBox.prevBat <= 45 ? "#f59e0b" : "#10b981")))
                                                        readonly property color rFg: modelData === "wifi"
                                                            ? (prevBox.prevWifi ? host.onAccent : host.cTextDim)
                                                            : (modelData === "bt" ? (prevBox.prevBt ? "#ffffff" : host.cTextDim) : "#ffffff")

                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 42
                                                        radius: host.r(14)
                                                        color: prevBox.prevSel === index ? (host.selKind === "manga" ? Qt.alpha(host.accent, 0.13) : host.glass(host.accent, 0.16)) : "transparent"
                                                        border.width: (prevBox.prevSel === index && (host.selKind === "outline" || host.selKind === "manga")) ? 1 : 0
                                                        border.color: host.selKind === "manga" ? Qt.alpha(host.accent, 0.45) : host.accent

                                                        Rectangle {
                                                            visible: prevBox.prevSel === prevRowItem.index && host.selKind === "manga"
                                                            width: 3; radius: 1.5; height: parent.height * 0.5
                                                            anchors.left: parent.left; anchors.leftMargin: 3; anchors.verticalCenter: parent.verticalCenter
                                                            color: host.accent
                                                        }

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: host.selKind === "manga" ? 11 : 8
                                                            anchors.rightMargin: 8; spacing: 10

                                                            Rectangle {
                                                                Layout.preferredWidth: 28; Layout.preferredHeight: 28
                                                                radius: host.iconKind === "circle" ? 14 : (host.iconKind === "squircle" ? 8 : (host.iconKind === "square" ? 4 : (host.iconKind === "manga" ? 7 : 0)))
                                                                color: host.iconKind === "plain" ? "transparent" : (host.iconKind === "manga" ? Qt.alpha(prevRowItem.rBg, 0.16) : prevRowItem.rBg)
                                                                border.width: host.iconKind === "manga" ? 1 : 0
                                                                border.color: Qt.alpha(prevRowItem.rBg, 0.4)
                                                                Text {
                                                                    anchors.centerIn: parent; text: prevRowItem.rIco; textFormat: Text.PlainText
                                                                    color: host.iconKind === "plain" ? (prevBox.prevSel === prevRowItem.index ? host.accent : host.cTextDim) : (host.iconKind === "manga" ? prevRowItem.rBg : prevRowItem.rFg)
                                                                    font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13
                                                                }
                                                            }

                                                            Column {
                                                                Layout.fillWidth: true; spacing: 1
                                                                Text {
                                                                    text: prevRowItem.rTitle; textFormat: Text.PlainText

                                                                    color: host.cText

                                                                    font.family: host.fontUi

                                                                    font.pixelSize: host.fs(13)

                                                                    font.weight: Font.DemiBold

                                                                }

                                                                Text {

                                                                    text: prevRowItem.rSub; textFormat: Text.PlainText

                                                                    color: host.cTextDim

                                                                    font.family: host.fontUi

                                                                    font.pixelSize: host.fs(11)

                                                                }

                                                            }

                                                        }



                                                        MouseArea {

                                                            anchors.fill: parent

                                                            cursorShape: Qt.PointingHandCursor

                                                            onClicked: prevBox.prevSel = index

                                                        }

                                                    }

                                                }

                                            }

                                        }



                                        ColumnLayout {

                                            id: prevControls

                                            anchors.right: parent.right

                                            anchors.verticalCenter: parent.verticalCenter

                                            width: 252

                                            spacing: 12



                                            Row {

                                                spacing: 14

                                                Row {

                                                    spacing: 8

                                                    SettingsKit_UI.SText {

                                                        ui: host

                                                        anchors.verticalCenter: parent.verticalCenter

                                                        text: "Wi-Fi"

                                                        dim: true

                                                        size: 12

                                                    }

                                                    SettingsKit_UI.SToggle {

                                                        ui: host

                                                        checked: prevBox.prevWifi

                                                        onToggled: (v) => { prevBox.prevWifi = v; prevBox.prevSel = 0 }

                                                    }

                                                }

                                                Row {

                                                    spacing: 8

                                                    SettingsKit_UI.SText {

                                                        ui: host

                                                        anchors.verticalCenter: parent.verticalCenter

                                                        text: "BT"

                                                        dim: true

                                                        size: 12

                                                    }

                                                    SettingsKit_UI.SToggle {

                                                        ui: host

                                                        checked: prevBox.prevBt

                                                        onToggled: (v) => { prevBox.prevBt = v; prevBox.prevSel = 1 }

                                                    }

                                                }

                                            }



                                            RowLayout {

                                                Layout.fillWidth: true

                                                spacing: 8

                                                SettingsKit_UI.SSlider {

                                                    ui: host

                                                    Layout.fillWidth: true

                                                    from: 5

                                                    to: 100

                                                    stepSize: 1

                                                    value: prevBox.prevBat

                                                    onMoved: (v) => { prevBox.prevBat = Math.round(v); prevBox.prevSel = 2 }

                                                }

                                                SettingsKit_UI.SText {

                                                    ui: host

                                                    text: prevBox.prevBat + "%"

                                                    dim: true

                                                    size: 12

                                                    Layout.preferredWidth: 36

                                                    horizontalAlignment: Text.AlignRight

                                                }

                                            }



                                            Row {

                                                spacing: 8

                                                SettingsKit_UI.SButton {

                                                    ui: host

                                                    text: "Primary"

                                                    primary: true

                                                    onClicked: prevBox.runPrimary()

                                                }

                                                SettingsKit_UI.SButton {

                                                    ui: host

                                                    text: "Tonal"

                                                    primary: false

                                                    onClicked: prevBox.resetPreview()

                                                }

                                            }

                                        }

                                    }

                                }



                                // --- Галерея системных стилей ---

                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "System style"

                                    subtitle: "One tap switches shapes, colors, fonts, switches and motion of the whole panel"

                                    icon: ""

                                    stamp: "[ FRAME // PRESETS ]"

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        SettingsKit_UI.SText {
                                            ui: host
                                            dim: true
                                            size: 11
                                            text: Theme._rawStylePacks.length > 0
                                                  ? (Theme.allStylePresets.length + " Style Pack" + (Theme.allStylePresets.length === 1 ? "" : "s") + " in ~/.config/quickshell/styles/")
                                                  : "Fallback mode (DevX System) — drop Style Packs into ~/.config/quickshell/styles/<id>/"
                                            Layout.fillWidth: true
                                        }

                                        SettingsKit_UI.SButton {
                                            ui: host
                                            primary: false
                                            text: "↻ Rescan styles"
                                            onClicked: {
                                                Theme.reloadStylePacks()
                                                host.notify("Style packs rescanned")
                                            }
                                        }
                                    }

                                    GridLayout {

                                        id: styleGrid

                                        Layout.fillWidth: true

                                        columns: Math.max(2, Math.floor((appCol.width - 32) / 190))

                                        columnSpacing: 10

                                        rowSpacing: 10



                                        Repeater {

                                            model: host.stylePresets

                                            delegate: Rectangle {

                                                id: stTile

                                                required property var modelData

                                                readonly property bool isSel: host.stylePreset === modelData.id

                                                readonly property var tp: modelData.dark ? (host.isDark ? modelData.dark : modelData.light)

                                                                          : { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }

                                                readonly property color tAccent: modelData.accent !== "" ? modelData.accent : Theme.accentPrimary

                                                Layout.fillWidth: true

                                                Layout.preferredHeight: 128

                                                radius: Math.round(20 * modelData.r)

                                                color: tp.bg

                                                border.width: isSel ? 2 : 1

                                                border.color: isSel ? host.accent : (modelData.id === "system" ? Qt.alpha(tp.text, 0.2) : host.glass(host.cText, 0.12))

                                                scale: stM.pressed ? 0.96 : ((stM.containsMouse && host.hoverFx) ? 1.02 : 1.0)

                                                Behavior on scale { NumberAnimation { duration: host.dur(220); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



                                                Rectangle {

                                                    x: 10; y: 10; width: parent.width - 20; height: 52

                                                    radius: Math.round(14 * stTile.modelData.r)

                                                    color: stTile.tp.surface

                                                    border.width: stTile.modelData.id === "system" ? 1 : 0

                                                    border.color: Qt.alpha(stTile.tp.text, 0.14)

                                                    Row {

                                                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10; spacing: 8

                                                        Rectangle {

                                                            width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter

                                                            radius: stTile.modelData.icon === "circle" ? 11 : (stTile.modelData.icon === "squircle" ? 7 : (stTile.modelData.icon === "square" ? 3 : (stTile.modelData.icon === "manga" ? 6 : 0)))

                                                            color: stTile.modelData.icon === "plain" ? "transparent" : stTile.tAccent

                                                            Text { anchors.centerIn: parent; text: ""; color: stTile.modelData.icon === "plain" ? stTile.tAccent : "#ffffff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }

                                                        }

                                                        Column {

                                                            anchors.verticalCenter: parent.verticalCenter; spacing: 4

                                                            Rectangle { width: 54; height: 6; radius: 3; color: stTile.tp.text; opacity: 0.85 }

                                                            Rectangle { width: 36; height: 5; radius: 2.5; color: stTile.tp.dim; opacity: 0.7 }

                                                        }

                                                    }

                                                    Rectangle {

                                                        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter

                                                        width: stTile.modelData.sw === "fluent" ? 26 : 30

                                                        height: stTile.modelData.sw === "fluent" ? 13 : 17

                                                        radius: stTile.modelData.sw === "manga" ? 4 : height / 2

                                                        color: stTile.tAccent

                                                        Rectangle {

                                                            width: parent.height - 5; height: width; radius: stTile.modelData.sw === "manga" ? 2 : width / 2

                                                            anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 2.5

                                                            color: "#ffffff"

                                                        }

                                                    }

                                                }

                                                Column {

                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12

                                                    anchors.rightMargin: 38

                                                    spacing: 1

                                                    Text { width: parent.width; text: stTile.modelData.name; color: stTile.tp.text; font.family: stTile.modelData.font; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight }

                                                    Text { width: parent.width; text: stTile.modelData.sub; color: stTile.tp.dim; font.family: stTile.modelData.font; font.pixelSize: 10; elide: Text.ElideRight }

                                                }

                                                Rectangle {

                                                    visible: Boolean(stTile.modelData.isPack)

                                                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8

                                                    height: 16; width: packBdgTxt.implicitWidth + 10

                                                    radius: Math.max(3, Math.round(6 * stTile.modelData.r))

                                                    color: stTile.tAccent

                                                    Text {

                                                        id: packBdgTxt

                                                        anchors.centerIn: parent

                                                        text: "PACK"

                                                        textFormat: Text.PlainText

                                                        color: Theme._onColor(stTile.tAccent)

                                                        font.family: "JetBrainsMono Nerd Font"

                                                        font.pixelSize: 8

                                                        font.bold: true

                                                    }

                                                }

                                                Rectangle {

                                                    visible: stTile.isSel

                                                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10

                                                    width: 22; height: 22; radius: 11; color: host.accent

                                                    Text { anchors.centerIn: parent; text: ""; color: host.onAccent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }

                                                }

                                                MouseArea { id: stM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: host.applyPreset(stTile.modelData.id) }

                                            }

                                        }

                                    }

                                }

                                // --- Панель инспекции активного Concept Pack ---
                                SettingsKit_UI.SCard {
                                    id: activeConceptCard
                                    ui: host
                                    title: "Active Concept: " + host.sty.name
                                    subtitle: {
                                        const ext = (host.sty && host.sty.extendsId) ? ("extends " + host.sty.extendsId) : "standalone";
                                        const assetsTag = Theme.activeStyleAssetsUrl !== "" ? " · assets/" : "";
                                        return "id: " + host.sty.id + " · " + ext + assetsTag + " · IPC: quickshell ipc call style <cmd>";
                                    }
                                    icon: "\uf1b2"
                                    stamp: "[ SANDBOX // CONCEPT ]"

                                    readonly property bool isStrict: Theme.activeStyleIsolation === "strict"
                                    readonly property var ovKeys: {
                                        const _r = Theme.stylePacksRev;
                                        return Object.keys(Theme.activeStyleOverrides || {});
                                    }
                                    readonly property var enList: Theme.activeStyleEnabledSlots
                                    readonly property var disList: Theme.activeStyleDisabledSlots
                                    readonly property var strictActiveList: {
                                        const out = [];
                                        for (let i = 0; i < ovKeys.length; i++) out.push(ovKeys[i]);
                                        for (let j = 0; j < enList.length; j++) {
                                            if (out.indexOf(enList[j]) === -1) out.push(enList[j]);
                                        }
                                        return out;
                                    }
                                    readonly property var addonList: Theme.activeStyleAddons
                                    readonly property var errEntries: {
                                        const _er = Theme.styleSlotErrorsRev;
                                        const m = Theme.styleSlotErrors || {};
                                        const ks = Object.keys(m);
                                        const out = [];
                                        for (let i = 0; i < ks.length; i++) out.push({ "key": ks[i], "msg": m[ks[i]] });
                                        return out;
                                    }

                                    // Ошибки загрузки QML (fallback active) — видны прямо в Settings
                                    Rectangle {
                                        visible: activeConceptCard.errEntries.length > 0
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: errCol.implicitHeight + 16
                                        radius: host.r(10)
                                        color: Qt.alpha(host.cDanger, host.isDark ? 0.16 : 0.12)
                                        border.width: 1
                                        border.color: host.cDanger

                                        ColumnLayout {
                                            id: errCol
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 4

                                            Text {
                                                text: "STYLE LOAD ERRORS (FALLBACK ACTIVE)"
                                                textFormat: Text.PlainText
                                                color: host.cDanger
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                            }

                                            Repeater {
                                                model: activeConceptCard.errEntries
                                                delegate: Text {
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    text: "• [" + modelData.key + "] " + modelData.msg
                                                    textFormat: Text.PlainText
                                                    color: host.cText
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 10
                                                    wrapMode: Text.WordWrap
                                                }
                                            }
                                        }
                                    }

                                    // Режим изоляции Concept Pack (STRICT SANDBOX / INHERIT)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.preferredHeight: 22
                                            Layout.preferredWidth: isoBadgeTxt.implicitWidth + 14
                                            radius: host.r(6)
                                            color: activeConceptCard.isStrict ? Qt.alpha(host.accent, 0.18) : host.glass(host.cText, 0.08)
                                            border.width: 1
                                            border.color: activeConceptCard.isStrict ? host.accent : host.glass(host.cText, 0.18)

                                            Text {
                                                id: isoBadgeTxt
                                                anchors.centerIn: parent
                                                text: activeConceptCard.isStrict ? "STRICT SANDBOX" : "INHERIT"
                                                textFormat: Text.PlainText
                                                color: activeConceptCard.isStrict ? host.accent : host.cTextDim
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 9
                                                font.bold: true
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: activeConceptCard.isStrict
                                                  ? "Only overrides/, enabledSlots[], addons[] + protected (Settings, LockScreen, Power) are mounted"
                                                  : "All built-in DevX-Desk slots active except disabledSlots[]"
                                            textFormat: Text.PlainText
                                            color: host.cTextDim
                                            font.family: host.fontUi
                                            font.pixelSize: host.fs(10)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Overrides & Active/Disabled сводка
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Math.max(54, ovCol.implicitHeight + 14)
                                            radius: host.r(10)
                                            color: host.glass(host.cBg, 0.50)
                                            border.width: 1
                                            border.color: host.glass(host.cText, 0.10)

                                            ColumnLayout {
                                                id: ovCol
                                                anchors.fill: parent
                                                anchors.margins: 7
                                                spacing: 4

                                                Text {
                                                    text: "OVERRIDES (" + activeConceptCard.ovKeys.length + ")"
                                                    textFormat: Text.PlainText
                                                    color: host.cTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: activeConceptCard.ovKeys.length > 0
                                                          ? activeConceptCard.ovKeys.join(", ")
                                                          : "None (all built-in components)"
                                                    textFormat: Text.PlainText
                                                    color: activeConceptCard.ovKeys.length > 0 ? host.accent : host.cTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 10
                                                    wrapMode: Text.WordWrap
                                                }
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Math.max(54, disCol.implicitHeight + 14)
                                            radius: host.r(10)
                                            color: host.glass(host.cBg, 0.50)
                                            border.width: 1
                                            border.color: host.glass(host.cText, 0.10)

                                            ColumnLayout {
                                                id: disCol
                                                anchors.fill: parent
                                                anchors.margins: 7
                                                spacing: 4

                                                Text {
                                                    text: activeConceptCard.isStrict
                                                          ? ("ACTIVE SLOTS (" + activeConceptCard.strictActiveList.length + " + 3 protected)")
                                                          : ("DISABLED SLOTS (" + activeConceptCard.disList.length + ")")
                                                    textFormat: Text.PlainText
                                                    color: host.cTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: activeConceptCard.isStrict
                                                          ? ((activeConceptCard.strictActiveList.length > 0 ? (activeConceptCard.strictActiveList.join(", ") + " · ") : "") + "Settings, LockScreen, Power")
                                                          : (activeConceptCard.disList.length > 0 ? activeConceptCard.disList.join(", ") : "None (all slots active)")
                                                    textFormat: Text.PlainText
                                                    color: activeConceptCard.isStrict
                                                           ? host.accent
                                                           : (activeConceptCard.disList.length > 0 ? host.cDanger : host.cTextDim)
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 10
                                                    wrapMode: Text.WordWrap
                                                }
                                            }
                                        }
                                    }

                                    // Addons список с кнопками Toggle / Open
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: "CONCEPT ADDONS (" + activeConceptCard.addonList.length + ")"
                                            textFormat: Text.PlainText
                                            color: host.cTextDim
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                        }

                                        Text {
                                            visible: activeConceptCard.addonList.length === 0
                                            text: "No custom addons in this Concept Pack — add QML files in styles/" + host.sty.id + "/addons/"
                                            textFormat: Text.PlainText
                                            color: host.cTextDim
                                            font.family: host.fontUi
                                            font.pixelSize: host.fs(11)
                                            wrapMode: Text.WordWrap
                                            Layout.fillWidth: true
                                        }

                                        Repeater {
                                            model: activeConceptCard.addonList
                                            delegate: Rectangle {
                                                id: addonRow
                                                required property var modelData
                                                readonly property var rtState: {
                                                    const _ar = Theme.activeAddonStatesRev;
                                                    return (Theme.activeAddonStates && Theme.activeAddonStates[modelData.id]) ? Theme.activeAddonStates[modelData.id] : null;
                                                }
                                                readonly property bool hasErr: {
                                                    const _er = Theme.styleSlotErrorsRev;
                                                    return Boolean(Theme.styleSlotErrors && Theme.styleSlotErrors["addon:" + modelData.id]);
                                                }
                                                readonly property bool isLive: Boolean(rtState && rtState.active && rtState.open)
                                                readonly property string statusText: hasErr ? "ERROR"
                                                                                 : (modelData.enabled === false ? "DISABLED"
                                                                                    : (isLive ? "ACTIVE" : (modelData.mode === "onDemand" ? "ON-DEMAND" : "HIDDEN")))
                                                readonly property color statusCol: hasErr ? host.cDanger : (isLive ? host.accent : host.cTextDim)

                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 46
                                                radius: host.r(10)
                                                color: host.glass(host.cBg, 0.55)
                                                border.width: 1
                                                border.color: hasErr ? host.cDanger : (isLive ? Qt.alpha(host.accent, 0.45) : host.glass(host.cText, 0.10))

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 10
                                                    spacing: 10

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 1
                                                        Text {
                                                            text: addonRow.modelData.name + "  (" + addonRow.modelData.id + ")"
                                                            textFormat: Text.PlainText
                                                            color: host.cText
                                                            font.family: host.fontUi
                                                            font.pixelSize: host.fs(12)
                                                            font.bold: true
                                                            elide: Text.ElideRight
                                                            Layout.fillWidth: true
                                                        }
                                                        Text {
                                                            text: (addonRow.modelData.sub ? (addonRow.modelData.sub + " · ") : "") + addonRow.modelData.file + " · " + addonRow.modelData.mode
                                                            textFormat: Text.PlainText
                                                            color: host.cTextDim
                                                            font.family: Theme.uiFontMono
                                                            font.pixelSize: 9
                                                            elide: Text.ElideRight
                                                            Layout.fillWidth: true
                                                        }
                                                    }

                                                    Rectangle {
                                                        Layout.preferredHeight: 20
                                                        Layout.preferredWidth: stBadgeTxt.implicitWidth + 12
                                                        radius: host.r(6)
                                                        color: Qt.alpha(addonRow.statusCol, 0.16)
                                                        border.width: 1
                                                        border.color: Qt.alpha(addonRow.statusCol, 0.55)

                                                        Text {
                                                            id: stBadgeTxt
                                                            anchors.centerIn: parent
                                                            text: addonRow.statusText
                                                            textFormat: Text.PlainText
                                                            color: addonRow.statusCol
                                                            font.family: Theme.uiFontMono
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                        }
                                                    }

                                                    SettingsKit_UI.SButton {
                                                        ui: host
                                                        primary: false
                                                        enabled: addonRow.modelData.enabled !== false
                                                        text: addonRow.modelData.mode === "onDemand" && !addonRow.isLive ? "Open" : "Toggle"
                                                        onClicked: Theme.requestAddonAction("toggle", addonRow.modelData.id, "", "")
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }



                                // --- Ярлыки приложений (Нижнее меню / Dock) ---
                                SettingsKit_UI.SCard {
                                    id: dockSettingsCard
                                    ui: host
                                    title: "Ярлыки приложений"
                                    subtitle: host.dockLaunchAnim === "dock_off"
                                              ? "Нижнее меню отключено (0% CPU, без резервирования экрана)"
                                              : ("Нижнее меню в стиле манга-эдитов · Режим: " + host.dockLaunchAnim.replace("_", " ").toUpperCase())
                                    icon: "\uf00a"
                                    stamp: "[ FRAME // DOCK ]"

                                    property string appSearchQuery: ""
                                    property int appSearchIndex: 0
                                    property bool appSearchOpen: false
                                    readonly property var appSearchResults: appSearchQuery.trim() !== "" ? host.searchInstalledApps(appSearchQuery) : []

                                    Component.onCompleted: {
                                        if (!host.installedAppsLoaded) host.loadInstalledApps()
                                    }

                                    onAppSearchQueryChanged: {
                                        appSearchIndex = 0
                                        appSearchOpen = appSearchQuery.trim().length > 0
                                        if (appSearchOpen && !host.installedAppsLoaded) host.loadInstalledApps()
                                    }

                                    function selectSearchResult(idx) {
                                        if (idx < 0 || idx >= appSearchResults.length) return
                                        const picked = appSearchResults[idx]
                                        if (picked) {
                                            host.pinInstalledApp(picked)
                                            appSearchInput.text = ""
                                            appSearchQuery = ""
                                            appSearchOpen = false
                                            appSearchIndex = 0
                                        }
                                    }

                                    // ---------------------------------------------------------
                                    // БЛОК 1: Анимация открытия ярлыков (4 + Dock Off) и Static
                                    // ---------------------------------------------------------
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        SettingsKit_UI.SText {
                                            ui: host
                                            text: "Анимация открытия ярлыков (и отключение дока)"
                                            size: 13
                                            font.weight: Font.DemiBold
                                        }

                                        GridLayout {
                                            Layout.fillWidth: true
                                            columns: Math.max(2, Math.floor((appCol.width - 32) / 185))
                                            columnSpacing: 8
                                            rowSpacing: 8

                                            Repeater {
                                                model: [
                                                    { id: "kinetic_bounce", title: "Kinetic Bounce", sub: "Пружинный подскок и сжатие", tag: "01", danger: false },
                                                    { id: "katana_slash",   title: "Katana Slash",   sub: "Диагональный луч 45° + отдача", tag: "02", danger: false },
                                                    { id: "shatter_pulse",  title: "Shatter Pulse",  sub: "Импульс-разлом и угловые трещины", tag: "03", danger: false },
                                                    { id: "glitch_zoom",    title: "Glitch Zoom",    sub: "Рывок со спидлайнами и RGB", tag: "04", danger: false },
                                                    { id: "dock_off",       title: "Отключить док",  sub: "Скрыть нижнее меню (Dock Off)", tag: "OFF", danger: true }
                                                ]

                                                delegate: Rectangle {
                                                    id: dAnimTile
                                                    required property var modelData
                                                    readonly property bool isSel: host.dockLaunchAnim === modelData.id
                                                    readonly property color tileAccent: modelData.danger ? host.cDanger : host.accent

                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 74
                                                    radius: host.r(12)
                                                    color: isSel
                                                           ? Qt.alpha(tileAccent, host.isDark ? 0.18 : 0.14)
                                                           : host.glass(host.cBg, 0.55)
                                                    border.width: isSel ? 1.5 : 1
                                                    border.color: isSel ? tileAccent : (host.isManga ? host.inkBorder : host.glass(host.cText, 0.10))
                                                    clip: true

                                                    scale: dAnimM.pressed ? 0.97 : ((dAnimM.containsMouse && host.hoverFx) ? 1.02 : 1.0)
                                                    Behavior on scale { NumberAnimation { duration: host.dur(170); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }

                                                    Rectangle {
                                                        visible: dAnimTile.isSel
                                                        anchors.left: parent.left
                                                        anchors.top: parent.top
                                                        anchors.bottom: parent.bottom
                                                        width: 3
                                                        color: dAnimTile.tileAccent
                                                    }

                                                    Rectangle {
                                                        anchors.right: parent.right
                                                        anchors.top: parent.top
                                                        anchors.margins: 8
                                                        width: 28
                                                        height: 18
                                                        radius: 4
                                                        color: Qt.alpha(dAnimTile.tileAccent, dAnimTile.isSel ? 0.25 : 0.12)
                                                        border.width: 1
                                                        border.color: Qt.alpha(dAnimTile.tileAccent, 0.5)
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: dAnimTile.modelData.tag
                                                            color: dAnimTile.tileAccent
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                        }
                                                    }

                                                    Column {
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        anchors.leftMargin: 12
                                                        anchors.rightMargin: 42
                                                        spacing: 3
                                                        Text {
                                                            width: parent.width
                                                            text: dAnimTile.modelData.title
                                                            color: dAnimTile.isSel ? dAnimTile.tileAccent : host.cText
                                                            font.family: host.fontUi
                                                            font.pixelSize: host.fs(12)
                                                            font.bold: true
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            width: parent.width
                                                            text: dAnimTile.modelData.sub
                                                            color: host.cTextDim
                                                            font.family: host.fontUi
                                                            font.pixelSize: host.fs(10)
                                                            wrapMode: Text.WordWrap
                                                            maximumLineCount: 2
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: dAnimM
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            host.dockLaunchAnim = dAnimTile.modelData.id
                                                            host.notify(dAnimTile.modelData.id === "dock_off" ? "Нижнее меню отключено" : ("Ярлыки: " + dAnimTile.modelData.title))
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        SettingsKit_UI.SRow {
                                            ui: host
                                            enabled: host.dockLaunchAnim !== "dock_off"
                                            opacity: enabled ? 1.0 : 0.45
                                            title: "Фильтр анимаций (Без анимации / Static)"
                                            subtitle: "Оставить док видимым, но запускать ярлыки мгновенно без визуальных эффектов"
                                            SettingsKit_UI.SToggle {
                                                ui: host
                                                checked: host.dockAnimStatic
                                                onToggled: (v) => host.dockAnimStatic = v
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: host.glass(host.cText, 0.07)
                                    }

                                    // ---------------------------------------------------------
                                    // БЛОК 2: Анимация наведения (Hover) — заголовок сверху, 4 кнопки ровно снизу
                                    // ---------------------------------------------------------
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        enabled: host.dockLaunchAnim !== "dock_off"
                                        opacity: enabled ? 1.0 : 0.45
                                        spacing: 8

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            SettingsKit_UI.SText {
                                                ui: host
                                                text: "Анимация наведения (Hover)"
                                                size: 13
                                                font.weight: Font.DemiBold
                                            }
                                            SettingsKit_UI.SText {
                                                ui: host
                                                text: "Поведение иконок при движении курсора по нижнему меню"
                                                dim: true
                                                size: 11
                                            }
                                        }

                                        GridLayout {
                                            Layout.fillWidth: true
                                            columns: (appCol.width - 32) < 520 ? 2 : 4
                                            columnSpacing: 8
                                            rowSpacing: 8

                                            Repeater {
                                                model: [
                                                    { id: "jump",    t: "Подскок",           sub: "Jump / Bounce" },
                                                    { id: "magnify", t: "Увеличение волной", sub: "macOS Wave" },
                                                    { id: "hybrid",  t: "Гибрид",            sub: "Зум + срез" },
                                                    { id: "static",  t: "Статичный",         sub: "Highlight only" }
                                                ]
                                                delegate: Rectangle {
                                                    id: hoverModeBtn
                                                    required property var modelData
                                                    readonly property bool isSel: host.dockHoverMode === modelData.id

                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 52
                                                    radius: host.r(10)
                                                    color: isSel
                                                           ? Qt.alpha(host.accent, host.isDark ? 0.20 : 0.15)
                                                           : host.glass(host.cBg, 0.55)
                                                    border.width: isSel ? 1.5 : 1
                                                    border.color: isSel ? host.accent : (host.isManga ? host.inkBorder : host.glass(host.cText, 0.10))

                                                    scale: hovBtnM.pressed ? 0.97 : ((hovBtnM.containsMouse && host.hoverFx) ? 1.02 : 1.0)
                                                    Behavior on scale { NumberAnimation { duration: host.dur(150); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }

                                                    Column {
                                                        anchors.centerIn: parent
                                                        width: parent.width - 14
                                                        spacing: 2
                                                        Text {
                                                            width: parent.width
                                                            horizontalAlignment: Text.AlignHCenter
                                                            text: hoverModeBtn.modelData.t
                                                            color: hoverModeBtn.isSel ? host.accent : host.cText
                                                            font.family: host.fontUi
                                                            font.pixelSize: host.fs(12)
                                                            font.weight: hoverModeBtn.isSel ? Font.Bold : Font.Medium
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            width: parent.width
                                                            horizontalAlignment: Text.AlignHCenter
                                                            text: hoverModeBtn.modelData.sub
                                                            color: host.cTextDim
                                                            font.family: host.fontUi
                                                            font.pixelSize: host.fs(10)
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: hovBtnM
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            host.dockHoverMode = hoverModeBtn.modelData.id
                                                            host.notify("Hover: " + hoverModeBtn.modelData.t)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: host.glass(host.cText, 0.07)
                                    }

                                    // ---------------------------------------------------------
                                    // БЛОК 3: Независимая прозрачность нижнего меню (0% .. 100%)
                                    // ---------------------------------------------------------
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        enabled: host.dockLaunchAnim !== "dock_off"
                                        opacity: enabled ? 1.0 : 0.45
                                        spacing: 6

                                        SettingsKit_UI.SRow {
                                            ui: host
                                            title: "Прозрачность нижнего меню"
                                            subtitle: host.dockTransparency < 0
                                                      ? ("По умолчанию · " + Math.round(host.effectiveDockTransparency * 100) + "%")
                                                      : (Math.round(host.dockTransparency * 100) + "% прозрачности фона")
                                            SettingsKit_UI.SButton {
                                                ui: host
                                                visible: host.dockTransparency >= 0
                                                primary: false
                                                text: "Reset"
                                                onClicked: host.dockTransparency = -1
                                            }
                                        }
                                        SettingsKit_UI.SSlider {
                                            ui: host
                                            from: 0.0
                                            to: 1.0
                                            stepSize: 0.01
                                            value: host.effectiveDockTransparency
                                            onMoved: (v) => host.dockTransparency = v
                                        }
                                    }

                                    // ---------------------------------------------------------
                                    // БЛОК 4: Размер иконок и Auto-hide
                                    // ---------------------------------------------------------
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        enabled: host.dockLaunchAnim !== "dock_off"
                                        opacity: enabled ? 1.0 : 0.45
                                        spacing: 6

                                        SettingsKit_UI.SRow {
                                            ui: host
                                            title: "Размер иконок"
                                            subtitle: host.dockIconSize + " px (диапазон 34–64 px)"
                                        }
                                        SettingsKit_UI.SSlider {
                                            ui: host
                                            from: 34
                                            to: 64
                                            stepSize: 2
                                            value: host.dockIconSize
                                            onMoved: (v) => host.dockIconSize = Math.round(v)
                                        }
                                    }

                                    SettingsKit_UI.SRow {
                                        ui: host
                                        enabled: host.dockLaunchAnim !== "dock_off"
                                        opacity: enabled ? 1.0 : 0.45
                                        title: "Auto-hide (Автоскрытие)"
                                        subtitle: "Скрывать док и не резервировать место, пока курсор не у нижней границы экрана"
                                        SettingsKit_UI.SToggle {
                                            ui: host
                                            checked: host.dockAutoHide
                                            onToggled: (v) => host.dockAutoHide = v
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: host.glass(host.cText, 0.07)
                                    }

                                    // ---------------------------------------------------------
                                    // БЛОК 5: Живой поиск установленных приложений и закреплённые ярлыки
                                    // ---------------------------------------------------------
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            SettingsKit_UI.SText {
                                                ui: host
                                                text: "Закреплённые приложения"
                                                size: 13
                                                font.weight: Font.DemiBold
                                            }
                                            SettingsKit_UI.SText {
                                                ui: host
                                                text: host.dockPinnedApps.length > 0
                                                      ? ("Закреплено: " + host.dockPinnedApps.length + " · Добавляйте установленные программы через поиск ниже")
                                                      : "Найдите установленное приложение через поиск, чтобы закрепить его в левой части дока"
                                                dim: true
                                                size: 11
                                            }
                                        }

                                        // Поле живого поиска с навигацией стрелками
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 40
                                            radius: host.r(10)
                                            color: host.glass(host.cBg, 0.72)
                                            border.width: appSearchInput.activeFocus ? 1.5 : 1
                                            border.color: appSearchInput.activeFocus ? host.accent : (host.isManga ? host.inkBorder : host.glass(host.cText, 0.14))

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 10
                                                spacing: 8

                                                Text {
                                                    text: "\uf002"
                                                    color: appSearchInput.activeFocus ? host.accent : host.cTextDim
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                }

                                                TextInput {
                                                    id: appSearchInput
                                                    Layout.fillWidth: true
                                                    color: host.cText
                                                    selectionColor: Qt.alpha(host.accent, 0.35)
                                                    selectedTextColor: host.cText
                                                    font.family: host.fontUi
                                                    font.pixelSize: host.fs(12)
                                                    clip: true
                                                    Timer {
                                                        id: appSearchDebounce
                                                        interval: 50
                                                        repeat: false
                                                        onTriggered: dockSettingsCard.appSearchQuery = appSearchInput.text
                                                    }
                                                    onTextChanged: appSearchDebounce.restart()
                                                    onActiveFocusChanged: {
                                                        if (activeFocus && !host.installedAppsLoaded) host.loadInstalledApps()
                                                    }
                                                    Keys.onUpPressed: (ev) => {
                                                        if (dockSettingsCard.appSearchResults.length > 0) {
                                                            dockSettingsCard.appSearchIndex = (dockSettingsCard.appSearchIndex - 1 + dockSettingsCard.appSearchResults.length) % dockSettingsCard.appSearchResults.length
                                                            searchDropList.positionViewAtIndex(dockSettingsCard.appSearchIndex, ListView.Contain)
                                                        }
                                                        ev.accepted = true
                                                    }
                                                    Keys.onDownPressed: (ev) => {
                                                        if (dockSettingsCard.appSearchResults.length > 0) {
                                                            dockSettingsCard.appSearchIndex = (dockSettingsCard.appSearchIndex + 1) % dockSettingsCard.appSearchResults.length
                                                            searchDropList.positionViewAtIndex(dockSettingsCard.appSearchIndex, ListView.Contain)
                                                        }
                                                        ev.accepted = true
                                                    }
                                                    Keys.onReturnPressed: (ev) => {
                                                        if (dockSettingsCard.appSearchResults.length > 0) {
                                                            dockSettingsCard.selectSearchResult(dockSettingsCard.appSearchIndex)
                                                        }
                                                        ev.accepted = true
                                                    }
                                                    Keys.onEnterPressed: (ev) => {
                                                        if (dockSettingsCard.appSearchResults.length > 0) {
                                                            dockSettingsCard.selectSearchResult(dockSettingsCard.appSearchIndex)
                                                        }
                                                        ev.accepted = true
                                                    }
                                                    Keys.onEscapePressed: (ev) => {
                                                        text = ""
                                                        dockSettingsCard.appSearchOpen = false
                                                        ev.accepted = true
                                                    }

                                                    Text {
                                                        visible: appSearchInput.text === ""
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: "Поиск приложений (zen-, браузер, code, tg, term...)"
                                                        color: host.cTextDim
                                                        opacity: 0.72
                                                        font.family: host.fontUi
                                                        font.pixelSize: host.fs(12)
                                                    }
                                                }

                                                Text {
                                                    visible: appSearchInput.text !== ""
                                                    text: "×"
                                                    color: clearSearchM.containsMouse ? host.cDanger : host.cTextDim
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 14
                                                    font.bold: true
                                                    MouseArea {
                                                        id: clearSearchM
                                                        anchors.fill: parent
                                                        anchors.margins: -5
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            appSearchInput.text = ""
                                                            dockSettingsCard.appSearchOpen = false
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Выпадающий список найденных установленных приложений (до ~6 строк с прокруткой)
                                        Rectangle {
                                            visible: dockSettingsCard.appSearchOpen
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: dockSettingsCard.appSearchResults.length === 0
                                                                    ? 44
                                                                    : Math.min(264, dockSettingsCard.appSearchResults.length * 44 + 8)
                                            radius: host.r(10)
                                            color: host.glass(host.cBg, 0.92)
                                            border.width: 1
                                            border.color: Qt.alpha(host.accent, 0.52)
                                            clip: true

                                            Text {
                                                visible: dockSettingsCard.appSearchResults.length === 0
                                                anchors.centerIn: parent
                                                text: "Ничего не найдено"
                                                color: host.cTextDim
                                                font.family: host.fontUi
                                                font.pixelSize: host.fs(12)
                                            }

                                                ListView {
                                                    id: searchDropList
                                                    visible: dockSettingsCard.appSearchResults.length > 0
                                                    anchors.fill: parent
                                                    anchors.margins: 4
                                                    model: dockSettingsCard.appSearchResults
                                                    spacing: 2
                                                    clip: true
                                                    reuseItems: true
                                                    pixelAligned: true
                                                    cacheBuffer: 180
                                                    boundsBehavior: Flickable.StopAtBounds
                                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                                delegate: Rectangle {
                                                    id: dropRow
                                                    required property var modelData
                                                    required property int index
                                                    readonly property bool isCur: index === dockSettingsCard.appSearchIndex
                                                    readonly property bool alreadyPinned: host.isDockAppPinned(modelData.id, modelData.startupClass)
                                                    readonly property string resolvedIcon: host.resolveSystemIcon(modelData.icon)

                                                    width: searchDropList.width
                                                    height: 42
                                                    radius: host.r(8)
                                                    color: (isCur || dropM.containsMouse)
                                                           ? Qt.alpha(host.accent, host.isDark ? 0.20 : 0.14)
                                                           : "transparent"
                                                    border.width: isCur ? 1 : 0
                                                    border.color: Qt.alpha(host.accent, 0.55)

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 8
                                                        anchors.rightMargin: 10
                                                        spacing: 10

                                                        Item {
                                                            Layout.preferredWidth: 26
                                                            Layout.preferredHeight: 26

                                                            Image {
                                                                id: dropIconImg
                                                                anchors.fill: parent
                                                                source: dropRow.resolvedIcon
                                                                sourceSize.width: 48
                                                                sourceSize.height: 48
                                                                smooth: true
                                                                cache: true
                                                                asynchronous: true
                                                                fillMode: Image.PreserveAspectFit
                                                                visible: status === Image.Ready
                                                            }
                                                            Rectangle {
                                                                visible: dropIconImg.status !== Image.Ready
                                                                anchors.fill: parent
                                                                radius: 6
                                                                color: Qt.alpha(host.accent, 0.18)
                                                                border.width: 1
                                                                border.color: Qt.alpha(host.accent, 0.45)
                                                                Text {
                                                                    anchors.centerIn: parent
                                                                    text: (dropRow.modelData.name || "?").slice(0, 2).toUpperCase()
                                                                    color: host.accent
                                                                    font.family: host.fontUi
                                                                    font.pixelSize: 10
                                                                    font.bold: true
                                                                }
                                                            }
                                                        }

                                                        ColumnLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 0
                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: dropRow.modelData.name || dropRow.modelData.id
                                                                color: host.cText
                                                                font.family: host.fontUi
                                                                font.pixelSize: host.fs(12)
                                                                font.weight: Font.DemiBold
                                                                elide: Text.ElideRight
                                                            }
                                                            Text {
                                                                Layout.fillWidth: true
                                                                readonly property string desc: dropRow.modelData.genericName || dropRow.modelData.comment || dropRow.modelData.id
                                                                visible: desc !== ""
                                                                text: desc
                                                                color: host.cTextDim
                                                                font.family: host.fontUi
                                                                font.pixelSize: host.fs(10)
                                                                elide: Text.ElideRight
                                                            }
                                                        }

                                                        Rectangle {
                                                            visible: dropRow.alreadyPinned
                                                            Layout.preferredHeight: 20
                                                            Layout.preferredWidth: addedLbl.implicitWidth + 12
                                                            radius: 4
                                                            color: Qt.alpha(host.accent, 0.18)
                                                            border.width: 1
                                                            border.color: Qt.alpha(host.accent, 0.5)
                                                            Text {
                                                                id: addedLbl
                                                                anchors.centerIn: parent
                                                                text: "Добавлено"
                                                                color: host.accent
                                                                font.family: host.fontUi
                                                                font.pixelSize: 10
                                                                font.bold: true
                                                            }
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: dropM
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onEntered: dockSettingsCard.appSearchIndex = dropRow.index
                                                        onClicked: dockSettingsCard.selectSearchResult(dropRow.index)
                                                    }
                                                }
                                            }
                                        }

                                        // Пустое состояние, если пользователь ничего не закрепил
                                        Rectangle {
                                            visible: host.dockPinnedApps.length === 0
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 42
                                            radius: host.r(8)
                                            color: host.glass(host.cBg, 0.42)
                                            border.width: 1
                                            border.color: host.glass(host.cText, 0.08)

                                            Text {
                                                anchors.centerIn: parent
                                                width: parent.width - 20
                                                horizontalAlignment: Text.AlignHCenter
                                                text: "Закреплённых приложений пока нет — найдите и добавьте выше"
                                                color: host.cTextDim
                                                font.family: host.fontUi
                                                font.pixelSize: host.fs(11)
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Список закреплённых приложений с иконкой, порядком и удалением
                                        Flow {
                                            visible: host.dockPinnedApps.length > 0
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Repeater {
                                                model: host.dockPinnedApps
                                                delegate: Rectangle {
                                                    id: pinChip
                                                    required property var modelData
                                                    required property int index
                                                    readonly property string resolvedIcon: host.resolveSystemIcon(modelData.icon)

                                                    height: 32
                                                    width: pinRow.implicitWidth + 16
                                                    radius: host.r(8)
                                                    color: host.glass(host.cBg, 0.65)
                                                    border.width: 1
                                                    border.color: host.isManga ? host.inkBorder : host.glass(host.cText, 0.14)

                                                    Row {
                                                        id: pinRow
                                                        anchors.centerIn: parent
                                                        spacing: 6

                                                        Item {
                                                            width: 18
                                                            height: 18
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            Image {
                                                                id: pinChipImg
                                                                anchors.fill: parent
                                                                source: pinChip.resolvedIcon
                                                                sourceSize.width: 32
                                                                sourceSize.height: 32
                                                                smooth: true
                                                                cache: true
                                                                asynchronous: true
                                                                fillMode: Image.PreserveAspectFit
                                                                visible: status === Image.Ready
                                                            }
                                                            Text {
                                                                visible: pinChipImg.status !== Image.Ready
                                                                anchors.centerIn: parent
                                                                text: (pinChip.modelData.name || pinChip.modelData.id || "?").slice(0, 1).toUpperCase()
                                                                color: host.accent
                                                                font.family: host.fontUi
                                                                font.pixelSize: 10
                                                                font.bold: true
                                                            }
                                                        }

                                                        Text {
                                                            text: pinChip.modelData.name || pinChip.modelData.id
                                                            color: host.cText
                                                            font.family: host.fontUi
                                                            font.pixelSize: host.fs(11)
                                                            font.weight: Font.Medium
                                                            anchors.verticalCenter: parent.verticalCenter
                                                        }

                                                        Text {
                                                            visible: pinChip.index > 0
                                                            text: "←"
                                                            color: mvLeftM.containsMouse ? host.accent : host.cTextDim
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 10
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            MouseArea {
                                                                id: mvLeftM
                                                                anchors.fill: parent
                                                                anchors.margins: -3
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: host.moveDockPinnedApp(pinChip.index, -1)
                                                            }
                                                        }

                                                        Text {
                                                            visible: pinChip.index < host.dockPinnedApps.length - 1
                                                            text: "→"
                                                            color: mvRightM.containsMouse ? host.accent : host.cTextDim
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 10
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            MouseArea {
                                                                id: mvRightM
                                                                anchors.fill: parent
                                                                anchors.margins: -3
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: host.moveDockPinnedApp(pinChip.index, 1)
                                                            }
                                                        }

                                                        Text {
                                                            text: "×"
                                                            color: pinDelM.containsMouse ? host.cDanger : host.cTextDim
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 13
                                                            font.bold: true
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            MouseArea {
                                                                id: pinDelM
                                                                anchors.fill: parent
                                                                anchors.margins: -4
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: host.removeDockPinnedApp(pinChip.modelData.desktopId || pinChip.modelData.id)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // --- Lock Screen Studio Shortcut (dedicated tab: SettingsLockScreen_UI.qml) ---
                                SettingsKit_UI.SCard {
                                    ui: host
                                    title: "Lock Screen Studio (10 Styles)"
                                    subtitle: "Active style: " + host.lockStyle.toUpperCase() + "  ·  Includes 3D Aether Lotus, 3D Chronos Astrolabe, Cyber Vault, Synthwave & more"
                                    icon: "\uf023"
                                    stamp: "[ LINK // LOCKSCREEN ]"

                                    SettingsKit_UI.SRow {
                                        ui: host
                                        title: "Configure Lock Screen"
                                        subtitle: "Open the dedicated Lock Screen tab with live 3D preview and all 9 concepts"

                                        Row {
                                            spacing: 8
                                            SettingsKit_UI.SButton {
                                                ui: host
                                                primary: true
                                                icon: "\uf023"
                                                text: "Open Lock Screen →"
                                                onClicked: host.switchTab(7)
                                            }
                                            SettingsKit_UI.SButton {
                                                ui: host
                                                primary: false
                                                text: "Preview Lock"
                                                onClicked: Quickshell.execDetached(["quickshell", "-p", Quickshell.shellPath("lock.qml")])
                                            }
                                        }
                                    }
                                }



                                // --- Цвет ---

                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "Color"

                                    subtitle: "Theme mode, accent color and Material You dynamic color"

                                    icon: ""

                                    stamp: "[ FRAME // PALETTE ]"



                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Theme mode"

                                        subtitle: (host.sty.id === "system" && !host.dynamicColor) ? "Soft Editorial Manga (" + (host.isDark ? "Dark" : "Light") + ")"

                                                  : (host.colorMode === "auto" ? ("Dark from " + host.pad2(host.autoDarkFrom) + ":00 to " + host.pad2(host.autoDarkTo) + ":00") : "")

                                        Repeater {

                                            model: appFlick.colorModes

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; icon: modelData.i; selected: host.colorMode === modelData.id; onClicked: host.colorMode = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        visible: host.colorMode === "auto"

                                        ui: host

                                        title: "Dark hours"

                                        subtitle: "Switches by itself with the time of day"

                                        SettingsKit_UI.SStepper { ui: host; value: host.autoDarkFrom; from: 0; to: 23; suffix: ":00"; onEdited: (v) => host.autoDarkFrom = v }

                                        SettingsKit_UI.SText { ui: host; text: "→"; dim: true }

                                        SettingsKit_UI.SStepper { ui: host; value: host.autoDarkTo; from: 0; to: 23; suffix: ":00"; onEdited: (v) => host.autoDarkTo = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Accent source"

                                        Repeater {

                                            model: appFlick.accentSources

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.accentMode === modelData.id; onClicked: host.accentMode = modelData.id }

                                        }

                                    }

                                    Flow {

                                        Layout.fillWidth: true

                                        spacing: 8

                                        Repeater {

                                            model: host.accentSwatches

                                            delegate: Rectangle {

                                                id: swTile

                                                required property string modelData

                                                readonly property bool isSel: host.accentMode === "custom" && Qt.colorEqual(host.customAccent, modelData)

                                                width: 34; height: 34

                                                radius: (host.iconKind === "square" || host.iconKind === "manga") ? 8 : 17

                                                color: modelData

                                                border.width: isSel ? 2.5 : (host.isManga ? 1 : 0)

                                                border.color: isSel ? host.cText : host.inkBorder

                                                scale: (swM.containsMouse && host.hoverFx) ? 1.12 : 1.0

                                                Behavior on scale { NumberAnimation { duration: host.dur(180); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }

                                                Text { visible: swTile.isSel; anchors.centerIn: parent; text: ""; color: host.onColor(swTile.modelData); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }

                                                MouseArea { id: swM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { host.customAccent = swTile.modelData; host.accentMode = "custom" } }

                                            }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Custom hue"

                                        subtitle: "Drag across the rainbow · " + host.customAccent.toString()

                                        Rectangle { width: 24; height: 24; radius: 12; color: host.customAccent; border.width: 2; border.color: host.glass(host.cText, 0.3) }

                                    }

                                    Rectangle {

                                        id: hueBar

                                        Layout.fillWidth: true

                                        height: 22

                                        radius: host.r(11)

                                        border.width: host.isManga ? 1 : 0; border.color: host.inkBorder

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
                                            width: 8; height: 30; radius: 4
                                            anchors.verticalCenter: parent.verticalCenter
                                            transform: Translate { x: Math.round(Math.max(0, host.customAccent.hslHue) * (hueBar.width - hueMarker.width)) }
                                            color: "#ffffff"; border.width: 1.5; border.color: "#18181b"
                                        }
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: false; preventStealing: true; cursorShape: Qt.PointingHandCursor

                                            function pick(mx) {

                                                const h = Math.max(0, Math.min(0.999, mx / width))

                                                host.customAccent = Qt.hsla(h, 0.78, 0.58, 1)

                                                host.accentMode = "custom"

                                            }

                                            onPressed: (m) => pick(m.x)

                                            onPositionChanged: (m) => { if (pressed) pick(m.x) }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Dynamic color (Material You)"

                                        subtitle: "Tint backgrounds and cards with the accent hue"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.dynamicColor; onToggled: (v) => host.dynamicColor = v }

                                    }

                                }



                                // --- Микро-фильтр ---

                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "Fine-tuning"

                                    subtitle: "Micro-filter on top of any style: mix One UI shapes with Fluent switches, Manga Pop — anything"

                                    icon: ""

                                    stamp: "[ FRAME // TUNING ]"



                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Corner roundness"

                                        subtitle: host.radiusOverride < 0 ? ("From style · " + host.sty.r.toFixed(2) + "x") : (host.radiusOverride.toFixed(2) + "x")

                                        SettingsKit_UI.SButton { ui: host; visible: host.radiusOverride >= 0; primary: false; text: "Reset"; onClicked: host.radiusOverride = -1 }

                                    }

                                    SettingsKit_UI.SSlider { ui: host; from: 0; to: 2; stepSize: 0.05; value: host.rMul; onMoved: (v) => host.radiusOverride = v }



                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Window transparency"

                                        subtitle: host.solid ? "Off — solid surfaces / performance mode" : (Math.round((1 - host.panelAlpha) * 100) + "% see-through")

                                        SettingsKit_UI.SButton { ui: host; visible: host.opacityOverride >= 0; primary: false; text: "Reset"; onClicked: host.opacityOverride = -1 }

                                    }

                                    SettingsKit_UI.SSlider { ui: host; enabled: !host.solid; opacity: enabled ? 1.0 : 0.4; from: 0.12; to: 1.0; stepSize: 0.01; value: host.panelAlpha; onMoved: (v) => host.opacityOverride = v }



                                    SettingsKit_UI.SRow { ui: host; title: "Text size"; subtitle: Math.round(host.fontScale * 100) + "%" }

                                    SettingsKit_UI.SSlider { ui: host; from: 0.8; to: 1.35; stepSize: 0.05; value: host.fontScale; onMoved: (v) => host.fontScale = v }



                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Density"

                                        Repeater {

                                            model: appFlick.densities

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.density === modelData.id; onClicked: host.density = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Window size"

                                        Repeater {

                                            model: appFlick.winSizes

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: Math.abs(host.winScale - modelData.v) < 0.01; onClicked: host.winScale = modelData.v }

                                        }

                                    }



                                    SettingsKit_UI.SText { ui: host; text: "Icon shape"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: appFlick.iconShapes

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.iconStyle === modelData.id; onClicked: host.iconStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: host; text: "Selection style"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: appFlick.selStyles

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.selStyle === modelData.id; onClicked: host.selStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: host; text: "Switches & sliders"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: appFlick.switchStyles

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.switchStyle === modelData.id; onClicked: host.switchStyle = modelData.id }

                                        }

                                    }

                                    ColumnLayout {

                                        id: fontStudio

                                        Layout.fillWidth: true

                                        spacing: 10



                                        property var allFonts: []

                                        property string searchQuery: ""

                                        property bool dropdownOpen: false

                                        property int highlightIndex: 0

                                        property string hoveredFont: ""

                                        property int specimenSize: 28

                                        property bool specimenBold: false

                                        property bool specimenUpper: true



                                        readonly property bool hasInvalidPathFont: {

                                            const f = String(host.fontOverride || "");

                                            const low = f.toLowerCase();

                                            return f.indexOf("/") !== -1 || f.indexOf("\\") !== -1

                                                || low.endsWith(".ttf") || low.endsWith(".otf")

                                                || low.endsWith(".ttc") || low.endsWith(".woff") || low.endsWith(".woff2");

                                        }

                                        readonly property string previewFamily: hoveredFont !== "" ? hoveredFont : (hasInvalidPathFont ? host.sty.font : host.fontUi)

                                        readonly property var filteredFonts: {

                                            const q = String(searchQuery || "").trim().toLowerCase();

                                            const out = [];

                                            if (q === "") {

                                                out.push({ "name": "", "isAuto": true, "isDevx": false });

                                            }

                                            const src = allFonts;

                                            for (let i = 0; i < src.length; i++) {

                                                const fam = src[i];

                                                if (q === "" || fam.toLowerCase().indexOf(q) !== -1) {

                                                    out.push({ "name": fam, "isAuto": false, "isDevx": Boolean(appFlick.devxBundledFonts[fam]) });

                                                }

                                            }

                                            return out;

                                        }



                                        function reloadFonts() {

                                            const raw = Qt.fontFamilies();

                                            const seen = Object.create(null);

                                            const list = [];

                                            for (let i = 0; i < raw.length; i++) {

                                                const fam = String(raw[i] || "").trim();

                                                if (fam === "" || seen[fam]) continue;

                                                seen[fam] = true;

                                                list.push(fam);

                                            }

                                            list.sort(function(a, b) {

                                                const da = Boolean(appFlick.devxBundledFonts[a]);

                                                const db = Boolean(appFlick.devxBundledFonts[b]);

                                                if (da !== db) return da ? -1 : 1;

                                                const la = a.toLowerCase();

                                                const lb = b.toLowerCase();

                                                if (la < lb) return -1;

                                                if (la > lb) return 1;

                                                return 0;

                                            });

                                            allFonts = list;

                                        }



                                        function applyFontEntry(entry) {

                                            if (!entry) return;

                                            host.fontOverride = entry.isAuto ? "" : String(entry.name || "");

                                            hoveredFont = "";

                                            highlightIndex = 0;

                                            dropdownOpen = false;

                                            searchQuery = "";

                                            if (fontSearchInput.text !== "") fontSearchInput.text = "";

                                            fontSearchInput.focus = false;

                                        }



                                        function normalizeFontToken(str) {

                                            return String(str || "").toLowerCase().replace(/[^a-z0-9]+/g, "");

                                        }



                                        function applyTypedFont(rawText) {

                                            const t = String(rawText || "").trim();

                                            const low = t.toLowerCase();

                                            const isPath = t.indexOf("/") !== -1 || t.indexOf("\\") !== -1

                                                || low.endsWith(".ttf") || low.endsWith(".otf")

                                                || low.endsWith(".ttc") || low.endsWith(".woff") || low.endsWith(".woff2");



                                            if (t === "") {

                                                if (dropdownOpen && filteredFonts.length > 0 && highlightIndex >= 0 && highlightIndex < filteredFonts.length) {

                                                    applyFontEntry(filteredFonts[highlightIndex]);

                                                } else {

                                                    applyFontEntry({ "name": "", "isAuto": true });

                                                }

                                                return;

                                            }



                                            if (!isPath && dropdownOpen && filteredFonts.length > 0 && highlightIndex >= 0 && highlightIndex < filteredFonts.length) {

                                                const sel = filteredFonts[highlightIndex];

                                                if (sel) {

                                                    applyFontEntry(sel);

                                                    return;

                                                }

                                            }



                                            let cand = t;

                                            if (isPath) {

                                                const parts = cand.split(/[\\/]/);

                                                cand = parts[parts.length - 1]

                                                    .replace(/\.(ttf|otf|ttc|woff2?)$/i, "")

                                                    .replace(/\[[^\]]*\]/g, "")

                                                    .replace(/[-_](VariableFont.*|ExtraLight|SemiBold|ExtraBold|Regular|Italic|Light|Medium|Bold|Thin|Black|VF)+(?:Italic)?$/i, "")

                                                    .replace(/[-_]+/g, " ")

                                                    .trim();

                                            }

                                            const normCand = normalizeFontToken(cand);

                                            const list = allFonts;

                                            for (let i = 0; i < list.length; i++) {

                                                if (list[i].toLowerCase() === cand.toLowerCase() || (normCand !== "" && normalizeFontToken(list[i]) === normCand)) {

                                                    applyFontEntry({ "name": list[i], "isAuto": false });

                                                    return;

                                                }

                                            }

                                            for (let j = 0; j < list.length; j++) {

                                                const nf = normalizeFontToken(list[j]);

                                                if (normCand.length >= 3 && nf.indexOf(normCand) !== -1) {

                                                    applyFontEntry({ "name": list[j], "isAuto": false });

                                                    return;

                                                }

                                            }

                                            if (filteredFonts.length > 0 && highlightIndex >= 0 && highlightIndex < filteredFonts.length) {

                                                applyFontEntry(filteredFonts[highlightIndex]);

                                            }

                                        }



                                        onDropdownOpenChanged: {

                                            if (!dropdownOpen) hoveredFont = "";

                                        }



                                        Component.onCompleted: reloadFonts()



                                        // Заголовок + предупреждение при пути вместо имени семейства

                                        RowLayout {

                                            Layout.fillWidth: true

                                            spacing: 8



                                            SettingsKit_UI.SText {

                                                ui: host

                                                text: "Font · now: " + (fontStudio.hasInvalidPathFont ? host.sty.font : host.fontUi)

                                                size: 13

                                                font.weight: Font.Medium

                                                Layout.fillWidth: true

                                            }



                                            Rectangle {

                                                visible: fontStudio.hasInvalidPathFont

                                                Layout.preferredHeight: 20

                                                Layout.preferredWidth: pathWarnTxt.implicitWidth + 14

                                                radius: host.r(6)

                                                color: Qt.alpha(host.cDanger, host.isDark ? 0.18 : 0.12)

                                                border.width: 1

                                                border.color: host.cDanger



                                                Text {

                                                    id: pathWarnTxt

                                                    anchors.centerIn: parent

                                                    text: "Path detected — pick family name below"

                                                    textFormat: Text.PlainText

                                                    renderType: Text.QtRendering

                                                    color: host.cDanger

                                                    font.family: Theme.uiFontMono

                                                    font.pixelSize: 10

                                                    font.bold: true

                                                }

                                            }



                                            SettingsKit_UI.SChip {

                                                visible: host.fontOverride !== ""

                                                ui: host

                                                text: "Reset"

                                                selected: false

                                                onClicked: fontStudio.applyFontEntry({ "name": "", "isAuto": true })

                                            }

                                        }



                                        // Быстрые чипы пресетов (включая DevX-Desk шрифты)

                                        Flow {

                                            Layout.fillWidth: true; spacing: 8

                                            Repeater {

                                                model: appFlick.fontPresets

                                                delegate: SettingsKit_UI.SChip {

                                                    required property string modelData

                                                    ui: host

                                                    text: modelData === "" ? "From style" : modelData

                                                    selected: host.fontOverride === modelData

                                                    onClicked: fontStudio.applyFontEntry({ "name": modelData, "isAuto": modelData === "" })

                                                }

                                            }

                                        }



                                        // Поле поиска с выпадающим списком всех шрифтов системы

                                        Rectangle {

                                            id: fontSearchBox

                                            Layout.fillWidth: true

                                            Layout.preferredHeight: 40

                                            radius: host.r(10)

                                            color: host.glass(host.cBg, 0.72)

                                            border.width: fontSearchInput.activeFocus || fontStudio.dropdownOpen ? 2 : 1

                                            border.color: fontSearchInput.activeFocus || fontStudio.dropdownOpen ? host.accent : host.glass(host.cText, 0.18)



                                            RowLayout {

                                                anchors.fill: parent

                                                anchors.leftMargin: 12

                                                anchors.rightMargin: 8

                                                spacing: 8



                                                Text {

                                                    text: "\uf002"

                                                    textFormat: Text.PlainText

                                                    renderType: Text.QtRendering

                                                    color: fontSearchInput.activeFocus ? host.accent : host.cTextDim

                                                    font.family: Theme.uiFontMono

                                                    font.pixelSize: 12

                                                }



                                                TextInput {

                                                    id: fontSearchInput

                                                    Layout.fillWidth: true

                                                    Layout.alignment: Qt.AlignVCenter

                                                    selectByMouse: true

                                                    color: host.cText

                                                    selectionColor: Qt.alpha(host.accent, 0.35)

                                                    font.family: host.fontUi

                                                    font.pixelSize: 13

                                                    clip: true

                                                    onActiveFocusChanged: {

                                                        if (activeFocus) fontStudio.dropdownOpen = true;

                                                    }

                                                    onTextEdited: {

                                                        fontStudio.searchQuery = text;

                                                        fontStudio.dropdownOpen = true;

                                                        fontStudio.highlightIndex = 0;

                                                        if (fontListView.count > 0) fontListView.positionViewAtBeginning();

                                                    }

                                                    Keys.onPressed: (ev) => {

                                                        if (ev.key === Qt.Key_Down) {

                                                            fontStudio.dropdownOpen = true;

                                                            if (fontStudio.filteredFonts.length > 0) {

                                                                fontStudio.highlightIndex = Math.min(fontStudio.filteredFonts.length - 1, fontStudio.highlightIndex + 1);

                                                                fontListView.positionViewAtIndex(fontStudio.highlightIndex, ListView.Contain);

                                                                const it = fontStudio.filteredFonts[fontStudio.highlightIndex];

                                                                if (it) fontStudio.hoveredFont = it.isAuto ? host.sty.font : it.name;

                                                            }

                                                            ev.accepted = true;

                                                        } else if (ev.key === Qt.Key_Up) {

                                                            fontStudio.dropdownOpen = true;

                                                            if (fontStudio.filteredFonts.length > 0) {

                                                                fontStudio.highlightIndex = Math.max(0, fontStudio.highlightIndex - 1);

                                                                fontListView.positionViewAtIndex(fontStudio.highlightIndex, ListView.Contain);

                                                                const it = fontStudio.filteredFonts[fontStudio.highlightIndex];

                                                                if (it) fontStudio.hoveredFont = it.isAuto ? host.sty.font : it.name;

                                                            }

                                                            ev.accepted = true;

                                                        } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {

                                                            fontStudio.applyTypedFont(text);

                                                            ev.accepted = true;

                                                        } else if (ev.key === Qt.Key_Escape) {

                                                            fontStudio.dropdownOpen = false;

                                                            focus = false;

                                                            ev.accepted = true;

                                                        }

                                                    }



                                                    Text {

                                                        anchors.fill: parent

                                                        verticalAlignment: Text.AlignVCenter

                                                        visible: fontSearchInput.text === ""

                                                        text: "Search " + fontStudio.allFonts.length + " installed fonts (Silkscreen, Pixelify, Doto…)"

                                                        textFormat: Text.PlainText

                                                        renderType: Text.QtRendering

                                                        color: host.cTextDim

                                                        font.family: host.fontUi

                                                        font.pixelSize: 12

                                                        elide: Text.ElideRight

                                                    }

                                                }



                                                Rectangle {

                                                    visible: fontSearchInput.text !== ""

                                                    Layout.preferredWidth: 22

                                                    Layout.preferredHeight: 22

                                                    radius: host.r(6)

                                                    color: clearFontSearchM.containsMouse ? host.glass(host.cText, 0.14) : "transparent"

                                                    Text {

                                                        anchors.fill: parent

                                                        horizontalAlignment: Text.AlignHCenter

                                                        verticalAlignment: Text.AlignVCenter

                                                        text: "×"

                                                        textFormat: Text.PlainText

                                                        renderType: Text.QtRendering

                                                        color: host.cTextDim

                                                        font.family: Theme.uiFontMono

                                                        font.pixelSize: 14

                                                        font.bold: true

                                                    }

                                                    MouseArea {

                                                        id: clearFontSearchM

                                                        anchors.fill: parent

                                                        hoverEnabled: true

                                                        cursorShape: Qt.PointingHandCursor

                                                        onClicked: {

                                                            fontSearchInput.text = "";

                                                            fontStudio.searchQuery = "";

                                                            fontStudio.highlightIndex = 0;

                                                            if (fontListView.count > 0) fontListView.positionViewAtBeginning();

                                                            fontSearchInput.forceActiveFocus();

                                                        }

                                                    }

                                                }



                                                Rectangle {

                                                    Layout.preferredHeight: 22

                                                    Layout.preferredWidth: countTxt.implicitWidth + 12

                                                    radius: host.r(6)

                                                    color: host.glass(host.cText, 0.08)

                                                    Text {

                                                        id: countTxt

                                                        anchors.centerIn: parent

                                                        text: String(fontStudio.filteredFonts.length)

                                                        textFormat: Text.PlainText

                                                        renderType: Text.QtRendering

                                                        color: host.cTextDim

                                                        font.family: Theme.uiFontMono

                                                        font.pixelSize: 10

                                                        font.bold: true

                                                    }

                                                }



                                                Rectangle {

                                                    Layout.preferredWidth: 28

                                                    Layout.preferredHeight: 26

                                                    radius: host.r(7)

                                                    color: toggleDropM.containsMouse ? Qt.alpha(host.accent, 0.18) : host.glass(host.cText, 0.06)

                                                    border.width: 1

                                                    border.color: fontStudio.dropdownOpen ? host.accent : host.glass(host.cText, 0.14)

                                                    Text {

                                                        anchors.fill: parent

                                                        horizontalAlignment: Text.AlignHCenter

                                                        verticalAlignment: Text.AlignVCenter

                                                        text: fontStudio.dropdownOpen ? "▴" : "▾"

                                                        textFormat: Text.PlainText

                                                        renderType: Text.QtRendering

                                                        color: fontStudio.dropdownOpen ? host.accent : host.cText

                                                        font.family: Theme.uiFontMono

                                                        font.pixelSize: 12

                                                    }

                                                    MouseArea {

                                                        id: toggleDropM

                                                        anchors.fill: parent

                                                        hoverEnabled: true

                                                        cursorShape: Qt.PointingHandCursor

                                                        onClicked: fontStudio.dropdownOpen = !fontStudio.dropdownOpen

                                                    }

                                                }

                                            }

                                        }



                                        // Выпадающий список шрифтов с живым превью каждой строки

                                        Rectangle {

                                            id: fontDropdown

                                            visible: fontStudio.dropdownOpen

                                            Layout.fillWidth: true

                                            Layout.preferredHeight: Math.min(264, Math.max(54, fontListView.count * 54 + 8))

                                            radius: host.r(10)

                                            color: host.isDark ? Qt.rgba(0.06, 0.07, 0.09, 0.96) : host.glass(host.cSurface, 0.98)

                                            border.width: 1

                                            border.color: Qt.alpha(host.accent, 0.55)



                                            HoverHandler {

                                                onHoveredChanged: if (!hovered) fontStudio.hoveredFont = ""

                                            }



                                            ListView {

                                                id: fontListView

                                                anchors.fill: parent

                                                anchors.margins: 4

                                                model: fontStudio.filteredFonts

                                                reuseItems: true

                                                pixelAligned: true

                                                clip: true

                                                spacing: 2

                                                boundsBehavior: Flickable.StopAtBounds

                                                cacheBuffer: 320

                                                interactive: contentHeight > height

                                                ScrollBar.vertical: SScrollBar { ui: host }



                                                delegate: Rectangle {

                                                    id: fontRow

                                                    required property var modelData

                                                    required property int index

                                                    readonly property bool isCurrent: fontRow.modelData.isAuto ? (host.fontOverride === "") : (host.fontOverride === fontRow.modelData.name)

                                                    readonly property bool isHighlighted: fontStudio.highlightIndex === fontRow.index

                                                    readonly property string effFam: fontRow.modelData.isAuto ? host.sty.font : String(fontRow.modelData.name || "")



                                                    width: fontListView.width - (fontListView.interactive ? 12 : 0)

                                                    height: 52

                                                    radius: host.r(8)

                                                    color: fontRow.isCurrent ? Qt.alpha(host.accent, host.isDark ? 0.20 : 0.14)

                                                         : (fontRow.isHighlighted ? host.glass(host.cText, 0.09) : "transparent")

                                                    border.width: fontRow.isCurrent ? 1 : 0

                                                    border.color: Qt.alpha(host.accent, 0.55)



                                                    ColumnLayout {

                                                        anchors.fill: parent

                                                        anchors.leftMargin: 10

                                                        anchors.rightMargin: 10

                                                        anchors.topMargin: 5

                                                        anchors.bottomMargin: 5

                                                        spacing: 1



                                                        RowLayout {

                                                            Layout.fillWidth: true

                                                            spacing: 6



                                                            Text {

                                                                Layout.fillWidth: true

                                                                text: fontRow.modelData.isAuto ? ("From style (" + host.sty.font + ")") : fontRow.modelData.name

                                                                textFormat: Text.PlainText

                                                                renderType: Text.QtRendering

                                                                color: fontRow.isCurrent ? host.accent : host.cText

                                                                font.family: host.fontUi

                                                                font.pixelSize: 12

                                                                font.weight: fontRow.isCurrent ? Font.DemiBold : Font.Medium

                                                                elide: Text.ElideRight

                                                            }



                                                            Rectangle {

                                                                visible: fontRow.modelData.isDevx

                                                                Layout.preferredHeight: 16

                                                                Layout.preferredWidth: devxTagTxt.implicitWidth + 10

                                                                radius: host.r(4)

                                                                color: Qt.alpha(host.accent, 0.18)

                                                                border.width: 1

                                                                border.color: Qt.alpha(host.accent, 0.45)

                                                                Text {

                                                                    id: devxTagTxt

                                                                    anchors.centerIn: parent

                                                                    text: "DEVX"

                                                                    textFormat: Text.PlainText

                                                                    renderType: Text.QtRendering

                                                                    color: host.accent

                                                                    font.family: Theme.uiFontMono

                                                                    font.pixelSize: 9

                                                                    font.bold: true

                                                                }

                                                            }



                                                            Rectangle {

                                                                visible: fontRow.isCurrent

                                                                Layout.preferredHeight: 16

                                                                Layout.preferredWidth: actTagTxt.implicitWidth + 10

                                                                radius: host.r(4)

                                                                color: host.accent

                                                                Text {

                                                                    id: actTagTxt

                                                                    anchors.centerIn: parent

                                                                    text: "ACTIVE"

                                                                    textFormat: Text.PlainText

                                                                    renderType: Text.QtRendering

                                                                    color: host.onAccent

                                                                    font.family: Theme.uiFontMono

                                                                    font.pixelSize: 9

                                                                    font.bold: true

                                                                }

                                                            }

                                                        }



                                                        Text {

                                                            Layout.fillWidth: true

                                                            text: "Aa Bb Cc · The quick brown fox 0123"

                                                            textFormat: Text.PlainText

                                                            renderType: Text.QtRendering

                                                            color: host.cTextDim

                                                            font.family: fontRow.effFam

                                                            font.pixelSize: 13

                                                            elide: Text.ElideRight

                                                        }

                                                    }



                                                    MouseArea {

                                                        anchors.fill: parent

                                                        hoverEnabled: true

                                                        cursorShape: Qt.PointingHandCursor

                                                        onEntered: {

                                                            fontStudio.highlightIndex = fontRow.index;

                                                            fontStudio.hoveredFont = fontRow.effFam;

                                                        }

                                                        onClicked: fontStudio.applyFontEntry(fontRow.modelData)

                                                    }

                                                }

                                            }



                                            Text {

                                                anchors.centerIn: parent

                                                visible: fontListView.count === 0

                                                text: "No matching font families found"

                                                textFormat: Text.PlainText

                                                renderType: Text.QtRendering

                                                color: host.cTextDim

                                                font.family: host.fontUi

                                                font.pixelSize: 12

                                            }

                                        }



                                        // Карточка-спесимен в стиле Google Fonts (редактируемый живой предпросмотр)

                                        Rectangle {

                                            Layout.fillWidth: true

                                            Layout.preferredHeight: specimenCol.implicitHeight + 24

                                            radius: host.r(12)

                                            color: host.glass(host.cBg, 0.76)

                                            border.width: 1

                                            border.color: fontStudio.hoveredFont !== "" ? host.accent : host.glass(host.cText, 0.14)



                                            ColumnLayout {

                                                id: specimenCol

                                                anchors.fill: parent

                                                anchors.margins: 12

                                                spacing: 10



                                                RowLayout {

                                                    Layout.fillWidth: true

                                                    spacing: 8



                                                    Text {

                                                        Layout.fillWidth: true

                                                        text: fontStudio.previewFamily

                                                        textFormat: Text.PlainText

                                                        renderType: Text.QtRendering

                                                        color: host.cText

                                                        font.family: fontStudio.previewFamily

                                                        font.pixelSize: 22

                                                        elide: Text.ElideRight

                                                    }



                                                    Rectangle {

                                                        Layout.preferredHeight: 20

                                                        Layout.preferredWidth: specBadgeTxt.implicitWidth + 14

                                                        radius: host.r(6)

                                                        color: fontStudio.hoveredFont !== ""

                                                             ? Qt.alpha(host.accent, 0.22)

                                                             : host.glass(host.cText, 0.08)

                                                        border.width: 1

                                                        border.color: fontStudio.hoveredFont !== ""

                                                                    ? host.accent

                                                                    : host.glass(host.cText, 0.18)



                                                        Text {

                                                            id: specBadgeTxt

                                                            anchors.centerIn: parent

                                                            text: fontStudio.hoveredFont !== "" ? "HOVER PREVIEW"

                                                                : (fontStudio.hasInvalidPathFont ? "FALLBACK ACTIVE"

                                                                : (appFlick.devxBundledFonts[fontStudio.previewFamily] ? "DEVX FONT"

                                                                : (host.fontOverride === "" ? "STYLE DEFAULT" : "ACTIVE")))

                                                            textFormat: Text.PlainText

                                                            renderType: Text.QtRendering

                                                            color: fontStudio.hoveredFont !== "" ? host.accent : host.cTextDim

                                                            font.family: Theme.uiFontMono

                                                            font.pixelSize: 9

                                                            font.bold: true

                                                        }

                                                    }

                                                }



                                                Flow {

                                                    Layout.fillWidth: true

                                                    spacing: 6



                                                    Repeater {

                                                        model: appFlick.specimenSamples

                                                        delegate: SettingsKit_UI.SChip {

                                                            required property var modelData

                                                            ui: host

                                                            text: modelData.label

                                                            selected: specimenEdit.text === modelData.text

                                                            onClicked: specimenEdit.text = modelData.text

                                                        }

                                                    }



                                                    Repeater {

                                                        model: appFlick.specimenSizes

                                                        delegate: SettingsKit_UI.SChip {

                                                            required property int modelData

                                                            ui: host

                                                            text: modelData + "px"

                                                            selected: fontStudio.specimenSize === modelData

                                                            onClicked: fontStudio.specimenSize = modelData

                                                        }

                                                    }



                                                    SettingsKit_UI.SChip {

                                                        ui: host

                                                        text: "B"

                                                        selected: fontStudio.specimenBold

                                                        onClicked: fontStudio.specimenBold = !fontStudio.specimenBold

                                                    }



                                                    SettingsKit_UI.SChip {

                                                        ui: host

                                                        text: "AA"

                                                        selected: fontStudio.specimenUpper

                                                        onClicked: fontStudio.specimenUpper = !fontStudio.specimenUpper

                                                    }

                                                }



                                                Rectangle {

                                                    Layout.fillWidth: true

                                                    Layout.preferredHeight: Math.max(116, specimenEdit.implicitHeight + 36)

                                                    radius: host.r(10)

                                                    color: host.isDark ? Qt.rgba(0.04, 0.05, 0.07, 0.92) : host.glass(host.cSurface, 0.92)

                                                    border.width: 1

                                                    border.color: specimenEdit.activeFocus ? host.accent : host.glass(host.cText, 0.12)



                                                    TextEdit {

                                                        id: specimenEdit

                                                        width: parent.width - 28

                                                        anchors.centerIn: parent

                                                        text: appFlick.specimenSamples[0].text

                                                        textFormat: TextEdit.PlainText

                                                        renderType: Text.QtRendering

                                                        wrapMode: TextEdit.Wrap

                                                        horizontalAlignment: TextEdit.AlignHCenter

                                                        selectByMouse: true

                                                        color: host.cText

                                                        selectionColor: Qt.alpha(host.accent, 0.35)

                                                        font.family: fontStudio.previewFamily

                                                        font.pixelSize: fontStudio.specimenSize

                                                        font.bold: fontStudio.specimenBold

                                                        font.capitalization: fontStudio.specimenUpper ? Font.AllUppercase : Font.MixedCase

                                                    }

                                                }



                                                Text {

                                                    Layout.fillWidth: true

                                                    text: "Editable specimen — click text to type your own preview"

                                                    textFormat: Text.PlainText

                                                    renderType: Text.QtRendering

                                                    color: host.cTextDim

                                                    font.family: host.fontUi

                                                    font.pixelSize: 10

                                                }

                                            }

                                        }

                                    }



                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Solid surfaces"

                                        subtitle: "No transparency — less work for the compositor"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.solidSurfaces; onToggled: (v) => host.solidSurfaces = v }

                                    }

                                    RowLayout {

                                        Layout.fillWidth: true

                                        Item { Layout.fillWidth: true }

                                        SettingsKit_UI.SButton { ui: host; primary: false; icon: ""; text: "Reset fine-tuning"; onClicked: host.resetMicro() }

                                    }

                                }

                            }

                        }


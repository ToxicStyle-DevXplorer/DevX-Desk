// =========================================================================
// [UI] DEVX SETTINGS — TAB 4: APPEARANCE, 12 OS STYLES & LOCKSCREEN THEMES
// Live preview, OS style gallery, LockScreen concepts, colors & micro-filters
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../theme"
import "../../services"

                        Flickable {
                            id: appFlick
    required property var host
                            anchors.fill: parent
                            anchors.rightMargin: -12
                            contentHeight: appCol.implicitHeight + 16
                            clip: true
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

                                                    model: [

                                                        {

                                                            title: "Wi-Fi",

                                                            sub: prevBox.prevWifi ? "Home_5G · Connected" : "Off",

                                                            ico: "\uf1eb",

                                                            bg: prevBox.prevWifi ? host.accent : host.glass(host.cText, 0.12),

                                                            fg: prevBox.prevWifi ? host.onAccent : host.cTextDim

                                                        },

                                                        {

                                                            title: "Bluetooth",

                                                            sub: prevBox.prevBt ? "2 devices" : "Off",

                                                            ico: "\uf293",

                                                            bg: prevBox.prevBt ? "#8b5cf6" : host.glass(host.cText, 0.12),

                                                            fg: prevBox.prevBt ? "#ffffff" : host.cTextDim

                                                        },

                                                        {

                                                            title: "Battery",

                                                            sub: prevBox.prevBat + "% · " + Math.max(1, Math.round(prevBox.prevBat * 7 / 100)) + " h left",

                                                            ico: "\uf240",

                                                            bg: prevBox.prevBat <= 20 ? "#ef4444" : (prevBox.prevBat <= 45 ? "#f59e0b" : "#10b981"),

                                                            fg: "#ffffff"

                                                        }

                                                    ]



                                                    delegate: Rectangle {

                                                        Layout.fillWidth: true

                                                        Layout.preferredHeight: 42

                                                        radius: host.r(14)

                                                        color: prevBox.prevSel === index ? (host.selKind === "manga" ? Qt.alpha(host.accent, 0.13) : host.glass(host.accent, 0.16)) : "transparent"

                                                        border.width: (prevBox.prevSel === index && (host.selKind === "outline" || host.selKind === "manga")) ? 1 : 0

                                                        border.color: host.selKind === "manga" ? Qt.alpha(host.accent, 0.45) : host.accent



                                                        Rectangle {

                                                            visible: prevBox.prevSel === index && host.selKind === "manga"

                                                            width: 3; radius: 1.5

                                                            height: parent.height * 0.5

                                                            anchors.left: parent.left; anchors.leftMargin: 3

                                                            anchors.verticalCenter: parent.verticalCenter

                                                            color: host.accent

                                                        }



                                                        RowLayout {

                                                            anchors.fill: parent

                                                            anchors.leftMargin: host.selKind === "manga" ? 11 : 8

                                                            anchors.rightMargin: 8

                                                            spacing: 10



                                                            Rectangle {

                                                                Layout.preferredWidth: 28

                                                                Layout.preferredHeight: 28

                                                                radius: host.iconKind === "circle" ? 14 : (host.iconKind === "squircle" ? 8 : (host.iconKind === "square" ? 4 : (host.iconKind === "manga" ? 7 : 0)))

                                                                color: host.iconKind === "plain" ? "transparent" : (host.iconKind === "manga" ? Qt.alpha(modelData.bg, 0.16) : modelData.bg)

                                                                border.width: host.iconKind === "manga" ? 1 : 0

                                                                border.color: Qt.alpha(modelData.bg, 0.4)

                                                                Text {

                                                                    anchors.centerIn: parent

                                                                    text: modelData.ico

                                                                    color: host.iconKind === "plain" ? (prevBox.prevSel === index ? host.accent : host.cTextDim) : (host.iconKind === "manga" ? modelData.bg : modelData.fg)

                                                                    font.family: "JetBrainsMono Nerd Font"

                                                                    font.pixelSize: 13

                                                                }

                                                            }



                                                            Column {

                                                                Layout.fillWidth: true

                                                                spacing: 1

                                                                Text {

                                                                    text: modelData.title

                                                                    color: host.cText

                                                                    font.family: host.fontUi

                                                                    font.pixelSize: host.fs(13)

                                                                    font.weight: Font.DemiBold

                                                                }

                                                                Text {

                                                                    text: modelData.sub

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



                                // --- Ярлыки приложений (Нижнее меню / Dock) ---
                                SettingsKit_UI.SCard {
                                    ui: host
                                    title: "Ярлыки приложений"
                                    subtitle: host.dockLaunchAnim === "dock_off"
                                              ? "Нижнее меню отключено (0% CPU, без резервирования экрана)"
                                              : ("Нижнее меню в стиле манга-эдитов · Режим: " + host.dockLaunchAnim.replace("_", " ").toUpperCase())
                                    icon: "\uf00a"
                                    stamp: "[ FRAME // DOCK ]"

                                    // 2.1 Селектор открытия ярлыков (4 анимации + 5-й режим отключения дока)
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

                                                // Top diagonal accent tag
                                                Rectangle {
                                                    visible: dAnimTile.isSel
                                                    anchors.left: parent.left
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    width: 3
                                                    color: dAnimTile.tileAccent
                                                }

                                                // Mini visual preview glyph on right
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

                                    // Компактный тумблер «Фильтр анимаций (Без анимации / Static)»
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

                                    // 2.2 Анимация наведения (Hover) на нижнее меню
                                    SettingsKit_UI.SRow {
                                        ui: host
                                        enabled: host.dockLaunchAnim !== "dock_off"
                                        opacity: enabled ? 1.0 : 0.45
                                        title: "Анимация наведения (Hover)"
                                        subtitle: "Поведение иконок при движении курсора по док-панели"

                                        Flow {
                                            spacing: 6
                                            Repeater {
                                                model: [
                                                    { id: "jump",    t: "Подскок" },
                                                    { id: "magnify", t: "Увеличение волной" },
                                                    { id: "hybrid",  t: "Гибрид" },
                                                    { id: "static",  t: "Статичный" }
                                                ]
                                                delegate: SettingsKit_UI.SChip {
                                                    required property var modelData
                                                    ui: host
                                                    text: modelData.t
                                                    selected: host.dockHoverMode === modelData.id
                                                    onClicked: host.dockHoverMode = modelData.id
                                                }
                                            }
                                        }
                                    }

                                    // 2.3 Размер иконок и Auto-hide
                                    SettingsKit_UI.SRow {
                                        ui: host
                                        enabled: host.dockLaunchAnim !== "dock_off"
                                        opacity: enabled ? 1.0 : 0.45
                                        title: "Размер иконок"
                                        subtitle: host.dockIconSize + " px (диапазон 34–64 px)"
                                    }
                                    SettingsKit_UI.SSlider {
                                        ui: host
                                        enabled: host.dockLaunchAnim !== "dock_off"
                                        opacity: enabled ? 1.0 : 0.45
                                        from: 34
                                        to: 64
                                        stepSize: 2
                                        value: host.dockIconSize
                                        onMoved: (v) => host.dockIconSize = Math.round(v)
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

                                    // Управление списком закреплённых приложений
                                    SettingsKit_UI.SRow {
                                        ui: host
                                        title: "Закреплённые приложения"
                                        subtitle: "Хранится в ~/.config/quickshell/shortcuts.json (" + host.dockPinnedApps.length + " шт.)"
                                        SettingsKit_UI.SButton {
                                            ui: host
                                            primary: false
                                            text: "Открыть shortcuts.json"
                                            onClicked: host.openShortcutsConfig()
                                        }
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Repeater {
                                            model: host.dockPinnedApps
                                            delegate: Rectangle {
                                                id: pinChip
                                                required property var modelData
                                                height: 28
                                                width: pinRow.implicitWidth + 16
                                                radius: host.r(8)
                                                color: host.glass(host.cBg, 0.65)
                                                border.width: 1
                                                border.color: host.isManga ? host.inkBorder : host.glass(host.cText, 0.14)

                                                Row {
                                                    id: pinRow
                                                    anchors.centerIn: parent
                                                    spacing: 6
                                                    Text {
                                                        text: pinChip.modelData.name || pinChip.modelData.id
                                                        color: host.cText
                                                        font.family: host.fontUi
                                                        font.pixelSize: host.fs(11)
                                                        font.weight: Font.Medium
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                    Text {
                                                        text: "×"
                                                        color: pinDelM.containsMouse ? host.cDanger : host.cTextDim
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        MouseArea {
                                                            id: pinDelM
                                                            anchors.fill: parent
                                                            anchors.margins: -4
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: host.removeDockPinnedApp(pinChip.modelData.id)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    SettingsKit_UI.SField {
                                        ui: host
                                        placeholder: "Добавить приложение (например: firefox, code, steam, kitty) и Enter"
                                        onAccepted: (v) => host.addDockPinnedApp(v)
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

                                            model: [ { id: "light", t: "Light", i: "" }, { id: "dark", t: "Dark", i: "" }, { id: "auto", t: "Auto", i: "" } ]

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

                                            model: [ { id: "preset", t: "Style" }, { id: "system", t: "Theme" }, { id: "custom", t: "Custom" } ]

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

                                            width: 8; height: 30; radius: 4

                                            anchors.verticalCenter: parent.verticalCenter

                                            x: Math.max(0, host.customAccent.hslHue) * (hueBar.width - width)

                                            color: "#ffffff"; border.width: 1.5; border.color: "#18181b"

                                        }

                                        MouseArea {

                                            anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor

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

                                            model: [ { id: "compact", t: "Compact" }, { id: "normal", t: "Normal" }, { id: "comfy", t: "Comfy" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.density === modelData.id; onClicked: host.density = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Window size"

                                        Repeater {

                                            model: [ { v: 0.85, t: "S" }, { v: 1.0, t: "M" }, { v: 1.15, t: "L" }, { v: 1.3, t: "XL" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: Math.abs(host.winScale - modelData.v) < 0.01; onClicked: host.winScale = modelData.v }

                                        }

                                    }



                                    SettingsKit_UI.SText { ui: host; text: "Icon shape"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "preset", t: "Auto" }, { id: "circle", t: "Circle" }, { id: "squircle", t: "Squircle" }, { id: "square", t: "Square" }, { id: "plain", t: "Plain" }, { id: "manga", t: "Manga Pop" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.iconStyle === modelData.id; onClicked: host.iconStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: host; text: "Selection style"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "preset", t: "Auto" }, { id: "tint", t: "Tint (One UI)" }, { id: "fill", t: "Pill (M3 / iOS)" }, { id: "indicator", t: "Bar (Fluent)" }, { id: "outline", t: "Outline (Nothing)" }, { id: "manga", t: "Manga Pop" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.selStyle === modelData.id; onClicked: host.selStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: host; text: "Switches & sliders"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "preset", t: "Auto" }, { id: "m3", t: "Material 3" }, { id: "oneui", t: "One UI" }, { id: "ios", t: "iOS" }, { id: "fluent", t: "Fluent" }, { id: "manga", t: "Manga Pop" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: host; text: modelData.t; selected: host.switchStyle === modelData.id; onClicked: host.switchStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: host; text: "Font · now: " + host.fontUi; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: ["", "Inter", "Roboto", "Google Sans", "SF Pro Display", "Noto Sans", "Ubuntu", "Cantarell", "JetBrains Mono"]

                                            delegate: SettingsKit_UI.SChip { required property string modelData; ui: host; text: modelData === "" ? "From style" : modelData; selected: host.fontOverride === modelData; onClicked: host.fontOverride = modelData }

                                        }

                                    }

                                    SettingsKit_UI.SField { ui: host; placeholder: "Any installed font family, then Enter"; onAccepted: (v) => { if (v.trim() !== "") host.fontOverride = v.trim() } }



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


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
    readonly property var root: host
                            anchors.fill: parent
                            anchors.rightMargin: -12
                            contentHeight: appCol.implicitHeight + 16
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: SScrollBar { ui: root }

                            ColumnLayout {

                                id: appCol

                                width: appFlick.width - 28

                                spacing: 12



                                // --- Живое превью текущего стиля ---

                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Preview"

                                    subtitle: root.sty.name + " · " + root.mot.name + " motion · " + (root.isDark ? "Dark" : "Light")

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

                                            radius: root.r(18)

                                            color: root.glass(root.cBg, 0.55)

                                            border.width: 1

                                            border.color: root.isManga ? root.inkBorder : root.glass(root.cText, 0.08)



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

                                                            bg: prevBox.prevWifi ? root.accent : root.glass(root.cText, 0.12),

                                                            fg: prevBox.prevWifi ? root.onAccent : root.cTextDim

                                                        },

                                                        {

                                                            title: "Bluetooth",

                                                            sub: prevBox.prevBt ? "2 devices" : "Off",

                                                            ico: "\uf293",

                                                            bg: prevBox.prevBt ? "#8b5cf6" : root.glass(root.cText, 0.12),

                                                            fg: prevBox.prevBt ? "#ffffff" : root.cTextDim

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

                                                        radius: root.r(14)

                                                        color: prevBox.prevSel === index ? (root.selKind === "manga" ? Qt.alpha(root.accent, 0.13) : root.glass(root.accent, 0.16)) : "transparent"

                                                        border.width: (prevBox.prevSel === index && (root.selKind === "outline" || root.selKind === "manga")) ? 1 : 0

                                                        border.color: root.selKind === "manga" ? Qt.alpha(root.accent, 0.45) : root.accent



                                                        Rectangle {

                                                            visible: prevBox.prevSel === index && root.selKind === "manga"

                                                            width: 3; radius: 1.5

                                                            height: parent.height * 0.5

                                                            anchors.left: parent.left; anchors.leftMargin: 3

                                                            anchors.verticalCenter: parent.verticalCenter

                                                            color: root.accent

                                                        }



                                                        RowLayout {

                                                            anchors.fill: parent

                                                            anchors.leftMargin: root.selKind === "manga" ? 11 : 8

                                                            anchors.rightMargin: 8

                                                            spacing: 10



                                                            Rectangle {

                                                                Layout.preferredWidth: 28

                                                                Layout.preferredHeight: 28

                                                                radius: root.iconKind === "circle" ? 14 : (root.iconKind === "squircle" ? 8 : (root.iconKind === "square" ? 4 : (root.iconKind === "manga" ? 7 : 0)))

                                                                color: root.iconKind === "plain" ? "transparent" : (root.iconKind === "manga" ? Qt.alpha(modelData.bg, 0.16) : modelData.bg)

                                                                border.width: root.iconKind === "manga" ? 1 : 0

                                                                border.color: Qt.alpha(modelData.bg, 0.4)

                                                                Text {

                                                                    anchors.centerIn: parent

                                                                    text: modelData.ico

                                                                    color: root.iconKind === "plain" ? (prevBox.prevSel === index ? root.accent : root.cTextDim) : (root.iconKind === "manga" ? modelData.bg : modelData.fg)

                                                                    font.family: "JetBrainsMono Nerd Font"

                                                                    font.pixelSize: 13

                                                                }

                                                            }



                                                            Column {

                                                                Layout.fillWidth: true

                                                                spacing: 1

                                                                Text {

                                                                    text: modelData.title

                                                                    color: root.cText

                                                                    font.family: root.fontUi

                                                                    font.pixelSize: root.fs(13)

                                                                    font.weight: Font.DemiBold

                                                                }

                                                                Text {

                                                                    text: modelData.sub

                                                                    color: root.cTextDim

                                                                    font.family: root.fontUi

                                                                    font.pixelSize: root.fs(11)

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

                                                        ui: root

                                                        anchors.verticalCenter: parent.verticalCenter

                                                        text: "Wi-Fi"

                                                        dim: true

                                                        size: 12

                                                    }

                                                    SettingsKit_UI.SToggle {

                                                        ui: root

                                                        checked: prevBox.prevWifi

                                                        onToggled: (v) => { prevBox.prevWifi = v; prevBox.prevSel = 0 }

                                                    }

                                                }

                                                Row {

                                                    spacing: 8

                                                    SettingsKit_UI.SText {

                                                        ui: root

                                                        anchors.verticalCenter: parent.verticalCenter

                                                        text: "BT"

                                                        dim: true

                                                        size: 12

                                                    }

                                                    SettingsKit_UI.SToggle {

                                                        ui: root

                                                        checked: prevBox.prevBt

                                                        onToggled: (v) => { prevBox.prevBt = v; prevBox.prevSel = 1 }

                                                    }

                                                }

                                            }



                                            RowLayout {

                                                Layout.fillWidth: true

                                                spacing: 8

                                                SettingsKit_UI.SSlider {

                                                    ui: root

                                                    Layout.fillWidth: true

                                                    from: 5

                                                    to: 100

                                                    stepSize: 1

                                                    value: prevBox.prevBat

                                                    onMoved: (v) => { prevBox.prevBat = Math.round(v); prevBox.prevSel = 2 }

                                                }

                                                SettingsKit_UI.SText {

                                                    ui: root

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

                                                    ui: root

                                                    text: "Primary"

                                                    primary: true

                                                    onClicked: prevBox.runPrimary()

                                                }

                                                SettingsKit_UI.SButton {

                                                    ui: root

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

                                    ui: root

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

                                            model: root.stylePresets

                                            delegate: Rectangle {

                                                id: stTile

                                                required property var modelData

                                                readonly property bool isSel: root.stylePreset === modelData.id

                                                readonly property var tp: modelData.dark ? (root.isDark ? modelData.dark : modelData.light)

                                                                          : { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }

                                                readonly property color tAccent: modelData.accent !== "" ? modelData.accent : Theme.accentPrimary

                                                Layout.fillWidth: true

                                                Layout.preferredHeight: 128

                                                radius: Math.round(20 * modelData.r)

                                                color: tp.bg

                                                border.width: isSel ? 2 : 1

                                                border.color: isSel ? root.accent : (modelData.id === "system" ? Qt.alpha(tp.text, 0.2) : root.glass(root.cText, 0.12))

                                                scale: stM.pressed ? 0.96 : ((stM.containsMouse && root.hoverFx) ? 1.02 : 1.0)

                                                Behavior on scale { NumberAnimation { duration: root.dur(220); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }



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

                                                    width: 22; height: 22; radius: 11; color: root.accent

                                                    Text { anchors.centerIn: parent; text: ""; color: root.onAccent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }

                                                }

                                                MouseArea { id: stM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.applyPreset(stTile.modelData.id) }

                                            }

                                        }

                                    }

                                }



                                // --- Стили экрана блокировки (4 концепта с Cava и Lyrics) ---

                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Lock Screen"

                                    subtitle: "4 independent lock screen concepts with live Cava visualizer & synced Lyrics"

                                    icon: "\uf023"

                                    stamp: "[ FRAME // LOCKSCREEN ]"



                                    GridLayout {

                                        Layout.fillWidth: true

                                        columns: 2

                                        columnSpacing: 10

                                        rowSpacing: 10



                                        Repeater {

                                            model: [

                                                { id: "phonk",     name: "Phonk Tunnel",     sub: "3D Beat Tilt · Tunnel · Cava + Lyrics", file: "LockPhonkTunnel_UI.qml",     badge: "01" },

                                                { id: "vinyl",     name: "Vinyl Lyric Deck", sub: "Spinning Platter · Radial Cava · Studio Lyrics", file: "LockVinylDeck_UI.qml", badge: "02" },

                                                { id: "editorial", name: "Editorial Poster", sub: "Manga Cover · Mirrored Cava · Dialogue Lyrics", file: "LockEditorialPoster_UI.qml", badge: "03" },

                                                { id: "prism",     name: "Prism HUD",        sub: "Dual-Ring Radar · Telemetry Wings · Console", file: "LockPrismHud_UI.qml", badge: "04" },

                                                { id: "bios",      name: "Minimal BIOS Matrix", sub: "Clean btop TUI · POST Cascade · Block Cava", file: "LockBiosMatrix_UI.qml", badge: "05" },

                                                { id: "fighter",   name: "Ace Combat HUD",      sub: "Collimator Pitch Ladder · Target Lock · Comms", file: "LockFighterHud_UI.qml", badge: "06" },

                                                { id: "synth",     name: "Synthwave Horizon",   sub: "55/45 Sun & 3D Grid · Hyperjump · VHS OSD", file: "LockSynthHorizon_UI.qml", badge: "07" },

                                                { id: "vault",     name: "Biometric Vault",     sub: "3-Ring Bolt Lock · +15° Dial · Blast Doors", file: "LockCyberVault_UI.qml", badge: "08" }

                                            ]



                                            delegate: Rectangle {

                                                id: lsTile

                                                required property var modelData

                                                readonly property bool isSel: root.lockStyle === modelData.id

                                                Layout.fillWidth: true

                                                Layout.preferredHeight: 122

                                                radius: root.r(18)

                                                color: isSel ? root.glass(root.accent, 0.14) : root.glass(root.cBg, 0.62)

                                                border.width: isSel ? 2 : 1

                                                border.color: isSel ? root.accent : (lsM.containsMouse ? root.glass(root.cText, 0.24) : root.glass(root.cText, 0.10))

                                                scale: lsM.pressed ? 0.97 : (root.hoverFx && lsM.containsMouse ? 1.015 : 1.0)

                                                Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                                Behavior on border.color { ColorAnimation { duration: root.dur(140) } }



                                                RowLayout {

                                                    anchors.fill: parent

                                                    anchors.margins: 12

                                                    spacing: 12



                                                    // Мини-превью концепта LockScreen

                                                    Rectangle {

                                                        Layout.preferredWidth: 104

                                                        Layout.fillHeight: true

                                                        radius: root.r(12)

                                                        color: root.isDark ? "#0d0e14" : "#efeae2"

                                                        border.width: 1

                                                        border.color: isSel ? root.accent : root.glass(root.cText, 0.16)

                                                        clip: true



                                                        // Превью 1: Phonk Tunnel

                                                        Item {

                                                            anchors.fill: parent

                                                            visible: lsTile.modelData.id === "phonk"

                                                            Rectangle { anchors.centerIn: parent; width: 78; height: 54; color: "transparent"; border.width: 1; border.color: Qt.alpha(root.accent, 0.35) }

                                                            Rectangle { anchors.centerIn: parent; width: 52; height: 34; color: "transparent"; border.width: 1; border.color: Qt.alpha(root.accent, 0.65) }

                                                            Text { anchors.centerIn: parent; text: "12:45"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16; font.bold: true }

                                                            Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 8; width: 52; height: 4; radius: 2; color: root.accent }

                                                        }



                                                        // Превью 2: Vinyl Deck

                                                        Item {

                                                            anchors.fill: parent

                                                            visible: lsTile.modelData.id === "vinyl"

                                                            Rectangle {

                                                                x: 10; anchors.verticalCenter: parent.verticalCenter

                                                                width: 44; height: 44; radius: 22; color: "#15161c"; border.width: 2; border.color: root.accent

                                                                Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; color: root.accent }

                                                            }

                                                            Column {

                                                                x: 60; anchors.verticalCenter: parent.verticalCenter; spacing: 5

                                                                Rectangle { width: 32; height: 8; radius: 3; color: root.cText }

                                                                Rectangle { width: 28; height: 4; radius: 2; color: root.accent }

                                                                Rectangle { width: 22; height: 4; radius: 2; color: root.cTextDim }

                                                            }

                                                        }



                                                        // Превью 3: Editorial Poster

                                                        Item {

                                                            anchors.fill: parent

                                                            visible: lsTile.modelData.id === "editorial"

                                                            Rectangle { x: 8; y: 8; width: 38; height: 6; color: root.accent }

                                                            Text { x: 8; y: 18; text: "09:30"; color: root.cText; font.pixelSize: 18; font.weight: Font.Black }

                                                            Row {

                                                                anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 12; spacing: 3

                                                                Repeater {

                                                                    model: [10, 18, 24, 14, 22, 16, 12, 20, 11]

                                                                    Rectangle { required property int modelData; width: 6; height: modelData; anchors.verticalCenter: parent.verticalCenter; color: modelData >= 20 ? root.accent : root.cText }

                                                                }

                                                            }

                                                        }



                                                        // Превью 4: Prism HUD

                                                        Item {

                                                            anchors.fill: parent

                                                            visible: lsTile.modelData.id === "prism"

                                                            Rectangle { x: 6; y: 14; width: 16; height: 48; radius: 4; color: Qt.alpha(root.cText, 0.12); border.width: 1; border.color: Qt.alpha(root.accent, 0.5) }

                                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; y: 14; width: 16; height: 48; radius: 4; color: Qt.alpha(root.cText, 0.12); border.width: 1; border.color: Qt.alpha(root.accent, 0.5) }

                                                            Rectangle {

                                                                anchors.centerIn: parent; anchors.verticalCenterOffset: -4

                                                                width: 42; height: 42; radius: 21; color: Qt.alpha(root.accent, 0.14); border.width: 2; border.color: root.accent

                                                                Text { anchors.centerIn: parent; text: "HUD"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }

                                                            }

                                                            Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 8; width: 58; height: 6; radius: 3; color: Qt.alpha(root.accent, 0.5) }

                                                        }

                                                        // Превью 5: Minimal BIOS Matrix
                                                        Item {
                                                            anchors.fill: parent
                                                            visible: lsTile.modelData.id === "bios"
                                                            Rectangle { x: 6; y: 6; width: 92; height: 12; color: "transparent"; border.width: 1; border.color: Qt.alpha(root.accent, 0.65) }
                                                            Rectangle { x: 6; y: 22; width: 42; height: 42; color: "transparent"; border.width: 1; border.color: Qt.alpha(root.cText, 0.28)
                                                                Text { anchors.centerIn: parent; text: "12:00"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                                            }
                                                            Rectangle { x: 52; y: 22; width: 46; height: 42; color: "transparent"; border.width: 1; border.color: Qt.alpha(root.cText, 0.28)
                                                                Row { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 5; spacing: 2
                                                                    Repeater { model: [8, 16, 22, 12, 18, 10]; Rectangle { required property int modelData; width: 4; height: modelData; anchors.bottom: parent.bottom; color: modelData >= 18 ? root.accent : Qt.alpha(root.cText, 0.6) } }
                                                                }
                                                            }
                                                            Rectangle { x: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 7; width: 92; height: 14; color: Qt.alpha(root.accent, 0.16); border.width: 1; border.color: root.accent
                                                                Text { anchors.centerIn: parent; text: "$ auth ██_"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true }
                                                            }
                                                        }

                                                        // Превью 6: Ace Combat Fighter HUD
                                                        Item {
                                                            anchors.fill: parent
                                                            visible: lsTile.modelData.id === "fighter"
                                                            Rectangle { x: 10; y: 14; width: 2; height: 56; color: Qt.alpha(root.accent, 0.75) }
                                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 10; y: 14; width: 2; height: 56; color: Qt.alpha(root.accent, 0.75) }
                                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 22; width: 52; height: 1; color: Qt.alpha(root.cText, 0.35) }
                                                            Text { anchors.centerIn: parent; anchors.verticalCenterOffset: -6; text: "09:42"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; font.bold: true }
                                                            Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 12; width: 46; height: 16; color: "transparent"; border.width: 1; border.color: root.accent
                                                                Text { anchors.centerIn: parent; text: "LOCK"; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true }
                                                            }
                                                        }

                                                        // Превью 7: Synthwave Horizon Grid
                                                        Item {
                                                            anchors.fill: parent
                                                            visible: lsTile.modelData.id === "synth"
                                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: 40; height: 40; radius: 20; color: Qt.alpha(root.accent, 0.85) }
                                                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 48; height: 50; color: root.isDark ? "#0d0e14" : "#efeae2" }
                                                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 48; height: 2; color: root.accent }
                                                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 60; height: 1; color: Qt.alpha(root.accent, 0.55) }
                                                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 74; height: 1; color: Qt.alpha(root.accent, 0.75) }
                                                            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 20; text: "22:15"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true }
                                                        }

                                                        // Превью 8: Biometric Cyber Vault
                                                        Item {
                                                            anchors.fill: parent
                                                            visible: lsTile.modelData.id === "vault"
                                                            Rectangle { anchors.centerIn: parent; width: 64; height: 64; radius: 32; color: "transparent"; border.width: 1.5; border.color: Qt.alpha(root.cText, 0.35) }
                                                            Rectangle { anchors.centerIn: parent; width: 50; height: 50; radius: 25; color: "transparent"; border.width: 4; border.color: Qt.alpha(root.accent, 0.82) }
                                                            Rectangle { anchors.centerIn: parent; width: 32; height: 32; radius: 16; color: Qt.alpha(root.cSurface, 0.92); border.width: 1; border.color: root.accent
                                                                Text { anchors.centerIn: parent; text: "15°"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
                                                            }
                                                        }

                                                    }



                                                    // Описание стиля

                                                    ColumnLayout {

                                                        Layout.fillWidth: true

                                                        Layout.fillHeight: true

                                                        spacing: 3

                                                        RowLayout {

                                                            Layout.fillWidth: true

                                                            Text { text: lsTile.modelData.name; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }

                                                            Rectangle {

                                                                height: 18; width: lsBdg.implicitWidth + 10; radius: 6

                                                                color: isSel ? root.accent : root.glass(root.cText, 0.10)

                                                                Text { id: lsBdg; anchors.centerIn: parent; text: lsTile.modelData.badge; color: isSel ? root.onAccent : root.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }

                                                            }

                                                        }

                                                        Text {

                                                            Layout.fillWidth: true

                                                            text: lsTile.modelData.sub

                                                            color: root.cTextDim

                                                            font.family: root.fontUi

                                                            font.pixelSize: root.fs(11)

                                                            wrapMode: Text.WordWrap

                                                            maximumLineCount: 2

                                                            elide: Text.ElideRight

                                                        }

                                                        Item { Layout.fillHeight: true }

                                                        Text {

                                                            Layout.fillWidth: true

                                                            text: lsTile.modelData.file

                                                            color: isSel ? root.accent : Qt.alpha(root.cTextDim, 0.72)

                                                            font.family: "JetBrainsMono Nerd Font"

                                                            font.pixelSize: 10

                                                            elide: Text.ElideRight

                                                        }

                                                    }

                                                }



                                                MouseArea {

                                                    id: lsM

                                                    anchors.fill: parent

                                                    hoverEnabled: true

                                                    cursorShape: Qt.PointingHandCursor

                                                    onClicked: {

                                                        root.lockStyle = lsTile.modelData.id;

                                                        root.notify("Lock Screen: " + lsTile.modelData.name);

                                                    }

                                                }

                                            }

                                        }

                                    }



                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Test active lock screen"

                                        subtitle: "Launches DevX LockScreen with the selected style immediately"

                                        SettingsKit_UI.SButton {

                                            ui: root

                                            primary: false

                                            text: "Preview Lock"

                                            onClicked: Quickshell.execDetached(["quickshell", "-p", Quickshell.shellPath("lock.qml")])

                                        }

                                    }

                                }



                                // --- Цвет ---

                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Color"

                                    subtitle: "Theme mode, accent color and Material You dynamic color"

                                    icon: ""

                                    stamp: "[ FRAME // PALETTE ]"



                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Theme mode"

                                        subtitle: (root.sty.id === "system" && !root.dynamicColor) ? "Soft Editorial Manga (" + (root.isDark ? "Dark" : "Light") + ")"

                                                  : (root.colorMode === "auto" ? ("Dark from " + root.pad2(root.autoDarkFrom) + ":00 to " + root.pad2(root.autoDarkTo) + ":00") : "")

                                        Repeater {

                                            model: [ { id: "light", t: "Light", i: "" }, { id: "dark", t: "Dark", i: "" }, { id: "auto", t: "Auto", i: "" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: root; text: modelData.t; icon: modelData.i; selected: root.colorMode === modelData.id; onClicked: root.colorMode = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        visible: root.colorMode === "auto"

                                        ui: root

                                        title: "Dark hours"

                                        subtitle: "Switches by itself with the time of day"

                                        SettingsKit_UI.SStepper { ui: root; value: root.autoDarkFrom; from: 0; to: 23; suffix: ":00"; onEdited: (v) => root.autoDarkFrom = v }

                                        SettingsKit_UI.SText { ui: root; text: "→"; dim: true }

                                        SettingsKit_UI.SStepper { ui: root; value: root.autoDarkTo; from: 0; to: 23; suffix: ":00"; onEdited: (v) => root.autoDarkTo = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Accent source"

                                        Repeater {

                                            model: [ { id: "preset", t: "Style" }, { id: "system", t: "Theme" }, { id: "custom", t: "Custom" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: root; text: modelData.t; selected: root.accentMode === modelData.id; onClicked: root.accentMode = modelData.id }

                                        }

                                    }

                                    Flow {

                                        Layout.fillWidth: true

                                        spacing: 8

                                        Repeater {

                                            model: root.accentSwatches

                                            delegate: Rectangle {

                                                id: swTile

                                                required property string modelData

                                                readonly property bool isSel: root.accentMode === "custom" && Qt.colorEqual(root.customAccent, modelData)

                                                width: 34; height: 34

                                                radius: (root.iconKind === "square" || root.iconKind === "manga") ? 8 : 17

                                                color: modelData

                                                border.width: isSel ? 2.5 : (root.isManga ? 1 : 0)

                                                border.color: isSel ? root.cText : root.inkBorder

                                                scale: (swM.containsMouse && root.hoverFx) ? 1.12 : 1.0

                                                Behavior on scale { NumberAnimation { duration: root.dur(180); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                                Text { visible: swTile.isSel; anchors.centerIn: parent; text: ""; color: root.onColor(swTile.modelData); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }

                                                MouseArea { id: swM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.customAccent = swTile.modelData; root.accentMode = "custom" } }

                                            }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Custom hue"

                                        subtitle: "Drag across the rainbow · " + root.customAccent.toString()

                                        Rectangle { width: 24; height: 24; radius: 12; color: root.customAccent; border.width: 2; border.color: root.glass(root.cText, 0.3) }

                                    }

                                    Rectangle {

                                        id: hueBar

                                        Layout.fillWidth: true

                                        height: 22

                                        radius: root.r(11)

                                        border.width: root.isManga ? 1 : 0; border.color: root.inkBorder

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

                                            x: Math.max(0, root.customAccent.hslHue) * (hueBar.width - width)

                                            color: "#ffffff"; border.width: 1.5; border.color: "#18181b"

                                        }

                                        MouseArea {

                                            anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor

                                            function pick(mx) {

                                                const h = Math.max(0, Math.min(0.999, mx / width))

                                                root.customAccent = Qt.hsla(h, 0.78, 0.58, 1)

                                                root.accentMode = "custom"

                                            }

                                            onPressed: (m) => pick(m.x)

                                            onPositionChanged: (m) => { if (pressed) pick(m.x) }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Dynamic color (Material You)"

                                        subtitle: "Tint backgrounds and cards with the accent hue"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.dynamicColor; onToggled: (v) => root.dynamicColor = v }

                                    }

                                }



                                // --- Микро-фильтр ---

                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Fine-tuning"

                                    subtitle: "Micro-filter on top of any style: mix One UI shapes with Fluent switches, Manga Pop — anything"

                                    icon: ""

                                    stamp: "[ FRAME // TUNING ]"



                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Corner roundness"

                                        subtitle: root.radiusOverride < 0 ? ("From style · " + root.sty.r.toFixed(2) + "x") : (root.radiusOverride.toFixed(2) + "x")

                                        SettingsKit_UI.SButton { ui: root; visible: root.radiusOverride >= 0; primary: false; text: "Reset"; onClicked: root.radiusOverride = -1 }

                                    }

                                    SettingsKit_UI.SSlider { ui: root; from: 0; to: 2; stepSize: 0.05; value: root.rMul; onMoved: (v) => root.radiusOverride = v }



                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Window transparency"

                                        subtitle: root.solid ? "Off — solid surfaces / performance mode" : (Math.round((1 - root.panelAlpha) * 100) + "% see-through")

                                        SettingsKit_UI.SButton { ui: root; visible: root.opacityOverride >= 0; primary: false; text: "Reset"; onClicked: root.opacityOverride = -1 }

                                    }

                                    SettingsKit_UI.SSlider { ui: root; enabled: !root.solid; opacity: enabled ? 1.0 : 0.4; from: 0.12; to: 1.0; stepSize: 0.01; value: root.panelAlpha; onMoved: (v) => root.opacityOverride = v }



                                    SettingsKit_UI.SRow { ui: root; title: "Text size"; subtitle: Math.round(root.fontScale * 100) + "%" }

                                    SettingsKit_UI.SSlider { ui: root; from: 0.8; to: 1.35; stepSize: 0.05; value: root.fontScale; onMoved: (v) => root.fontScale = v }



                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Density"

                                        Repeater {

                                            model: [ { id: "compact", t: "Compact" }, { id: "normal", t: "Normal" }, { id: "comfy", t: "Comfy" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: root; text: modelData.t; selected: root.density === modelData.id; onClicked: root.density = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Window size"

                                        Repeater {

                                            model: [ { v: 0.85, t: "S" }, { v: 1.0, t: "M" }, { v: 1.15, t: "L" }, { v: 1.3, t: "XL" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: root; text: modelData.t; selected: Math.abs(root.winScale - modelData.v) < 0.01; onClicked: root.winScale = modelData.v }

                                        }

                                    }



                                    SettingsKit_UI.SText { ui: root; text: "Icon shape"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "preset", t: "Auto" }, { id: "circle", t: "Circle" }, { id: "squircle", t: "Squircle" }, { id: "square", t: "Square" }, { id: "plain", t: "Plain" }, { id: "manga", t: "Manga Pop" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: root; text: modelData.t; selected: root.iconStyle === modelData.id; onClicked: root.iconStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: root; text: "Selection style"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "preset", t: "Auto" }, { id: "tint", t: "Tint (One UI)" }, { id: "fill", t: "Pill (M3 / iOS)" }, { id: "indicator", t: "Bar (Fluent)" }, { id: "outline", t: "Outline (Nothing)" }, { id: "manga", t: "Manga Pop" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: root; text: modelData.t; selected: root.selStyle === modelData.id; onClicked: root.selStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: root; text: "Switches & sliders"; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "preset", t: "Auto" }, { id: "m3", t: "Material 3" }, { id: "oneui", t: "One UI" }, { id: "ios", t: "iOS" }, { id: "fluent", t: "Fluent" }, { id: "manga", t: "Manga Pop" } ]

                                            delegate: SettingsKit_UI.SChip { required property var modelData; ui: root; text: modelData.t; selected: root.switchStyle === modelData.id; onClicked: root.switchStyle = modelData.id }

                                        }

                                    }

                                    SettingsKit_UI.SText { ui: root; text: "Font · now: " + root.fontUi; size: 13; font.weight: Font.Medium }

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: ["", "Inter", "Roboto", "Google Sans", "SF Pro Display", "Noto Sans", "Ubuntu", "Cantarell", "JetBrains Mono"]

                                            delegate: SettingsKit_UI.SChip { required property string modelData; ui: root; text: modelData === "" ? "From style" : modelData; selected: root.fontOverride === modelData; onClicked: root.fontOverride = modelData }

                                        }

                                    }

                                    SettingsKit_UI.SField { ui: root; placeholder: "Any installed font family, then Enter"; onAccepted: (v) => { if (v.trim() !== "") root.fontOverride = v.trim() } }



                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Solid surfaces"

                                        subtitle: "No transparency — less work for the compositor"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.solidSurfaces; onToggled: (v) => root.solidSurfaces = v }

                                    }

                                    RowLayout {

                                        Layout.fillWidth: true

                                        Item { Layout.fillWidth: true }

                                        SettingsKit_UI.SButton { ui: root; primary: false; icon: ""; text: "Reset fine-tuning"; onClicked: root.resetMicro() }

                                    }

                                }

                            }

                        }


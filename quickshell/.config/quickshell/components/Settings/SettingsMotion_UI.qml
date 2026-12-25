// =========================================================================
// [UI] DEVX SETTINGS — TAB 5: MOTION PROFILES & PERFORMANCE
// Animation profiles, spring tuning, GPU performance mode & hardware detect
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Flickable {
    id: motFlick
    required property var host

    readonly property bool animOn: !host.perfMode && host.durMul > 0
    readonly property var allAnimProfiles: [
        { "id": "auto", "name": "Auto", "sub": "Follow the system style", "mul": 1, "std": Easing.OutCubic, "emph": Easing.OutBack, "ov": 1 }
    ].concat(host.animProfiles)
    readonly property var speedPresets: [0, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0]
    readonly property var tabAnimChoices: [
        { "id": "auto",    "t": "Auto"        },
        { "id": "fade",    "t": "Fade"        },
        { "id": "slideUp", "t": "Slide up"    },
        { "id": "slideX",  "t": "Shared axis" },
        { "id": "zoom",    "t": "Zoom"        },
        { "id": "none",    "t": "None"        }
    ]
    readonly property var hwTiers: [
        { "id": "lite",     "t": "Lite",     "s": "Old / weak PC", "i": "" },
        { "id": "balanced", "t": "Balanced", "s": "Most laptops",  "i": "" },
        { "id": "ultra",    "t": "Ultra",    "s": "Strong GPU",    "i": "" }
    ]

    anchors.fill: parent
    anchors.rightMargin: -12
    contentHeight: motCol.implicitHeight + 16
    clip: true
    pixelAligned: true
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: SScrollBar { ui: motFlick.host }

    ColumnLayout {
        id: motCol
        width: motFlick.width - 28
        spacing: 12

        SettingsKit_UI.SCard {
            ui: motFlick.host
            title: "Animation style"
            subtitle: motFlick.host.reduceMotion ? "Reduce motion is on — using Minimal"
                      : (motFlick.host.animProfile === "auto"
                         ? ("Auto — follows " + motFlick.host.sty.name + ": " + motFlick.host.mot.name)
                         : (motFlick.host.mot.name + " · " + motFlick.host.mot.sub))
            icon: ""
            stamp: "[ FRAME // MOTION ]"

            GridLayout {
                id: animGrid
                Layout.fillWidth: true
                columns: Math.max(2, Math.floor((motCol.width - 32) / 200))
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: motFlick.allAnimProfiles
                    delegate: Rectangle {
                        id: apTile
                        required property var modelData
                        readonly property bool isSel: motFlick.host.animProfile === modelData.id
                        readonly property var prof: modelData.id === "auto"
                                                    ? motFlick.host.findById(motFlick.host.animProfiles, motFlick.host.sty.anim, 0)
                                                    : modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 86
                        radius: motFlick.host.r(18)
                        color: isSel ? motFlick.host.glass(motFlick.host.accent, 0.14)
                             : (apM.containsMouse ? motFlick.host.glass(motFlick.host.cText, 0.06) : motFlick.host.glass(motFlick.host.cBg, 0.55))
                        border.width: isSel ? 1.5 : (motFlick.host.isManga ? 1 : 0)
                        border.color: isSel ? motFlick.host.inkBorderActive : motFlick.host.inkBorder
                        Behavior on color { enabled: motFlick.animOn; ColorAnimation { duration: motFlick.host.dur(150) } }

                        Column {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                            spacing: 1
                            Text {
                                width: parent.width
                                text: apTile.modelData.name
                                textFormat: Text.PlainText
                                color: apTile.isSel ? motFlick.host.accent : motFlick.host.cText
                                font.family: motFlick.host.fontUi; font.pixelSize: motFlick.host.fs(13); font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: apTile.modelData.sub
                                textFormat: Text.PlainText
                                color: motFlick.host.cTextDim
                                font.family: motFlick.host.fontUi; font.pixelSize: motFlick.host.fs(10)
                                elide: Text.ElideRight
                            }
                        }

                        Item {
                            id: lane
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12
                            height: 14

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width; height: 2; radius: 1
                                color: motFlick.host.glass(motFlick.host.cText, 0.14)
                            }

                            Rectangle {
                                id: ball
                                x: 0
                                width: 14; height: 14; radius: 7
                                color: motFlick.host.accent
                                anchors.verticalCenter: parent.verticalCenter
                                transform: Translate { id: ballTr; x: 0 }
                            }

                            SequentialAnimation {
                                running: (apM.containsMouse || apTile.isSel) && motFlick.host.open && motFlick.host.currentTab === 5 && apTile.prof.mul > 0
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) ballTr.x = 0

                                NumberAnimation {
                                    target: ballTr; property: "x"
                                    from: 0; to: Math.max(0, lane.width - ball.width)
                                    duration: Math.max(1, Math.round(560 * apTile.prof.mul * Math.max(0.25, motFlick.host.animSpeed)))
                                    easing.type: apTile.prof.emph
                                    easing.overshoot: apTile.prof.ov * motFlick.host.overshootMul
                                }
                                PauseAnimation { duration: 450 }
                                NumberAnimation {
                                    target: ballTr; property: "x"
                                    to: 0
                                    duration: Math.max(1, Math.round(420 * apTile.prof.mul * Math.max(0.25, motFlick.host.animSpeed)))
                                    easing.type: apTile.prof.std
                                }
                                PauseAnimation { duration: 350 }
                            }
                        }

                        MouseArea {
                            id: apM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: motFlick.host.animProfile = apTile.modelData.id
                        }
                    }
                }
            }
        }

        SettingsKit_UI.SCard {
            ui: motFlick.host
            title: "Speed"
            subtitle: motFlick.host.durMul === 0 ? "Animations are off"
                      : ("Duration scale " + motFlick.host.animSpeed.toFixed(2) + "x · effective " + motFlick.host.durMul.toFixed(2) + "x")
            icon: ""
            stamp: "[ FRAME // TIMING ]"

            Flow {
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: motFlick.speedPresets
                    delegate: SettingsKit_UI.SChip {
                        required property real modelData
                        ui: motFlick.host
                        text: modelData === 0 ? "Off" : (modelData + "x")
                        selected: Math.abs(motFlick.host.animSpeed - modelData) < 0.01
                        onClicked: motFlick.host.animSpeed = modelData
                    }
                }
            }

            SettingsKit_UI.SSlider { ui: motFlick.host; from: 0; to: 3; stepSize: 0.05; value: motFlick.host.animSpeed; onMoved: (v) => motFlick.host.animSpeed = v }
            SettingsKit_UI.SRow { ui: motFlick.host; title: "Bounce strength"; subtitle: "Spring overshoot " + motFlick.host.overshoot.toFixed(2) }
            SettingsKit_UI.SSlider { ui: motFlick.host; from: 0; to: 2.5; stepSize: 0.05; value: motFlick.host.overshootMul; onMoved: (v) => motFlick.host.overshootMul = v }
        }

        SettingsKit_UI.SCard {
            ui: motFlick.host
            title: "Effects"
            subtitle: "Choose exactly what animates"
            icon: ""
            stamp: "[ FRAME // FX ]"

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "Window open / close"
                subtitle: "Scale " + motFlick.host.mot.openScale + (motFlick.host.mot.openY > 0 ? " + slide up" : "") + " + fade"
                SettingsKit_UI.SToggle { ui: motFlick.host; checked: motFlick.host.animWindow; onToggled: (v) => motFlick.host.animWindow = v }
            }

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "Page transitions"
                subtitle: "Now: " + motFlick.host.tabAnim
                SettingsKit_UI.SToggle { ui: motFlick.host; checked: motFlick.host.animTabs; onToggled: (v) => motFlick.host.animTabs = v }
            }

            Flow {
                visible: motFlick.host.animTabs
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: motFlick.tabAnimChoices
                    delegate: SettingsKit_UI.SChip {
                        required property var modelData
                        ui: motFlick.host
                        text: modelData.t
                        selected: motFlick.host.tabAnimOverride === modelData.id
                        onClicked: { motFlick.host.tabAnimOverride = modelData.id; motFlick.host.tabReveal = 0.0; motFlick.host.replayTabReveal(); }
                    }
                }
            }

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "Hover & press effects"
                subtitle: "Buttons grow under the cursor and squish when pressed"
                SettingsKit_UI.SToggle { ui: motFlick.host; checked: motFlick.host.animHover; onToggled: (v) => motFlick.host.animHover = v }
            }

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "Reduce motion"
                subtitle: "Accessibility: short fades only, no bounce"
                SettingsKit_UI.SToggle { ui: motFlick.host; checked: motFlick.host.reduceMotion; onToggled: (v) => motFlick.host.reduceMotion = v }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                SettingsKit_UI.SButton { ui: motFlick.host; primary: false; icon: ""; text: "Replay window animation"; onClicked: motFlick.host.replayWindowAnim() }
                Item { Layout.fillWidth: true }
                SettingsKit_UI.SButton { ui: motFlick.host; primary: false; icon: ""; text: "Reset motion"; onClicked: motFlick.host.resetMotion() }
            }
        }

        SettingsKit_UI.SCard {
            ui: motFlick.host
            title: "Performance"
            subtitle: "Make it fly on any PC — from an old laptop to a gaming rig"
            icon: ""
            stamp: "[ FRAME // ENGINE ]"

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "Performance mode"
                subtitle: "Solid surfaces, shorter animations, no hover effects, hidden pages unloaded"
                SettingsKit_UI.SToggle { ui: motFlick.host; checked: motFlick.host.perfMode; onToggled: (v) => motFlick.host.perfMode = v }
            }

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "Lazy pages"
                subtitle: "Heavy widget previews are created only when you open that tab"
                SettingsKit_UI.SToggle { ui: motFlick.host; checked: motFlick.host.lazyPages; onToggled: (v) => motFlick.host.lazyPages = v }
            }

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "FPS counter"
                subtitle: "Real frame rate in the header"
                SettingsKit_UI.SToggle { ui: motFlick.host; checked: motFlick.host.showFps; onToggled: (v) => motFlick.host.showFps = v }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: motFlick.host.glass(motFlick.host.cText, 0.08) }

            SettingsKit_UI.SRow {
                ui: motFlick.host
                title: "Auto-tune for this PC"
                subtitle: motFlick.host.hwInfo !== "" ? (motFlick.host.hwInfo + "  →  recommended: " + motFlick.host.hwTier) : "Detect CPU / RAM and pick the best profile"
                SettingsKit_UI.SButton { ui: motFlick.host; primary: false; icon: ""; text: motFlick.host.hwInfo === "" ? "Detect" : "Re-detect"; onClicked: motFlick.host.redetectHardware() }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: motFlick.hwTiers
                    delegate: Rectangle {
                        id: tierTile
                        required property var modelData
                        readonly property bool rec: motFlick.host.hwTier === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        radius: motFlick.host.r(18)
                        color: tierM.containsMouse ? motFlick.host.glass(motFlick.host.accent, 0.14) : motFlick.host.glass(motFlick.host.cBg, 0.55)
                        border.width: rec ? 1.5 : (motFlick.host.isManga ? 1 : 0)
                        border.color: rec ? motFlick.host.inkBorderActive : motFlick.host.inkBorder
                        Behavior on color { enabled: motFlick.animOn; ColorAnimation { duration: motFlick.host.dur(150) } }

                        Row {
                            anchors.centerIn: parent; spacing: 10
                            Text {
                                visible: tierTile.modelData.i !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: tierTile.modelData.i
                                textFormat: Text.PlainText
                                color: motFlick.host.accent
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: tierTile.modelData.t + (tierTile.rec ? "  ★" : ""); textFormat: Text.PlainText; color: motFlick.host.cText; font.family: motFlick.host.fontUi; font.pixelSize: motFlick.host.fs(13); font.bold: true }
                                Text { text: tierTile.modelData.s; textFormat: Text.PlainText; color: motFlick.host.cTextDim; font.family: motFlick.host.fontUi; font.pixelSize: motFlick.host.fs(10) }
                            }
                        }

                        MouseArea {
                            id: tierM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: motFlick.host.applyTier(tierTile.modelData.id)
                        }
                    }
                }
            }
        }
    }
}

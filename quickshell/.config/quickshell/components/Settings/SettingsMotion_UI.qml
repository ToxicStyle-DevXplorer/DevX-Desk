// =========================================================================
// [UI] DEVX SETTINGS — TAB 5: MOTION PROFILES & PERFORMANCE
// Animation profiles, spring tuning, GPU performance mode & hardware detect
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../theme"
import "../../services"

                        Flickable {
                            id: motFlick
    required property var host
                            anchors.fill: parent
                            anchors.rightMargin: -12
                            contentHeight: motCol.implicitHeight + 16
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: SScrollBar { ui: host }

                            ColumnLayout {

                                id: motCol

                                width: motFlick.width - 28

                                spacing: 12



                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "Animation style"

                                    subtitle: host.reduceMotion ? "Reduce motion is on — using Minimal"

                                              : (host.animProfile === "auto" ? ("Auto — follows " + host.sty.name + ": " + host.mot.name) : (host.mot.name + " · " + host.mot.sub))

                                    icon: ""

                                    stamp: "[ FRAME // MOTION ]"



                                    GridLayout {

                                        id: animGrid

                                        Layout.fillWidth: true

                                        columns: Math.max(2, Math.floor((motCol.width - 32) / 200))

                                        columnSpacing: 10

                                        rowSpacing: 10



                                        Repeater {

                                            model: [{ id: "auto", name: "Auto", sub: "Follow the system style", mul: 1, std: Easing.OutCubic, emph: Easing.OutBack, ov: 1 }].concat(host.animProfiles)

                                            delegate: Rectangle {

                                                id: apTile

                                                required property var modelData

                                                readonly property bool isSel: host.animProfile === modelData.id

                                                readonly property var prof: modelData.id === "auto" ? host.findById(host.animProfiles, host.sty.anim, 0) : modelData

                                                Layout.fillWidth: true

                                                Layout.preferredHeight: 86

                                                radius: host.r(18)

                                                color: isSel ? host.glass(host.accent, 0.14) : (apM.containsMouse ? host.glass(host.cText, 0.06) : host.glass(host.cBg, 0.55))

                                                border.width: isSel ? 1.5 : (host.isManga ? 1 : 0)

                                                border.color: isSel ? host.inkBorderActive : host.inkBorder

                                                Behavior on color { ColorAnimation { duration: host.dur(150) } }



                                                Column {

                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12

                                                    spacing: 1

                                                    Text { width: parent.width; text: apTile.modelData.name; color: apTile.isSel ? host.accent : host.cText; font.family: host.fontUi; font.pixelSize: host.fs(13); font.bold: true; elide: Text.ElideRight }

                                                    Text { width: parent.width; text: apTile.modelData.sub; color: host.cTextDim; font.family: host.fontUi; font.pixelSize: host.fs(10); elide: Text.ElideRight }

                                                }



                                                Item {

                                                    id: lane

                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12

                                                    height: 14

                                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: host.glass(host.cText, 0.14) }

                                                    Rectangle { id: ball; width: 14; height: 14; radius: 7; color: host.accent; anchors.verticalCenter: parent.verticalCenter; x: 0 }

                                                    SequentialAnimation {

                                                        running: (apM.containsMouse || apTile.isSel) && host.open && host.currentTab === 5 && apTile.prof.mul > 0

                                                        loops: Animation.Infinite

                                                        onRunningChanged: if (!running) ball.x = 0

                                                        NumberAnimation { target: ball; property: "x"; from: 0; to: Math.max(0, lane.width - ball.width); duration: Math.max(1, Math.round(560 * apTile.prof.mul * Math.max(0.25, host.animSpeed))); easing.type: apTile.prof.emph; easing.overshoot: apTile.prof.ov * host.overshootMul }

                                                        PauseAnimation { duration: 450 }

                                                        NumberAnimation { target: ball; property: "x"; to: 0; duration: Math.max(1, Math.round(420 * apTile.prof.mul * Math.max(0.25, host.animSpeed))); easing.type: apTile.prof.std }

                                                        PauseAnimation { duration: 350 }

                                                    }

                                                }

                                                MouseArea { id: apM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: host.animProfile = apTile.modelData.id }

                                            }

                                        }

                                    }

                                }



                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "Speed"

                                    subtitle: host.durMul === 0 ? "Animations are off" : ("Duration scale " + host.animSpeed.toFixed(2) + "x · effective " + host.durMul.toFixed(2) + "x")

                                    icon: ""

                                    stamp: "[ FRAME // TIMING ]"

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [0, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0]

                                            delegate: SettingsKit_UI.SChip { required property real modelData; ui: host; text: modelData === 0 ? "Off" : (modelData + "x"); selected: Math.abs(host.animSpeed - modelData) < 0.01; onClicked: host.animSpeed = modelData }

                                        }

                                    }

                                    SettingsKit_UI.SSlider { ui: host; from: 0; to: 3; stepSize: 0.05; value: host.animSpeed; onMoved: (v) => host.animSpeed = v }

                                    SettingsKit_UI.SRow { ui: host; title: "Bounce strength"; subtitle: "Spring overshoot " + host.overshoot.toFixed(2) }

                                    SettingsKit_UI.SSlider { ui: host; from: 0; to: 2.5; stepSize: 0.05; value: host.overshootMul; onMoved: (v) => host.overshootMul = v }

                                }



                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "Effects"

                                    subtitle: "Choose exactly what animates"

                                    icon: ""

                                    stamp: "[ FRAME // FX ]"

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Window open / close"

                                        subtitle: "Scale " + host.mot.openScale + (host.mot.openY > 0 ? " + slide up" : "") + " + fade"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.animWindow; onToggled: (v) => host.animWindow = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Page transitions"

                                        subtitle: "Now: " + host.tabAnim

                                        SettingsKit_UI.SToggle { ui: host; checked: host.animTabs; onToggled: (v) => host.animTabs = v }

                                    }

                                    Flow {

                                        visible: host.animTabs

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "auto", t: "Auto" }, { id: "fade", t: "Fade" }, { id: "slideUp", t: "Slide up" }, { id: "slideX", t: "Shared axis" }, { id: "zoom", t: "Zoom" }, { id: "none", t: "None" } ]

                                            delegate: SettingsKit_UI.SChip {

                                                required property var modelData

                                                ui: host; text: modelData.t; selected: host.tabAnimOverride === modelData.id

                                                onClicked: { host.tabAnimOverride = modelData.id; host.tabReveal = 0.0; host.replayTabReveal() }

                                            }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Hover & press effects"

                                        subtitle: "Buttons grow under the cursor and squish when pressed"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.animHover; onToggled: (v) => host.animHover = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Reduce motion"

                                        subtitle: "Accessibility: short fades only, no bounce"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.reduceMotion; onToggled: (v) => host.reduceMotion = v }

                                    }

                                    RowLayout {

                                        Layout.fillWidth: true; spacing: 8

                                        SettingsKit_UI.SButton { ui: host; primary: false; icon: ""; text: "Replay window animation"; onClicked: host.replayWindowAnim() }

                                        Item { Layout.fillWidth: true }

                                        SettingsKit_UI.SButton { ui: host; primary: false; icon: ""; text: "Reset motion"; onClicked: host.resetMotion() }

                                    }

                                }



                                SettingsKit_UI.SCard {

                                    ui: host

                                    title: "Performance"

                                    subtitle: "Make it fly on any PC — from an old laptop to a gaming rig"

                                    icon: ""

                                    stamp: "[ FRAME // ENGINE ]"

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Performance mode"

                                        subtitle: "Solid surfaces, shorter animations, no hover effects, hidden pages unloaded"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.perfMode; onToggled: (v) => host.perfMode = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Lazy pages"

                                        subtitle: "Heavy widget previews are created only when you open that tab"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.lazyPages; onToggled: (v) => host.lazyPages = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "FPS counter"

                                        subtitle: "Real frame rate in the header"

                                        SettingsKit_UI.SToggle { ui: host; checked: host.showFps; onToggled: (v) => host.showFps = v }

                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: host.glass(host.cText, 0.08) }

                                    SettingsKit_UI.SRow {

                                        ui: host

                                        title: "Auto-tune for this PC"

                                        subtitle: host.hwInfo !== "" ? (host.hwInfo + "  →  recommended: " + host.hwTier) : "Detect CPU / RAM and pick the best profile"

                                        SettingsKit_UI.SButton { ui: host; primary: false; icon: ""; text: host.hwInfo === "" ? "Detect" : "Re-detect"; onClicked: { host.redetectHardware() } }

                                    }

                                    RowLayout {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "lite", t: "Lite", s: "Old / weak PC", i: "" }, { id: "balanced", t: "Balanced", s: "Most laptops", i: "" }, { id: "ultra", t: "Ultra", s: "Strong GPU", i: "" } ]

                                            delegate: Rectangle {

                                                id: tierTile

                                                required property var modelData

                                                readonly property bool rec: host.hwTier === modelData.id

                                                Layout.fillWidth: true

                                                Layout.preferredHeight: 64

                                                radius: host.r(18)

                                                color: tierM.containsMouse ? host.glass(host.accent, 0.14) : host.glass(host.cBg, 0.55)

                                                border.width: rec ? 1.5 : (host.isManga ? 1 : 0)

                                                border.color: rec ? host.inkBorderActive : host.inkBorder

                                                Behavior on color { ColorAnimation { duration: host.dur(150) } }

                                                Row {

                                                    anchors.centerIn: parent; spacing: 10

                                                    Text { anchors.verticalCenter: parent.verticalCenter; text: tierTile.modelData.i; color: host.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18 }

                                                    Column {

                                                        anchors.verticalCenter: parent.verticalCenter

                                                        Text { text: tierTile.modelData.t + (tierTile.rec ? "  ★" : ""); color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(13); font.bold: true }

                                                        Text { text: tierTile.modelData.s; color: host.cTextDim; font.family: host.fontUi; font.pixelSize: host.fs(10) }

                                                    }

                                                }

                                                MouseArea { id: tierM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: host.applyTier(tierTile.modelData.id) }

                                            }

                                        }

                                    }

                                }

                            }

                        }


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
    readonly property var root: host
                            anchors.fill: parent
                            anchors.rightMargin: -12
                            contentHeight: motCol.implicitHeight + 16
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: SScrollBar { ui: root }

                            ColumnLayout {

                                id: motCol

                                width: motFlick.width - 28

                                spacing: 12



                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Animation style"

                                    subtitle: root.reduceMotion ? "Reduce motion is on — using Minimal"

                                              : (root.animProfile === "auto" ? ("Auto — follows " + root.sty.name + ": " + root.mot.name) : (root.mot.name + " · " + root.mot.sub))

                                    icon: ""

                                    stamp: "[ FRAME // MOTION ]"



                                    GridLayout {

                                        id: animGrid

                                        Layout.fillWidth: true

                                        columns: Math.max(2, Math.floor((motCol.width - 32) / 200))

                                        columnSpacing: 10

                                        rowSpacing: 10



                                        Repeater {

                                            model: [{ id: "auto", name: "Auto", sub: "Follow the system style", mul: 1, std: Easing.OutCubic, emph: Easing.OutBack, ov: 1 }].concat(root.animProfiles)

                                            delegate: Rectangle {

                                                id: apTile

                                                required property var modelData

                                                readonly property bool isSel: root.animProfile === modelData.id

                                                readonly property var prof: modelData.id === "auto" ? root.findById(root.animProfiles, root.sty.anim, 0) : modelData

                                                Layout.fillWidth: true

                                                Layout.preferredHeight: 86

                                                radius: root.r(18)

                                                color: isSel ? root.glass(root.accent, 0.14) : (apM.containsMouse ? root.glass(root.cText, 0.06) : root.glass(root.cBg, 0.55))

                                                border.width: isSel ? 1.5 : (root.isManga ? 1 : 0)

                                                border.color: isSel ? root.inkBorderActive : root.inkBorder

                                                Behavior on color { ColorAnimation { duration: root.dur(150) } }



                                                Column {

                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12

                                                    spacing: 1

                                                    Text { width: parent.width; text: apTile.modelData.name; color: apTile.isSel ? root.accent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true; elide: Text.ElideRight }

                                                    Text { width: parent.width; text: apTile.modelData.sub; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(10); elide: Text.ElideRight }

                                                }



                                                Item {

                                                    id: lane

                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12

                                                    height: 14

                                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: root.glass(root.cText, 0.14) }

                                                    Rectangle { id: ball; width: 14; height: 14; radius: 7; color: root.accent; anchors.verticalCenter: parent.verticalCenter; x: 0 }

                                                    SequentialAnimation {

                                                        running: (apM.containsMouse || apTile.isSel) && root.open && root.currentTab === 5 && apTile.prof.mul > 0

                                                        loops: Animation.Infinite

                                                        onRunningChanged: if (!running) ball.x = 0

                                                        NumberAnimation { target: ball; property: "x"; from: 0; to: Math.max(0, lane.width - ball.width); duration: Math.max(1, Math.round(560 * apTile.prof.mul * Math.max(0.25, root.animSpeed))); easing.type: apTile.prof.emph; easing.overshoot: apTile.prof.ov * root.overshootMul }

                                                        PauseAnimation { duration: 450 }

                                                        NumberAnimation { target: ball; property: "x"; to: 0; duration: Math.max(1, Math.round(420 * apTile.prof.mul * Math.max(0.25, root.animSpeed))); easing.type: apTile.prof.std }

                                                        PauseAnimation { duration: 350 }

                                                    }

                                                }

                                                MouseArea { id: apM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.animProfile = apTile.modelData.id }

                                            }

                                        }

                                    }

                                }



                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Speed"

                                    subtitle: root.durMul === 0 ? "Animations are off" : ("Duration scale " + root.animSpeed.toFixed(2) + "x · effective " + root.durMul.toFixed(2) + "x")

                                    icon: ""

                                    stamp: "[ FRAME // TIMING ]"

                                    Flow {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [0, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0]

                                            delegate: SettingsKit_UI.SChip { required property real modelData; ui: root; text: modelData === 0 ? "Off" : (modelData + "x"); selected: Math.abs(root.animSpeed - modelData) < 0.01; onClicked: root.animSpeed = modelData }

                                        }

                                    }

                                    SettingsKit_UI.SSlider { ui: root; from: 0; to: 3; stepSize: 0.05; value: root.animSpeed; onMoved: (v) => root.animSpeed = v }

                                    SettingsKit_UI.SRow { ui: root; title: "Bounce strength"; subtitle: "Spring overshoot " + root.overshoot.toFixed(2) }

                                    SettingsKit_UI.SSlider { ui: root; from: 0; to: 2.5; stepSize: 0.05; value: root.overshootMul; onMoved: (v) => root.overshootMul = v }

                                }



                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Effects"

                                    subtitle: "Choose exactly what animates"

                                    icon: ""

                                    stamp: "[ FRAME // FX ]"

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Window open / close"

                                        subtitle: "Scale " + root.mot.openScale + (root.mot.openY > 0 ? " + slide up" : "") + " + fade"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.animWindow; onToggled: (v) => root.animWindow = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Page transitions"

                                        subtitle: "Now: " + root.tabAnim

                                        SettingsKit_UI.SToggle { ui: root; checked: root.animTabs; onToggled: (v) => root.animTabs = v }

                                    }

                                    Flow {

                                        visible: root.animTabs

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "auto", t: "Auto" }, { id: "fade", t: "Fade" }, { id: "slideUp", t: "Slide up" }, { id: "slideX", t: "Shared axis" }, { id: "zoom", t: "Zoom" }, { id: "none", t: "None" } ]

                                            delegate: SettingsKit_UI.SChip {

                                                required property var modelData

                                                ui: root; text: modelData.t; selected: root.tabAnimOverride === modelData.id

                                                onClicked: { root.tabAnimOverride = modelData.id; root.tabReveal = 0.0; root.replayTabReveal() }

                                            }

                                        }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Hover & press effects"

                                        subtitle: "Buttons grow under the cursor and squish when pressed"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.animHover; onToggled: (v) => root.animHover = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Reduce motion"

                                        subtitle: "Accessibility: short fades only, no bounce"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.reduceMotion; onToggled: (v) => root.reduceMotion = v }

                                    }

                                    RowLayout {

                                        Layout.fillWidth: true; spacing: 8

                                        SettingsKit_UI.SButton { ui: root; primary: false; icon: ""; text: "Replay window animation"; onClicked: root.replayWindowAnim() }

                                        Item { Layout.fillWidth: true }

                                        SettingsKit_UI.SButton { ui: root; primary: false; icon: ""; text: "Reset motion"; onClicked: root.resetMotion() }

                                    }

                                }



                                SettingsKit_UI.SCard {

                                    ui: root

                                    title: "Performance"

                                    subtitle: "Make it fly on any PC — from an old laptop to a gaming rig"

                                    icon: ""

                                    stamp: "[ FRAME // ENGINE ]"

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Performance mode"

                                        subtitle: "Solid surfaces, shorter animations, no hover effects, hidden pages unloaded"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.perfMode; onToggled: (v) => root.perfMode = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Lazy pages"

                                        subtitle: "Heavy widget previews are created only when you open that tab"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.lazyPages; onToggled: (v) => root.lazyPages = v }

                                    }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "FPS counter"

                                        subtitle: "Real frame rate in the header"

                                        SettingsKit_UI.SToggle { ui: root; checked: root.showFps; onToggled: (v) => root.showFps = v }

                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.glass(root.cText, 0.08) }

                                    SettingsKit_UI.SRow {

                                        ui: root

                                        title: "Auto-tune for this PC"

                                        subtitle: root.hwInfo !== "" ? (root.hwInfo + "  →  recommended: " + root.hwTier) : "Detect CPU / RAM and pick the best profile"

                                        SettingsKit_UI.SButton { ui: root; primary: false; icon: ""; text: root.hwInfo === "" ? "Detect" : "Re-detect"; onClicked: { root.redetectHardware() } }

                                    }

                                    RowLayout {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: [ { id: "lite", t: "Lite", s: "Old / weak PC", i: "" }, { id: "balanced", t: "Balanced", s: "Most laptops", i: "" }, { id: "ultra", t: "Ultra", s: "Strong GPU", i: "" } ]

                                            delegate: Rectangle {

                                                id: tierTile

                                                required property var modelData

                                                readonly property bool rec: root.hwTier === modelData.id

                                                Layout.fillWidth: true

                                                Layout.preferredHeight: 64

                                                radius: root.r(18)

                                                color: tierM.containsMouse ? root.glass(root.accent, 0.14) : root.glass(root.cBg, 0.55)

                                                border.width: rec ? 1.5 : (root.isManga ? 1 : 0)

                                                border.color: rec ? root.inkBorderActive : root.inkBorder

                                                Behavior on color { ColorAnimation { duration: root.dur(150) } }

                                                Row {

                                                    anchors.centerIn: parent; spacing: 10

                                                    Text { anchors.verticalCenter: parent.verticalCenter; text: tierTile.modelData.i; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18 }

                                                    Column {

                                                        anchors.verticalCenter: parent.verticalCenter

                                                        Text { text: tierTile.modelData.t + (tierTile.rec ? "  ★" : ""); color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }

                                                        Text { text: tierTile.modelData.s; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(10) }

                                                    }

                                                }

                                                MouseArea { id: tierM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.applyTier(tierTile.modelData.id) }

                                            }

                                        }

                                    }

                                }

                            }

                        }


pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../Shared"

Item {
    id: book
    required property var dash
    width: 1240
    height: 760
    scale: Math.max(0.42, Math.min((parent.width - 40) / width, (parent.height - 40) / height))
    transformOrigin: Item.Center
    opacity: dash.isOpen ? 1 : 0
    enabled: visible && dash.isOpen
    readonly property bool motion: enabled && !dash.perfMode && !dash.reduceMotion
    readonly property bool turning: flip.isFlipping
    readonly property int currentPage: flip.currentPage
    readonly property color paper: dash.isDark ? "#0f1014" : "#f6f4ef"
    readonly property color ink: dash.isDark ? "#ededf4" : "#272833"
    readonly property color frame: dash.isDark ? "#16171d" : "#fcfbf8"
    readonly property color chip: dash.isDark ? "#1e2028" : "#ece8de"
    readonly property color tint: dash.cAccent
    readonly property color coverColor: dash.isDark ? "#282b39" : "#dad5c8"
    readonly property real unit: Math.max(0.72, Math.min(1.55, Math.min(width / 1080, height / 680) * dash.winScale * dash.densK))
    readonly property int small: Math.max(9, Math.min(17, Math.round(dash.fs(12) * unit)))
    readonly property var titles: ["CORE ENGINE", "GRAPHICS UNIT", "MEMORY MATRIX", "OPS & GEAR"]
    readonly property var labels: ["CPU", "GPU", "RAM", "OPS"]
    readonly property var actions: ["Shot", "Record", "Walls", "Picker", "Clip", "Reload"]
    property string stamp: ""
    property real kick: 0
    property real sweep: 1
    property real tiltX: motion && pointer.hovered ? (pointer.point.position.y / height - 0.5) * 2.8 : 0
    property real tiltY: motion && pointer.hovered ? (pointer.point.position.x / width - 0.5) * -2.8 : 0
    Behavior on tiltX {
        enabled: book.motion
        NumberAnimation {
            duration: 120
        }
    }
    Behavior on tiltY {
        enabled: book.motion
        NumberAnimation {
            duration: 120
        }
    }
    transform: [
        Rotation {
            origin.x: book.width / 2
            origin.y: book.height / 2
            axis.x: 1
            axis.y: 0
            axis.z: 0
            angle: book.tiltX
        },
        Rotation {
            origin.x: book.width / 2
            origin.y: book.height / 2
            axis.x: 0
            axis.y: 1
            axis.z: 0
            angle: book.tiltY
        }
    ]
    HoverHandler {
        id: pointer
    }
    TapHandler {
        onPressedChanged: if (pressed)
            book.dash.restoreFocus()
    }
    function resetFlipState() {
        flip.resetFlipState();
    }
    function repaintActiveCanvases() {
        refresh();
    }
    signal refresh
    signal entrance
    function prevPage() {
        flip.stepPage(-1);
    }
    function nextPage() {
        flip.stepPage(1);
    }
    function goToPage(i) {
        flip.goToPage(i);
    }
    function val(n, s) {
        return n >= 0 ? n + s : "—";
    }
    function toast(s) {
        stamp = s;
        stampTimer.restart();
    }
    function run(i) {
        toast(actions[i].toUpperCase() + " // REQUEST");
        dash.quick(i);
    }
    onEnabledChanged: {
        if (enabled)
            Qt.callLater(book.entrance);
        else
            stamp = "";
    }
    Timer {
        id: stampTimer
        interval: 1100
        onTriggered: book.stamp = ""
    }
    Repeater {
        model: ["F1", "F2", "F3", "F4", "1", "2", "3", "4", "5", "6", "R", "Tab", "Esc"]
        delegate: Item {
            id: key
            required property int index
            required property string modelData
            Shortcut {
                sequence: key.modelData
                enabled: book.dash.isOpen && book.dash.isManga
                context: Qt.ApplicationShortcut
                onActivated: {
                    let i = key.index;
                    if (i < 4)
                        book.goToPage(i);
                    else if (i < 10)
                        book.run(i - 4);
                    else if (i === 10)
                        book.dash.triggerRefresh();
                    else if (i === 11)
                        book.goToPage((book.currentPage + 1) % 4);
                    else
                        book.dash.closePanel();
                }
            }
        }
    }
    
    
    
    
    
    
    Rectangle {
        anchors.fill: parent
        color: book.coverColor
        radius: 14
    }
    Rectangle {
        id: spineArea
        width: 34 * book.unit
        height: parent.height
        color: book.chip
        radius: 9
        Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
            anchors.centerIn: parent
            rotation: -90
            text: "VOL. 01  //  DEVX SYSTEM  //  ISSUE #01"
            font.letterSpacing: 1
            width: spineArea.height * 0.71
            horizontalAlignment: Text.AlignHCenter
        }
        Repeater {
            model: [0.10, 0.90]
            Rectangle {
                required property real modelData
                y: spineArea.height * modelData
                width: spineArea.width
                height: 7
                radius: 3
                color: book.coverColor
            }
        }
        Shape {
            x: spineArea.width / 2 - 6
            width: 12
            height: 62
            transformOrigin: Item.Top
            rotation: book.kick
            ShapePath {
                fillColor: book.tint
                strokeWidth: -1
                PathPolyline {
                    path: [Qt.point(0, 0), Qt.point(12, 0), Qt.point(12, 61), Qt.point(6, 54), Qt.point(0, 61), Qt.point(0, 0)]
                }
            }
        }
    }
    SpringAnimation {
        id: swing
        target: book
        property: "kick"
        to: 0
        spring: 3
        damping: 0.16
    }
    Column {
        id: tabs
        anchors.right: parent.right
        width: 65 * book.unit
        height: parent.height
        Repeater {
            model: book.labels
            Rectangle {
                required property int index
                required property string modelData
                width: tabs.width
                height: tabs.height / 4
                color: flip.destination === index ? book.tint : (tabHover.hovered ? book.chip : book.coverColor)
                radius: 8
                Text {
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                    anchors.centerIn: parent
                    text: "0" + (parent.index + 1) + "\n" + parent.modelData
                    horizontalAlignment: Text.AlignHCenter
                    color: flip.destination === parent.index ? book.dash.onAccent : book.ink
                }
                HoverHandler {
                    id: tabHover
                }
                TapHandler {
                    onTapped: book.goToPage(parent.index)
                }
            }
        }
    }
    Rectangle {
        id: sheet
        anchors.left: spineArea.right
        anchors.right: tabs.left
        height: book.height
        color: book.paper
        clip: true
        Text {
        color: book.ink
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
            x: 14
            y: 5
            height: 28
            text: "CH.0" + (book.currentPage + 1) + "   //   " + book.titles[book.currentPage]
            font.bold: true
            font.pixelSize: book.small + 5
        }
        Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 5
            height: 28
            text: "DEVX    /    ×"
            TapHandler {
                onTapped: book.dash.closePanel()
            }
        }
        TelemetryPageFlip_UX {
            id: flip
            anchors.fill: parent
            anchors.topMargin: 35
            anchors.bottomMargin: 28
            pages: [cpu, gpu, ram, ops]
            motion: book.motion
            opened: book.enabled
            turnDuration: Math.max(190, book.dash.dur(420))
            chipBg: book.chip
            ink: book.ink
            accent: book.tint
            onFocusRequested: book.dash.restoreFocus()
            onLanded: page => {
                book.refresh();
                book.entrance();
                if (book.motion) {
                    swing.stop();
                    book.kick = 15 * direction;
                    swing.start();
                }
            }
            onRecoil: if (book.motion) {
                swing.stop();
                book.kick = -9;
                swing.start();
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 25
            width: parent.width
            height: 1
            color: Qt.alpha(book.ink, 0.18)
            Rectangle {
                height: 2
                width: parent.width * 0.12
                color: book.tint
                x: (parent.width + width) * book.sweep - width
                visible: book.motion
            }
        }
        Connections {
            target: book.dash
            function onCpuSamplesChanged() {
                if (book.motion)
                    beam.restart();
            }
        }
        NumberAnimation {
            id: beam
            target: book
            property: "sweep"
            from: 0
            to: 1
            duration: 720
        }
        Rectangle {
            x: 14
            y: sheet.height - 16
            width: 7
            height: 7
            radius: 4
            color: book.tint
            SequentialAnimation on opacity {
                running: book.motion
                loops: Animation.Infinite
                NumberAnimation {
                    to: 0.25
                    duration: 600 - 4 * Math.max(book.dash.cpuValue, book.dash.gpuBusyPct)
                }
                NumberAnimation {
                    to: 1
                    duration: 220
                }
            }
        }
        Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
            x: 28
            y: sheet.height - 24
            height: 23
            text: Qt.formatTime(new Date(book.dash.nowMs), "hh:mm:ss") + "    /    LIVE     •     " + book.dash.kernelShort
        }
        Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: sheet.height - 24
            height: 23
            text: "0" + (book.currentPage + 1) + "    /    04"
        }
        Rectangle {
            visible: book.motion && pointer.hovered
            width: sheet.width * 0.35
            height: sheet.height
            x: pointer.point.position.x - width / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: "transparent"
                }
                GradientStop {
                    position: 0.5
                    color: "#0dffffff"
                }
                GradientStop {
                    position: 1
                    color: "transparent"
                }
            }
        }
    }
    Rectangle {
        id: stampBox
        anchors.centerIn: parent
        rotation: -6
        visible: opacity > 0.01
        color: book.paper
        border.width: 2
        border.color: book.tint
        radius: 7
        width: seal.implicitWidth + 38
        height: 55
        Text {
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
            id: seal
            anchors.centerIn: parent
            property string lastStamp: ""
            Connections {
                target: book
                function onStampChanged() {
                    if (book.stamp)
                        seal.lastStamp = book.stamp;
                }
            }
            text: lastStamp
            color: book.tint
            font.pixelSize: 20
        }
        transform: Translate {
            y: book.motion ? -30 * (1 - stampBox.opacity) : 0
        }
        opacity: book.stamp ? 0.95 : 0
        Behavior on opacity {
            enabled: book.motion
            NumberAnimation {
                duration: 180
            }
        }
    }
    
    Component {
        id: cpu
        Rectangle {
        color: book.paper
        property real gap: 8 * book.unit
            id: c
            TelemetryPolygonPanel_UI {
        id: pan
        bookRef: book
        Connections { target: book; function onEntrance() { if (pan.visible && typeof pan.enter === "function") pan.enter(); } }
                x: c.gap
                y: 13
                width: c.width - 2 * x
                height: c.height * 0.48 - y
                title: "CPU   /   HISTORY"
                hot: book.dash.cpuValue > 75 || book.dash.fanBoostActive
                TelemetryGraph_UI {
                    id: cpuGraph
                    anchors.fill: parent
                    samples: book.dash.cpuSamples
                
        accent: book.tint
        ink: book.ink
        activePage: book.enabled && book.currentPage === 0 && !flip.isFlipping
        Connections { target: book; function onRefresh() { if (typeof cpuGraph.refresh === "function") cpuGraph.refresh(); } }
    }
            }
            Rectangle {
        id: stkr_0
        color: book.chip
        radius: 6
        border.color: Qt.alpha(book.ink, 0.18)
        height: 26
                x: pan.width * 0.29
                y: 3
                rotation: -1.5
                property string copy: book.dash.cpuValue + "%   /   " + book.val(book.dash.cpuHeat, "°C")
                width: pan.width * 0.25
            
        Connections { target: book; function onEntrance() { if (stkr_0.visible && book.motion) stkrEnt_0.restart(); } }
        SequentialAnimation { id: stkrEnt_0; PauseAnimation { duration: stkr_0.rotation < 0 ? 35 : 70 }
            NumberAnimation { target: stkr_0; property: "scale"; from: 0.88; to: 1; duration: 260; easing.type: Easing.OutBack } }
        Text { id: stkrCap_0; anchors.centerIn: parent; width: parent.width - 12; text: stkr_0.copy; horizontalAlignment: Text.AlignHCenter; color: book.ink; font.family: book.dash.fontUi; font.pixelSize: book.small + 1; font.weight: Font.DemiBold; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
    }
            Rectangle {
        id: stkr_1
        color: book.chip
        radius: 6
        border.color: Qt.alpha(book.ink, 0.18)
        width: Math.min(parent.width * 0.43, stkrCap_1.implicitWidth + 22)
        height: 26
                anchors.right: pan.right
                anchors.rightMargin: 16
                y: 3
                rotation: 1.5
                property string copy: book.dash.cpuFreqGhz + "   /   " + book.dash.cpuGovernor
            
        Connections { target: book; function onEntrance() { if (stkr_1.visible && book.motion) stkrEnt_1.restart(); } }
        SequentialAnimation { id: stkrEnt_1; PauseAnimation { duration: stkr_1.rotation < 0 ? 35 : 70 }
            NumberAnimation { target: stkr_1; property: "scale"; from: 0.88; to: 1; duration: 260; easing.type: Easing.OutBack } }
        Text { id: stkrCap_1; anchors.centerIn: parent; width: parent.width - 12; text: stkr_1.copy; horizontalAlignment: Text.AlignHCenter; color: book.ink; font.family: book.dash.fontUi; font.pixelSize: book.small + 1; font.weight: Font.DemiBold; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
    }
            TelemetryPolygonPanel_UI {
        id: threads
        bookRef: book
        Connections { target: book; function onEntrance() { if (threads.visible && typeof threads.enter === "function") threads.enter(); } }
                x: c.gap
                y: c.height * 0.48 + c.gap
                width: (c.width - 3 * c.gap) * 0.62
                height: c.height - y - c.gap
                title: "THREADS   //   EQUALIZER"
                kind: 1
                order: 1
                ColumnLayout {
                    anchors.fill: parent
                    Item {
                        id: bars
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        property int count: book.dash.coreLoads.length || 16
                        Repeater {
                            model: [0.25, 0.50, 0.75]
                            Rectangle {
                                required property real modelData
                                y: bars.height * modelData
                                width: bars.width
                                height: 1
                                color: Qt.alpha(book.ink, 0.16)
                            }
                        }
                        Repeater {
                            model: bars.count
                            Item {
                                required property int index
                                width: bars.width / bars.count
                                height: bars.height
                                x: index * width
                                Rectangle {
                                    width: parent.width * 0.8
                                    anchors.bottom: parent.bottom
                                    height: Math.max(2, parent.height * (book.dash.coreLoads[parent.index] || 0))
                                    radius: Math.min(4, width / 2)
                                    color: hi.hovered ? book.ink : book.tint
                                }
                                Rectangle {
                                    width: parent.width * 0.8
                                    height: 2
                                    y: Math.max(0, parent.height * (1 - (book.dash.corePeaks[parent.index] || 0)) - 3)
                                    color: book.ink
                                }
                                HoverHandler {
                                    id: hi
                                    onHoveredChanged: book.dash.hoveredCore = hovered ? parent.index : -1
                                }
                            }
                        }
                    }
                    Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                        text: book.dash.hoveredCore >= 0 ? "T" + book.dash.hoveredCore + "    " + Math.round(100 * (book.dash.coreLoads[book.dash.hoveredCore] || 0)) + "%" : bars.count + "    /    LOGICAL THREADS"
                    }
                }
            }
            TelemetryPolygonPanel_UI {
        id: powerPanel
        bookRef: book
        Connections { target: book; function onEntrance() { if (powerPanel.visible && typeof powerPanel.enter === "function") powerPanel.enter(); } }
                x: threads.x + threads.width + c.gap
                y: threads.y
                width: c.width - x - c.gap
                height: threads.height
                title: "POWER & COOLING"
                kind: 2
                order: 2
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 2
                    Rectangle {
        id: sbar_0
        signal chosen(int i)
        color: book.chip
        radius: 6
        implicitHeight: 28
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(30, parent.height * 0.22)
                        property var options: ["Quiet", "Balanced", "Perf"]
                        property var modes: ["power-saver", "balanced", "performance"]
                        property int selected: modes.indexOf(book.dash.powerProfileName)
                        onChosen: i => {
                            book.dash.setPowerProfile(modes[i]);
                            book.toast(options[i].toUpperCase() + " // REQUEST");
                        }
                    
        Rectangle { visible: sbar_0.selected >= 0; width: sbar_0.width / sbar_0.options.length; height: sbar_0.height; radius: 6; color: book.tint; x: sbar_0.selected * width; Behavior on x { enabled: book.motion; SpringAnimation { spring: 5; damping: 0.38 } } }
        Row { anchors.fill: parent; Repeater { model: sbar_0.options; Text { required property string modelData; required property int index; width: sbar_0.width / sbar_0.options.length; height: sbar_0.height; text: modelData; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.family: book.dash.fontUi; font.weight: Font.DemiBold; font.pixelSize: book.small; color: index === sbar_0.selected ? book.dash.onAccent : book.ink; TapHandler { onTapped: sbar_0.chosen(parent.index) } } } }
    }
                    GridLayout {
        rowSpacing: 0
        columnSpacing: 6
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        columns: 2
                        property var lines: ["GOV  " + book.dash.cpuGovernor, "TEMP  " + book.val(book.dash.cpuHeat, "°C"), "LOAD  " + book.dash.loadAvgText.split(" ")[0], "PROCS  " + book.dash.procsCountText, "UP  " + book.dash.uptimeText, "KERNEL  " + book.dash.kernelShort]
                    
        Repeater { model: parent.lines; Text { required property string modelData; Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0; color: book.ink; font.family: book.dash.fontUi; font.weight: Font.DemiBold; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.pixelSize: Math.min(book.small + 2, Math.max(8, height - 1)); text: modelData } }
    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        Layout.minimumHeight: 42
                        Layout.maximumHeight: 42
                        radius: 7
                        color: book.dash.fanBoostActive ? book.tint : book.chip
                        Text {
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                            anchors.centerIn: parent
                            text: book.dash.fanBoostActive ? "STOP  /  " + book.dash.formatCountdown(book.dash.fanBoostSecondsLeft) : "FAN BOOST  (3m)"
                            color: book.dash.fanBoostActive ? book.dash.onAccent : book.ink
                        }
                        TapHandler {
                            onTapped: {
                                book.toast(book.dash.fanBoostActive ? "AUTO // REQUEST" : "MAX COOLING // REQUEST");
                                book.dash.setFanMode(book.dash.fanBoostActive ? 0 : 180);
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: gpu
        Rectangle {
        color: book.paper
        property real gap: 8 * book.unit
            id: g
            TelemetryPolygonPanel_UI {
        id: render
        bookRef: book
        Connections { target: book; function onEntrance() { if (render.visible && typeof render.enter === "function") render.enter(); } }
                x: g.gap
                y: g.gap
                width: (g.width - g.gap * 4) * 0.48
                height: g.height - 2 * y
                kind: 1
                title: "GPU RENDER"
                hot: book.dash.gpuBusyPct > 75
                ColumnLayout {
                    anchors.fill: parent
                    Text {
        color: book.ink
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                        text: book.val(book.dash.gpuBusyPct, "%")
                        font.pixelSize: book.small * 4
                    }
                    Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                        text: "DRAW   /   " + book.dash.gpuPowerWatts
                    }
                    TelemetryGraph_UI {
                        id: gpuGraph
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        samples: book.dash.gpuHistory
                    
        accent: book.tint
        ink: book.ink
        activePage: book.enabled && book.currentPage === 1 && !flip.isFlipping
        Connections { target: book; function onRefresh() { if (typeof gpuGraph.refresh === "function") gpuGraph.refresh(); } }
    }
                }
            }
            TelemetryPolygonPanel_UI {
        id: matrix
        bookRef: book
        Connections { target: book; function onEntrance() { if (matrix.visible && typeof matrix.enter === "function") matrix.enter(); } }
                x: render.x + render.width + g.gap
                y: g.gap
                width: (g.width - g.gap * 4) * 0.27
                height: render.height
                kind: 3
                title: "VRAM MATRIX"
                order: 1
                ColumnLayout {
                    anchors.fill: parent
                    Text {
        color: book.ink
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                        text: book.dash.vramTotalGb ? book.dash.vramPercentSafe + "%" : "—"
                        font.pixelSize: book.small * 2
                    }
                    Repeater {
                        model: 12
                        Rectangle {
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 3
                            color: (11 - index) * 100 / 12 < book.dash.vramPercentSafe ? book.tint : book.chip
                        }
                    }
                    Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                        text: book.dash.vramUsedGb.toFixed(1) + " / " + book.dash.vramTotalGb.toFixed(1) + " GB"
                    }
                    Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                        text: "GTT   " + book.dash.gttUsedGb.toFixed(2) + " GB"
                    }
                    Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                        text: "SCLK   " + book.dash.gpuClockMhz + " MHz"
                    }
                }
            }
            TelemetryPolygonPanel_UI {
        id: irisPanel
        bookRef: book
        Connections { target: book; function onEntrance() { if (irisPanel.visible && typeof irisPanel.enter === "function") irisPanel.enter(); } }
                x: matrix.x + matrix.width + g.gap
                y: g.gap
                width: g.width - x - g.gap
                height: render.height
                kind: 2
                title: "CYBER-IRIS"
                order: 2
                Item {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height * 0.7)
                    height: width
                    rotation: book.dash.turbineAngle
                    Repeater {
                        model: 12
                        Rectangle {
                            id: blade
                            required property int index
                            x: parent.width * 0.45
                            y: parent.height * 0.05
                            width: parent.width * 0.1
                            height: parent.height * 0.36
                            radius: width / 2
                            color: Qt.alpha(book.tint, 0.35 + index * 0.05)
                            transform: Rotation {
                                origin.x: blade.width * 0.5
                                origin.y: blade.height * 1.25
                                angle: index * 30
                            }
                        }
                    }
                }
                Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    text: "iGPU  " + book.val(book.dash.igpuTemp, "°C")
                }
            }
        }
    }
    Component {
        id: ram
        Rectangle {
        color: book.paper
        property real gap: 8 * book.unit
            id: m
            TelemetryPolygonPanel_UI {
        id: mem
        bookRef: book
        Connections { target: book; function onEntrance() { if (mem.visible && typeof mem.enter === "function") mem.enter(); } }
                x: m.gap
                y: m.gap
                width: (m.width - 3 * m.gap) * 0.65
                height: (m.height - 3 * m.gap) * 0.56
                title: "MEMORY   /   " + book.dash.ramPercentSafe + "%"
                kind: 1
                TelemetryGraph_UI {
                    id: ramGraph
                    anchors.fill: parent
                    samples: book.dash.ramSamples
                
        accent: book.tint
        ink: book.ink
        activePage: book.enabled && book.currentPage === 2 && !flip.isFlipping
        Connections { target: book; function onRefresh() { if (typeof ramGraph.refresh === "function") ramGraph.refresh(); } }
    }
            }
            TelemetryPolygonPanel_UI {
        id: storagePanel
        bookRef: book
        Connections { target: book; function onEntrance() { if (storagePanel.visible && typeof storagePanel.enter === "function") storagePanel.enter(); } }
                x: mem.width + 2 * m.gap
                y: m.gap
                width: m.width - x - m.gap
                height: mem.height
                title: "STORAGE // NVME"
                kind: 2
                order: 1
                GridLayout {
        columns: 1
        rowSpacing: 0
        columnSpacing: 6
                    anchors.fill: parent
                    property var lines: ["/home   " + book.dash.homeFreeSpace + " free", "NVME   " + book.val(book.dash.nvmeTemp, "°C"), "READ   " + book.dash.diskReadRate, "WRITE   " + book.dash.diskWriteRate]
                
        Repeater { model: parent.lines; Text { required property string modelData; Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0; color: book.ink; font.family: book.dash.fontUi; font.weight: Font.DemiBold; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.pixelSize: Math.min(book.small + 2, Math.max(8, height - 1)); text: modelData } }
    }
            }
            TelemetryPolygonPanel_UI {
        id: swap
        bookRef: book
        Connections { target: book; function onEntrance() { if (swap.visible && typeof swap.enter === "function") swap.enter(); } }
                x: m.gap
                y: mem.height + 2 * m.gap
                width: (m.width - 3 * m.gap) * 0.36
                height: m.height - y - m.gap
                title: "SWAP & SYSTEM"
                kind: 5
                order: 2
                GridLayout {
        columns: 1
        rowSpacing: 0
        columnSpacing: 6
                    anchors.fill: parent
                    property var lines: ["ZRAM   " + book.dash.zramUsed, "FREE RAM   " + book.dash.freeRam.toFixed(1) + " GB", "ACTIVE PROCS   " + book.dash.procsCountText, "FAILED UNITS   " + book.dash.failedUnitsCount]
                
        Repeater { model: parent.lines; Text { required property string modelData; Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0; color: book.ink; font.family: book.dash.fontUi; font.weight: Font.DemiBold; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.pixelSize: Math.min(book.small + 2, Math.max(8, height - 1)); text: modelData } }
    }
            }
            TelemetryPolygonPanel_UI {
        id: ramTopPanel
        bookRef: book
        Connections { target: book; function onEntrance() { if (ramTopPanel.visible && typeof ramTopPanel.enter === "function") ramTopPanel.enter(); } }
                x: swap.width + 2 * m.gap
                y: swap.y
                width: m.width - x - m.gap
                height: swap.height
                title: "TOP RAM CONSUMERS"
                kind: 3
                order: 3
                Column {
                    anchors.fill: parent
                    Repeater {
                        model: book.dash.topRamProcs
                        Item {
                            id: procRow
                            required property int index
                            required property var modelData
                            width: parent.width
                            height: parent.height / 3
                            Text {
        color: book.ink
        font.pixelSize: book.small + 1
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                                width: parent.width
                                height: parent.height - 4
                                text: "#" + (parent.index + 1) + "     " + parent.modelData.name + "     /     " + parent.modelData.rss + "     " + parent.modelData.pct
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 3
                                color: book.chip
                                Rectangle {
                                    width: parent.width * Math.min(1, procRow.modelData.pctNum / 100)
                                    height: 3
                                    color: book.tint
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: ops
        Rectangle {
        color: book.paper
        property real gap: 8 * book.unit
            id: o
            TelemetryPolygonPanel_UI {
        id: wifi
        bookRef: book
        Connections { target: book; function onEntrance() { if (wifi.visible && typeof wifi.enter === "function") wifi.enter(); } }
                x: o.gap
                y: o.gap
                width: (o.width - 3 * o.gap) / 2
                height: (o.height - 55) * 0.54
                kind: 4
                title: "WI-FI   //   " + book.dash.wifiSsid
                GridLayout {
        columns: 1
        rowSpacing: 0
        columnSpacing: 6
                    anchors.fill: parent
                    property var lines: [book.dash.wifiDbm + "   " + book.dash.wifiBand + "   " + book.dash.wifiBitrate, "IPv4    " + book.dash.localIpAddr, "↓ " + book.dash.netRxTotal + "    ↑ " + book.dash.netTxTotal]
                
        Repeater { model: parent.lines; Text { required property string modelData; Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0; color: book.ink; font.family: book.dash.fontUi; font.weight: Font.DemiBold; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.pixelSize: Math.min(book.small + 2, Math.max(8, height - 1)); text: modelData } }
    }
            }
            TelemetryPolygonPanel_UI {
        id: batteryPanel
        bookRef: book
        Connections { target: book; function onEntrance() { if (batteryPanel.visible && typeof batteryPanel.enter === "function") batteryPanel.enter(); } }
                x: wifi.width + 2 * o.gap
                y: o.gap
                width: wifi.width
                height: wifi.height
                kind: 5
                title: "BATTERY   //   " + book.val(book.dash.batCapacityPct, "%")
                order: 1
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 1
                    GridLayout {
        columns: 1
        rowSpacing: 0
        columnSpacing: 6
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        property var lines: [book.dash.powerWattsText + "   /   ETA  " + book.dash.batTimeLeft, "HEALTH   " + book.val(book.dash.batHealthPct, "%") + "    CYCLES   " + book.val(book.dash.batCycles, "")]
                    
        Repeater { model: parent.lines; Text { required property string modelData; Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0; color: book.ink; font.family: book.dash.fontUi; font.weight: Font.DemiBold; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.pixelSize: Math.min(book.small + 2, Math.max(8, height - 1)); text: modelData } }
    }
                    Rectangle {
        id: sbar_1
        signal chosen(int i)
        color: book.chip
        radius: 6
        implicitHeight: 28
                        Layout.fillWidth: true
                        Layout.preferredHeight: 23
                        property var options: ["80%", "100%"]
                        property int selected: [80, 100].indexOf(book.dash.batChargeLimit)
                        onChosen: i => book.dash.setChargeLimit(i ? 100 : 80)
                    
        Rectangle { visible: sbar_1.selected >= 0; width: sbar_1.width / sbar_1.options.length; height: sbar_1.height; radius: 6; color: book.tint; x: sbar_1.selected * width; Behavior on x { enabled: book.motion; SpringAnimation { spring: 5; damping: 0.38 } } }
        Row { anchors.fill: parent; Repeater { model: sbar_1.options; Text { required property string modelData; required property int index; width: sbar_1.width / sbar_1.options.length; height: sbar_1.height; text: modelData; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.family: book.dash.fontUi; font.weight: Font.DemiBold; font.pixelSize: book.small; color: index === sbar_1.selected ? book.dash.onAccent : book.ink; TapHandler { onTapped: sbar_1.chosen(parent.index) } } } }
    }
                }
            }
            TelemetryPolygonPanel_UI {
        id: netPanel
        bookRef: book
        Connections { target: book; function onEntrance() { if (netPanel.visible && typeof netPanel.enter === "function") netPanel.enter(); } }
                x: o.gap
                y: wifi.height + 2 * o.gap
                width: o.width - 2 * x
                height: o.height - y - 44 - o.gap
                title: "LIVE THROUGHPUT    ↓ " + book.dash.netRxRate + "    ↑ " + book.dash.netTxRate + "    DISK   " + book.dash.diskReadRate + " / " + book.dash.diskWriteRate
                kind: 3
                order: 2
                TelemetryGraph_UI {
                    id: netGraph
                    anchors.fill: parent
                    network: true
                    samples: book.dash.netHistory
                
        accent: book.tint
        ink: book.ink
        activePage: book.enabled && book.currentPage === 3 && !flip.isFlipping
        Connections { target: book; function onRefresh() { if (typeof netGraph.refresh === "function") netGraph.refresh(); } }
    }
            }
            Row {
                x: o.gap
                y: o.height - 44
                width: o.width - 2 * x
                height: 35
                Repeater {
                    model: book.actions
                    Item {
                        id: action
                        required property int index
                        required property string modelData
                        width: parent.width / 6
                        height: parent.height
                        clip: true
                        Rectangle {
                            width: action.width * 0.18
                            height: action.height - 4
                            y: 2
                            rotation: 15
                            color: "#44ffffff"
                            visible: glint.running
                            z: 1
                            NumberAnimation on x {
                                id: glint
                                from: -28
                                to: action.width + 25
                                duration: 360
                                running: hov.hovered && book.motion
                            }
                        }
                        scale: tap.pressed && book.motion ? 0.94 : 1
                        Shape {
                            anchors.fill: parent
                            ShapePath {
                                strokeWidth: -1
                                fillColor: hov.hovered ? book.tint : book.chip
                                PathPolyline {
                                    path: [Qt.point(8, 0), Qt.point(action.width - 2, 0), Qt.point(action.width - 10, 35), Qt.point(0, 35), Qt.point(8, 0)]
                                }
                            }
                        }
                        Text {
        font.family: book.dash.fontUi
        font.weight: Font.DemiBold
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
                            anchors.centerIn: parent
                            font.pixelSize: book.small
                            text: "[0" + (action.index + 1) + "] " + action.modelData
                            color: hov.hovered ? book.dash.onAccent : book.ink
                        }
                        HoverHandler {
                            id: hov
                        }
                        TapHandler {
                            id: tap
                            onTapped: book.run(action.index)
                        }
                    }
                }
            }
        }
    }

    // Единый TikTok Edit × Manga слой поверх манга-артбука (RGB лучи, видоискатели, хрома на входе и перелистывании)
    MangaEditChrome_UI {
        id: artbookEditChrome
        accent: book.dash.cAccent
        radius: 14
        isDark: book.dash.isDark
        perfMode: book.dash.perfMode
        fxEnabled: book.motion
        durMul: book.dash.durMul
        tagText: "DEVX // ARTBOOK"
        showAmbient: false
        showHalftone: false
        clip: true
        z: 95
        Connections {
            target: book
            function onEnabledChanged() {
                if (book.enabled) artbookEditChrome.triggerImpact();
            }
            function onCurrentPageChanged() {
                if (book.enabled) artbookEditChrome.triggerChromaOnly();
            }
        }
    }
}

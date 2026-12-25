pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "tel_mem_1x1"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false
    property var sysStats: ({ memUsed: 6.5, memTotal: 16.0, memPct: 40, diskUsed: 90.1, diskTotal: 256.0, diskPct: 35 })

    readonly property bool is1x1: variant === "tel_mem_1x1" || variant === "tel_disk_1x1" || variant === "tel_cpu_1x1" || variant === "tel_gpu_1x1"
    readonly property bool is2x1: variant === "tel_mem_2x1" || variant === "tel_disk_2x1" || variant === "tel_cpu_2x1" || variant === "tel_gpu_2x1" || variant === "tel_dual_2x1" || variant === "cnt_oval_2" || variant === "cnt_oval"
    readonly property bool is1x2: variant === "cnt_vert"

    implicitWidth: (is1x1 || is1x2) ? 86 : 180
    implicitHeight: (is1x1 || is2x1) ? 86 : 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f7f8fa")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color accMain: styleMode === "auto" ? sysAcc : "#3b82f6"
    readonly property color accSoft: styleMode === "auto" ? Qt.lighter(sysAcc, 1.32) : "#60a5fa"
    readonly property color accDeep: styleMode === "auto" ? Qt.darker(sysAcc, 1.25) : "#2563eb"
    readonly property color accPale: styleMode === "auto" ? Qt.lighter(sysAcc, 1.55) : "#93c5fd"
    readonly property color fgMuted: Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.58)
    readonly property color trackColor: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.12) : (useDark ? "#2d323e" : "#e2e5ea")

    readonly property string helperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_helper"

    readonly property real memUsed: sysStats && sysStats.memUsed !== undefined ? sysStats.memUsed : 6.5
    readonly property int memPct: sysStats && sysStats.memPct !== undefined ? sysStats.memPct : 75
    readonly property real diskUsed: sysStats && sysStats.diskUsed !== undefined ? sysStats.diskUsed : 90.1
    readonly property int diskPct: sysStats && sysStats.diskPct !== undefined ? sysStats.diskPct : 75
    property int cpuPct: 24
    property int gpuPct: 18

    property int tapCount: previewMode ? 150 : 0

    function incrementTap() {
        if (previewMode) return
        tapCount = (tapCount >= 300) ? 0 : (tapCount + 1)
    }

    Process {
        id: cgProc
        command: [root.helperPath, "--cpu-gpu"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse((this.text || "").trim())
                    if (o.cpu !== undefined) root.cpuPct = Math.max(0, Math.min(100, o.cpu))
                    if (o.gpu !== undefined) root.gpuPct = Math.max(0, Math.min(100, o.gpu))
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 4000
        running: !root.previewMode && (root.variant.indexOf("cpu") !== -1 || root.variant.indexOf("gpu") !== -1)
        repeat: true; triggeredOnStart: true
        onTriggered: if (!cgProc.running) cgProc.running = true
    }

    component ArcGauge: Canvas {
        property real pct: 0.45
        property color arcColor: root.accMain
        property color trackCol: "#e2e5ea"
        property string valueText: "6.5"
        property string kindLabel: "MEM"
        property color textColor: "#111318"
        property string iconKind: "mem"
        width: 70; height: 70
        renderStrategy: Canvas.Cooperative
        onPctChanged: requestPaint()
        onTrackColChanged: requestPaint()
        onArcColorChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
            var cx = width * 0.5, cy = height * 0.46, r = width * 0.37
            var start = Math.PI * 0.78, end = Math.PI * 2.22
            ctx.lineWidth = 6.5; ctx.lineCap = "round"
            ctx.strokeStyle = trackCol
            ctx.beginPath(); ctx.arc(cx, cy, r, start, end); ctx.stroke()
            ctx.strokeStyle = arcColor
            ctx.beginPath(); ctx.arc(cx, cy, r, start, start + (end - start) * Math.max(0.05, Math.min(1.0, pct))); ctx.stroke()

            ctx.fillStyle = textColor
            ctx.strokeStyle = textColor
            if (iconKind === "mem" || iconKind === "cpu") {
                ctx.fillRect(cx - 5, cy - 6, 10, 8)
                ctx.lineWidth = 1.4
                for (var p = -3; p <= 3; p += 3) {
                    ctx.beginPath(); ctx.moveTo(cx + p, cy - 8); ctx.lineTo(cx + p, cy - 6); ctx.stroke()
                    ctx.beginPath(); ctx.moveTo(cx + p, cy + 2); ctx.lineTo(cx + p, cy + 4); ctx.stroke()
                }
            } else if (iconKind === "gpu") {
                ctx.beginPath(); ctx.roundedRect(cx - 6.5, cy - 5, 13, 8, 2, 2); ctx.fill()
                ctx.fillStyle = trackCol
                ctx.beginPath(); ctx.arc(cx - 2.5, cy - 1, 2.1, 0, Math.PI * 2); ctx.fill()
                ctx.beginPath(); ctx.arc(cx + 2.5, cy - 1, 2.1, 0, Math.PI * 2); ctx.fill()
            } else {
                ctx.beginPath(); ctx.moveTo(cx, cy - 1); ctx.arc(cx, cy - 1, 5.5, 0.3, Math.PI * 1.65); ctx.closePath(); ctx.fill()
            }
        }
        Text {
            anchors.bottom: valTxt.top; anchors.bottomMargin: -1; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText
            text: parent.kindLabel; color: parent.arcColor; font.pixelSize: 8; font.weight: Font.Black
        }
        Text {
            id: valTxt
            anchors.bottom: parent.bottom; anchors.bottomMargin: 1; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText
            text: parent.valueText; color: parent.textColor; font.pixelSize: 11; font.weight: Font.Bold
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: {
            if (root.is1x1) return comp1x1
            if (root.variant === "tel_mem_2x1" || root.variant === "tel_disk_2x1" || root.variant === "tel_cpu_2x1" || root.variant === "tel_gpu_2x1") return compBar2x1
            switch (root.variant) {
            case "tel_dual_2x1": return compDual2x1
            case "cnt_square": return compCntSquare
            case "cnt_oval_2": return compCntOval2
            case "cnt_vert": return compCntVert
            case "cnt_oval": return compCntOval
            case "cnt_dark": return compCntDark
            case "age_tracker": return compAgeTracker
            default: return comp1x1
            }
        }
    }

    // 1. SMALL 1x1 GAUGES
    Component {
        id: comp1x1
        Rectangle {
            id: c1x1
            radius: 22; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            readonly property string kind: root.variant === "tel_disk_1x1" ? "disk" : (root.variant === "tel_cpu_1x1" ? "cpu" : (root.variant === "tel_gpu_1x1" ? "gpu" : "mem"))
            ArcGauge {
                anchors.centerIn: parent; width: 70; height: 70
                iconKind: c1x1.kind
                kindLabel: c1x1.kind === "disk" ? "SSD" : (c1x1.kind === "cpu" ? "CPU" : (c1x1.kind === "gpu" ? "GPU" : "MEM"))
                pct: c1x1.kind === "disk" ? root.diskPct / 100.0 : (c1x1.kind === "cpu" ? root.cpuPct / 100.0 : (c1x1.kind === "gpu" ? root.gpuPct / 100.0 : root.memPct / 100.0))
                arcColor: c1x1.kind === "disk" ? (root.styleMode === "auto" ? Qt.lighter(root.accMain, 1.25) : "#06b6d4") : (c1x1.kind === "cpu" ? "#f59e0b" : (c1x1.kind === "gpu" ? "#8b5cf6" : root.accMain))
                trackCol: root.trackColor; textColor: root.fgPrimary
                valueText: c1x1.kind === "disk" ? root.diskUsed.toFixed(1) : (c1x1.kind === "cpu" ? (root.cpuPct + "%") : (c1x1.kind === "gpu" ? (root.gpuPct + "%") : root.memUsed.toFixed(1)))
            }
        }
    }

    // 2. 2x1 PROGRESS BARS
    Component {
        id: compBar2x1
        Rectangle {
            id: cBar
            radius: 43; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            readonly property string kind: root.variant === "tel_disk_2x1" ? "disk" : (root.variant === "tel_cpu_2x1" ? "cpu" : (root.variant === "tel_gpu_2x1" ? "gpu" : "mem"))
            readonly property int valPct: kind === "disk" ? root.diskPct : (kind === "cpu" ? root.cpuPct : (kind === "gpu" ? root.gpuPct : root.memPct))
            Row {
                x: 20; y: 17; spacing: 6
                Text { textFormat: Text.PlainText; text: cBar.valPct + "%"; color: root.fgPrimary; font.pixelSize: 17; font.weight: Font.Bold }
                Text { y: 4; textFormat: Text.PlainText; text: cBar.kind === "disk" ? "Storage" : (cBar.kind === "cpu" ? "CPU" : (cBar.kind === "gpu" ? "GPU" : "Memory")); color: root.fgMuted; font.pixelSize: 11 }
            }
            Rectangle {
                x: 20; y: 46; width: 140; height: 22; radius: 11; color: root.trackColor
                Rectangle {
                    width: Math.max(22, parent.width * (cBar.valPct / 100.0))
                    height: 22; radius: 11
                    color: cBar.kind === "disk" ? (root.styleMode === "auto" ? Qt.lighter(root.accMain, 1.25) : "#06b6d4") : (cBar.kind === "cpu" ? "#f59e0b" : (cBar.kind === "gpu" ? "#8b5cf6" : root.accMain))
                }
            }
        }
    }

    // 3. MEMORY / STORAGE DUAL (2x1)
    Component {
        id: compDual2x1
        Rectangle {
            radius: 43; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            ArcGauge { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 68; height: 68; iconKind: "disk"; kindLabel: "SSD"; pct: root.diskPct / 100.0; arcColor: (root.styleMode === "auto" ? Qt.lighter(root.accMain, 1.25) : "#06b6d4"); trackCol: root.trackColor; textColor: root.fgPrimary; valueText: root.diskUsed.toFixed(1) }
            ArcGauge { x: 96; anchors.verticalCenter: parent.verticalCenter; width: 68; height: 68; iconKind: "mem"; kindLabel: "MEM"; pct: root.memPct / 100.0; arcColor: root.accMain; trackCol: root.trackColor; textColor: root.fgPrimary; valueText: root.memUsed.toFixed(1) }
        }
    }

    // 4. TAP COUNTER SQUARE (2x2)
    Component {
        id: compCntSquare
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            Text { x: 16; y: 16; textFormat: Text.PlainText; text: "Tap Counter"; color: root.accMain; font.pixelSize: 17; font.weight: Font.Bold }
            Text { x: 16; y: 82; textFormat: Text.PlainText; text: "" + root.tapCount; color: root.fgPrimary; font.pixelSize: 20; font.weight: Font.Bold }
            Text {
                x: 16; y: 108; textFormat: Text.PlainText; text: "Click to reset (max 300)"; color: root.fgMuted; font.pixelSize: 10
                MouseArea { anchors.fill: parent; onClicked: root.tapCount = 0 }
            }
            Rectangle {
                x: 16; y: 132; width: 148; height: 26; radius: 13; color: root.trackColor; clip: true
                Rectangle {
                    height: 26; radius: 13
                    width: root.tapCount === 0 ? 0 : Math.max(26, parent.width * Math.min(1.0, root.tapCount / 300.0))
                    Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: root.accSoft } GradientStop { position: 1.0; color: Qt.alpha(root.accDeep, root.surfaceOpacity) } }
                }
            }
            MouseArea { anchors.fill: parent; z: -1; onClicked: root.incrementTap() }
        }
    }

    // 5. TAP COUNTER OVAL 2 (2x1)
    Component {
        id: compCntOval2
        Rectangle {
            radius: 43; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 16; textFormat: Text.PlainText; text: "" + root.tapCount; color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Bold }
            Rectangle {
                x: 20; y: 46; width: 140; height: 22; radius: 11; color: root.trackColor; clip: true
                Rectangle {
                    height: 22; radius: 11
                    width: root.tapCount === 0 ? 0 : Math.max(22, parent.width * Math.min(1.0, root.tapCount / 300.0))
                    Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: root.accSoft } GradientStop { position: 1.0; color: Qt.alpha(root.accDeep, root.surfaceOpacity) } }
                }
            }
            MouseArea { anchors.fill: parent; onClicked: root.incrementTap() }
        }
    }

    // 6. TAP COUNTER VERTICAL (1x2)
    Component {
        id: compCntVert
        Item {
            scale: vertMa.pressed ? 0.96 : 1.0
            Behavior on scale { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

            Item {
                id: vertContent
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Rectangle { anchors.fill: parent; color: root.bgCard }
                Rectangle {
                    anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                    height: parent.height * Math.min(1.0, root.tapCount / 300.0)
                    Behavior on height { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.alpha(root.accDeep, root.surfaceOpacity) }
                        GradientStop { position: 0.55; color: Qt.alpha(root.accSoft, root.surfaceOpacity) }
                        GradientStop { position: 1.0; color: Qt.alpha(root.accPale, root.surfaceOpacity) }
                    }
                }
            }
            Rectangle {
                id: vertMask
                anchors.fill: parent; radius: 26; visible: false; layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: vertContent.layer.enabled ? vertContent : null
                maskEnabled: vertMask.layer.enabled
                maskSource: vertMask.layer.enabled ? vertMask : null
            }
            Rectangle {
                anchors.fill: parent; radius: 26; color: "transparent"
                border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.10); border.width: 1
            }
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: "" + root.tapCount
                color: (root.tapCount >= 165) ? "#ffffff" : (root.useDark ? "#f4f6fa" : "#111318")
                Behavior on color { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; ColorAnimation { duration: 180 } }
                font.pixelSize: 22; font.weight: Font.Black
            }
            MouseArea { id: vertMa; anchors.fill: parent; onClicked: root.incrementTap() }
        }
    }

    // 7. TAP COUNTER OVAL (2x1)
    Component {
        id: compCntOval
        Item {
            scale: ovalMa.pressed ? 0.96 : 1.0
            Behavior on scale { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

            Item {
                id: ovalContent
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Rectangle { anchors.fill: parent; color: root.bgCard }
                Rectangle {
                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                    width: parent.width * Math.min(1.0, root.tapCount / 300.0)
                    Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.alpha(root.accPale, root.surfaceOpacity) }
                        GradientStop { position: 0.45; color: Qt.alpha(root.accSoft, root.surfaceOpacity) }
                        GradientStop { position: 1.0; color: Qt.alpha(root.accDeep, root.surfaceOpacity) }
                    }
                }
            }
            Rectangle {
                id: ovalMask
                anchors.fill: parent; radius: 26; visible: false; layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: ovalContent.layer.enabled ? ovalContent : null
                maskEnabled: ovalMask.layer.enabled
                maskSource: ovalMask.layer.enabled ? ovalMask : null
            }
            Rectangle {
                anchors.fill: parent; radius: 26; color: "transparent"
                border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.10); border.width: 1
            }
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: "" + root.tapCount
                color: (root.tapCount >= 175) ? "#ffffff" : (root.useDark ? "#f4f6fa" : "#111318")
                Behavior on color { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; ColorAnimation { duration: 180 } }
                font.pixelSize: 22; font.weight: Font.Black
            }
            MouseArea { id: ovalMa; anchors.fill: parent; onClicked: root.incrementTap() }
        }
    }

    // 8. TAP COUNTER DARK (2x2)
    Component {
        id: compCntDark
        Rectangle {
            radius: 28; color: root.styleMode === "auto" ? Qt.darker(root.accMain, 1.8) : "#64748b"
            Rectangle {
                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 12
                width: 24; height: 24; radius: 12; color: Qt.rgba(0, 0, 0, 0.22)
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "↺"; color: "#ffffff"; font.pixelSize: 13; font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: root.tapCount = 0 }
            }
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "" + root.tapCount; color: "#ffffff"; font.pixelSize: 42; font.weight: Font.Black }
            MouseArea { anchors.fill: parent; z: -1; onClicked: root.incrementTap() }
        }
    }

    // 9. AGE TRACKER (2x2)
    Component {
        id: compAgeTracker
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            Rectangle {
                x: 16; y: 16; width: 48; height: 48; radius: 14
                gradient: Gradient { GradientStop { position: 0.0; color: "#fde047" } GradientStop { position: 1.0; color: "#f97316" } }
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "😎"; font.pixelSize: 28 }
            }
            Text { x: 16; y: 92; textFormat: Text.PlainText; text: "NOT AGING - LEVEL UP"; color: "#eab308"; font.pixelSize: 9; font.weight: Font.Bold }
            Text { x: 16; y: 112; textFormat: Text.PlainText; text: "5844 DAYS"; color: root.fgPrimary; font.pixelSize: 19; font.weight: Font.Black }
            Text { x: 16; y: 140; textFormat: Text.PlainText; text: "16.0 YEAR"; color: root.fgMuted; font.pixelSize: 11 }
        }
    }
}

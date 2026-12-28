pragma ComponentBehavior: Bound

// =========================================================================
// [UX] STUDENT COMPANION — iOS Sliding-Pill Segmented Filter Control
// Clean zero-dot segmented track with concentric geometry, hairline dividers,
// proportional full-width stretch, and iOS spring gliding active capsule.
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: track

    required property var ui
    required property var items      // [{ value: ..., label: "..." }]
    property var currentValue: null
    property bool active: true
    property bool proportionalWidth: true
    property bool autoWidth: false
    property color pillColor: ui.accent
    property color pillTextColor: ui.onColor(pillColor)
    property int trackHeight: 36
    property int pad: 3
    property int trackRadius: Math.max(8, ui.r(14))
    property int pillRadius: Math.max(5, trackRadius - pad)
    property int fontSize: ui.fs(12)
    property string fontFamily: ui.fontUi

    signal selected(var value)

    property int hovIdx: -1
    property bool animReady: false

    readonly property bool allowAnim: !ui.reduceMotion && !ui.perfMode && ui.durMul > 0
    readonly property color cTrackBg: ui.isDark ? Qt.alpha(ui.cBg, 0.78) : Qt.alpha(ui.cText, 0.048)
    readonly property color cTrackBorder: ui.isDark ? Qt.alpha(ui.cText, 0.11) : Qt.alpha(ui.cText, 0.095)
    readonly property color cHoverWash: Qt.alpha(ui.cText, ui.isDark ? 0.08 : 0.055)
    readonly property color cDivider: Qt.alpha(ui.cText, ui.isDark ? 0.12 : 0.10)
    readonly property color cLabelDim: Qt.alpha(ui.cText, ui.isDark ? 0.80 : 0.74)
    readonly property color cPillBorder: Qt.alpha(pillTextColor, 0.10)
    readonly property int selIdx: {
        if (!Array.isArray(items)) return -1;
        for (let i = 0; i < items.length; i++) {
            if (items[i] && items[i].value === currentValue) return i;
        }
        return -1;
    }

    function _resetAnim() {
        track.animReady = false;
        readyTimer.restart();
    }

    onItemsChanged: _resetAnim()
    Component.onCompleted: _resetAnim()

    Timer {
        id: readyTimer
        interval: 30
        repeat: false
        onTriggered: track.animReady = true
    }

    Layout.fillWidth: !autoWidth
    implicitHeight: trackHeight
    height: trackHeight
    implicitWidth: autoWidth ? (rowLay.implicitWidth + pad * 2) : Math.max(120, rowLay.implicitWidth + pad * 2)
    radius: trackRadius
    color: cTrackBg
    border.width: 1
    border.color: cTrackBorder
    clip: true

    // Single iOS spring sliding active pill
    Rectangle {
        id: slider
        readonly property Item targetBtn: (track.selIdx >= 0 && rep.count > track.selIdx) ? rep.itemAt(track.selIdx) : null
        readonly property bool shown: track.active && targetBtn !== null

        x: targetBtn ? (track.pad + targetBtn.x) : track.pad
        y: track.pad
        width: targetBtn ? targetBtn.width : 0
        height: Math.max(4, track.height - track.pad * 2)
        radius: track.pillRadius
        color: track.pillColor
        border.width: 1
        border.color: track.cPillBorder
        opacity: shown ? 1.0 : 0.0
        scale: shown ? 1.0 : 0.90
        transformOrigin: Item.Center

        Behavior on x {
            enabled: track.allowAnim && track.animReady && slider.opacity > 0.05
            NumberAnimation {
                duration: 280
                easing.type: Easing.OutBack
                easing.overshoot: 0.72
            }
        }
        Behavior on width {
            enabled: track.allowAnim && track.animReady && slider.opacity > 0.05
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutQuart
            }
        }
        Behavior on opacity {
            enabled: track.allowAnim
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            enabled: track.allowAnim
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutBack
                easing.overshoot: 0.90
            }
        }
        Behavior on color {
            enabled: track.allowAnim
            ColorAnimation { duration: 150 }
        }
    }

    RowLayout {
        id: rowLay
        anchors.fill: parent
        anchors.margins: track.pad
        spacing: 2

        Repeater {
            id: rep
            model: track.items

            delegate: Item {
                id: slot
                required property var modelData
                required property int index
                readonly property bool isSel: track.active && track.selIdx === slot.index
                readonly property bool isHov: ma.containsMouse

                Layout.fillWidth: !track.autoWidth
                Layout.fillHeight: true
                Layout.preferredWidth: track.proportionalWidth
                                       ? Math.max(44, lbl.implicitWidth + 24)
                                       : (track.autoWidth ? Math.max(44, lbl.implicitWidth + 24) : 1)
                Layout.minimumWidth: track.proportionalWidth
                                     ? (lbl.implicitWidth + 12)
                                     : (track.autoWidth ? (lbl.implicitWidth + 14) : 28)

                scale: !track.enabled ? 1.0 : (ma.pressed ? 0.93 : (ma.containsMouse && !slot.isSel ? 1.02 : 1.0))
                Behavior on scale {
                    enabled: track.allowAnim
                    NumberAnimation {
                        duration: ma.pressed ? 95 : 220
                        easing.type: ma.pressed ? Easing.OutQuad : Easing.OutBack
                        easing.overshoot: 1.15
                    }
                }

                // Subtle hover wash for unselected items
                Rectangle {
                    anchors.fill: parent
                    radius: track.pillRadius
                    color: (!slot.isSel && ma.containsMouse) ? track.cHoverWash : "transparent"
                    Behavior on color {
                        enabled: track.allowAnim
                        ColorAnimation { duration: 120 }
                    }
                }

                // Native iOS hairline divider between unselected adjacent items
                Rectangle {
                    visible: slot.index < (rep.count - 1)
                    anchors.right: parent.right
                    anchors.rightMargin: -1.5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: Math.max(10, Math.round(track.trackHeight * 0.42))
                    radius: 0.5
                    color: track.cDivider
                    opacity: (!slot.isSel && track.selIdx !== (slot.index + 1) && !slot.isHov && track.hovIdx !== (slot.index + 1)) ? 1.0 : 0.0
                    Behavior on opacity {
                        enabled: track.allowAnim
                        NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                    }
                }

                Text {
                    id: lbl
                    anchors.centerIn: parent
                    width: Math.max(8, parent.width - 8)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: (slot.modelData && slot.modelData.label !== undefined) ? String(slot.modelData.label) : ""
                    textFormat: Text.PlainText
                    font.family: track.fontFamily
                    font.pixelSize: track.fontSize
                    font.bold: slot.isSel
                    font.weight: slot.isSel ? Font.DemiBold : Font.Medium
                    color: slot.isSel
                           ? track.pillTextColor
                           : (ma.containsMouse ? track.ui.cText : track.cLabelDim)
                    Behavior on color {
                        enabled: track.allowAnim
                        ColorAnimation { duration: 140 }
                    }
                }

                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: track.enabled
                    cursorShape: Qt.PointingHandCursor
                    onEntered: track.hovIdx = slot.index
                    onExited: if (track.hovIdx === slot.index) track.hovIdx = -1
                    onClicked: {
                        if (slot.modelData !== undefined && slot.modelData !== null) {
                            track.selected(slot.modelData.value);
                        }
                    }
                }
            }
        }
    }
}

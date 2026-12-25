pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

// =========================================================================
// [UX] DEVX STUDIO SEGMENTED BAR — Sliding GPU Pill with iOS Spring Physics
// Items: [{ value, label, icon?, dotColor?, showDot? }]
// Zero glass/blur; strictly Theme colors.
// =========================================================================
Rectangle {
    id: seg

    property var items: []
    property string currentValue: ""
    property int trackHeight: 28
    property int pad: 3
    property int itemHPad: 10
    property int fontSize: Math.round(11 * Theme.uiFontScale)
    property bool mono: false
    signal selected(string value)

    readonly property bool allowAnim: !Theme.uiPerfMode && !Theme.uiReduceMotion && Theme.uiAllowAnims
    readonly property int activeIndex: {
        const arr = seg.items || [];
        for (let i = 0; i < arr.length; i++) {
            if (String(arr[i].value) === seg.currentValue) return i;
        }
        return -1;
    }

    property var _itemX: ({})
    property var _itemW: ({})
    property bool _pressedAny: false

    function _updateMetric(idx, mx, mw) {
        if (_itemX[idx] === mx && _itemW[idx] === mw) return;
        const nx = Object.assign({}, _itemX);
        const nw = Object.assign({}, _itemW);
        nx[idx] = mx;
        nw[idx] = mw;
        _itemX = nx;
        _itemW = nw;
    }

    implicitHeight: trackHeight
    implicitWidth: slotRow.implicitWidth + pad * 2
    radius: Theme.uiRad(9)
    color: Qt.alpha(Theme.uiText, 0.06)
    border.width: 1
    border.color: Qt.alpha(Theme.uiText, 0.10)

    // Sliding active pill (GPU Translate + spring width)
    Rectangle {
        id: activePill
        visible: seg.activeIndex >= 0 && (seg._itemW[seg.activeIndex] || 0) > 0
        y: seg.pad
        height: seg.height - seg.pad * 2
        width: seg._itemW[seg.activeIndex] || 0
        radius: Math.max(4, seg.radius - 2)
        color: Theme.uiAccent
        scale: seg._pressedAny ? 0.94 : 1.0

        transform: Translate {
            id: pillTr
            x: seg.pad + (seg._itemX[seg.activeIndex] || 0)
            Behavior on x {
                enabled: seg.allowAnim
                NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
            }
        }

        Behavior on width {
            enabled: seg.allowAnim
            NumberAnimation { duration: 220; easing.type: Easing.OutQuart }
        }
        Behavior on scale {
            enabled: seg.allowAnim
            NumberAnimation { duration: 120; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
        }
    }

    Row {
        id: slotRow
        x: seg.pad
        y: seg.pad
        height: seg.height - seg.pad * 2
        spacing: 2

        Repeater {
            model: seg.items

            delegate: Item {
                id: slot
                required property var modelData
                required property int index

                readonly property bool isAct: String(slot.modelData.value) === seg.currentValue
                readonly property bool hasDot: Boolean(slot.modelData.showDot)
                readonly property string ico: String(slot.modelData.icon || "")

                height: slotRow.height
                width: slotInner.implicitWidth + seg.itemHPad * 2

                onXChanged: seg._updateMetric(slot.index, x, width)
                onWidthChanged: seg._updateMetric(slot.index, x, width)
                Component.onCompleted: seg._updateMetric(slot.index, x, width)

                Row {
                    id: slotInner
                    anchors.centerIn: parent
                    spacing: 5

                    Rectangle {
                        visible: slot.hasDot
                        width: 6; height: 6; radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: slot.modelData.dotColor !== undefined ? slot.modelData.dotColor : Theme.uiSuccess
                    }

                    Text {
                        visible: slot.ico !== ""
                        text: slot.ico
                        textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        color: slot.isAct ? Theme.uiOnAccent : (slotM.containsMouse ? Theme.uiText : Theme.uiTextDim)
                        font.family: Theme.uiFontMono
                        font.pixelSize: seg.fontSize
                    }

                    Text {
                        text: String(slot.modelData.label || "")
                        textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        color: slot.isAct ? Theme.uiOnAccent : (slotM.containsMouse ? Theme.uiText : Theme.uiTextDim)
                        font.family: seg.mono ? Theme.uiFontMono : Theme.uiFontDisplay
                        font.pixelSize: seg.fontSize
                        font.bold: slot.isAct
                    }
                }

                MouseArea {
                    id: slotM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: seg._pressedAny = true
                    onReleased: seg._pressedAny = false
                    onCanceled: seg._pressedAny = false
                    onClicked: seg.selected(String(slot.modelData.value))
                }
            }
        }
    }
}

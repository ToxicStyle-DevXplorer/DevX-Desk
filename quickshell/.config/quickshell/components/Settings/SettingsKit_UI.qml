// =========================================================================
// [UI] DEVX SETTINGS — ADAPTIVE UI-KIT COMPONENTS
// Shared controls (SText, SCard, SRow, SToggle, SSlider, SChip, SButton, SStepper, SField)
// Note: No `pragma ComponentBehavior: Bound` here due to inline `component` declarations.
// =========================================================================
import QtQuick
import QtQuick.Layouts

QtObject {
    component SText: Text {
        property var ui
        property int size: 13
        property bool dim: false
        textFormat: Text.PlainText
        color: dim ? ui.cTextDim : ui.cText
        font.family: ui.fontUi
        font.pixelSize: ui.fs(size)
        elide: Text.ElideRight
    }

    component SCard: Item {
        id: cardRoot
        property var ui
        property string title: ""
        property string subtitle: ""
        property string icon: ""
        property string stamp: ""
        default property alias content: cardBody.data
        Layout.fillWidth: true
        implicitHeight: cardCol.implicitHeight + 32
        readonly property real cardRad: ui.isManga ? ui.r(20) : ui.r(26)

        Rectangle {
            visible: cardRoot.ui.isManga
            x: 2; y: 2
            width: parent.width; height: parent.height
            radius: cardRoot.cardRad
            color: cardRoot.ui.hardShadow
        }

        Rectangle {
            id: cardFace
            anchors.fill: parent
            radius: cardRoot.cardRad
            color: cardRoot.ui.cardColor
            border.width: cardRoot.ui.isManga ? 1 : cardRoot.ui.cardBorderW
            border.color: cardRoot.ui.isManga ? cardRoot.ui.inkBorder : cardRoot.ui.glass(cardRoot.ui.cText, 0.07)
            clip: cardRoot.ui.isManga

            // Lazy corner halftone Canvas (0 Canvas in non-manga styles or perfMode)
            Loader {
                anchors.top: parent.top
                anchors.right: parent.right
                width: 126
                height: 70
                active: cardRoot.ui.isManga && !cardRoot.ui.perfMode && !cardRoot.ui.solidSurfaces
                sourceComponent: Canvas {
                    anchors.fill: parent
                    layer.enabled: true
                    renderStrategy: Canvas.Cooperative
                    property color dotColor: cardRoot.ui.cText
                    onDotColorChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (width <= 0 || height <= 0) return;
                        ctx.fillStyle = dotColor;
                        const step = 7;
                        const maxD = Math.sqrt(width * width + height * height);
                        const invMaxD = 1.0 / maxD;
                        const twoPi = Math.PI * 2;
                        for (let y = 4; y < height; y += step) {
                            const row = Math.round(y / step);
                            const xOff = (row % 2 === 1) ? step * 0.5 : 0;
                            for (let x = 0; x < width - 4; x += step) {
                                const px = x + xOff;
                                const dx = width - px;
                                const k = Math.max(0, 1.0 - Math.sqrt(dx * dx + y * y) * invMaxD);
                                if (k > 0.12) {
                                    ctx.globalAlpha = 0.04 * k;
                                    ctx.beginPath();
                                    ctx.arc(px, y, 1.0, 0, twoPi);
                                    ctx.fill();
                                }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                id: cardCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 16
                spacing: 12

                ColumnLayout {
                    visible: cardRoot.title !== ""
                    Layout.fillWidth: true; spacing: 8
                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Rectangle {
                            visible: cardRoot.icon !== ""
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30
                            radius: cardRoot.ui.iconKind === "circle" ? 15 : (cardRoot.ui.iconKind === "square" ? 4 : (cardRoot.ui.iconKind === "manga" ? 7 : 9))
                            color: cardRoot.ui.glass(cardRoot.ui.accent, 0.14)
                            border.width: cardRoot.ui.isManga ? 1 : 0
                            border.color: Qt.alpha(cardRoot.ui.accent, 0.32)
                            Text {
                                anchors.centerIn: parent
                                text: cardRoot.icon
                                textFormat: Text.PlainText
                                color: cardRoot.ui.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: cardRoot.title
                                textFormat: Text.PlainText
                                color: cardRoot.ui.cText
                                font.family: cardRoot.ui.fontUi
                                font.pixelSize: cardRoot.ui.fs(15)
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                visible: cardRoot.subtitle !== ""
                                text: cardRoot.subtitle
                                textFormat: Text.PlainText
                                color: cardRoot.ui.cTextDim
                                font.family: cardRoot.ui.fontUi
                                font.pixelSize: cardRoot.ui.fs(11)
                                wrapMode: Text.WordWrap
                            }
                        }
                        Text {
                            visible: cardRoot.ui.isManga
                            Layout.alignment: Qt.AlignTop
                            text: cardRoot.stamp !== "" ? cardRoot.stamp : "[ FRAME // ACTIVE ]"
                            textFormat: Text.PlainText
                            color: cardRoot.ui.cTextDim
                            opacity: 0.55
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 1.0
                        }
                    }
                    Rectangle {
                        visible: cardRoot.ui.isManga
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Qt.alpha(cardRoot.ui.cText, 0.08)
                    }
                }

                ColumnLayout { id: cardBody; Layout.fillWidth: true; spacing: 10 }
            }
        }
    }

    component SRow: Item {
        id: rowRoot
        property var ui
        property string title: ""
        property string subtitle: ""
        default property alias trailing: rowTrail.data
        Layout.fillWidth: true
        implicitHeight: Math.max(Math.round(42 * ui.densK), rowTexts.implicitHeight + 8, rowTrail.implicitHeight + 8)

        RowLayout {
            anchors.fill: parent; spacing: 12
            ColumnLayout {
                id: rowTexts
                Layout.fillWidth: true; spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: rowRoot.title
                    textFormat: Text.PlainText
                    color: rowRoot.ui.cText
                    font.family: rowRoot.ui.fontUi
                    font.pixelSize: rowRoot.ui.fs(13)
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: rowRoot.subtitle !== ""
                    text: rowRoot.subtitle
                    textFormat: Text.PlainText
                    color: rowRoot.ui.cTextDim
                    font.family: rowRoot.ui.fontUi
                    font.pixelSize: rowRoot.ui.fs(11)
                    wrapMode: Text.WordWrap
                }
            }
            RowLayout { id: rowTrail; spacing: 8 }
        }
    }

    component SToggle: Item {
        id: tg
        property var ui
        property bool checked: false
        signal toggled(bool value)
        readonly property string kind: ui.switchKind
        readonly property bool manga: kind === "manga"
        readonly property bool animOn: !ui.perfMode && ui.durMul > 0
        implicitWidth: kind === "fluent" ? 42 : (kind === "ios" ? 50 : 52)
        implicitHeight: kind === "fluent" ? 22 : 30

        Rectangle {
            visible: tg.manga
            x: 1.5; y: 1.5
            width: parent.width; height: parent.height
            radius: 6
            color: tg.checked ? tg.ui.hardShadowActive : tg.ui.hardShadow
        }

        Rectangle {
            anchors.fill: parent
            radius: tg.manga ? 6 : height / 2
            color: tg.checked ? tg.ui.accent
                 : (tg.manga ? tg.ui.cSurface
                    : (tg.kind === "fluent" ? tg.ui.glass(tg.ui.cText, tgM.containsMouse ? 0.14 : 0.09)
                       : tg.ui.glass(tg.ui.cText, tgM.containsMouse ? 0.22 : 0.16)))
            border.width: tg.manga ? 1 : ((!tg.checked && tg.kind === "fluent") ? 1 : 0)
            border.color: tg.manga ? (tg.checked ? Qt.alpha(tg.ui.accent, 0.65) : Qt.alpha(tg.ui.cText, 0.25)) : tg.ui.glass(tg.ui.cText, 0.42)
            Behavior on color { enabled: tg.animOn; ColorAnimation { duration: tg.ui.dur(180) } }
        }

        Rectangle {
            id: thumb
            readonly property real d: tg.manga ? (tg.height - 8)
                                    : (tg.kind === "m3" ? (tg.checked ? 22 : (tgM.pressed ? 24 : 16))
                                       : (tg.kind === "fluent" ? (tgM.containsMouse ? 14 : 12) : tg.height - 6))
            width: tg.manga ? (tgM.pressed ? d + 3 : d) : ((tg.kind === "ios" || tg.kind === "oneui") && tgM.pressed ? d + 5 : d)
            height: d
            radius: tg.manga ? 4 : d / 2
            anchors.verticalCenter: parent.verticalCenter
            x: 0
            transform: Translate {
                x: tg.checked ? (tg.width - thumb.width - (tg.height - thumb.d) / 2) : ((tg.height - thumb.d) / 2)
                Behavior on x {
                    enabled: tg.animOn
                    NumberAnimation {
                        duration: tg.ui.dur(260)
                        easing.type: tg.manga ? Easing.OutBack : tg.ui.easeEmph
                        easing.overshoot: tg.manga ? 1.08 : tg.ui.overshoot
                    }
                }
            }
            color: tg.manga ? (tg.checked ? tg.ui.onAccent : Qt.alpha(tg.ui.cText, 0.78))
                 : (tg.checked ? (tg.kind === "ios" ? "#ffffff" : tg.ui.onAccent)
                    : ((tg.kind === "ios" || tg.kind === "oneui") ? (tg.ui.isDark ? "#e6e8ec" : "#ffffff") : tg.ui.glass(tg.ui.cText, 0.72)))
            opacity: tg.checked ? 1.0 : 0.92
            Behavior on width { enabled: tg.animOn; NumberAnimation { duration: tg.ui.dur(160) } }
            Behavior on height { enabled: tg.animOn; NumberAnimation { duration: tg.ui.dur(160) } }
            Behavior on color { enabled: tg.animOn; ColorAnimation { duration: tg.ui.dur(160) } }

            Rectangle {
                visible: tg.manga
                width: 1.5; height: Math.round(parent.height * 0.48)
                anchors.centerIn: parent
                color: tg.checked ? tg.ui.accent : tg.ui.cSurface
                opacity: 0.75
            }
        }

        MouseArea {
            id: tgM
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tg.toggled(!tg.checked)
        }
    }

    component SSlider: Item {
        id: sl
        property var ui
        property real from: 0
        property real to: 1
        property real value: 0
        property real stepSize: 0
        signal moved(real value)
        readonly property bool m3: ui.switchKind === "m3"
        readonly property bool manga: ui.switchKind === "manga"
        readonly property bool animOn: !ui.perfMode && ui.durMul > 0
        readonly property real pos: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
        Layout.fillWidth: true
        implicitHeight: 30
        implicitWidth: 160

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: sl.manga ? 8 : (sl.m3 ? 14 : 4)
            radius: sl.manga ? 5 : height / 2
            color: sl.manga ? sl.ui.cSurface : sl.ui.glass(sl.ui.cText, 0.14)
            border.width: sl.manga ? 1 : 0
            border.color: Qt.alpha(sl.ui.cText, 0.25)
        }

        Rectangle {
            id: slFill
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(height, sl.pos * sl.width)
            height: sl.manga ? 8 : (sl.m3 ? 14 : 4)
            radius: sl.manga ? 5 : height / 2
            color: sl.ui.accent
            border.width: sl.manga ? 1 : 0
            border.color: Qt.alpha(sl.ui.accent, 0.65)
            clip: sl.manga

            // Cached full-width stripe Canvas (0 repaints during drag — clipped on GPU!)
            Loader {
                x: 0; y: 0
                width: sl.width
                height: slFill.height
                active: sl.manga && !sl.ui.perfMode
                sourceComponent: Canvas {
                    anchors.fill: parent
                    layer.enabled: true
                    renderStrategy: Canvas.Cooperative
                    property color stripeColor: sl.ui.onAccent
                    onStripeColorChanged: requestPaint()
                    onWidthChanged: if (width > 0) requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (width <= 0 || height <= 0) return;
                        ctx.strokeStyle = stripeColor;
                        ctx.globalAlpha = 0.22;
                        ctx.lineWidth = 1.2;
                        ctx.beginPath();
                        for (let x = -height; x < width + height; x += 6) {
                            ctx.moveTo(x, height);
                            ctx.lineTo(x + height, 0);
                        }
                        ctx.stroke();
                    }
                }
            }
        }

        Rectangle {
            visible: sl.manga
            x: 0
            width: 10; height: 22; radius: 5
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1.5
            transform: Translate { x: Math.round(Math.max(0, Math.min(sl.width - 10, sl.pos * sl.width - 5)) + 1.5) }
            color: sl.ui.hardShadow
        }

        Rectangle {
            id: slThumb
            readonly property real d: sl.manga ? 10 : (sl.m3 ? 4 : (slM.pressed ? 22 : 18))
            x: 0
            width: d
            height: sl.manga ? 22 : (sl.m3 ? 28 : d)
            radius: sl.manga ? 5 : (sl.m3 ? 2 : d / 2)
            anchors.verticalCenter: parent.verticalCenter
            transform: Translate { x: Math.round(Math.max(0, Math.min(sl.width - slThumb.width, sl.pos * sl.width - slThumb.width / 2))) }
            color: sl.manga ? sl.ui.cSurface : (sl.m3 ? sl.ui.accent : "#ffffff")
            border.width: sl.manga ? 1 : (sl.m3 ? 0 : 4)
            border.color: sl.manga ? Qt.alpha(sl.ui.cText, 0.35) : sl.ui.accent
            Behavior on width { enabled: sl.animOn; NumberAnimation { duration: sl.ui.dur(120) } }
        }

        MouseArea {
            id: slM
            anchors.fill: parent
            hoverEnabled: false
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function upd(mx) {
                const p = Math.max(0, Math.min(1, mx / width));
                let v = sl.from + p * (sl.to - sl.from);
                if (sl.stepSize > 0) v = sl.from + Math.round((v - sl.from) / sl.stepSize) * sl.stepSize;
                sl.moved(Math.max(sl.from, Math.min(sl.to, v)));
            }
            onPressed: (m) => upd(m.x)
            onPositionChanged: (m) => { if (pressed) upd(m.x); }
            onWheel: (w) => {
                const st = sl.stepSize > 0 ? sl.stepSize : (sl.to - sl.from) / 50;
                sl.moved(Math.max(sl.from, Math.min(sl.to, sl.value + (w.angleDelta.y > 0 ? st : -st))));
            }
        }
    }

    component SChip: Item {
        id: ch
        property var ui
        property string text: ""
        property string icon: ""
        property bool selected: false
        property color dotColor: "transparent"
        signal clicked()
        readonly property bool manga: ui.selKind === "manga"
        readonly property bool animOn: !ui.perfMode && ui.durMul > 0
        implicitHeight: Math.round(34 * ui.densK)
        implicitWidth: chRow.implicitWidth + 26
        scale: (!manga && chM.pressed && ui.hoverFx) ? 0.94 : 1.0
        Behavior on scale { enabled: ch.animOn; NumberAnimation { duration: ch.ui.dur(200); easing.type: ch.ui.easeEmph; easing.overshoot: ch.ui.overshoot } }

        Rectangle {
            visible: ch.manga && ch.selected
            x: 1.5; y: 1.5
            width: parent.width; height: parent.height
            radius: 6
            color: ch.ui.hardShadowActive
        }

        Rectangle {
            anchors.fill: parent
            radius: ch.manga ? 6 : ch.ui.r(17)
            color: ch.selected ? ch.ui.accent : (chM.containsMouse ? ch.ui.glass(ch.ui.cText, 0.08) : (ch.manga ? ch.ui.cSurface : ch.ui.glass(ch.ui.cBg, 0.6)))
            border.width: ch.manga ? 1 : ((!ch.selected && ch.ui.selKind === "outline") ? 1 : 0)
            border.color: ch.manga ? (ch.selected ? Qt.alpha(ch.ui.accent, 0.6) : Qt.alpha(ch.ui.cText, 0.18)) : ch.ui.glass(ch.ui.cText, 0.25)
            Behavior on color { enabled: ch.animOn; ColorAnimation { duration: ch.ui.dur(150) } }

            Row {
                id: chRow; anchors.centerIn: parent; spacing: 6
                Rectangle { visible: ch.dotColor.a > 0; width: 10; height: 10; radius: 5; color: ch.dotColor; anchors.verticalCenter: parent.verticalCenter }
                Text { visible: ch.icon !== ""; text: ch.icon; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; color: ch.selected ? ch.ui.onAccent : ch.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                Text { visible: ch.text !== ""; text: ch.text; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; color: ch.selected ? ch.ui.onAccent : ch.ui.cText; font.family: ch.ui.fontUi; font.pixelSize: ch.ui.fs(12); font.bold: ch.selected }
            }
        }

        MouseArea { id: chM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.clicked() }
    }

    component SButton: Item {
        id: bt
        property var ui
        property string text: ""
        property string icon: ""
        property bool primary: true
        property color tint: "transparent"
        signal clicked()
        readonly property color base: tint.a > 0 ? tint : ui.accent
        readonly property bool manga: ui.isManga
        readonly property bool animOn: !ui.perfMode && ui.durMul > 0
        implicitHeight: Math.round(40 * ui.densK)
        implicitWidth: btRow.implicitWidth + 34
        opacity: enabled ? 1.0 : 0.45
        scale: (!manga && btM.pressed) ? 0.95 : ((!manga && btM.containsMouse && ui.hoverFx) ? 1.03 : 1.0)
        Behavior on scale { enabled: bt.animOn; NumberAnimation { duration: bt.ui.dur(200); easing.type: bt.ui.easeEmph; easing.overshoot: bt.ui.overshoot } }

        Rectangle {
            visible: bt.manga
            x: 2; y: 2
            width: parent.width; height: parent.height
            radius: bt.ui.r(18)
            color: bt.primary ? Qt.alpha(bt.base, 0.18) : bt.ui.hardShadow
        }

        Rectangle {
            width: parent.width; height: parent.height
            radius: bt.ui.r(18)
            color: bt.primary ? bt.base : (bt.manga ? bt.ui.cSurface : bt.ui.glass(bt.base, btM.containsMouse ? 0.26 : 0.16))
            border.width: bt.manga ? 1 : 0
            border.color: bt.primary ? Qt.alpha(bt.base, 0.65) : Qt.alpha(bt.ui.cText, 0.18)
            Behavior on color { enabled: bt.animOn; ColorAnimation { duration: bt.ui.dur(150) } }

            transform: Translate {
                x: bt.manga ? (btM.pressed ? 1.5 : ((btM.containsMouse && bt.ui.hoverFx) ? -1.5 : 0)) : 0
                y: bt.manga ? (btM.pressed ? 1.5 : ((btM.containsMouse && bt.ui.hoverFx) ? -1.5 : 0)) : 0
                Behavior on x { enabled: bt.animOn; NumberAnimation { duration: bt.ui.dur(140); easing.type: Easing.OutCubic } }
                Behavior on y { enabled: bt.animOn; NumberAnimation { duration: bt.ui.dur(140); easing.type: Easing.OutCubic } }
            }

            Row {
                id: btRow; anchors.centerIn: parent; spacing: 8
                Text { visible: bt.icon !== ""; text: bt.icon; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; color: bt.primary ? bt.ui.onColor(bt.base) : bt.base; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                Text { visible: bt.text !== ""; text: bt.text; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; color: bt.primary ? bt.ui.onColor(bt.base) : bt.base; font.family: bt.ui.fontUi; font.pixelSize: bt.ui.fs(13); font.bold: true }
            }
        }

        MouseArea { id: btM; anchors.fill: parent; hoverEnabled: true; enabled: bt.enabled; cursorShape: Qt.PointingHandCursor; onClicked: bt.clicked() }
    }

    component SStepper: Rectangle {
        id: stp
        property var ui
        property int value: 0
        property int from: 0
        property int to: 23
        property int step: 1
        property bool wrap: true
        property string suffix: ""
        signal edited(int value)
        function bump(dir) {
            let v = value + dir * step;
            if (v > to) v = wrap ? from : to;
            if (v < from) v = wrap ? to - ((to - from) % step) : from;
            stp.edited(v);
        }
        implicitHeight: 36; implicitWidth: 124
        radius: ui.r(18)
        color: ui.isManga ? ui.cSurface : ui.glass(ui.cBg, 0.6)
        border.width: ui.isManga ? 1 : 0
        border.color: ui.inkBorder

        RowLayout {
            anchors.fill: parent; anchors.margins: 3; spacing: 0
            Rectangle {
                Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: stp.ui.r(15)
                color: mnM.containsMouse ? stp.ui.glass(stp.ui.accent, 0.2) : "transparent"
                Text { anchors.centerIn: parent; text: "−"; textFormat: Text.PlainText; color: stp.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true }
                MouseArea { id: mnM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: stp.bump(-1) }
            }
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                text: stp.ui.pad2(stp.value) + stp.suffix
                textFormat: Text.PlainText
                color: stp.ui.cText
                font.family: stp.ui.fontUi; font.pixelSize: stp.ui.fs(14); font.bold: true
                MouseArea { anchors.fill: parent; hoverEnabled: false; onWheel: (w) => stp.bump(w.angleDelta.y > 0 ? 1 : -1) }
            }
            Rectangle {
                Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: stp.ui.r(15)
                color: plM.containsMouse ? stp.ui.glass(stp.ui.accent, 0.2) : "transparent"
                Text { anchors.centerIn: parent; text: "+"; textFormat: Text.PlainText; color: stp.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true }
                MouseArea { id: plM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: stp.bump(1) }
            }
        }
    }

    component SField: Rectangle {
        id: fld
        property var ui
        property alias text: fldIn.text
        property string placeholder: ""
        signal accepted(string value)
        Layout.fillWidth: true
        implicitHeight: 38
        radius: ui.r(14)
        color: ui.isManga ? ui.cSurface : ui.glass(ui.cBg, 0.7)
        border.width: fldIn.activeFocus ? 1.5 : 1
        border.color: fldIn.activeFocus ? ui.accent : (ui.isManga ? ui.inkBorder : ui.glass(ui.cText, 0.12))

        TextInput {
            id: fldIn
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter; clip: true
            color: fld.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12
            selectByMouse: true
            onAccepted: fld.accepted(text)
            onEditingFinished: fld.accepted(text)
        }

        Text {
            visible: fldIn.text === "" && !fldIn.activeFocus
            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 12
            text: fld.placeholder
            textFormat: Text.PlainText
            color: fld.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: wd
    property var ui
    readonly property bool animOn: !wd.ui.perfMode && wd.ui.durMul > 0

    readonly property var bgModes: [
        { "id": "solid", "label": "Solid", "op": 1.0  },
        { "id": "blur",  "label": "Blur",  "op": 0.55 },
        { "id": "none",  "label": "Off",   "op": 0.0  }
    ]
    readonly property var themeModes: [
        { "id": "auto",  "label": "Auto"  },
        { "id": "light", "label": "Light" },
        { "id": "dark",  "label": "Dark"  }
    ]

    function commitOpacity(): void {
        const v = wd.ui.wOpacity;
        wd.ui.activeWidgets = wd.ui.activeWidgets.map(w => Object.assign({}, w, { opacity: v }));
        wd.ui.saveWidgetSettings({ widgets: wd.ui.activeWidgets });
    }

    function commitScale(): void {
        const r = wd.ui.wScale;
        wd.ui.activeWidgets = wd.ui.activeWidgets.map(w => Object.assign({}, w, { scale: r }));
        wd.ui.saveWidgetSettings({ widgets: wd.ui.activeWidgets });
    }

    Layout.fillWidth: true
    implicitHeight: wdCol.implicitHeight + 20
    radius: wd.ui.r(22)
    color: wd.ui.glass(wd.ui.cSurface, 0.62)
    border.width: 1
    border.color: wd.ui.glass(wd.ui.cText, 0.06)

    ColumnLayout {
        id: wdCol
        anchors.fill: parent
        anchors.margins: 10
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Bg"
                textFormat: Text.PlainText
                color: wd.ui.cTextDim
                font.family: wd.ui.fontUi
                font.pixelSize: wd.ui.fs(11)
                font.bold: true
            }

            Repeater {
                model: wd.bgModes
                delegate: Rectangle {
                    id: bgBtn
                    required property var modelData
                    readonly property bool act: (modelData.id === "none" && wd.ui.wOpacity <= 0.01)
                                             || (modelData.id === "solid" && wd.ui.wOpacity >= 0.99)
                                             || (modelData.id === "blur" && wd.ui.wOpacity > 0.01 && wd.ui.wOpacity < 0.99)
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: wdBgTxt.implicitWidth + 16
                    radius: wd.ui.r(14)
                    color: act ? wd.ui.accent : wd.ui.glass(wd.ui.cBg, 0.55)

                    Text {
                        id: wdBgTxt
                        anchors.centerIn: parent
                        text: bgBtn.modelData.label
                        textFormat: Text.PlainText
                        color: bgBtn.act ? wd.ui.onAccent : wd.ui.cText
                        font.family: wd.ui.fontUi
                        font.pixelSize: wd.ui.fs(11)
                        font.bold: bgBtn.act
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            wd.ui.wBgMode = bgBtn.modelData.id;
                            wd.ui.wOpacity = bgBtn.modelData.op;
                            wd.commitOpacity();
                        }
                    }
                }
            }

            // Opacity slider (zero process spawns while dragging — commits on release!)
            Item {
                id: opSl
                Layout.fillWidth: true
                implicitHeight: 28
                readonly property bool m3: wd.ui.switchKind === "m3"
                readonly property real pos: Math.max(0, Math.min(1, wd.ui.wOpacity))

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: opSl.m3 ? 12 : 4
                    radius: height / 2
                    color: wd.ui.glass(wd.ui.cText, 0.14)
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(height, opSl.pos * opSl.width)
                    height: opSl.m3 ? 12 : 4
                    radius: height / 2
                    color: wd.ui.accent
                }
                Rectangle {
                    id: opThumb
                    readonly property real d: opSl.m3 ? 4 : (opM.pressed ? 20 : 16)
                    x: 0
                    width: d
                    height: opSl.m3 ? 24 : d
                    radius: opSl.m3 ? 2 : d / 2
                    anchors.verticalCenter: parent.verticalCenter
                    transform: Translate { x: Math.round(Math.max(0, Math.min(opSl.width - opThumb.width, opSl.pos * opSl.width - opThumb.width / 2))) }
                    color: opSl.m3 ? wd.ui.accent : "#ffffff"
                    border.width: opSl.m3 ? 0 : 3
                    border.color: wd.ui.accent
                }
                MouseArea {
                    id: opM
                    anchors.fill: parent
                    hoverEnabled: false
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    function updLocal(mx: real): void {
                        const v = Math.round(Math.max(0, Math.min(1, mx / width)) * 50) / 50;
                        wd.ui.wOpacity = v;
                        wd.ui.wBgMode = v <= 0.01 ? "none" : (v >= 0.99 ? "solid" : "blur");
                    }
                    onPressed: (m) => updLocal(m.x)
                    onPositionChanged: (m) => { if (pressed) updLocal(m.x); }
                    onReleased: wd.commitOpacity()
                }
            }

            Text {
                text: wd.ui.wOpacity <= 0.01 ? "0%" : Math.round(wd.ui.wOpacity * 100) + "%"
                textFormat: Text.PlainText
                color: wd.ui.cTextDim
                font.family: wd.ui.fontUi
                font.pixelSize: wd.ui.fs(11)
                font.bold: true
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignRight
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; color: wd.ui.glass(wd.ui.cText, 0.1) }

            Text {
                text: "Size"
                textFormat: Text.PlainText
                color: wd.ui.cTextDim
                font.family: wd.ui.fontUi
                font.pixelSize: wd.ui.fs(11)
                font.bold: true
            }

            // Scale slider (zero process spawns while dragging — commits on release!)
            Item {
                id: scSl
                Layout.fillWidth: true
                implicitHeight: 28
                readonly property bool m3: wd.ui.switchKind === "m3"
                readonly property real pos: Math.max(0, Math.min(1, (wd.ui.wScale - 0.5) / 1.5))

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: scSl.m3 ? 12 : 4
                    radius: height / 2
                    color: wd.ui.glass(wd.ui.cText, 0.14)
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(height, scSl.pos * scSl.width)
                    height: scSl.m3 ? 12 : 4
                    radius: height / 2
                    color: wd.ui.accent
                }
                Rectangle {
                    id: scThumb
                    readonly property real d: scSl.m3 ? 4 : (scM.pressed ? 20 : 16)
                    x: 0
                    width: d
                    height: scSl.m3 ? 24 : d
                    radius: scSl.m3 ? 2 : d / 2
                    anchors.verticalCenter: parent.verticalCenter
                    transform: Translate { x: Math.round(Math.max(0, Math.min(scSl.width - scThumb.width, scSl.pos * scSl.width - scThumb.width / 2))) }
                    color: scSl.m3 ? wd.ui.accent : "#ffffff"
                    border.width: scSl.m3 ? 0 : 3
                    border.color: wd.ui.accent
                }
                MouseArea {
                    id: scM
                    anchors.fill: parent
                    hoverEnabled: false
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    function updLocal(mx: real): void {
                        const v = 0.5 + Math.max(0, Math.min(1, mx / width)) * 1.5;
                        wd.ui.wScale = Math.round(v * 20) / 20;
                    }
                    onPressed: (m) => updLocal(m.x)
                    onPositionChanged: (m) => { if (pressed) updLocal(m.x); }
                    onReleased: wd.commitScale()
                }
            }

            Text {
                text: Math.round(wd.ui.wScale * 100) + "%"
                textFormat: Text.PlainText
                color: wd.ui.cTextDim
                font.family: wd.ui.fontUi
                font.pixelSize: wd.ui.fs(11)
                font.bold: true
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Theme"
                textFormat: Text.PlainText
                color: wd.ui.cTextDim
                font.family: wd.ui.fontUi
                font.pixelSize: wd.ui.fs(11)
                font.bold: true
            }

            Repeater {
                model: wd.themeModes
                delegate: Rectangle {
                    id: thBtn
                    required property var modelData
                    readonly property bool isSel: wd.ui.wStyle === modelData.id
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 60
                    radius: wd.ui.r(15)
                    color: isSel ? wd.ui.accent : wd.ui.glass(wd.ui.cBg, 0.55)

                    Text {
                        anchors.centerIn: parent
                        text: thBtn.modelData.label
                        textFormat: Text.PlainText
                        color: thBtn.isSel ? wd.ui.onAccent : wd.ui.cText
                        font.family: wd.ui.fontUi
                        font.pixelSize: wd.ui.fs(11)
                        font.bold: thBtn.isSel
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            wd.ui.wStyle = thBtn.modelData.id;
                            wd.ui.activeWidgets = wd.ui.activeWidgets.map(w => Object.assign({}, w, { styleMode: thBtn.modelData.id }));
                            wd.ui.saveWidgetSettings({ widgets: wd.ui.activeWidgets });
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredHeight: 34
                Layout.preferredWidth: mvLbl.implicitWidth + 28
                radius: wd.ui.r(17)
                color: mvM.containsMouse ? Qt.lighter(wd.ui.accent, 1.08) : wd.ui.accent
                scale: mvM.pressed ? 0.97 : 1.0
                Behavior on scale { enabled: wd.animOn; NumberAnimation { duration: wd.ui.dur(120) } }

                Text {
                    id: mvLbl
                    anchors.centerIn: parent
                    text: "Move on Desktop"
                    textFormat: Text.PlainText
                    color: wd.ui.onAccent
                    font.family: wd.ui.fontUi
                    font.pixelSize: wd.ui.fs(12)
                    font.bold: true
                }

                MouseArea {
                    id: mvM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        wd.ui.wEditMode = true;
                        wd.ui.saveWidgetSettings({ editMode: true });
                        wd.ui.open = false;
                    }
                }
            }
        }
    }
}

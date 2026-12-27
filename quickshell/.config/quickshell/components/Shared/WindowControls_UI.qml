// =========================================================================
// [UI] DEVX WINDOW CONTROLS — Left-Aligned Red / Yellow / Green Controls
// Manga-edit stylized traffic-light controls (Close / Minimize / Maximize)
// Selective hiding:
//   1) Per-window toggle: showWindowControls: false
//   2) Global exclusion list in ~/.config/quickshell/devx-ui.json:
//      "hiddenWindowControlsClasses": ["TARGET_WINDOW_CLASS", "title:Some Title"]
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Item {
    id: wcRoot

    property bool showWindowControls: true
    property string windowClass: ""
    property string windowTitle: ""
    property bool showStyleTrigger: true
    property string styleModuleId: windowClass
    property string styleModuleTitle: windowTitle
    property bool isMaximized: false
    property int buttonSize: 15
    property int buttonSpacing: 7

    property var st: styleModuleId !== "" ? Theme.resolveStyle(styleModuleId) : null
    onStyleModuleIdChanged: st = styleModuleId !== "" ? Theme.resolveStyle(styleModuleId) : null
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (wcRoot.styleModuleId !== "" && (id === "" || id === wcRoot.styleModuleId)) {
                wcRoot.st = Theme.resolveStyle(wcRoot.styleModuleId);
            }
        }
    }

    readonly property bool controlsVisible: showWindowControls && !Theme.isWindowControlsHidden(windowClass, windowTitle)
    readonly property string preferredSide: Theme.stylePropFor(styleModuleId, "windowControls.side", "left")
    readonly property bool styleTriggerVisible: showStyleTrigger && styleModuleId !== "" && styleModuleId !== "devx-settings"
    readonly property bool anyVisible: controlsVisible || styleTriggerVisible
    readonly property bool groupHovered: groupHover.hovered
    readonly property bool effIsManga: st ? st.isManga : Theme.uiIsManga
    readonly property bool effIsDark: st ? st.isDark : Theme.uiIsDark
    readonly property int dotRadius: effIsManga ? Math.max(3, Math.round(buttonSize * 0.28)) : Math.round(buttonSize * 0.5)
    readonly property int glyphPx: Math.max(9, Math.round(buttonSize * 0.66))
    readonly property bool animOk: !Theme.uiPerfMode && !Theme.uiReduceMotion && (st ? st.allowAnims : Theme.uiAllowAnims)
    readonly property color cHoverBorder: effIsDark ? "#FFFFFF" : "#111216"

    readonly property var buttonDefs: [
        { "kind": "close", "color": "#FF3B5C" },
        { "kind": "min",   "color": "#F5B700" },
        { "kind": "max",   "color": "#22C55E" }
    ]

    signal closeRequested()
    signal minimizeRequested()
    signal maximizeToggled()

    visible: anyVisible
    implicitWidth: anyVisible && btnLoader.item ? btnLoader.item.implicitWidth : 0
    implicitHeight: anyVisible ? Math.max(buttonSize + 8, styleTriggerVisible ? 26 : 0) : 0

    HoverHandler {
        id: groupHover
        enabled: wcRoot.controlsVisible
    }

    // Lazy buttons row (0 items created when anyVisible === false)
    Loader {
        id: btnLoader
        anchors.verticalCenter: parent.verticalCenter
        active: wcRoot.anyVisible
        sourceComponent: Row {
            spacing: 0

            Row {
                visible: wcRoot.controlsVisible
                anchors.verticalCenter: parent.verticalCenter
                spacing: wcRoot.buttonSpacing

                Repeater {
                    model: wcRoot.controlsVisible ? wcRoot.buttonDefs : []
                    delegate: Rectangle {
                        id: dotBtn
                        required property var modelData

                        readonly property color dotColor: modelData.color
                        readonly property color cPressed: Qt.darker(dotColor, 1.18)
                        readonly property color cBorderIdle: Qt.darker(dotColor, 1.32)
                        readonly property color cIdleFill: Qt.alpha(dotColor, Theme.uiIsDark ? 0.86 : 0.92)
                        readonly property string glyph: modelData.kind === "close" ? "×"
                                                      : (modelData.kind === "min" ? "−" : (wcRoot.isMaximized ? "↙" : "+"))
                        readonly property string tooltipText: modelData.kind === "close" ? "Закрыть"
                                                            : (modelData.kind === "min" ? "Свернуть"
                                                               : (wcRoot.isMaximized ? "Уменьшить" : "Развернуть"))

                        width: wcRoot.buttonSize
                        height: wcRoot.buttonSize
                        radius: wcRoot.dotRadius
                        color: dotMouse.pressed ? cPressed
                             : (dotMouse.containsMouse || wcRoot.groupHovered ? dotColor : cIdleFill)
                        border.width: 1
                        border.color: dotMouse.containsMouse ? wcRoot.cHoverBorder : cBorderIdle
                        scale: dotMouse.pressed ? 0.88 : (dotMouse.containsMouse ? 1.14 : 1.0)

                        Behavior on scale {
                            enabled: wcRoot.animOk
                            NumberAnimation { duration: Theme.uiDur(120); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                        }
                        Behavior on color {
                            enabled: wcRoot.animOk
                            ColorAnimation { duration: Theme.uiDur(100) }
                        }

                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: dotBtn.glyph
                            textFormat: Text.PlainText
                            visible: wcRoot.groupHovered || dotMouse.containsMouse
                            color: "#0D0E12"
                            font.family: Theme.uiFontMono
                            font.pixelSize: wcRoot.glyphPx
                            font.bold: true
                            opacity: dotMouse.containsMouse ? 1.0 : 0.82
                        }

                        MouseArea {
                            id: dotMouse
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (dotBtn.modelData.kind === "close") wcRoot.closeRequested();
                                else if (dotBtn.modelData.kind === "min") wcRoot.minimizeRequested();
                                else wcRoot.maximizeToggled();
                            }
                        }
                    }
                }
            }

            // Аккуратный разделитель между светофором и кнопкой персонального стиля
            Item {
                visible: wcRoot.controlsVisible && wcRoot.styleTriggerVisible
                width: 15
                height: 26
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: 14
                    radius: 0.5
                    color: Theme.uiBorder
                }
            }

            // Ленивый StyleTriggerBtn_UI (0 узлов, когда showStyleTrigger выключен или moduleId пуст)
            Loader {
                active: wcRoot.styleTriggerVisible
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: StyleTriggerBtn_UI {
                    moduleId: wcRoot.styleModuleId
                    moduleTitle: wcRoot.styleModuleTitle
                    btnSize: 26
                }
            }
        }
    }
}

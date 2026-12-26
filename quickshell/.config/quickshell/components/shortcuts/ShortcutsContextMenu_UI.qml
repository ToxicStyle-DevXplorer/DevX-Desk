pragma ComponentBehavior: Bound

// =========================================================================
// [UI] SHORTCUTS CONTEXT MENU — Manga-Edit RMB Menu for Dock Items
// Actions: Открыть новое окно / Свернуть или развернуть / Закрыть / Открепить
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../theme"

Item {
    id: ctxRoot
    visible: dock.ctxMenuOpen && dock.ctxApp !== null

    required property var dock
    required property real anchorX
    required property real parentWidth

    readonly property var app: dock.ctxApp
    readonly property bool hasRunning: app ? !!app.running : false
    readonly property bool hasMinimized: app ? !!app.minimized : false
    readonly property bool isPinned: app ? !!app.pinned : false

    // Cached visual tokens (per-component override)
    readonly property var sty: dock.sty
    readonly property int cardRadius: Math.max(4, sty.rad(10))
    readonly property int btnRadius: Math.max(3, sty.rad(6))
    readonly property color shadowColor: sty.isDark ? Qt.rgba(0, 0, 0, 0.72) : Qt.alpha(sty.text, 0.18)
    readonly property color cardBgColor: sty.isDark ? Qt.alpha(sty.bg, 0.97) : Qt.alpha(sty.bg, 0.98)
    readonly property color dividerColor10: sty.isDark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color dividerColor08: sty.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
    readonly property real hoverAlpha: sty.isDark ? 0.22 : 0.16

    readonly property var menuActions: [
        {
            actionId: "new",
            shown: true,
            dividerBefore: false,
            iconText: "\uf067",
            label: "Открыть новое окно",
            danger: false,
            warnTint: false
        },
        {
            actionId: "toggle_min",
            shown: hasRunning || hasMinimized,
            dividerBefore: false,
            iconText: hasMinimized ? "\uf2d0" : "\uf2d1",
            label: hasMinimized ? "Развернуть окно" : "Свернуть окно",
            danger: false,
            warnTint: hasMinimized
        },
        {
            actionId: "close",
            shown: hasRunning || hasMinimized,
            dividerBefore: false,
            iconText: "\uf00d",
            label: "Закрыть",
            danger: true,
            warnTint: false
        },
        {
            actionId: "toggle_pin",
            shown: true,
            dividerBefore: true,
            iconText: "\uf08d",
            label: isPinned ? "Открепить" : "Закрепить на панели",
            danger: false,
            warnTint: false
        },
        {
            actionId: "dock_style",
            shown: true,
            dividerBefore: true,
            iconText: "\uf1fc",
            label: "Стиль панели",
            danger: false,
            warnTint: false
        }
    ]

    function triggerAction(actionId: string): void {
        if (actionId === "dock_style") {
            dock.closeContextMenu();
            Theme.openComponentStyle("shortcuts", "Shortcuts Dock");
            return;
        }
        if (!app) return;
        if (actionId === "new") {
            dock.launchNewInstance(app);
        } else if (actionId === "toggle_min") {
            if (hasMinimized) dock.restoreMinimizedApp(app);
            else dock.minimizeApp(app);
        } else if (actionId === "close") {
            dock.closeApp(app);
        } else if (actionId === "toggle_pin") {
            if (isPinned) dock.unpinApp(app.id);
            else dock.pinApp(app);
        }
        dock.closeContextMenu();
    }

    width: 224
    height: menuCol.implicitHeight + 16
    x: Math.max(12, Math.min(parentWidth - width - 12, Math.round(anchorX - width * 0.5)))

    // Sharp offset manga drop shadow
    Rectangle {
        x: 3
        y: 3
        width: parent.width
        height: parent.height
        radius: ctxRoot.cardRadius
        color: ctxRoot.shadowColor
    }

    Rectangle {
        id: menuCard
        anchors.fill: parent
        radius: ctxRoot.cardRadius
        color: ctxRoot.cardBgColor
        border.width: 1.5
        border.color: ctxRoot.sty.accent
        clip: true

        // Top kinetic manga slash line
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#FF2A6D" }
                GradientStop { position: 0.5; color: ctxRoot.sty.accent }
                GradientStop { position: 1.0; color: "#05D9E8" }
            }
        }

        // Corner fracture accents
        Rectangle { x: 4; y: 5; width: 9; height: 1.5; color: Theme.uiAccent; opacity: 0.75 }
        Rectangle { x: 4; y: 5; width: 1.5; height: 9; color: Theme.uiAccent; opacity: 0.75 }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 9; height: 1.5; color: "#05D9E8"; opacity: 0.7 }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 1.5; height: 9; color: "#05D9E8"; opacity: 0.7 }

        ColumnLayout {
            id: menuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 4

            // Header with app title & status stamp
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.bottomMargin: 2
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: (ctxRoot.app && ctxRoot.app.name) ? ctxRoot.app.name : "Приложение"
                    textFormat: Text.PlainText
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    text: ctxRoot.hasMinimized ? "MIN" : (ctxRoot.hasRunning ? "RUN" : "PIN")
                    textFormat: Text.PlainText
                    color: ctxRoot.hasMinimized ? Theme.uiWarning : Theme.uiAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 9
                    font.bold: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: ctxRoot.dividerColor10
            }

            Repeater {
                model: ctxRoot.menuActions
                delegate: ColumnLayout {
                    id: actWrap
                    required property var modelData
                    visible: !!modelData.shown
                    Layout.fillWidth: true
                    spacing: 4

                    Rectangle {
                        visible: !!actWrap.modelData.dividerBefore
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: ctxRoot.dividerColor08
                    }

                    Rectangle {
                        id: mBtn
                        readonly property color tintColor: actWrap.modelData.danger
                            ? Theme.uiDanger
                            : (actWrap.modelData.warnTint ? Theme.uiWarning : Theme.uiAccent)

                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: ctxRoot.btnRadius
                        color: mArea.containsMouse ? Qt.alpha(tintColor, ctxRoot.hoverAlpha) : "transparent"
                        border.width: mArea.containsMouse ? 1 : 0
                        border.color: Qt.alpha(tintColor, 0.65)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: actWrap.modelData.iconText
                                textFormat: Text.PlainText
                                color: actWrap.modelData.danger ? Theme.uiDanger : (mArea.containsMouse ? mBtn.tintColor : Theme.uiTextDim)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                text: actWrap.modelData.label
                                textFormat: Text.PlainText
                                color: actWrap.modelData.danger ? Theme.uiDanger : Theme.uiText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 12
                                font.weight: mArea.containsMouse ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: mArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ctxRoot.triggerAction(actWrap.modelData.actionId)
                        }
                    }
                }
            }
        }
    }
}

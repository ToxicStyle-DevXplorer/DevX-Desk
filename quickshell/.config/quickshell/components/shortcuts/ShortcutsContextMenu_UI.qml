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

    width: 224
    height: menuCol.implicitHeight + 16
    x: Math.max(12, Math.min(parentWidth - width - 12, Math.round(anchorX - width * 0.5)))

    // Sharp offset manga drop shadow
    Rectangle {
        x: 3
        y: 3
        width: parent.width
        height: parent.height
        radius: Math.max(4, Theme.uiRad(10))
        color: Theme.uiIsDark ? Qt.rgba(0, 0, 0, 0.72) : Qt.alpha(Theme.uiText, 0.18)
    }

    Rectangle {
        id: menuCard
        anchors.fill: parent
        radius: Math.max(4, Theme.uiRad(10))
        color: Theme.uiIsDark ? Qt.alpha("#0B0C10", 0.97) : Qt.alpha(Theme.uiBg, 0.98)
        border.width: 1.5
        border.color: Theme.uiAccent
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
                GradientStop { position: 0.5; color: Theme.uiAccent }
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
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    text: ctxRoot.hasMinimized ? "MIN" : (ctxRoot.hasRunning ? "RUN" : "PIN")
                    color: ctxRoot.hasMinimized ? Theme.uiWarning : Theme.uiAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 9
                    font.bold: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.uiIsDark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
            }

            // Action 1: Открыть новое окно
            MenuActionBtn {
                iconText: "\uf067"
                label: "Открыть новое окно"
                onTriggered: {
                    dock.launchNewInstance(ctxRoot.app);
                    dock.closeContextMenu();
                }
            }

            // Action 2: Свернуть / Развернуть (connected to special:minimized)
            MenuActionBtn {
                visible: ctxRoot.hasRunning || ctxRoot.hasMinimized
                iconText: ctxRoot.hasMinimized ? "\uf2d0" : "\uf2d1"
                label: ctxRoot.hasMinimized ? "Развернуть окно" : "Свернуть окно"
                accentTint: ctxRoot.hasMinimized ? Theme.uiWarning : Theme.uiAccent
                onTriggered: {
                    if (ctxRoot.hasMinimized) dock.restoreMinimizedApp(ctxRoot.app);
                    else dock.minimizeApp(ctxRoot.app);
                    dock.closeContextMenu();
                }
            }

            // Action 3: Закрыть
            MenuActionBtn {
                visible: ctxRoot.hasRunning || ctxRoot.hasMinimized
                iconText: "\uf00d"
                label: "Закрыть"
                danger: true
                onTriggered: {
                    dock.closeApp(ctxRoot.app);
                    dock.closeContextMenu();
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.uiIsDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
            }

            // Action 4: Открепить / Закрепить
            MenuActionBtn {
                iconText: ctxRoot.isPinned ? "\uf08d" : "\uf08d"
                label: ctxRoot.isPinned ? "Открепить" : "Закрепить на панели"
                onTriggered: {
                    if (ctxRoot.isPinned) dock.unpinApp(ctxRoot.app.id);
                    else dock.pinApp(ctxRoot.app);
                    dock.closeContextMenu();
                }
            }
        }
    }

    component MenuActionBtn: Rectangle {
        id: mBtn
        property string iconText: ""
        property string label: ""
        property bool danger: false
        property color accentTint: Theme.uiAccent
        signal triggered()

        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: Math.max(3, Theme.uiRad(6))
        color: mArea.containsMouse
               ? Qt.alpha(danger ? Theme.uiDanger : accentTint, Theme.uiIsDark ? 0.22 : 0.16)
               : "transparent"
        border.width: mArea.containsMouse ? 1 : 0
        border.color: Qt.alpha(danger ? Theme.uiDanger : accentTint, 0.65)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8

            Text {
                text: mBtn.iconText
                color: mBtn.danger ? Theme.uiDanger : (mArea.containsMouse ? mBtn.accentTint : Theme.uiTextDim)
                font.family: Theme.uiFontMono
                font.pixelSize: 11
            }
            Text {
                Layout.fillWidth: true
                text: mBtn.label
                color: mBtn.danger ? Theme.uiDanger : Theme.uiText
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
            onClicked: mBtn.triggered()
        }
    }
}

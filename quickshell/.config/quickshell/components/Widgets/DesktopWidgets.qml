import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"

Scope {
    id: scope

    property var devices: []
    property var screenData: ({ totalSeconds: 0, apps: [], otherSeconds: 0 })
    property var widgets: []
    property bool editMode: false

    property bool pickerOpen: false
    property string pickerTargetId: ""
    property var availableImages: []

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_devices.py"

    function reloadAll() {
        cfgProc.running = false; cfgProc.running = true
        devProc.running = false; devProc.running = true
    }

    function persistWidgets() {
        const payload = JSON.stringify({ editMode: scope.editMode, widgets: scope.widgets })
        saveProc.command = ["python3", scope.scriptPath, "--save-config", payload]
        saveProc.running = false; saveProc.running = true
    }

    function updateWidgetPos(id, nx, ny) {
        let arr = scope.widgets.slice()
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { x: Math.round(nx), y: Math.round(ny) }); break }
        }
        scope.widgets = arr; scope.persistWidgets()
    }

    function updateWidgetImage(id, imgPath) {
        let arr = scope.widgets.slice()
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { imagePath: imgPath }); break }
        }
        scope.widgets = arr; scope.persistWidgets()
    }

    function removeWidget(id) {
        scope.widgets = scope.widgets.filter(w => w.id !== id)
        scope.persistWidgets()
    }

    function openPhotoPicker(widgetId) {
        scope.pickerTargetId = widgetId
        imgListProc.running = false; imgListProc.running = true
        scope.pickerOpen = true
    }

    Component.onCompleted: reloadAll()

    IpcHandler {
        target: "widgets"
        function reload(): void { scope.reloadAll() }
    }

    Timer {
        interval: 8000; running: scope.widgets.length > 0; repeat: true
        onTriggered: { devProc.running = false; devProc.running = true }
    }

    Process {
        id: cfgProc; command: ["python3", scope.scriptPath, "--get-config"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    scope.editMode = !!data.editMode
                    scope.widgets = data.widgets || []
                } catch (e) {}
            }
        }
    }

    Process {
        id: devProc; command: ["python3", scope.scriptPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    scope.devices = data.devices || []
                    scope.screenData = data.screentime || ({ totalSeconds: 0, apps: [], otherSeconds: 0 })
                } catch (e) {}
            }
        }
    }

    Process {
        id: imgListProc; command: ["python3", scope.scriptPath, "--list-images"]
        stdout: StdioCollector {
            onStreamFinished: { try { scope.availableImages = JSON.parse(this.text).images || [] } catch (e) {} }
        }
    }

    Process { id: saveProc }

    Variants {
        model: scope.widgets
        PanelWindow {
            required property var modelData
            visible: !scope.editMode
            color: "transparent"
            anchors { top: true; left: true }
            margins.left: modelData.x || 48
            margins.top: modelData.y || 48

            implicitWidth: loader.item ? loader.item.implicitWidth : 180
            implicitHeight: loader.item ? loader.item.implicitHeight : 180

            WlrLayershell.namespace: "devx-widget-" + modelData.id
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Loader {
                id: loader
                sourceComponent: {
                    if (modelData.type === "photo") return photoComp
                    if (modelData.type === "screentime") return stComp
                    return batComp
                }
            }
            Component {
                id: batComp
                BatteryCirclesWidget { devices: scope.devices; sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 }
            }
            Component {
                id: photoComp
                PhotoWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; imagePath: modelData.imagePath || "" }
            }
            Component {
                id: stComp
                ScreenTimeWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; screenData: scope.screenData }
            }

            MouseArea {
                anchors.fill: parent
                enabled: modelData.type === "photo"
                acceptedButtons: Qt.LeftButton
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: scope.openPhotoPicker(modelData.id)
            }
        }
    }

    PanelWindow {
        id: editWin
        visible: scope.editMode
        color: Qt.rgba(0, 0, 0, 0.25)
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.namespace: "devx-widget-edit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; anchors.topMargin: 24
            height: 44; width: topBarRow.implicitWidth + 28; radius: 22
            color: Qt.alpha(Theme.bgBase, 0.92); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.12)
            RowLayout {
                id: topBarRow; anchors.centerIn: parent; spacing: 14
                Text { text: "Drag widgets 1:1 · Click × to remove"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
                Rectangle {
                    height: 30; width: doneTxt.implicitWidth + 24; radius: 15; color: Theme.accentPrimary
                    Text { id: doneTxt; anchors.centerIn: parent; text: "Pin All"; color: Theme.bgBase; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                    MouseArea { anchors.fill: parent; onClicked: { scope.editMode = false; scope.persistWidgets() } }
                }
            }
        }

        Repeater {
            model: scope.editMode ? scope.widgets : []
            delegate: Item {
                id: dragItem
                required property var modelData
                x: modelData.x || 48; y: modelData.y || 48
                width: eLoader.item ? eLoader.item.implicitWidth : 180
                height: eLoader.item ? eLoader.item.implicitHeight : 180

                Loader {
                    id: eLoader
                    sourceComponent: {
                        if (modelData.type === "photo") return ePhotoComp
                        if (modelData.type === "screentime") return eStComp
                        return eBatComp
                    }
                }
                Component { id: eBatComp; BatteryCirclesWidget { devices: scope.devices; sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; border.width: 2; border.color: Theme.accentPrimary } }
                Component { id: ePhotoComp; PhotoWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; imagePath: modelData.imagePath || "" } }
                Component { id: eStComp; ScreenTimeWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; screenData: scope.screenData; border.width: 2; border.color: Theme.accentPrimary } }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: dragItem; drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0; drag.maximumX: Math.max(0, editWin.width - dragItem.width)
                    drag.minimumY: 0; drag.maximumY: Math.max(0, editWin.height - dragItem.height)
                    onReleased: scope.updateWidgetPos(modelData.id, dragItem.x, dragItem.y)
                }

                Rectangle {
                    width: 26; height: 26; radius: 13
                    anchors.top: parent.top; anchors.right: parent.right; anchors.margins: -6
                    color: "#ef4444"
                    Text { anchors.centerIn: parent; text: "×"; color: "#ffffff"; font.pixelSize: 15; font.bold: true }
                    MouseArea { anchors.fill: parent; onClicked: scope.removeWidget(modelData.id) }
                }
            }
        }
    }

    PanelWindow {
        id: photoPickerWin
        visible: scope.pickerOpen
        color: Qt.rgba(0, 0, 0, 0.45)
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.namespace: "devx-photo-picker"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        MouseArea { anchors.fill: parent; onClicked: scope.pickerOpen = false }

        Rectangle {
            anchors.centerIn: parent; width: 560; height: 460; radius: 28
            color: Qt.alpha(Theme.bgBase, 0.95); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.1)
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 20; spacing: 14
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 2
                        Text { text: "Choose Photo"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                        Text { text: "~/Downloads & ~/Pictures"; color: Theme.textSecondary; font.family: "sans-serif"; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 32; width: 72; radius: 16; color: Qt.alpha(Theme.bgElevated, 0.8)
                        Text { anchors.centerIn: parent; text: "Clear"; color: Theme.textSecondary; font.family: "sans-serif"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: { scope.updateWidgetImage(scope.pickerTargetId, ""); scope.pickerOpen = false } }
                    }
                    Rectangle {
                        width: 34; height: 34; radius: 17; color: Qt.alpha(Theme.bgElevated, 0.8)
                        Text { anchors.centerIn: parent; text: "×"; color: Theme.textPrimary; font.pixelSize: 16 }
                        MouseArea { anchors.fill: parent; onClicked: scope.pickerOpen = false }
                    }
                }

                GridView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    cellWidth: 128; cellHeight: 128; clip: true
                    model: scope.availableImages
                    delegate: Item {
                        required property var modelData
                        width: 124; height: 124
                        Rectangle {
                            anchors.fill: parent; anchors.margins: 4; radius: 18; color: Qt.alpha(Theme.bgElevated, 0.6); clip: true
                            Image { anchors.fill: parent; source: "file://" + modelData.path; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Rectangle {
                                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 24; color: Qt.rgba(0, 0, 0, 0.55)
                                Text { anchors.centerIn: parent; width: parent.width - 10; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: modelData.name; color: "#ffffff"; font.family: "sans-serif"; font.pixelSize: 10 }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { scope.updateWidgetImage(scope.pickerTargetId, modelData.path); scope.pickerOpen = false } }
                        }
                    }
                }
            }
        }
    }
}

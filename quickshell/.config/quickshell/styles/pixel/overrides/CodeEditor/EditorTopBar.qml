pragma ComponentBehavior: Bound
// =========================================================================
// [UI] EDITOR TOP BAR — Timber Plank Tab Shelf, Hanging Lanterns & Ribbons
// Dwarven bookmark-ribbon tabs styled after Runeforge IDE, preserving full
// tab scrolling, middle-click close, dirty dots, RO badges & '+' scratch tab.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"

Item {
    id: topBar

    required property var editor

    readonly property var actTab: EditorService.activeTab
    readonly property string forgeFont: editor.forgeFont

    Layout.fillWidth: true
    Layout.preferredHeight: 54
    clip: true

    // Shield top bar from scrolled TextEdit hover/IBeam bleed-through
    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
        acceptedButtons: Qt.NoButton
    }

    function ensureActiveTabVisible(): void {
        const idx = EditorService.activeTabIndex;
        if (idx < 0 || idx >= tabsRep.count) return;
        const item = tabsRep.itemAt(idx);
        if (!item) return;
        const maxX = Math.max(0, tabsFlick.contentWidth - tabsFlick.width);
        if (maxX <= 0) {
            tabsFlick.contentX = 0;
            return;
        }
        const left = item.x;
        const right = item.x + item.width;
        if (left < tabsFlick.contentX) {
            tabsFlick.contentX = Math.max(0, left - 6);
        } else if (right > tabsFlick.contentX + tabsFlick.width) {
            tabsFlick.contentX = Math.min(maxX, right - tabsFlick.width + 8);
        }
    }

    Connections {
        target: EditorService
        function onActiveTabIndexChanged() {
            Qt.callLater(() => topBar.ensureActiveTabVisible());
        }
    }

    // Timber planks + wood grain + rivets + left/right hanging forge lanterns
    Canvas {
        id: plankBgCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, width, height);

            const W = Math.round(width);
            const H = Math.round(height);

            function r(x, y, w, h, c) {
                if (w <= 0 || h <= 0) return;
                ctx.fillStyle = c;
                ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
            }

            // 1. Horizontal dark oak planks
            const plankH = 18;
            const colors = ["#442817", "#3A2112", "#311B0F"];
            for (let row = 0; row < 3; row++) {
                const y = row * plankH;
                r(0, y, W, plankH, colors[row]);
                r(0, y, W, 1, "#5C3921");
                r(0, y + plankH - 1, W, 1, "#21130A");
                // Vertical plank joint seams staggered per row
                const offset = (row * 97 + 42) % 180;
                for (let jx = offset; jx < W; jx += 180) {
                    r(jx, y + 1, 1, plankH - 2, "#24140B");
                    r(jx + 1, y + 1, 1, plankH - 2, "#51301B");
                }
                // Subtle horizontal wood grain streaks
                ctx.fillStyle = "rgba(30, 18, 10, 0.22)";
                for (let gx = (row * 31) % 70; gx < W; gx += 76) {
                    ctx.fillRect(gx, y + 5 + (row % 2) * 3, 28, 1);
                    ctx.fillRect(gx + 14, y + 11 - (row % 2) * 2, 18, 1);
                }
            }

            // 2. Bottom brass/iron sill rail separating tab shelf from panels
            r(0, H - 5, W, 1, "#1E120A");
            r(0, H - 4, W, 2, "#9B6E36");
            r(0, H - 2, W, 1, "#C99955");
            r(0, H - 1, W, 1, "#1E120A");

            // Iron rivets along the shelf
            for (let rx = 28; rx < W - 20; rx += 96) {
                r(rx, H - 4, 3, 3, "#5A4A3D");
                r(rx, H - 4, 1, 1, "#FFE08A");
            }

            // 3. Pixel-art hanging forge lanterns (far left & far right)
            function drawLantern(cx) {
                // Soft warm amber radial glow behind lantern
                const g = ctx.createRadialGradient(cx, 28, 2, cx, 28, 36);
                g.addColorStop(0.0, "rgba(255, 200, 90, 0.36)");
                g.addColorStop(0.45, "rgba(240, 150, 50, 0.16)");
                g.addColorStop(1.0, "rgba(240, 140, 40, 0.0)");
                ctx.fillStyle = g;
                ctx.fillRect(cx - 36, 0, 72, H);

                // Hanging chain
                r(cx - 1, 0, 2, 10, "#1E120A");
                r(cx, 1, 1, 8, "#7D6A5B");
                // Roof cap
                r(cx - 7, 10, 14, 3, "#1E120A");
                r(cx - 6, 11, 12, 2, "#4F4036");
                r(cx - 4, 9, 8, 2, "#6E5D4F");
                // Glass cage outline
                r(cx - 6, 13, 12, 16, "#1E120A");
                // Warm amber ember glow glass
                r(cx - 4, 15, 8, 12, "#F5B841");
                r(cx - 3, 16, 6, 8, "#FFE68A");
                r(cx - 1, 17, 2, 4, "#FFFDF0");
                // Iron cage bars
                r(cx - 1, 13, 2, 16, "#2D231C");
                r(cx - 5, 20, 10, 2, "#2D231C");
                // Bottom base
                r(cx - 7, 29, 14, 3, "#1E120A");
                r(cx - 5, 30, 10, 2, "#4F4036");
                r(cx - 2, 32, 4, 2, "#2D231C");
            }

            drawLantern(22);
            drawLantern(W - 22);
        }
    }

    // Scrollable Bookmark Ribbon Tabs Strip (cleared from hanging lanterns)
    Flickable {
        id: tabsFlick
        anchors.fill: parent
        anchors.leftMargin: 46
        anchors.rightMargin: 46
        anchors.topMargin: 5
        anchors.bottomMargin: 5
        contentWidth: tabsRow.implicitWidth + 8
        contentHeight: height
        clip: true
        pixelAligned: true
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (ev) => {
                const maxX = Math.max(0, tabsFlick.contentWidth - tabsFlick.width);
                if (maxX <= 0) return;
                const delta = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.angleDelta.x;
                tabsFlick.contentX = Math.max(0, Math.min(maxX, tabsFlick.contentX - Math.round(delta * 0.45)));
                ev.accepted = true;
            }
        }

        Row {
            id: tabsRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Repeater {
                id: tabsRep
                model: EditorService.tabs
                delegate: Item {
                    id: tabPill
                    required property var modelData
                    required property int index
                    readonly property bool isAct: index === EditorService.activeTabIndex
                    readonly property bool isDirty: Boolean(modelData && modelData.isDirty)
                    readonly property bool isRo: Boolean(modelData && modelData.isReadOnly)

                    height: 36
                    width: Math.round(Math.min(208, Math.max(108, tabNameTxt.implicitWidth + (isRo ? 82 : 64))))

                    // Drop shadow under tab
                    Rectangle {
                        x: 2
                        y: 3
                        width: parent.width
                        height: parent.height
                        color: "#8C120A05"
                    }

                    // Tab main oak/bronze plate
                    Rectangle {
                        anchors.fill: parent
                        color: tabPill.isAct
                               ? "#694624"
                               : (tabM.containsMouse ? "#5B3A22" : "#4B2E1B")
                        border.width: tabPill.isAct ? 2 : 1
                        border.color: tabPill.isAct
                                      ? "#F5C754"
                                      : (tabM.containsMouse ? "#C99955" : "#8D6438")

                        // Top bevel highlight strip
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: tabPill.isAct ? 2 : 1
                            height: 2
                            color: tabPill.isAct ? "#FFE08A" : "#9B6E36"
                            opacity: tabPill.isAct ? 0.55 : 0.35
                        }

                        // Soft warm bottom inner shade
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: tabPill.isAct ? 2 : 1
                            height: 3
                            color: "#2B190E"
                            opacity: 0.45
                        }
                    }

                    // Left vertical swallowtail bookmark ribbon (gold if active, crimson if inactive)
                    Canvas {
                        id: ribbonCanvas
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.top: parent.top
                        anchors.topMargin: -2
                        width: 18
                        height: parent.height + 5
                        readonly property bool activeState: tabPill.isAct
                        renderStrategy: Canvas.Cooperative
                        Component.onCompleted: requestPaint()
                        onActiveStateChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            if (!ctx) return;
                            ctx.imageSmoothingEnabled = false;
                            ctx.clearRect(0, 0, width, height);

                            const colMain = activeState ? "#F5C754" : "#8F3D29";
                            const colHi = activeState ? "#FFF0A8" : "#B8523A";
                            const colSh = activeState ? "#B88428" : "#5E2316";
                            const colOut = "#1E120A";

                            // Ribbon outline
                            ctx.fillStyle = colOut;
                            ctx.fillRect(0, 0, 18, 35);
                            // Swallowtail bottom teeth
                            ctx.fillRect(0, 35, 7, 6);
                            ctx.fillRect(11, 35, 7, 6);
                            ctx.fillRect(1, 34, 6, 4);
                            ctx.fillRect(11, 34, 6, 4);

                            // Main ribbon body
                            ctx.fillStyle = colMain;
                            ctx.fillRect(2, 1, 14, 32);
                            ctx.fillRect(2, 33, 4, 6);
                            ctx.fillRect(12, 33, 4, 6);
                            ctx.fillRect(6, 33, 2, 2);
                            ctx.fillRect(10, 33, 2, 2);

                            // Side shading bevels
                            ctx.fillStyle = colHi;
                            ctx.fillRect(2, 1, 2, 37);
                            ctx.fillStyle = colSh;
                            ctx.fillRect(14, 1, 2, 37);

                            if (activeState) {
                                // Glowing 4-point star emblem on active gold ribbon
                                ctx.fillStyle = "#5E3A10";
                                ctx.fillRect(8, 12, 2, 10);
                                ctx.fillRect(4, 16, 10, 2);
                                ctx.fillStyle = "#FFFDF0";
                                ctx.fillRect(8, 13, 2, 8);
                                ctx.fillRect(5, 16, 8, 2);
                                ctx.fillRect(7, 15, 4, 4);
                            } else {
                                // Stitched dark line on crimson ribbon
                                ctx.fillStyle = "#D68A6E";
                                ctx.fillRect(8, 6, 2, 2);
                                ctx.fillRect(8, 12, 2, 2);
                                ctx.fillRect(8, 18, 2, 2);
                                ctx.fillRect(8, 24, 2, 2);
                            }
                        }
                    }

                    // Active/Dirty corner gem stud
                    Rectangle {
                        visible: tabPill.isAct || tabPill.isDirty
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: -3
                        anchors.rightMargin: -3
                        width: 8
                        height: 8
                        rotation: 45
                        color: tabPill.isDirty ? "#F59E0B" : "#FFE08A"
                        border.width: 1
                        border.color: "#1E120A"
                    }

                    // Tab label + RO + close button
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 30
                        anchors.rightMargin: 8
                        spacing: 4

                        Text {
                            id: tabNameTxt
                            Layout.fillWidth: true
                            text: tabPill.modelData ? (tabPill.modelData.name || "Untitled") : "Untitled"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: tabPill.isAct ? "#FFF2D0" : "#DFC5A0"
                            font.family: topBar.forgeFont
                            font.pixelSize: 11
                            font.bold: tabPill.isAct
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: tabPill.isRo
                            text: "RO"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#F0A840"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 9
                            font.bold: true
                        }

                        Text {
                            text: "×"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: tabClsM.containsMouse ? "#FF8A7A" : (tabPill.isAct ? "#FFE08A" : "#B08D6E")
                            opacity: (tabPill.isAct || tabM.containsMouse || tabClsM.containsMouse) ? 1.0 : 0.45
                            font.family: Theme.uiFontMono
                            font.pixelSize: 12
                            font.bold: true

                            MouseArea {
                                id: tabClsM
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: topBar.editor.requestCloseTab(tabPill.index)
                            }
                        }
                    }

                    MouseArea {
                        id: tabM
                        anchors.fill: parent
                        anchors.rightMargin: 22
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.MiddleButton) topBar.editor.requestCloseTab(tabPill.index);
                            else {
                                topBar.editor.flushCanvasContent();
                                EditorService.switchTab(tabPill.index);
                            }
                        }
                    }
                }
            }

            // '+' square brass rivet button to create a new scratch tab
            Rectangle {
                width: 30
                height: 30
                anchors.verticalCenter: parent.verticalCenter
                color: newTabM.containsMouse ? "#694624" : "#382012"
                border.width: 1
                border.color: newTabM.containsMouse ? "#F5C754" : "#9B6E36"

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: newTabM.containsMouse ? "#FFE08A" : "#D6B892"
                    font.family: Theme.uiFontMono
                    font.pixelSize: 14
                    font.bold: true
                }

                MouseArea {
                    id: newTabM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        topBar.editor.flushCanvasContent();
                        EditorService.openScratchTab("", "");
                    }
                }
            }
        }
    }
}

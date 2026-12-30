pragma ComponentBehavior: Bound
// =========================================================================
// [UI] FORGE FRAME — Ornate Dwarven Brass/Wood Outer Frame & Title Bar
// Paints Celtic-knotwork brass pillars, iron corner rivets, beveled oak
// header bar, pixel window controls (× − +), and centered RUNEFORGE plaque.
// Static Canvas repaints only on resize (0% idle CPU).
// =========================================================================
import QtQuick
import "../../../../theme"
import "../../../../services"

Item {
    id: frameRoot

    required property var editor

    // Layout metrics consumed by CodeEditorOverlay.qml
    readonly property int framePadX: 18
    readonly property int headerH: 44
    readonly property int framePadBottom: 10

    readonly property string projectLabel: {
        const rd = String(editor.projectRoot || "");
        if (rd !== "") {
            const parts = rd.split("/").filter(p => p.length > 0);
            if (parts.length > 0) return parts[parts.length - 1].toUpperCase();
        }
        return "DEEP FORGE CORE";
    }

    readonly property string headerFont: editor.forgeFont

    // Shield outer frame & title bar from scrolled TextEdit hover/IBeam bleed-through
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
        acceptedButtons: Qt.NoButton
    }

    // Main static outer frame art (outer outline, brass bevels, Celtic knotwork, corner plates)
    Canvas {
        id: frameArtCanvas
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
            const px = frameRoot.framePadX;
            const hh = frameRoot.headerH;
            const pb = frameRoot.framePadBottom;

            function r(x, y, w, h, c) {
                if (w <= 0 || h <= 0) return;
                ctx.fillStyle = c;
                ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
            }

            // 1. Solid dark oak base behind entire border
            r(0, 0, W, H, "#2B190E");

            // 2. Outer dark ink border
            r(0, 0, W, 2, "#1E120A");
            r(0, H - 2, W, 2, "#1E120A");
            r(0, 0, 2, H, "#1E120A");
            r(W - 2, 0, 2, H, "#1E120A");

            // 3. Outer beveled brass rim (top/left bright, bottom/right shadowed)
            r(2, 2, W - 4, 2, "#E3B866");
            r(2, 4, W - 4, 2, "#B38240");
            r(2, H - 4, W - 4, 2, "#6E4920");
            r(2, H - 6, W - 4, 2, "#9B6E36");
            r(2, 2, 2, H - 4, "#C99955");
            r(4, 2, 2, H - 4, "#9B6E36");
            r(W - 4, 2, 2, H - 4, "#6E4920");
            r(W - 6, 2, 2, H - 4, "#9B6E36");

            // 4. Top header recessed wood & knotwork channel
            r(6, 6, W - 12, hh - 8, "#472B19");
            r(6, 6, W - 12, 2, "#5E3A22");
            r(6, hh - 4, W - 12, 2, "#1E120A");
            r(6, hh - 2, W - 12, 2, "#C99955");

            // Horizontal wood/brass Celtic weave along top header bar
            const knotY = 12;
            const knotH = 22;
            r(8, knotY, W - 16, knotH, "#382012");
            r(8, knotY, W - 16, 1, "#6E4920");
            r(8, knotY + knotH - 1, W - 16, 1, "#1E120A");

            for (let kx = 14; kx < W - 26; kx += 28) {
                // Outer interlocking diamond/knot link
                r(kx, knotY + 4, 20, 2, "#9B6E36");
                r(kx, knotY + 16, 20, 2, "#7D5427");
                r(kx, knotY + 4, 2, 14, "#B38240");
                r(kx + 18, knotY + 4, 2, 14, "#6E4920");
                // Inner bright gold weave
                r(kx + 4, knotY + 8, 12, 2, "#C99955");
                r(kx + 4, knotY + 12, 12, 2, "#9B6E36");
                r(kx + 8, knotY + 2, 4, 2, "#E3B866");
                r(kx + 8, knotY + 18, 4, 2, "#6E4920");
                // Bridge bar connecting adjacent knots
                r(kx + 20, knotY + 10, 8, 2, "#B38240");
                r(kx + 20, knotY + 9, 8, 1, "#D6A65C");
                r(kx + 4, knotY + 10, 2, 2, "#1E120A");
                r(kx + 14, knotY + 10, 2, 2, "#1E120A");
            }

            // 5. Left & right carved brass/oak pillars with repeating knotwork
            function drawPillar(startX, innerEdgeLeft) {
                r(startX, hh, 12, H - hh - pb, "#472B19");
                r(startX + 1, hh, 10, H - hh - pb, "#382012");
                if (innerEdgeLeft) {
                    r(startX + 10, hh, 2, H - hh - pb, "#C99955");
                    r(startX + 11, hh, 1, H - hh - pb, "#1E120A");
                } else {
                    r(startX, hh, 2, H - hh - pb, "#C99955");
                    r(startX - 1, hh, 1, H - hh - pb, "#1E120A");
                }

                for (let ky = hh + 12; ky < H - pb - 20; ky += 28) {
                    r(startX + 2, ky, 8, 2, "#C99955");
                    r(startX + 2, ky + 18, 8, 2, "#6E4920");
                    r(startX + 2, ky, 2, 20, "#B38240");
                    r(startX + 8, ky, 2, 20, "#7D5427");
                    r(startX + 4, ky + 5, 4, 2, "#E3B866");
                    r(startX + 4, ky + 13, 4, 2, "#9B6E36");
                    r(startX + 5, ky + 8, 2, 4, "#C99955");
                    // connector
                    r(startX + 5, ky + 20, 2, 8, "#8C6130");
                    r(startX + 4, ky + 9, 1, 2, "#1E120A");
                    r(startX + 7, ky + 9, 1, 2, "#1E120A");
                }
            }

            drawPillar(6, true);
            drawPillar(W - px, false);

            // 6. Bottom brass trim rail
            r(6, H - pb, W - 12, 4, "#472B19");
            r(6, H - pb, W - 12, 1, "#1E120A");
            r(6, H - pb + 1, W - 12, 2, "#9B6E36");
            r(6, H - pb + 3, W - 12, 1, "#5A3B1B");

            // 7. Four corner iron plates with brass rivets
            function drawCornerPlate(cx, cy) {
                r(cx, cy, 14, 14, "#1E120A");
                r(cx + 1, cy + 1, 12, 12, "#5A4A3D");
                r(cx + 2, cy + 2, 10, 2, "#7C6A5B");
                r(cx + 2, cy + 2, 2, 10, "#6E5D4F");
                r(cx + 2, cy + 10, 10, 2, "#3E3228");
                // Brass rivet dots in corners of plate
                const pts = [[3, 3], [9, 3], [3, 9], [9, 9]];
                for (let i = 0; i < pts.length; i++) {
                    r(cx + pts[i][0], cy + pts[i][1], 2, 2, "#D6A65C");
                    r(cx + pts[i][0], cy + pts[i][1], 1, 1, "#FFE08A");
                }
            }

            drawCornerPlate(2, 2);
            drawCornerPlate(W - 16, 2);
            drawCornerPlate(2, H - 16);
            drawCornerPlate(W - 16, H - 16);

            // Subtle mid-pillar iron clasp rivets on left & right
            const midY = Math.round((hh + H - pb) * 0.5) - 6;
            r(3, midY, 12, 12, "#1E120A");
            r(4, midY + 1, 10, 10, "#5A4A3D");
            r(7, midY + 4, 4, 4, "#D6A65C");
            r(7, midY + 4, 2, 2, "#FFE08A");

            r(W - 15, midY, 12, 12, "#1E120A");
            r(W - 14, midY + 1, 10, 10, "#5A4A3D");
            r(W - 11, midY + 4, 4, 4, "#D6A65C");
            r(W - 11, midY + 4, 2, 2, "#FFE08A");
        }
    }

    // Top Header Interactive Bar
    Item {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: frameRoot.headerH

        // LEFT: Chunky pixel circular window controls (× − +) in wooden/brass tray
        Rectangle {
            id: winCtrlTray
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            width: ctrlRow.implicitWidth + 12
            color: "#2B190E"
            border.width: 2
            border.color: "#9B6E36"

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                color: "transparent"
                border.width: 1
                border.color: "#1E120A"
            }

            Row {
                id: ctrlRow
                anchors.centerIn: parent
                spacing: 6

                // Close (Red)
                PixelWinBtn {
                    fillCol: "#C84336"
                    hiCol: "#F28A78"
                    rimCol: "#732018"
                    glyph: "×"
                    onClicked: frameRoot.editor.requestCloseEditor()
                }
                // Minimize / Compact toggle (Amber)
                PixelWinBtn {
                    fillCol: "#D89A32"
                    hiCol: "#FCE08B"
                    rimCol: "#7E5312"
                    glyph: "−"
                    onClicked: {
                        if (EditorService.sizeMode === "compact") EditorService.setSizeMode("expanded");
                        else EditorService.setSizeMode("compact");
                    }
                }
                // Maximize toggle (Green)
                PixelWinBtn {
                    fillCol: "#5FA648"
                    hiCol: "#A9E68B"
                    rimCol: "#2E5E20"
                    glyph: "+"
                    onClicked: EditorService.toggleMaxMode()
                }
            }
        }

        // Back to FileManager button (if launched from FileManager)
        ForgeHeaderBtn {
            visible: EditorService.openedFromFileManager
            anchors.left: winCtrlTray.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            label: "← ФАЙЛЫ"
            accentText: true
            onTriggered: frameRoot.editor.requestCloseEditor()
        }

        // CENTER: Riveted beveled oak-and-brass title plaque with pixel crossed hammers (no binding loop)
        Item {
            id: titlePlaque
            readonly property int maxPlaqueW: Math.max(180, headerBar.width - (EditorService.openedFromFileManager ? 470 : 390))
            readonly property int maxTitleTextW: Math.max(72, maxPlaqueW - 94)
            anchors.centerIn: parent
            height: 30
            width: Math.min(maxPlaqueW, plaqueTitleTxt.implicitWidth + 94)

            // Outer bevel shadow
            Rectangle {
                x: 2
                y: 2
                width: parent.width
                height: parent.height
                color: "#1E120A"
            }

            // Main brass bevel plate
            Rectangle {
                anchors.fill: parent
                color: "#382012"
                border.width: 2
                border.color: "#C99955"

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    color: "#2B190E"
                    border.width: 1
                    border.color: "#6E4920"
                }

                // Corner brass rivets
                Rectangle { x: 4; y: 4; width: 3; height: 3; color: "#FFE08A" }
                Rectangle { x: parent.width - 7; y: 4; width: 3; height: 3; color: "#FFE08A" }
                Rectangle { x: 4; y: parent.height - 7; width: 3; height: 3; color: "#9B6E36" }
                Rectangle { x: parent.width - 7; y: parent.height - 7; width: 3; height: 3; color: "#9B6E36" }

                Row {
                    anchors.centerIn: parent
                    spacing: 10

                    CrossedHammersIcon {
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        id: plaqueTitleTxt
                        anchors.verticalCenter: parent.verticalCenter
                        text: "RUNEFORGE IDE v1.4.0 // " + frameRoot.projectLabel
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#F5C754"
                        font.family: frameRoot.headerFont
                        font.pixelSize: 13
                        font.bold: true
                        font.letterSpacing: 1.0
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        width: Math.min(implicitWidth, titlePlaque.maxTitleTextW)
                    }

                    CrossedHammersIcon {
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        // RIGHT: Compact brass utility buttons integrated into header wood trim
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            ForgeHeaderBtn {
                label: "[L]"
                tip: "Explorer"
                active: frameRoot.editor.showLeftPanel
                onTriggered: frameRoot.editor.showLeftPanel = !frameRoot.editor.showLeftPanel
            }
            ForgeHeaderBtn {
                label: "[R]"
                tip: "Blueprint"
                active: frameRoot.editor.showRightPanel
                onTriggered: frameRoot.editor.showRightPanel = !frameRoot.editor.showRightPanel
            }
            ForgeHeaderBtn {
                label: "CB"
                tip: "Clipboard"
                onTriggered: {
                    frameRoot.editor.flushCanvasContent();
                    EditorService.openFromClipboard();
                }
            }
            ForgeHeaderBtn {
                label: "CFG"
                tip: "Style & Font"
                active: frameRoot.editor.stylePickerOpen
                onTriggered: frameRoot.editor.stylePickerOpen = !frameRoot.editor.stylePickerOpen
            }
            ForgeHeaderBtn {
                visible: EditorService.activeTab !== null && EditorService.activeTab.path !== ""
                label: "VSC"
                tip: "VS Code"
                onTriggered: {
                    if (EditorService.activeTab) EditorService.openInVsCode(EditorService.activeTab.path);
                }
            }
        }
    }

    // Crisp 12x12 pixel crossed forge hammers emblem
    component CrossedHammersIcon: Canvas {
        width: 14
        height: 14
        renderStrategy: Canvas.Cooperative
        Component.onCompleted: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, width, height);
            const rows = [
                ".HH......HH.",
                "HHHH....HHHH",
                ".HHhH..HhHH.",
                "...hH..Hh...",
                "....hHHh....",
                ".....HH.....",
                "....hHHh....",
                "...hH..Hh...",
                "..hH....Hh..",
                ".hH......Hh.",
                ".H........H."
            ];
            for (let y = 0; y < rows.length; y++) {
                for (let x = 0; x < rows[y].length; x++) {
                    const ch = rows[y][x];
                    if (ch === ".") continue;
                    ctx.fillStyle = (ch === "H") ? "#FFE08A" : "#B38240";
                    ctx.fillRect(x + 1, y + 1, 1, 1);
                }
            }
        }
    }

    component PixelWinBtn: Rectangle {
        id: wb
        property color fillCol: "#C84336"
        property color hiCol: "#F28A78"
        property color rimCol: "#732018"
        property string glyph: "×"
        signal clicked()

        width: 16
        height: 16
        radius: 8
        color: wbMa.containsMouse ? wb.hiCol : wb.fillCol
        border.width: 2
        border.color: wb.rimCol

        // Subtle pixel top highlight
        Rectangle {
            x: 4
            y: 2
            width: 4
            height: 2
            radius: 1
            color: wb.hiCol
            opacity: wbMa.containsMouse ? 0.35 : 0.75
        }

        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: wb.glyph
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#1E120A"
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
        }

        MouseArea {
            id: wbMa
            anchors.fill: parent
            anchors.margins: -2
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: wb.clicked()
        }
    }

    component ForgeHeaderBtn: Rectangle {
        id: hb
        property string label: ""
        property string tip: ""
        property bool active: false
        property bool accentText: false
        signal triggered()

        height: 24
        width: Math.round(hbTxt.implicitWidth + 12)
        color: hb.active
               ? "#694624"
               : (hbMa.containsMouse ? "#52341E" : "#2B190E")
        border.width: 1
        border.color: (hb.active || hbMa.containsMouse) ? "#F5C754" : "#8D6438"

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: (hb.active || hbMa.containsMouse) ? "#FFE08A" : "#6E4920"
            opacity: 0.75
        }

        Text {
            id: hbTxt
            anchors.centerIn: parent
            text: hb.label
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: (hb.active || hb.accentText || hbMa.containsMouse) ? "#FFF2D0" : "#D6B892"
            font.family: frameRoot.headerFont
            font.pixelSize: 10
            font.bold: true
        }

        MouseArea {
            id: hbMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: hb.triggered()
        }
    }
}

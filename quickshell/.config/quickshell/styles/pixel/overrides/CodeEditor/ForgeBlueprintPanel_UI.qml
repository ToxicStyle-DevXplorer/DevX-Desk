pragma ComponentBehavior: Bound
// =========================================================================
// [UI] FORGE BLUEPRINT PANEL — Aged Parchment Scroll, Git Graph & Checklist
// Renders golden pixel git branch spine with diamond merge emblem, clickable
// TODO/FIXME checklist (or interactive Forge checklist), and pixel Anvil art.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"

Rectangle {
    id: bpRoot

    required property var editor
    property var gitCommits: []
    property var todoItems: [] // [{ line, text }]
    property var customChecks: [
        { text: "Temper core furnace alloy", done: true },
        { text: "Validate runic geometry", done: true },
        { text: "Bind Mithril mesh buffer", done: false },
        { text: "Calibrate magma intake valve", done: false }
    ]

    readonly property string forgeFont: editor.forgeFont
    readonly property bool hasTodos: Array.isArray(todoItems) && todoItems.length > 0

    // Normalized graph nodes (real git commits or fallback from open tabs)
    readonly property var graphRows: {
        const src = Array.isArray(gitCommits) ? gitCommits : [];
        if (src.length > 0) {
            return src.slice(0, 6);
        }
        const tabs = EditorService.tabs || [];
        if (tabs.length > 0) {
            const out = [];
            for (let i = 0; i < Math.min(4, tabs.length); i++) {
                out.push({
                    hash: String(i + 1),
                    refs: i === 0 ? "master" : "",
                    subject: tabs[i].name || "Untitled",
                    isMerge: i === 1,
                    lane: i === 1 ? 1 : 0
                });
            }
            return out;
        }
        return [
            { hash: "a1b2c3", refs: "master", subject: "master", isMerge: false, lane: 0 },
            { hash: "d4e5f6", refs: "feature/mithril", subject: "feature/mithril", isMerge: false, lane: 1 },
            { hash: "7f42",   refs: "", subject: "merge commit #7f42", isMerge: true, lane: 0 }
        ];
    }

    color: "#2B190E"
    border.width: 2
    border.color: "#9B6E36"
    clip: true

    // Shield panel from scrolled TextEdit IBeam bleed-through
    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
        acceptedButtons: Qt.NoButton
    }

    function toggleCustomCheck(idx: int): void {
        const next = customChecks.slice();
        if (idx < 0 || idx >= next.length) return;
        next[idx] = { text: next[idx].text, done: !next[idx].done };
        customChecks = next;
    }

    onGraphRowsChanged: gitGraphCanvas.requestPaint()

    // Outer recessed bevel & aged parchment scroll canvas
    Canvas {
        id: parchmentBgCanvas
        anchors.fill: parent
        anchors.margins: 3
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

            // Dark recessed wood backing
            ctx.fillStyle = "#1E120A";
            ctx.fillRect(0, 0, W, H);
            ctx.fillStyle = "#472B19";
            ctx.fillRect(2, 2, W - 4, H - 4);

            // Parchment outer edge
            ctx.fillStyle = "#8C6130";
            ctx.fillRect(6, 6, W - 12, H - 12);

            // Main aged parchment body
            const grad = ctx.createLinearGradient(0, 6, 0, H - 6);
            grad.addColorStop(0.0, "#F3E6C6");
            grad.addColorStop(0.18, "#EFE0BE");
            grad.addColorStop(0.82, "#EBDCBA");
            grad.addColorStop(1.0, "#DFC89A");
            ctx.fillStyle = grad;
            ctx.fillRect(8, 8, W - 16, H - 16);

            // Subtle aged inner shading border
            ctx.fillStyle = "#DEC89A";
            ctx.fillRect(8, 8, W - 16, 4);
            ctx.fillRect(8, H - 12, W - 16, 4);
            ctx.fillRect(8, 8, 4, H - 16);
            ctx.fillRect(W - 12, 8, 4, H - 16);

            // Crisp hairline ink rule inside parchment
            ctx.fillStyle = "#C8AE7B";
            ctx.fillRect(14, 14, W - 28, 1);
            ctx.fillRect(14, H - 15, W - 28, 1);
            ctx.fillRect(14, 14, 1, H - 28);
            ctx.fillRect(W - 15, 14, 1, H - 28);

            // Decorative corner notches on parchment
            const notches = [[7, 7], [W - 11, 7], [7, H - 11], [W - 11, H - 11]];
            for (let i = 0; i < notches.length; i++) {
                ctx.fillStyle = "#472B19";
                ctx.fillRect(notches[i][0], notches[i][1], 4, 4);
            }

            // 4 brass corner tacks / nails
            const nails = [[11, 11], [W - 15, 11], [11, H - 15], [W - 15, H - 15]];
            for (let i = 0; i < nails.length; i++) {
                ctx.fillStyle = "#6E4920";
                ctx.fillRect(nails[i][0], nails[i][1], 4, 4);
                ctx.fillStyle = "#D6A65C";
                ctx.fillRect(nails[i][0], nails[i][1], 3, 3);
                ctx.fillStyle = "#FFE08A";
                ctx.fillRect(nails[i][0], nails[i][1], 1, 1);
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 8

        // 1. Header ("BLUEPRINT & GIT GRAPH") + decorative diamond divider
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // Tiny scroll glyph
                Canvas {
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                    renderStrategy: Canvas.Cooperative
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        if (!ctx) return;
                        ctx.imageSmoothingEnabled = false;
                        ctx.clearRect(0, 0, width, height);
                        ctx.fillStyle = "#342010";
                        ctx.fillRect(2, 1, 10, 12);
                        ctx.fillStyle = "#D8BE8B";
                        ctx.fillRect(3, 2, 8, 10);
                        ctx.fillStyle = "#342010";
                        ctx.fillRect(4, 4, 6, 1);
                        ctx.fillRect(4, 6, 5, 1);
                        ctx.fillRect(4, 8, 6, 1);
                        ctx.fillRect(1, 1, 12, 2);
                        ctx.fillRect(1, 11, 12, 2);
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "BLUEPRINT & GIT GRAPH"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#342010"
                    font.family: bpRoot.forgeFont
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.4
                    elide: Text.ElideRight
                }
            }

            // Ornamental diamond rule divider
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 7
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#A88A5C"
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 6
                    height: 6
                    rotation: 45
                    color: "#EFE0BE"
                    border.width: 1
                    border.color: "#8C6130"
                }
            }
        }

        // 2. Golden Pixel Git Graph Spine + Labels
        Item {
            id: graphSection
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(220, Math.max(120, bpRoot.graphRows.length * 36 + 18))

            readonly property real rowStep: (height - 18) / Math.max(1, bpRoot.graphRows.length)

            // Left column: Brass/gold pixel git graph spine
            Canvas {
                id: gitGraphCanvas
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 48
                renderStrategy: Canvas.Cooperative
                Component.onCompleted: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    if (!ctx) return;
                    ctx.imageSmoothingEnabled = false;
                    ctx.clearRect(0, 0, width, height);

                    const rows = bpRoot.graphRows;
                    const n = rows.length;
                    if (n === 0) return;

                    const mainX = 16;
                    const brX = 34;
                    const startY = 16;
                    const step = n > 1 ? Math.min(44, (height - 32) / (n - 1)) : 0;

                    function nodeY(idx) { return Math.round(startY + idx * step); }

                    // Draw main golden trunk line with dark outline
                    if (n > 1) {
                        const y0 = nodeY(0);
                        const yLast = nodeY(n - 1);
                        ctx.fillStyle = "#6E4920";
                        ctx.fillRect(mainX - 3, y0, 6, yLast - y0);
                        ctx.fillStyle = "#B88428";
                        ctx.fillRect(mainX - 2, y0, 4, yLast - y0);
                        ctx.fillStyle = "#F5C754";
                        ctx.fillRect(mainX - 1, y0, 1, yLast - y0);
                    }

                    // Draw branch connectors only for nodes actually positioned on brX
                    for (let i = 0; i < n; i++) {
                        const r = rows[i];
                        const cy = nodeY(i);
                        if (r.lane === 1) {
                            const prevY = i > 0 ? nodeY(i - 1) : cy;
                            ctx.strokeStyle = "#8C6130";
                            ctx.lineWidth = 4;
                            ctx.beginPath();
                            ctx.moveTo(mainX, prevY);
                            ctx.lineTo(brX, cy);
                            ctx.stroke();

                            ctx.strokeStyle = "#E8B84B";
                            ctx.lineWidth = 2;
                            ctx.beginPath();
                            ctx.moveTo(mainX, prevY);
                            ctx.lineTo(brX, cy);
                            ctx.stroke();

                            if (i + 1 < n) {
                                const nextY = nodeY(i + 1);
                                ctx.strokeStyle = "#8C6130";
                                ctx.lineWidth = 4;
                                ctx.beginPath();
                                ctx.moveTo(brX, cy);
                                ctx.lineTo(mainX, nextY);
                                ctx.stroke();

                                ctx.strokeStyle = "#E8B84B";
                                ctx.lineWidth = 2;
                                ctx.beginPath();
                                ctx.moveTo(brX, cy);
                                ctx.lineTo(mainX, nextY);
                                ctx.stroke();
                            }
                        }
                    }

                    // Draw nodes (golden medallions & diamond merge emblem)
                    for (let i = 0; i < n; i++) {
                        const r = rows[i];
                        const cx = (r.lane === 1) ? brX : mainX;
                        const cy = nodeY(i);

                        if (r.isMerge) {
                            // Ornate diamond merge emblem
                            ctx.save();
                            ctx.translate(cx, cy);
                            ctx.rotate(Math.PI / 4);
                            ctx.fillStyle = "#5A3B1B";
                            ctx.fillRect(-7, -7, 14, 14);
                            ctx.fillStyle = "#F5C754";
                            ctx.fillRect(-5, -5, 10, 10);
                            ctx.fillStyle = "#EFE0BE";
                            ctx.fillRect(-3, -3, 6, 6);
                            ctx.fillStyle = "#B88428";
                            ctx.fillRect(-1, -1, 2, 2);
                            ctx.restore();
                        } else {
                            ctx.fillStyle = "#5A3B1B";
                            ctx.beginPath();
                            ctx.arc(cx, cy, i === 0 ? 7 : 5, 0, Math.PI * 2);
                            ctx.fill();

                            ctx.fillStyle = i === 0 ? "#FFE08A" : "#E8B84B";
                            ctx.beginPath();
                            ctx.arc(cx, cy, i === 0 ? 5 : 3.5, 0, Math.PI * 2);
                            ctx.fill();

                            ctx.fillStyle = "#B88428";
                            ctx.beginPath();
                            ctx.arc(cx, cy, i === 0 ? 2 : 1.5, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }

            // Right column: Aligned commit/branch labels
            Column {
                anchors.left: gitGraphCanvas.right
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 8
                spacing: 0

                Repeater {
                    model: bpRoot.graphRows
                    delegate: Item {
                        id: gRow
                        required property var modelData
                        required property int index
                        width: parent ? parent.width : 160
                        height: bpRoot.graphRows.length > 1
                                ? Math.min(44, (graphSection.height - 32) / Math.max(1, bpRoot.graphRows.length - 1))
                                : 32

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.topMargin: 1
                            text: {
                                const r = gRow.modelData;
                                if (r.refs && String(r.refs).trim() !== "") return String(r.refs).trim();
                                if (r.subject && String(r.subject).trim() !== "") return String(r.subject).trim();
                                return "#" + String(r.hash || "");
                            }
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: gRow.index === 0 ? "#2A180B" : "#4E341C"
                            font.family: bpRoot.forgeFont
                            font.pixelSize: 10
                            font.bold: gRow.index === 0 || Boolean(gRow.modelData.isMerge)
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Thin divider
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#C4A775"
        }

        // 3. Checklist (real TODO/FIXME from file OR interactive Forge checklist)
        Text {
            Layout.fillWidth: true
            text: bpRoot.hasTodos ? "QUEST LOG (TODO / FIXME)" : "FORGE CHECKLIST"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#6E5032"
            font.family: bpRoot.forgeFont
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 0.6
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: checkCol.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: checkCol
                width: parent.width
                spacing: 6

                // Real TODO/FIXME lines from active file (click jumps to line!)
                Repeater {
                    model: bpRoot.hasTodos ? bpRoot.todoItems : bpRoot.customChecks
                    delegate: Rectangle {
                        id: chkRow
                        required property var modelData
                        required property int index
                        readonly property bool isTodo: bpRoot.hasTodos
                        readonly property bool isDone: !isTodo && Boolean(modelData.done)

                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(20, chkTxt.implicitHeight + 4)
                        color: chkMa.containsMouse ? "#E3CE9E" : "transparent"
                        radius: 2

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 2
                            anchors.rightMargin: 2
                            spacing: 6

                            // Pixel checkbox
                            Rectangle {
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                Layout.alignment: Qt.AlignTop
                                Layout.topMargin: 2
                                color: "#F6EAD0"
                                border.width: 1
                                border.color: "#342010"

                                Text {
                                    visible: chkRow.isDone
                                    anchors.centerIn: parent
                                    text: "✓"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: "#342010"
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }

                            Text {
                                id: chkTxt
                                Layout.fillWidth: true
                                text: chkRow.isTodo
                                      ? ("L" + chkRow.modelData.line + ": " + chkRow.modelData.text)
                                      : chkRow.modelData.text
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: chkRow.isDone ? "#6E5032" : "#342010"
                                font.family: bpRoot.forgeFont
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                                elide: Text.ElideRight
                                maximumLineCount: 2
                            }
                        }

                        MouseArea {
                            id: chkMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (chkRow.isTodo) {
                                    bpRoot.editor.jumpToLine(chkRow.modelData.line);
                                } else {
                                    bpRoot.toggleCustomCheck(chkRow.index);
                                }
                            }
                        }
                    }
                }
            }
        }

        // 4. Bottom Pixel-Art Hammer & Anvil Illustration
        Canvas {
            id: anvilCanvas
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 112
            Layout.preferredHeight: 62
            renderStrategy: Canvas.Cooperative
            Component.onCompleted: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                if (!ctx) return;
                ctx.imageSmoothingEnabled = false;
                ctx.clearRect(0, 0, width, height);

                const p = 3;
                function r(gx, gy, gw, gh, c) {
                    ctx.fillStyle = c;
                    ctx.fillRect(gx * p, gy * p, gw * p, gh * p);
                }

                // Soft warm shadow beneath anvil
                r(7, 17, 22, 2, "rgba(52, 32, 16, 0.22)");

                // Wooden hammer resting diagonally above anvil
                r(16, 1, 8, 4, "#2B1B10");
                r(17, 2, 6, 2, "#8A7C6D");
                r(17, 2, 6, 1, "#B8A99A");
                // handle
                r(19, 5, 2, 1, "#2B1B10");
                r(20, 5, 2, 2, "#B87A3D");
                r(21, 6, 2, 2, "#A0642A");
                r(22, 7, 2, 2, "#B87A3D");
                r(23, 8, 2, 2, "#8C5220");

                // Anvil outline
                r(6, 9, 24, 5, "#2B1B10");
                r(4, 10, 4, 2, "#2B1B10");
                r(12, 13, 10, 4, "#2B1B10");
                r(8, 16, 18, 2, "#2B1B10");

                // Anvil body (iron gray + highlight bevel)
                r(7, 10, 22, 3, "#8A7C6D");
                r(7, 10, 22, 1, "#B8A99A");
                r(5, 11, 3, 1, "#8A7C6D");
                r(7, 13, 20, 1, "#594D42");
                // waist
                r(13, 13, 8, 3, "#6E6053");
                r(14, 13, 2, 3, "#8A7C6D");
                // base feet
                r(9, 16, 16, 1, "#7C6E60");
                r(10, 15, 3, 1, "#594D42");
                r(21, 15, 3, 1, "#594D42");
            }
        }
    }
}

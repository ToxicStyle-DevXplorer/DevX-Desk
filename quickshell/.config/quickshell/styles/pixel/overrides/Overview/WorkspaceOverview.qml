pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../../services"

PanelWindow {
    id: ovWindow

    property bool instantHide: false
    visible: SystemState.overviewOpen && !instantHide
    color: "transparent"

    WlrLayershell.namespace: "devx-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    readonly property string helperBin: decodeURIComponent(
        Qt.resolvedUrl("../../../../scripts/overview_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property alias stageItem: worldLayer
    readonly property alias viewportItem: mainScope

    readonly property var quickLaunchDefs: [
        { label: ">_ Term", bins: ["kitty", "foot", "alacritty", "ghostty", "wezterm"] },
        { label: "Zen",     bins: ["zen-browser", "zen", "firefox", "chromium", "brave"] },
        { label: "Files",   bins: ["dolphin", "nautilus", "thunar", "nemo"] }
    ]

    readonly property var baseBiomes: [
        { id: 1, title: "WS-01 GATEHOUSE",   subtitle: "WEB // PRISON",    levelText: "LVL 01",        x: 40,   y: 380, w: 320, h: 256, dotColor: "#f0b64d", borderColor: "#575068", bgLeft: "#161922", bgRight: "#1a1724", orbColor: "" },
        { id: 2, title: "WS-02 FORGE SHELL", subtitle: "TERM // OSSUARY",  levelText: "LVL 02 · 08",   x: 410,  y: 48,  w: 430, h: 256, dotColor: "#6ec96b", borderColor: "#c8943e", bgLeft: "#261b12", bgRight: "#1d1826", orbColor: "" },
        { id: 3, title: "WS-03 CITADEL",     subtitle: "DEV // STUDIO",    levelText: "LVL 15",        x: 946,  y: 146, w: 500, h: 316, dotColor: "#78d977", borderColor: "#c8943e", bgLeft: "#22241f", bgRight: "#201e2b", orbColor: "" },
        { id: 4, title: "WS-04 RAMPARTS",    subtitle: "WEB // SUNSET",    levelText: "LVL 08",        x: 410,  y: 374, w: 430, h: 256, dotColor: "#f0b64d", borderColor: "#575068", bgLeft: "#2a1e20", bgRight: "#261e1a", orbColor: "" },
        { id: 5, title: "WS-05 SEWER COMMS", subtitle: "COMMS // LINK",    levelText: "LVL 02",        x: 410,  y: 744, w: 430, h: 256, dotColor: "#5ea8e3", borderColor: "#575068", bgLeft: "#122126", bgRight: "#162119", orbColor: "" },
        { id: 6, title: "WS-06 CLOCKWORK",   subtitle: "STANDBY // IDLE",  levelText: "LVL 19.5 · 26", x: 946,  y: 696, w: 500, h: 280, dotColor: "#e04a3f", borderColor: "#575068", bgLeft: "#121a2d", bgRight: "#2c171b", orbColor: "#c88635" },
        { id: 7, title: "WS-07 THRONE",      subtitle: "BOSS // IDLE",     levelText: "END",           x: 1544, y: 344, w: 276, h: 410, dotColor: "#e04a3f", borderColor: "#575068", bgLeft: "#461822", bgRight: "#1b1c36", orbColor: "#c88635" }
    ]

    readonly property int baseWorldW: 1860
    readonly property int baseWorldH: 1048

    property var activeBiomes: baseBiomes
    property int worldW: baseWorldW
    property int worldH: baseWorldH

    property var clientsList: []
    property var clientsByWs: ({})
    property var waylandByAddr: ({})
    property int activeWsId: 1
    property string searchQuery: ""

    // Camera / hand-pan & cursor-anchored zoom
    property real panX: 0
    property real panY: 0
    property real zoom: 1.0
    property bool isPanning: false
    property bool _userMovedCamera: false
    property real _cardPanOrigX: 0
    property real _cardPanOrigY: 0
    property string _biomeSig: "1,2,3,4,5,6,7"

    // Window drag-and-drop state
    property var dragClient: null
    property real dragX: 0
    property real dragY: 0
    property int dragSourceWsId: 0
    property int dragTargetWsId: 0
    property bool _pendingRefresh: false

    readonly property int gridStep: Math.max(12, Math.round(24 * zoom))
    readonly property real gridOffX: (((panX % gridStep) + gridStep) % gridStep) - gridStep
    readonly property real gridOffY: (((panY % gridStep) + gridStep) % gridStep) - gridStep

    function modelToArray(m: var): var {
        if (!m) return [];
        if (m.values !== undefined) return m.values;
        const arr = [];
        if (typeof m.count === "number" && typeof m.get === "function") {
            for (let i = 0; i < m.count; i++) arr.push(m.get(i));
        }
        return arr;
    }

    function rebuildWaylandIndex(): void {
        const map = {};
        const hyprTops = modelToArray(Hyprland.toplevels);
        for (let i = 0; i < hyprTops.length; i++) {
            const ht = hyprTops[i];
            if (!ht || !ht.wayland) continue;
            const addr = String(ht.address || "").replace(/^0x/i, "").toLowerCase();
            if (addr !== "") map[addr] = ht.wayland;
        }
        waylandByAddr = map;
    }

    function normalizeAddr(raw: string): string {
        const s = String(raw || "").trim();
        if (s === "") return "";
        return s.startsWith("0x") ? s : ("0x" + s);
    }

    function categoryTagFor(clsLower: string): string {
        if (/(code|cursor|nvim|neovim|helix|zed|antigravity|idea|pycharm|rustrover|vscodium)/.test(clsLower)) return "DEV // STUDIO";
        if (/(zen|firefox|chrom|brave|vivaldi|edge|qutebrowser)/.test(clsLower)) return "WEB // GATE";
        if (/(kitty|foot|alacritty|ghostty|wezterm|konsole|xterm)/.test(clsLower)) return "TERM // SHELL";
        if (/(telegram|ayugram|discord|vesktop|slack|signal|element)/.test(clsLower)) return "COMMS // LINK";
        if (/(dolphin|nautilus|thunar|nemo|yazi)/.test(clsLower)) return "FILES // VAULT";
        if (/(mpv|vlc|spotify|obs)/.test(clsLower)) return "MEDIA // DECK";
        if (/(steam|lutris|heroic|gamescope)/.test(clsLower)) return "GAMES // ARENA";
        return "ACTIVE // ZONE";
    }

    function barsForClient(c: var): var {
        if (!c) return [];
        const cls = String(c.class || "").toLowerCase();
        if (/(zen|firefox|chrom|brave|vivaldi)/.test(cls)) {
            return [
                { w: 0.72, c: "#6ba6cf" },
                { w: 0.44, c: "#b59a6a" },
                { w: 0.84, c: "#5a7e5c" },
                { w: 0.56, c: "#5c4d7a" }
            ];
        }
        if (/(kitty|foot|alacritty|ghostty|wezterm|konsole)/.test(cls)) {
            return [
                { w: 0.52, c: "#6ec96b" },
                { w: 0.78, c: "#c8943e" },
                { w: 0.36, c: "#6ba6cf" }
            ];
        }
        if (/(telegram|ayugram|discord|vesktop|slack)/.test(cls)) {
            return [
                { w: 0.64, c: "#5ea8e3" },
                { w: 0.82, c: "#6b617a" },
                { w: 0.48, c: "#5ca354" }
            ];
        }
        return [
            { w: 0.66, c: "#c479a3" },
            { w: 0.48, c: "#a88d68" },
            { w: 0.74, c: "#5a7fa6" },
            { w: 0.38, c: "#5a5370" }
        ];
    }

    function extraBiomeTitle(wsId: int): string {
        if (wsId === 8) return "WS-08 ABYSS";
        if (wsId === 9) return "WS-09 SANCTUM";
        if (wsId === 10) return "WS-10 ASTROLABE";
        return "WS-" + (wsId < 10 ? ("0" + wsId) : String(wsId)) + " SECTOR";
    }

    function rebuildBucketsAndBiomes(): void {
        const byWs = {};
        const extraIds = [];
        const extraSeen = {};
        let hasSpecial = false;

        for (let i = 0; i < clientsList.length; i++) {
            const c = clientsList[i];
            if (!c) continue;
            const ws = c._wsId;
            if (!byWs[ws]) byWs[ws] = [];
            byWs[ws].push(c);
            if (ws < 0) hasSpecial = true;
            else if (ws > 7 && !extraSeen[ws]) {
                extraSeen[ws] = true;
                extraIds.push(ws);
            }
        }
        extraIds.sort((a, b) => a - b);
        clientsByWs = byWs;

        const nextBiomes = baseBiomes.slice();
        let maxW = baseWorldW;
        let maxH = baseWorldH;

        for (let j = 0; j < extraIds.length; j++) {
            const id = extraIds[j];
            const bx = 1916;
            const by = 146 + j * 304;
            nextBiomes.push({
                id: id,
                title: extraBiomeTitle(id),
                subtitle: "OUTER // REALM",
                levelText: "LVL " + id,
                x: bx,
                y: by,
                w: 430,
                h: 256,
                dotColor: "#c8943e",
                borderColor: "#c8943e",
                bgLeft: "#1b1626",
                bgRight: "#261d14",
                orbColor: ""
            });
            maxW = Math.max(maxW, bx + 430 + 60);
            maxH = Math.max(maxH, by + 256 + 60);
        }

        if (hasSpecial) {
            nextBiomes.push({
                id: -1,
                title: "SHADOW VAULT",
                subtitle: "SPECIAL // MINIMIZED",
                levelText: "HIDDEN",
                x: 946,
                y: 1056,
                w: 500,
                h: 240,
                dotColor: "#8f72e8",
                borderColor: "#8f72e8",
                bgLeft: "#1a1428",
                bgRight: "#12101d",
                orbColor: ""
            });
            maxH = Math.max(maxH, 1056 + 240 + 60);
        }

        worldW = maxW;
        worldH = maxH;
        const sig = nextBiomes.map(b => b.id).join(",");
        if (sig !== _biomeSig) {
            _biomeSig = sig;
            activeBiomes = nextBiomes;
        }
        if (SystemState.overviewOpen && !_userMovedCamera && ovWindow.width > 0 && ovWindow.height > 0) {
            resetView();
        }
    }

    function clientsForWs(wsId: int): var {
        return clientsByWs[wsId] || [];
    }

    function wsMatchesSearch(wsId: int): bool {
        const q = searchQuery.trim().toLowerCase();
        if (q === "") return true;
        const list = clientsForWs(wsId);
        for (let i = 0; i < list.length; i++) {
            if ((list[i]._searchHay || "").indexOf(q) !== -1) return true;
        }
        return false;
    }

    function firstMatchingClient(): var {
        const q = searchQuery.trim().toLowerCase();
        if (q === "") return null;
        for (let i = 0; i < clientsList.length; i++) {
            if ((clientsList[i]._searchHay || "").indexOf(q) !== -1) return clientsList[i];
        }
        return null;
    }

    // Camera math
    function clampPan(): void {
        const vw = Math.max(1, ovWindow.width);
        const vh = Math.max(1, ovWindow.height);
        const ww = worldW * zoom;
        const wh = worldH * zoom;
        const minX = vw * 0.25 - ww;
        const maxX = Math.max(vw * 0.75, 48);
        const minY = vh * 0.25 - wh;
        const maxY = Math.max(vh * 0.75, 48);
        panX = Math.max(minX, Math.min(maxX, panX));
        panY = Math.max(minY, Math.min(maxY, panY));
    }

    function resetView(): void {
        if (ovWindow.width <= 0 || ovWindow.height <= 0) return;
        const vw = ovWindow.width;
        const vh = ovWindow.height;
        const list = (activeBiomes && activeBiomes.length > 0) ? activeBiomes : baseBiomes;
        let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
        for (let i = 0; i < list.length; i++) {
            const b = list[i];
            if (!b) continue;
            if (b.x < minX) minX = b.x;
            if (b.y < minY) minY = b.y;
            if (b.x + b.w > maxX) maxX = b.x + b.w;
            if (b.y + b.h > maxY) maxY = b.y + b.h;
        }
        if (minX > maxX) { minX = 0; minY = 0; maxX = baseWorldW; maxY = baseWorldH; }
        const boxW = Math.max(1, maxX - minX);
        const boxH = Math.max(1, maxY - minY);
        const fit = Math.max(0.42, Math.min((vw - 88) / boxW, (vh - 110) / boxH, 1.0));
        zoom = fit;
        panX = (vw - (minX + maxX) * fit) * 0.5;
        panY = (vh - (minY + maxY) * fit) * 0.5;
        _userMovedCamera = false;
    }

    function startCardPan(): void {
        _cardPanOrigX = panX;
        _cardPanOrigY = panY;
        isPanning = true;
        _userMovedCamera = true;
    }

    function panBy(dx: real, dy: real): void {
        panX = _cardPanOrigX + dx;
        panY = _cardPanOrigY + dy;
        clampPan();
    }

    function endCardPan(): void {
        isPanning = false;
    }

    function applyZoom(factor: real, anchorX: real, anchorY: real): void {
        const nextZ = Math.max(0.42, Math.min(1.80, zoom * factor));
        if (Math.abs(nextZ - zoom) < 0.001) return;
        const worldAnchorX = (anchorX - panX) / zoom;
        const worldAnchorY = (anchorY - panY) / zoom;
        zoom = nextZ;
        panX = anchorX - worldAnchorX * nextZ;
        panY = anchorY - worldAnchorY * nextZ;
        _userMovedCamera = true;
        clampPan();
    }

    // Hyprland commands
    function refreshHyprState(): void {
        if (!hyprQueryProc.running) hyprQueryProc.running = true;
    }

    function closeOverview(): void {
        cancelDrag();
        isPanning = false;
        SystemState.overviewOpen = false;
    }

    function switchWorkspace(wsId: int): void {
        if (wsId < 1) return;
        instantHide = true;
        closeOverview();
        Qt.callLater(() => Quickshell.execDetached([helperBin, "batch", "dispatch workspace " + String(wsId)]));
    }

    function focusClient(client: var): void {
        if (!client) return;
        const addr = normalizeAddr(client.address);
        const wsId = client._wsId || -1;
        const targetWs = activeWsId > 0 ? activeWsId : 1;
        const waylandWin = waylandByAddr[client._addrClean] || null;
        instantHide = true;
        closeOverview();
        Qt.callLater(() => {
            if (addr !== "" && wsId < 0) {
                Quickshell.execDetached([
                    helperBin, "batch",
                    "dispatch movetoworkspace " + String(targetWs) + ",address:" + addr +
                    " ; dispatch focuswindow address:" + addr
                ]);
            } else if (addr !== "" && wsId > 0) {
                Quickshell.execDetached([
                    helperBin, "batch",
                    "dispatch workspace " + String(wsId) +
                    " ; dispatch focuswindow address:" + addr
                ]);
            } else if (addr !== "") {
                Quickshell.execDetached([helperBin, "batch", "dispatch focuswindow address:" + addr]);
            } else if (wsId > 0) {
                Quickshell.execDetached([helperBin, "batch", "dispatch workspace " + String(wsId)]);
            } else if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate();
            }
        });
    }

    function closeWindow(rawAddr: string): void {
        const addr = normalizeAddr(rawAddr);
        if (addr === "") return;
        Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + addr]);
        refreshDelayTimer.restart();
    }

    function moveWindowToWorkspace(rawAddr: string, wsId: int): void {
        const addr = normalizeAddr(rawAddr);
        if (addr === "" || wsId === 0) return;
        const clean = addr.replace(/^0x/i, "").toLowerCase();

        const next = clientsList.slice();
        for (let i = 0; i < next.length; i++) {
            if (next[i] && next[i]._addrClean === clean) {
                next[i]._wsId = wsId;
                next[i]._searchHay = String(next[i].title || "").toLowerCase() + " " + String(next[i].class || "").toLowerCase() + " ws " + wsId;
                if (next[i].workspace) next[i].workspace.id = wsId;
                break;
            }
        }
        _userMovedCamera = true;
        clientsList = next;
        rebuildBucketsAndBiomes();
        clampPan();

        if (wsId > 0) {
            Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsId) + ",address:" + addr]);
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", "special:minimized,address:" + addr]);
        }
        refreshDelayTimer.restart();
    }

    function dispatchAppOnWorkspace(wsId: int, binList: var): void {
        if (!binList || binList.length === 0) return;
        const targetWs = (wsId && wsId > 0) ? wsId : (activeWsId > 0 ? activeWsId : 1);
        Quickshell.execDetached([helperBin, "launch-ws", String(targetWs)].concat(binList));
        refreshDelayTimer.restart();
        postLaunchRefreshTimer.restart();
    }

    function hitTestBiome(sx: real, sy: real): int {
        for (let i = 0; i < activeBiomes.length; i++) {
            const b = activeBiomes[i];
            if (sx >= b.x && sx <= b.x + b.w && sy >= b.y && sy <= b.y + b.h) {
                return b.id;
            }
        }
        return 0;
    }

    function beginDrag(client: var, sx: real, sy: real): void {
        dragClient = client;
        dragSourceWsId = client ? (client._wsId || 0) : 0;
        dragX = sx;
        dragY = sy;
        dragTargetWsId = hitTestBiome(sx, sy);
    }

    function updateDrag(sx: real, sy: real): void {
        dragX = sx;
        dragY = sy;
        dragTargetWsId = hitTestBiome(sx, sy);
    }

    function finishDrag(): void {
        if (dragClient && dragTargetWsId !== 0 && dragTargetWsId !== dragSourceWsId) {
            moveWindowToWorkspace(String(dragClient.address || ""), dragTargetWsId);
        }
        cancelDrag();
    }

    function cancelDrag(): void {
        dragClient = null;
        dragSourceWsId = 0;
        dragTargetWsId = 0;
        if (_pendingRefresh && SystemState.overviewOpen) {
            _pendingRefresh = false;
            refreshDelayTimer.restart();
        }
    }

    function initOverview(): void {
        instantHide = false;
        searchQuery = "";
        isPanning = false;
        _userMovedCamera = false;
        cancelDrag();
        rebuildWaylandIndex();
        refreshHyprState();
        Qt.callLater(() => {
            if (!SystemState.overviewOpen) return;
            if (!ovWindow._userMovedCamera) ovWindow.resetView();
            mainScope.forceActiveFocus();
        });
    }

    onWidthChanged: if (SystemState.overviewOpen && !_userMovedCamera && width > 0 && height > 0) resetView()
    onHeightChanged: if (SystemState.overviewOpen && !_userMovedCamera && width > 0 && height > 0) resetView()
    onGridStepChanged: gridCanvas.requestPaint()

    Connections {
        target: SystemState
        function onOverviewOpenChanged(): void {
            if (SystemState.overviewOpen) {
                ovWindow.initOverview();
            } else {
                refreshDelayTimer.stop();
                postLaunchRefreshTimer.stop();
                if (hyprQueryProc.running) hyprQueryProc.running = false;
                ovWindow._pendingRefresh = false;
                ovWindow.waylandByAddr = ({});
                ovWindow.cancelDrag();
                ovWindow.isPanning = false;
                ovWindow._userMovedCamera = false;
                clickCloseTimer.stop();
            }
        }
    }

    Component.onCompleted: {
        if (SystemState.overviewOpen) initOverview();
    }

    Component.onDestruction: {
        refreshDelayTimer.stop();
        postLaunchRefreshTimer.stop();
        clickCloseTimer.stop();
        if (hyprQueryProc.running) hyprQueryProc.running = false;
        waylandByAddr = ({});
    }

    Timer {
        id: clickCloseTimer
        interval: 210
        onTriggered: if (SystemState.overviewOpen && !ovWindow.isPanning) ovWindow.closeOverview()
    }

    Timer {
        id: refreshDelayTimer
        interval: 150
        onTriggered: if (SystemState.overviewOpen) ovWindow.refreshHyprState()
    }

    Timer {
        id: postLaunchRefreshTimer
        interval: 650
        onTriggered: if (SystemState.overviewOpen) ovWindow.refreshHyprState()
    }

    Process {
        id: hyprQueryProc
        command: [ovWindow.helperBin, "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (ovWindow.dragClient !== null) {
                    ovWindow._pendingRefresh = true;
                    return;
                }
                try {
                    const data = JSON.parse((text || "").trim() || "{}");
                    const normalized = [];
                    const raw = data.clients || [];
                    for (let i = 0; i < raw.length; i++) {
                        const c = raw[i];
                        if (!c || !c.mapped || !c.workspace || c.workspace.id === 0) continue;
                        const clsLower = String(c.class || "").toLowerCase();
                        const titleLower = String(c.title || "").toLowerCase();
                        c._wsId = c.workspace.id < 0 ? -1 : c.workspace.id;
                        c._addrClean = String(c.address || "").replace(/^0x/i, "").toLowerCase();
                        c._categoryTag = ovWindow.categoryTagFor(clsLower);
                        c._searchHay = titleLower + " " + clsLower + " ws " + c._wsId + (c._wsId < 0 ? " shadow vault special hidden minimized" : "");
                        normalized.push(c);
                    }
                    normalized.sort((a, b) => (a._wsId - b._wsId) || ((a.focusHistoryID || 0) - (b.focusHistoryID || 0)));
                    ovWindow.clientsList = normalized;
                    if (data.active && data.active.id > 0) ovWindow.activeWsId = data.active.id;
                    ovWindow.rebuildWaylandIndex();
                    ovWindow.rebuildBucketsAndBiomes();
                } catch (e) {}
            }
        }
    }

    // Full-screen solid void backdrop
    Rectangle {
        anchors.fill: parent
        color: "#0e0c14"
    }

    // Infinite scrolling blueprint grid (paints ONCE per resize/zoom step — 144 FPS pan!)
    Canvas {
        id: gridCanvas
        x: Math.round(ovWindow.gridOffX)
        y: Math.round(ovWindow.gridOffY)
        width: ovWindow.width + ovWindow.gridStep * 2 + 8
        height: ovWindow.height + ovWindow.gridStep * 2 + 8
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            if (!ctx || width <= 0 || height <= 0) return;
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = "#191523";
            ctx.lineWidth = 1;
            const step = Math.max(12, ovWindow.gridStep);
            ctx.beginPath();
            for (let gx = 0; gx <= width; gx += step) {
                ctx.moveTo(gx + 0.5, 0);
                ctx.lineTo(gx + 0.5, height);
            }
            for (let gy = 0; gy <= height; gy += step) {
                ctx.moveTo(0, gy + 0.5);
                ctx.lineTo(width, gy + 0.5);
            }
            ctx.stroke();
        }
    }

    FocusScope {
        id: mainScope
        anchors.fill: parent
        focus: true

        // Cursor-anchored smooth zoom everywhere on screen (even over biome cards)
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (event) => {
                const dy = event.angleDelta.y;
                if (Math.abs(dy) < 1) return;
                const steps = Math.max(-3.0, Math.min(3.0, dy / 120.0));
                ovWindow.applyZoom(Math.pow(1.12, steps), event.x, event.y);
            }
        }

        Keys.onPressed: (ev) => {
            if (ev.key === Qt.Key_Escape) {
                ev.accepted = true;
                if (ovWindow.dragClient !== null) ovWindow.cancelDrag();
                else if (ovWindow.searchQuery !== "") ovWindow.searchQuery = "";
                else ovWindow.closeOverview();
                return;
            }
            if (ev.key === Qt.Key_Backspace) {
                ev.accepted = true;
                if (ovWindow.searchQuery.length > 0) {
                    ovWindow.searchQuery = ovWindow.searchQuery.slice(0, -1);
                }
                return;
            }
            if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                const match = ovWindow.firstMatchingClient();
                if (match) {
                    ev.accepted = true;
                    ovWindow.focusClient(match);
                }
                return;
            }
            const hasCmdMod = Boolean(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
            if (ovWindow.searchQuery === "" && !hasCmdMod) {
                if (ev.key === Qt.Key_0) {
                    ev.accepted = true;
                    ovWindow.resetView();
                    return;
                }
                if (ev.key === Qt.Key_Plus || ev.key === Qt.Key_Equal) {
                    ev.accepted = true;
                    ovWindow.applyZoom(1.15, ovWindow.width * 0.5, ovWindow.height * 0.5);
                    return;
                }
                if (ev.key === Qt.Key_Minus) {
                    ev.accepted = true;
                    ovWindow.applyZoom(1.0 / 1.15, ovWindow.width * 0.5, ovWindow.height * 0.5);
                    return;
                }
                const num = ev.key - Qt.Key_0;
                if (num >= 1 && num <= 9) {
                    ev.accepted = true;
                    ovWindow.switchWorkspace(num);
                    return;
                }
            }
            if (ev.text && ev.text.length === 1 && !hasCmdMod) {
                const code = ev.text.charCodeAt(0);
                if (code >= 32 && code !== 127) {
                    if (code === 32 && ovWindow.searchQuery === "") return;
                    ev.accepted = true;
                    ovWindow.searchQuery += ev.text;
                }
            }
        }

        // Grab-to-pan hand background MouseArea
        MouseArea {
            id: panArea
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: ovWindow.isPanning ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            property real startX: 0
            property real startY: 0
            property real origPanX: 0
            property real origPanY: 0
            property bool moved: false

            onPressed: (mouse) => {
                clickCloseTimer.stop();
                startX = mouse.x;
                startY = mouse.y;
                origPanX = ovWindow.panX;
                origPanY = ovWindow.panY;
                moved = false;
            }
            onPositionChanged: (mouse) => {
                if (!pressed) return;
                const dx = mouse.x - startX;
                const dy = mouse.y - startY;
                if (!moved && Math.hypot(dx, dy) > 5) {
                    moved = true;
                    ovWindow.isPanning = true;
                    ovWindow._userMovedCamera = true;
                }
                if (moved) {
                    ovWindow.panX = origPanX + dx;
                    ovWindow.panY = origPanY + dy;
                    ovWindow.clampPan();
                }
            }
            onReleased: (mouse) => {
                const didMove = moved;
                ovWindow.isPanning = false;
                moved = false;
                if (!didMove && mouse.button === Qt.LeftButton) {
                    clickCloseTimer.restart();
                }
            }
            onCanceled: {
                ovWindow.isPanning = false;
                moved = false;
            }
            onDoubleClicked: {
                clickCloseTimer.stop();
                ovWindow.resetView();
            }
        }

        // === WORLD-SPACE TRANSFORMED MAP ===
        Item {
            id: worldLayer
            x: Math.round(ovWindow.panX)
            y: Math.round(ovWindow.panY)
            width: ovWindow.worldW
            height: ovWindow.worldH
            scale: ovWindow.zoom
            transformOrigin: Item.TopLeft

            DungeonMapCanvas_UI {
                anchors.fill: parent
                biomes: ovWindow.activeBiomes
                activeWsId: ovWindow.activeWsId
                dragSourceWsId: ovWindow.dragSourceWsId
                dragTargetWsId: ovWindow.dragTargetWsId
            }

            Repeater {
                model: ovWindow.activeBiomes

                BiomeCard_UI {
                    required property var modelData
                    host: ovWindow
                    biome: modelData
                    clients: ovWindow.clientsForWs(modelData.id)
                    isActiveWs: ovWindow.activeWsId === modelData.id
                    isDragTarget: ovWindow.dragClient !== null && ovWindow.dragTargetWsId === modelData.id && ovWindow.dragSourceWsId !== modelData.id
                    hasSearchQuery: ovWindow.searchQuery.trim() !== ""
                    isSearchMatch: ovWindow.wsMatchesSearch(modelData.id)
                }
            }

            // World-space drag ghost card
            Rectangle {
                visible: ovWindow.dragClient !== null
                x: Math.round(ovWindow.dragX - width * 0.5)
                y: Math.round(ovWindow.dragY - height * 0.5)
                width: 220
                height: 52
                color: "#221b2b"
                border.width: 2
                border.color: "#f0b64d"
                opacity: 0.94
                z: 60

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: ovWindow.dragClient ? String(ovWindow.dragClient.title || ovWindow.dragClient.class || "Window") : ""
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.bold: true
                        color: "#f3e8d0"
                        elide: Text.ElideRight
                    }

                    Text {
                        text: (ovWindow.dragTargetWsId !== 0 && ovWindow.dragTargetWsId !== ovWindow.dragSourceWsId)
                              ? (ovWindow.dragTargetWsId < 0 ? "→ SHADOW VAULT" : ("→ WS-" + (ovWindow.dragTargetWsId < 10 ? ("0" + ovWindow.dragTargetWsId) : ovWindow.dragTargetWsId)))
                              : "DROP ON BIOME"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "Silkscreen"
                        font.pixelSize: 9
                        color: "#f0b64d"
                    }
                }
            }
        }

        // === FULL-SCREEN OUTER FRAME & GOLDEN L-CORNER BRACKETS ===
        Item {
            anchors.fill: parent
            z: 35

            Rectangle {
                anchors.fill: parent
                anchors.margins: 12
                color: "transparent"
                border.width: 1
                border.color: "#3b2f24"
            }
            // Top-left L
            Rectangle { x: 12; y: 12; width: 24; height: 2; color: "#c8943e" }
            Rectangle { x: 12; y: 12; width: 2; height: 24; color: "#c8943e" }
            // Top-right L
            Rectangle { x: parent.width - 36; y: 12; width: 24; height: 2; color: "#c8943e" }
            Rectangle { x: parent.width - 14; y: 12; width: 2; height: 24; color: "#c8943e" }
            // Bottom-left L
            Rectangle { x: 12; y: parent.height - 14; width: 24; height: 2; color: "#c8943e" }
            Rectangle { x: 12; y: parent.height - 36; width: 2; height: 24; color: "#c8943e" }
            // Bottom-right L
            Rectangle { x: parent.width - 36; y: parent.height - 14; width: 24; height: 2; color: "#c8943e" }
            Rectangle { x: parent.width - 14; y: parent.height - 36; width: 2; height: 24; color: "#c8943e" }
        }

        // === FLOATING CORNER HUD ===
        // Top-left live window count
        Rectangle {
            x: 24
            y: 22
            width: Math.round(statsTxt.implicitWidth + 20)
            height: 26
            color: "#e612101a"
            border.width: 1
            border.color: "#c8943e"
            z: 45

            Text {
                id: statsTxt
                anchors.centerIn: parent
                text: "⚔ " + ovWindow.clientsList.length + " WINDOWS · " + ovWindow.activeBiomes.length + " ZONES"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "Silkscreen"
                font.pixelSize: 10
                font.bold: true
                color: "#f0b64d"
            }
        }

        // Top-center floating search pill (visible while typing)
        Rectangle {
            visible: ovWindow.searchQuery !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: 22
            width: Math.max(180, Math.round(searchTxt.implicitWidth + 28))
            height: 26
            color: "#f2161320"
            border.width: 2
            border.color: "#f0b64d"
            z: 45

            Text {
                id: searchTxt
                anchors.centerIn: parent
                text: "SEARCH: " + ovWindow.searchQuery
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "Silkscreen"
                font.pixelSize: 10
                font.bold: true
                color: "#f0b64d"
            }
        }

        // Top-right zoom / fit / close controls
        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 24
            anchors.topMargin: 22
            spacing: 6
            z: 45

            Rectangle {
                width: Math.round(zoomTxt.implicitWidth + 14)
                height: 26
                color: "#e612101a"
                border.width: 1
                border.color: "#575068"
                Text {
                    id: zoomTxt
                    anchors.centerIn: parent
                    text: Math.round(ovWindow.zoom * 100) + "%"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                    font.bold: true
                    color: "#f3e8d0"
                }
            }

            Rectangle {
                width: Math.round(fitTxt.implicitWidth + 16)
                height: 26
                color: fitM.containsMouse ? "#f0b64d" : "#e612101a"
                border.width: 1
                border.color: "#c8943e"
                Text {
                    id: fitTxt
                    anchors.centerIn: parent
                    text: "⌂ FIT"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 9
                    font.bold: true
                    color: fitM.containsMouse ? "#12101a" : "#f0b64d"
                }
                MouseArea {
                    id: fitM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ovWindow.resetView()
                }
            }

            Rectangle {
                width: 26
                height: 26
                color: ovCloseM.containsMouse ? "#d15046" : "#b83b32"
                border.width: 1
                border.color: "#f0b64d"
                Text {
                    anchors.centerIn: parent
                    text: "×"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 12
                    font.bold: true
                    color: "#f3e8d0"
                }
                MouseArea {
                    id: ovCloseM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ovWindow.closeOverview()
                }
            }
        }

        // Bottom-right subtle navigation hint
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 24
            anchors.bottomMargin: 22
            width: Math.round(hintTxt.implicitWidth + 18)
            height: 22
            color: "#cc12101a"
            border.width: 1
            border.color: "#3b2f24"
            z: 45

            Text {
                id: hintTxt
                anchors.centerIn: parent
                text: "HAND DRAG: PAN · WHEEL: ZOOM · 1-9 JUMP · 0 FIT · TYPE: SEARCH · ESC: CLOSE"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                color: "#9b8fa8"
            }
        }
    }
}

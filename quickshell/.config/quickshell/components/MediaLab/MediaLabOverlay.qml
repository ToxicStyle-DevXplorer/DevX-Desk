pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

    // IPC: quickshell ipc call medialab toggle | openFile <path> | openUrl <url>
    property bool overlayVisible: false
    property bool animShown: false
    readonly property bool hasBackgroundJob: runningJob

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/medialab_helper").toString().replace(/^file:\/\//, "")
    )

    // Per-component theme tokens
    property var sty: Theme.resolveStyle("medialab")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "medialab") root.sty = Theme.resolveStyle("medialab");
        }
    }

    readonly property bool isDark: sty.isDark
    readonly property bool allowAnims: !Theme.uiPerfMode && !Theme.uiReduceMotion
    readonly property color cBg: sty.bg
    readonly property color cCard: sty.card
    readonly property color cElevated: sty.elevated
    readonly property color cText: sty.text
    readonly property color cTextDim: sty.textDim
    readonly property color cAccent: sty.accent
    readonly property color cOnAccent: sty.onAccent
    readonly property color cBorder: sty.border
    readonly property color cDanger: sty.danger
    readonly property color cSuccess: sty.success
    readonly property color cWarning: sty.warning
    readonly property color cInfo: sty.info
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.48 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.86, sty.alpha))
    readonly property color cAccent14: Qt.alpha(cAccent, 0.14)
    readonly property color cAccent38: Qt.alpha(cAccent, 0.38)
    readonly property color cSuccess14: Qt.alpha(cSuccess, 0.14)
    readonly property color cSuccess40: Qt.alpha(cSuccess, 0.40)
    readonly property color cDanger14: Qt.alpha(cDanger, 0.14)
    readonly property color cDanger40: Qt.alpha(cDanger, 0.40)
    readonly property color cWarning14: Qt.alpha(cWarning, 0.14)
    readonly property color cWarning40: Qt.alpha(cWarning, 0.40)
    readonly property color cTrackBg: Qt.alpha(cText, 0.10)

    readonly property int rad6: sty.rad(6)
    readonly property int rad8: sty.rad(8)
    readonly property int rad10: sty.rad(10)
    readonly property int rad12: sty.rad(12)
    readonly property int rad14: sty.rad(14)
    readonly property int rad22: sty.rad(22)

    function dur(ms: int): int { return sty.dur(ms); }
    function fs(n: real): int { return sty.fs(n); }

    readonly property var mainTabs: [
        { idx: 0, icon: "󰿎", title: "Video / Audio" },
        { idx: 1, icon: "󰋩", title: "Images" },
        { idx: 2, icon: "󰈦", title: "PDF & Docs" },
        { idx: 3, icon: "󰇚", title: "Download" }
    ]

    property int mainTab: 0             // 0=Video/Audio, 1=Images, 2=PDF & Docs, 3=Download
    property bool depsLoaded: false
    property var deps: ({
        ffmpeg: true, ffprobe: true, magick: true, cwebp: false, avifenc: false,
        exiftool: false, qpdf: false, gs: false, typst: false, pandoc: false,
        "yt-dlp": false, aria2c: false, vaapi: false
    })

    // --- Tab 0: Video / Audio state ---
    property string videoInputPath: ""
    property bool probing: false
    property bool probedOk: false
    property real mediaDuration: 0
    property real mediaSizeBytes: 0
    property int mediaWidth: 0
    property int mediaHeight: 0
    property real mediaFps: 0
    property string mediaVcodec: ""
    property string mediaAcodec: ""
    property bool mediaHasAudio: true
    property bool mediaHasVideo: true
    property bool vaapiAvailable: false

    property int videoSubMode: 0        // 0=compress, 1=trim, 2=gif, 3=audio
    property string compressPreset: "discord25"
    property string selectedCodec: "h264"
    property bool useVaapi: true
    property int qualityCrf: 24
    property string customTargetMb: "15"
    property int maxHeight: 0
    property string startText: "0:00"
    property string endText: ""
    property bool losslessTrim: true
    property int gifFps: 15
    property int gifWidth: 480
    property string audioFmt: "mp3"

    // --- Tab 1: Images state ---
    property var imageFiles: []
    property string imgFormat: "webp"
    property int imgQuality: 82
    property int imgMaxWidth: 0
    property bool imgStripExif: true

    // --- Tab 2: PDF & Docs state ---
    property int pdfSubMode: 0          // 0=compress, 1=merge, 2=split, 3=md2pdf
    property var pdfFiles: []
    property int pdfPages: 0
    property string pdfQuality: "ebook"
    property string pdfPageRange: "1-5"

    // --- Tab 3: Download state ---
    property string dlUrl: ""
    property string dlMode: "best"
    property string dlOutDir: "~/Downloads"

    // --- Shared job & UI state ---
    property bool runningJob: false
    property int progressPct: 0
    property string progressInfo: ""
    property string lastOutputPath: ""
    property real lastInSize: 0
    property real lastOutputSize: 0
    property string statusText: ""
    property string errorText: ""
    property bool isDragHover: false
    property string _pendingTaskJson: ""

    visible: overlayVisible || winOpacityAnim.running
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-medialab"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function fmtBytes(b: real): string {
        if (b <= 0) return "0 B";
        if (b >= 1073741824) return (b / 1073741824.0).toFixed(2) + " GB";
        if (b >= 1048576) return (b / 1048576.0).toFixed(2) + " MB";
        if (b >= 1024) return (b / 1024.0).toFixed(1) + " KB";
        return Math.round(b) + " B";
    }

    function fmtDuration(sec: real): string {
        const s = Math.max(0, Math.round(sec));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const r = s % 60;
        const pad = (n) => (n < 10 ? "0" + n : String(n));
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(r)) : (m + ":" + pad(r));
    }

    function parseTimeInput(raw: string): real {
        const s = (raw || "").trim();
        if (s === "") return 0;
        if (s.indexOf(":") >= 0) {
            const parts = s.split(":");
            let total = 0;
            for (let i = 0; i < parts.length; i++) {
                const v = parseFloat(parts[i]);
                if (isNaN(v)) return 0;
                total = total * 60 + v;
            }
            return Math.max(0, total);
        }
        const n = parseFloat(s);
        return isNaN(n) ? 0 : Math.max(0, n);
    }

    function baseName(p: string): string {
        if (!p) return "";
        const idx = p.lastIndexOf("/");
        return idx >= 0 ? p.slice(idx + 1) : p;
    }

    function parentDir(p: string): string {
        if (!p) return Quickshell.env("HOME");
        let s = String(p);
        if (s === "~") return Quickshell.env("HOME");
        if (s.indexOf("~/") === 0) s = Quickshell.env("HOME") + s.slice(1);
        while (s.length > 1 && s.charAt(s.length - 1) === "/") s = s.slice(0, -1);
        const idx = s.lastIndexOf("/");
        if (idx < 0) return Quickshell.env("HOME");
        return idx > 0 ? s.slice(0, idx) : "/";
    }

    function savingsLabel(): string {
        if (lastOutputSize <= 0 || lastInSize <= 0) return "";
        const diffPct = Math.round(((lastInSize - lastOutputSize) / lastInSize) * 100);
        if (diffPct > 0) return "(-" + diffPct + "%)";
        if (diffPct < 0) return "(+" + Math.abs(diffPct) + "%)";
        return "(0%)";
    }

    function copyInstallCmd(cmd: string): void {
        Quickshell.execDetached(["wl-copy", "--", cmd]);
        statusText = "Copied: " + cmd;
        errorText = "";
    }

    function extLower(p: string): string {
        const s = String(p || "").toLowerCase();
        const dot = s.lastIndexOf(".");
        return dot >= 0 ? s.slice(dot) : "";
    }

    function classifyDroppedPath(p: string): string {
        const e = extLower(p);
        if (e === ".mp4" || e === ".mkv" || e === ".webm" || e === ".mov" || e === ".avi" || e === ".m4v"
            || e === ".mp3" || e === ".flac" || e === ".wav" || e === ".ogg" || e === ".opus" || e === ".m4a" || e === ".aac") {
            return "video";
        }
        if (e === ".png" || e === ".jpg" || e === ".jpeg" || e === ".webp" || e === ".avif" || e === ".bmp" || e === ".tif" || e === ".tiff") {
            return "image";
        }
        if (e === ".pdf") return "pdf";
        if (e === ".md" || e === ".typ") return "doc";
        return "";
    }

    function ensureDeps(): void {
        if (depsLoaded || depsProc.running) return;
        depsProc.command = [root.helperPath, "--deps"];
        depsProc.running = true;
    }

    function open(): void {
        if (!overlayVisible) {
            overlayVisible = true;
            animShown = true;
            ensureDeps();
            if (Theme.uiIsManga && mangaLoader.item) {
                const mc = mangaLoader.item as MangaEditChrome_UI;
                if (mc) mc.triggerImpact();
            }
            Qt.callLater(() => {
                if (root.overlayVisible) keyCatcher.forceActiveFocus();
            });
        }
    }

    function close(): void {
        overlayVisible = false;
        animShown = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function openFile(path: string): void {
        open();
        if (path && path.trim() !== "") {
            handleIncomingPaths([path.trim()]);
        }
    }

    function openUrl(url: string): void {
        open();
        const u = (url || "").trim();
        if (u !== "") {
            mainTab = 3;
            dlUrl = u;
            errorText = "";
            statusText = "URL ready to download";
        }
    }

    function removeImageAt(idx: int): void {
        let next = imageFiles.slice();
        if (idx >= 0 && idx < next.length) next.splice(idx, 1);
        imageFiles = next;
    }

    function removePdfAt(idx: int): void {
        let next = pdfFiles.slice();
        if (idx >= 0 && idx < next.length) next.splice(idx, 1);
        pdfFiles = next;
    }

    function handleIncomingPaths(rawList: var): void {
        let vids = [];
        let imgs = [];
        let pdfs = [];
        let docs = [];
        let urls = [];

        for (let i = 0; i < rawList.length; i++) {
            let s = String(rawList[i] || "").trim();
            if (s === "") continue;
            if (s.indexOf("http://") === 0 || s.indexOf("https://") === 0) {
                urls.push(s);
                continue;
            }
            if (s.indexOf("file://") === 0) s = decodeURIComponent(s.slice(7));
            const k = classifyDroppedPath(s);
            if (k === "video") vids.push(s);
            else if (k === "image") imgs.push(s);
            else if (k === "pdf") pdfs.push(s);
            else if (k === "doc") docs.push(s);
        }

        if (urls.length > 0) {
            mainTab = 3;
            dlUrl = urls[0];
            errorText = "";
            statusText = "Link loaded for download";
            return;
        }
        if (imgs.length > 0) {
            mainTab = 1;
            let merged = imageFiles.slice();
            for (let i = 0; i < imgs.length; i++) {
                if (merged.indexOf(imgs[i]) === -1) merged.push(imgs[i]);
            }
            imageFiles = merged;
            errorText = "";
            statusText = merged.length + (merged.length === 1 ? " image queued" : " images queued");
            return;
        }
        if (pdfs.length > 0) {
            mainTab = 2;
            let mergedP = pdfFiles.slice();
            for (let i = 0; i < pdfs.length; i++) {
                if (mergedP.indexOf(pdfs[i]) === -1) mergedP.push(pdfs[i]);
            }
            pdfFiles = mergedP;
            if (mergedP.length >= 2) pdfSubMode = 1; // Auto-switch to Merge PDFs
            else {
                if (pdfSubMode === 3) pdfSubMode = 0;
                probePdfFile(mergedP[0]);
            }
            errorText = "";
            statusText = mergedP.length + (mergedP.length === 1 ? " PDF loaded" : " PDFs queued for merge");
            return;
        }
        if (docs.length > 0) {
            mainTab = 2;
            pdfSubMode = 3; // MD / Typst -> PDF
            pdfFiles = [docs[0]];
            pdfPages = 0;
            errorText = "";
            statusText = "Document loaded: " + baseName(docs[0]);
            return;
        }
        if (vids.length > 0) {
            mainTab = 0;
            probeVideoFile(vids[0]);
            return;
        }
        errorText = "Unsupported file type dropped";
    }

    function probeVideoFile(path: string): void {
        let clean = (path || "").trim();
        if (clean.indexOf("file://") === 0) clean = decodeURIComponent(clean.slice(7));
        if (clean === "") return;
        videoInputPath = clean;
        probedOk = false;
        errorText = "";
        statusText = "Probing media…";
        lastOutputPath = "";
        lastOutputSize = 0;
        progressPct = 0;
        progressInfo = "";
        probing = true;
        if (probeProc.running) probeProc.running = false;
        probeProc.targetKind = "video";
        probeProc.command = [root.helperPath, "--probe", clean];
        probeProc.running = true;
    }

    function probePdfFile(path: string): void {
        if (!path) return;
        if (probeProc.running) probeProc.running = false;
        probeProc.targetKind = "pdf";
        probeProc.command = [root.helperPath, "--probe", path];
        probeProc.running = true;
    }

    function canStartCurrentTab(): bool {
        if (runningJob) return true;
        if (mainTab === 0) return videoInputPath.trim() !== "";
        if (mainTab === 1) return imageFiles.length > 0;
        if (mainTab === 2) return pdfFiles.length > 0;
        if (mainTab === 3) return dlUrl.trim() !== "";
        return false;
    }

    function startCurrentTab(): void {
        if (runningJob) return;
        errorText = "";
        progressPct = 0;
        progressInfo = "";
        lastOutputPath = "";
        lastInSize = 0;
        lastOutputSize = 0;

        let flag = "";
        let payload = null;

        if (mainTab === 0) {
            if (videoInputPath.trim() === "") { errorText = "Drop or enter a video/audio file first"; return; }
            const subKeys = ["compress", "trim", "gif", "audio"];
            const parsedMb = parseFloat(customTargetMb);
            flag = "--run-video-stdin";
            payload = {
                input: videoInputPath.trim(),
                output: "",
                mode: subKeys[videoSubMode] || "compress",
                preset: compressPreset,
                codec: selectedCodec,
                useVaapi: useVaapi && vaapiAvailable,
                crf: qualityCrf,
                targetMb: (compressPreset === "custom" && !isNaN(parsedMb) && parsedMb > 0) ? parsedMb : 0,
                maxHeight: maxHeight,
                startSec: (videoSubMode >= 1) ? parseTimeInput(startText) : 0,
                endSec: (videoSubMode >= 1) ? parseTimeInput(endText) : 0,
                losslessTrim: losslessTrim,
                gifFps: gifFps,
                gifWidth: gifWidth,
                audioFmt: audioFmt,
                duration: mediaDuration,
                srcHeight: mediaHeight,
                hasAudio: mediaHasAudio,
                cancelOnStdinEof: true
            };
            statusText = "Starting ffmpeg…";
        } else if (mainTab === 1) {
            if (imageFiles.length === 0) { errorText = "Drop at least one image first"; return; }
            flag = "--run-image-stdin";
            payload = {
                files: imageFiles,
                format: imgFormat,
                quality: imgQuality,
                maxWidth: imgMaxWidth,
                stripExif: imgStripExif,
                outDir: "",
                cancelOnStdinEof: true
            };
            statusText = "Optimizing " + imageFiles.length + " image(s)…";
        } else if (mainTab === 2) {
            if (pdfFiles.length === 0) { errorText = "Drop a PDF / Markdown / Typst file first"; return; }
            const pdfActs = ["compress", "merge", "split", "md2pdf"];
            flag = "--run-pdf-stdin";
            payload = {
                action: pdfActs[pdfSubMode] || "compress",
                files: pdfFiles,
                input: pdfFiles[0] || "",
                output: "",
                pages: pdfPageRange,
                quality: pdfQuality,
                cancelOnStdinEof: true
            };
            statusText = "Processing document…";
        } else if (mainTab === 3) {
            if (dlUrl.trim() === "") { errorText = "Paste or drop a URL first"; return; }
            flag = "--run-download-stdin";
            payload = {
                url: dlUrl.trim(),
                mode: dlMode,
                outDir: dlOutDir.trim() !== "" ? dlOutDir.trim() : "~/Downloads",
                cancelOnStdinEof: true
            };
            statusText = "Starting download…";
        }

        if (!payload) return;
        _pendingTaskJson = JSON.stringify(payload) + "\n";
        runningJob = true;
        runProc.command = [root.helperPath, flag];
        runProc.stdinEnabled = true;
        runProc.running = true;
    }

    function cancelJob(): void {
        if (!runningJob) return;
        statusText = "Cancelling…";
        runProc.stdinEnabled = false;
        runProc.running = false;
        runningJob = false;
        progressPct = 0;
        progressInfo = "";
    }

    function playInMpv(): void {
        const target = lastOutputPath !== "" ? lastOutputPath : (mainTab === 0 ? videoInputPath : "");
        if (target === "") return;
        Quickshell.execDetached(["mpv", target]);
    }

    function openOutputFolder(): void {
        let target = lastOutputPath;
        if (target === "") {
            if (mainTab === 0) target = videoInputPath;
            else if (mainTab === 1 && imageFiles.length > 0) target = imageFiles[0];
            else if (mainTab === 2 && pdfFiles.length > 0) target = pdfFiles[0];
            else if (mainTab === 3) target = dlOutDir + "/.";
        }
        if (target === "") return;
        Quickshell.execDetached(["xdg-open", parentDir(target)]);
    }

    Component.onDestruction: {
        if (depsProc.running) depsProc.running = false;
        if (probeProc.running) probeProc.running = false;
        if (runProc.running) runProc.running = false;
        runningJob = false;
    }

    Process {
        id: depsProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    if (d.ok) {
                        root.deps = d;
                        root.depsLoaded = true;
                        root.vaapiAvailable = Boolean(d.vaapi);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: probeProc
        property string targetKind: "video"
        stdout: StdioCollector {
            onStreamFinished: {
                root.probing = false;
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    if (probeProc.targetKind === "pdf") {
                        if (d.ok) root.pdfPages = Number(d.pages) || 0;
                        return;
                    }
                    if (d.ok) {
                        root.probedOk = true;
                        root.mediaDuration = Number(d.duration) || 0;
                        root.mediaSizeBytes = Number(d.sizeBytes) || 0;
                        root.mediaWidth = Number(d.width) || 0;
                        root.mediaHeight = Number(d.height) || 0;
                        root.mediaFps = Number(d.fps) || 0;
                        root.mediaVcodec = String(d.vcodec || "");
                        root.mediaAcodec = String(d.acodec || "");
                        root.mediaHasAudio = Boolean(d.hasAudio);
                        root.mediaHasVideo = Boolean(d.hasVideo);
                        root.vaapiAvailable = Boolean(d.vaapiAvailable);
                        root.startText = "0:00";
                        root.endText = root.mediaDuration > 0 ? root.fmtDuration(root.mediaDuration) : "";
                        root.errorText = "";
                        root.statusText = root.vaapiAvailable ? "Ready · VA-API GPU detected" : "Ready · CPU encoder";
                    } else {
                        root.probedOk = false;
                        root.errorText = String(d.error || "Probe failed");
                        root.statusText = "";
                    }
                } catch (e) {
                    if (probeProc.targetKind === "video") {
                        root.probedOk = false;
                        root.errorText = "Failed to parse probe output";
                    }
                }
            }
        }
    }

    Process {
        id: runProc
        stdinEnabled: true
        onStarted: {
            if (root._pendingTaskJson !== "") {
                write(root._pendingTaskJson);
                root._pendingTaskJson = "";
            }
        }
        stdout: SplitParser {
            onRead: (line) => {
                const raw = (line || "").trim();
                if (!raw) return;
                try {
                    const ev = JSON.parse(raw);
                    if (ev.type === "progress") {
                        root.progressPct = Math.max(0, Math.min(100, Number(ev.pct) || 0));
                        root.progressInfo = String(ev.info || ev.speed || "");
                        root.statusText = root.progressInfo !== ""
                            ? (root.progressPct + "% · " + root.progressInfo)
                            : ("Working… " + root.progressPct + "%");
                    } else if (ev.type === "done") {
                        root.runningJob = false;
                        if (ev.ok) {
                            root.progressPct = 100;
                            root.lastOutputPath = String(ev.outPath || "");
                            root.lastInSize = Number(ev.inSize) || (root.mainTab === 0 ? root.mediaSizeBytes : 0);
                            root.lastOutputSize = Number(ev.outSize) || 0;
                            root.errorText = "";
                            const cnt = Number(ev.count) || 0;
                            root.statusText = cnt > 1
                                ? ("Done: " + cnt + " files optimized")
                                : ("Done: " + root.baseName(root.lastOutputPath));
                        } else if (ev.cancelled) {
                            root.statusText = "Cancelled";
                            root.errorText = "";
                        } else {
                            root.errorText = String(ev.error || "Task failed");
                            root.statusText = "";
                        }
                    }
                } catch (e) {}
            }
        }
        onExited: (exitCode) => {
            if (root.runningJob) {
                root.runningJob = false;
                if (exitCode !== 0 && root.errorText === "") {
                    root.errorText = "Process exited with code " + exitCode;
                }
            }
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: root.close()

        // Backdrop
        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: winBox.opacity
            visible: opacity > 0.001
            MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: root.close() }
        }

        // Main Window
        Rectangle {
            id: winBox
            property bool isMaximized: false
            width: Math.round(isMaximized ? Math.max(640, parent.width - 24) : Math.max(760, Math.min(1140, parent.width - 40)))
            height: Math.round(isMaximized ? Math.max(520, parent.height - 28) : Math.max(600, Math.min(840, parent.height - 48)))
            anchors.centerIn: parent
            Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            radius: root.rad22
            color: root.cPanelBg
            border.width: 1
            border.color: root.isDragHover ? root.cAccent : root.cBorder
            layer.enabled: winOpacityAnim.running || winScaleAnim.running

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : Theme.uiOpenScale
            Behavior on opacity {
                NumberAnimation { id: winOpacityAnim; duration: Theme.uiPerfMode ? 0 : root.dur(170); easing.type: Theme.uiEaseStd }
            }
            Behavior on scale {
                NumberAnimation { id: winScaleAnim; duration: Theme.uiPerfMode ? 0 : root.dur(210); easing.type: Theme.uiEaseEmph; easing.overshoot: Theme.uiOvershoot * 0.5 }
            }

            MouseArea { anchors.fill: parent; hoverEnabled: false }

            // Smart whole-window DropArea (Video/Audio, Images batch, PDF/MD/Typst, HTTP URLs)
            DropArea {
                anchors.fill: parent
                z: 40
                onEntered: (drag) => {
                    if (drag.hasUrls || drag.hasText) {
                        root.isDragHover = true;
                        drag.acceptProposedAction();
                    }
                }
                onExited: root.isDragHover = false
                onDropped: (drop) => {
                    root.isDragHover = false;
                    if (drop.hasUrls && drop.urls.length > 0) {
                        let list = [];
                        for (let i = 0; i < drop.urls.length; i++) list.push(String(drop.urls[i]));
                        root.handleIncomingPaths(list);
                    } else if (drop.hasText && drop.text.trim() !== "") {
                        root.handleIncomingPaths([drop.text.trim()]);
                    }
                }
            }

            // Drag highlight overlay
            Rectangle {
                visible: root.isDragHover
                anchors.fill: parent
                z: 35
                radius: winBox.radius
                color: root.cAccent14
                border.width: 2
                border.color: root.cAccent

                Text {
                    anchors.centerIn: parent
                    text: "󰿎  Drop Video / Audio · Images · PDF / MD · URL"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: root.fDisplay
                    font.pixelSize: root.fs(15)
                    font.bold: true
                    color: root.cAccent
                }
            }

            // Lazy Manga chrome
            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.overlayVisible && root.sty.isManga && !Theme.uiPerfMode
                asynchronous: true
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled && !Theme.uiPerfMode
                        accent: root.cAccent
                        radius: winBox.radius
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // MEDIALAB"
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12
                z: 2

                // 1. Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    WindowControls_UI {
                        styleModuleId: "medialab"
                        styleModuleTitle: "MediaLab"
                        isMaximized: winBox.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: winBox.isMaximized = !winBox.isMaximized
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: "MediaLab"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fDisplay
                            font.pixelSize: root.fs(16)
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            text: "VIDEO/AUDIO · BATCH IMAGES · PDF & DOCS · DOWNLOADER"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: root.fs(9)
                            color: root.cTextDim
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: Math.ceil(vaTxt.implicitWidth) + 16
                        radius: root.rad8
                        color: root.vaapiAvailable ? root.cSuccess14 : root.cElevated
                        border.width: 1
                        border.color: root.vaapiAvailable ? root.cSuccess40 : root.cBorder

                        Text {
                            id: vaTxt
                            anchors.centerIn: parent
                            text: root.vaapiAvailable ? "󰢮 VA-API" : "󰻠 CPU"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: root.fs(9)
                            font.bold: true
                            color: root.vaapiAvailable ? root.cSuccess : root.cTextDim
                        }
                    }
                }

                // 2. Top 4-Tab Switcher (GPU Translate iOS capsule, NO Liquid Glass)
                Rectangle {
                    id: mainTabTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: root.rad12
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder

                    readonly property real innerW: Math.max(4, width - 8)
                    readonly property real slotW: innerW / 4.0

                    Rectangle {
                        y: 4
                        height: parent.height - 8
                        width: Math.max(0, mainTabTrack.slotW)
                        radius: root.rad8
                        color: root.cAccent
                        transform: Translate {
                            x: 4 + root.mainTab * mainTabTrack.slotW
                            Behavior on x {
                                enabled: root.allowAnims
                                NumberAnimation {
                                    duration: root.dur(240)
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 0.72
                                }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 0

                        Repeater {
                            model: root.mainTabs
                            delegate: Item {
                                id: mtBtn
                                required property var modelData
                                readonly property bool sel: root.mainTab === modelData.idx
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                scale: mtMa.pressed ? 0.94 : 1.0
                                Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.dur(170); easing.type: Easing.OutBack } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: mtBtn.modelData.icon
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: root.fs(11)
                                        color: mtBtn.sel ? root.cOnAccent : root.cTextDim
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: mtBtn.modelData.title
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fDisplay
                                        font.pixelSize: root.fs(11)
                                        font.bold: true
                                        color: mtBtn.sel ? root.cOnAccent : root.cText
                                    }
                                }
                                MouseArea {
                                    id: mtMa
                                    anchors.fill: parent
                                    enabled: !root.runningJob
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.mainTab = mtBtn.modelData.idx
                                }
                            }
                        }
                    }
                }

                // 3. Strictly Lazy Tab Hosts (0% idle overhead for inactive tabs)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.mainTab === 0
                        visible: active
                        sourceComponent: Component {
                            MediaVideoTab_UI { host: root; keyFocusTarget: keyCatcher }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.mainTab === 1
                        visible: active
                        sourceComponent: Component {
                            MediaImageTab_UI { host: root; keyFocusTarget: keyCatcher }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.mainTab === 2
                        visible: active
                        sourceComponent: Component {
                            MediaPdfTab_UI { host: root; keyFocusTarget: keyCatcher }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.mainTab === 3
                        visible: active
                        sourceComponent: Component {
                            MediaDownloadTab_UI { host: root; keyFocusTarget: keyCatcher }
                        }
                    }
                }

                // 4. Unified Progress & Status Bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: progCol.implicitHeight + 16
                    radius: root.rad12
                    color: root.errorText !== "" ? root.cDanger14 : root.cCard
                    border.width: 1
                    border.color: root.errorText !== "" ? root.cDanger40 : (root.lastOutputPath !== "" ? root.cSuccess40 : root.cBorder)

                    ColumnLayout {
                        id: progCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.errorText !== ""
                                      ? root.errorText
                                      : (root.statusText !== "" ? root.statusText : "Drop any media, image, PDF, doc, or URL — then click Start")
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: root.fs(10)
                                font.bold: root.errorText !== "" || root.lastOutputPath !== ""
                                color: root.errorText !== "" ? root.cDanger : (root.lastOutputPath !== "" ? root.cSuccess : root.cText)
                            }

                            Text {
                                visible: root.lastOutputSize > 0
                                text: (root.lastInSize > 0 ? (root.fmtBytes(root.lastInSize) + " → ") : "") + root.fmtBytes(root.lastOutputSize) + (root.savingsLabel() !== "" ? (" " + root.savingsLabel()) : "")
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: root.cSuccess
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6
                            radius: 3
                            color: root.cTrackBg
                            clip: true

                            Rectangle {
                                height: parent.height
                                width: Math.round(parent.width * (root.progressPct / 100.0))
                                radius: 3
                                color: root.errorText !== "" ? root.cDanger : (root.progressPct >= 100 ? root.cSuccess : root.cAccent)
                                Behavior on width {
                                    enabled: root.allowAnims
                                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }
                }

                // 5. Footer Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        visible: root.mainTab === 0 || root.mainTab === 3
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: Math.ceil(mpvTxt.implicitWidth) + 22
                        radius: root.rad10
                        color: root.cElevated
                        border.width: 1
                        border.color: mpvMa.containsMouse ? root.cAccent : root.cBorder
                        opacity: (root.lastOutputPath !== "" || (root.mainTab === 0 && root.videoInputPath !== "")) ? 1.0 : 0.45
                        scale: mpvMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.dur(170); easing.type: Easing.OutBack } }

                        Text {
                            id: mpvTxt
                            anchors.centerIn: parent
                            text: "󰐊 Play in MPV"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: root.fs(10)
                            font.bold: true
                            color: root.cText
                        }
                        MouseArea {
                            id: mpvMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: root.lastOutputPath !== "" || (root.mainTab === 0 && root.videoInputPath !== "")
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.playInMpv()
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: Math.ceil(fldTxt.implicitWidth) + 22
                        radius: root.rad10
                        color: root.cElevated
                        border.width: 1
                        border.color: fldMa.containsMouse ? root.cAccent : root.cBorder
                        scale: fldMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.dur(170); easing.type: Easing.OutBack } }

                        Text {
                            id: fldTxt
                            anchors.centerIn: parent
                            text: "󰉋 Open Folder"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: root.fs(10)
                            font.bold: true
                            color: root.cText
                        }
                        MouseArea {
                            id: fldMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openOutputFolder()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: Math.max(118, Math.ceil(stTxt.implicitWidth) + 28)
                        radius: root.rad10
                        color: root.runningJob ? root.cDanger : root.cAccent
                        opacity: root.canStartCurrentTab() ? 1.0 : 0.45
                        scale: stMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.dur(170); easing.type: Easing.OutBack } }
                        Behavior on color { enabled: root.allowAnims; ColorAnimation { duration: root.dur(140) } }

                        Text {
                            id: stTxt
                            anchors.centerIn: parent
                            text: root.runningJob ? "󰜺 Cancel" : "󰐌 Start"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: root.fs(11)
                            font.bold: true
                            color: root.runningJob ? "#FFFFFF" : root.cOnAccent
                        }
                        MouseArea {
                            id: stMa
                            anchors.fill: parent
                            enabled: root.canStartCurrentTab()
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.runningJob ? root.cancelJob() : root.startCurrentTab()
                        }
                    }
                }
            }
        }
    }
}

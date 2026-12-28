// =========================================================================
// [UX] DEVX STYLE SLOT — Safe Drop-in QML Override & Isolation Wrapper
// Switches between Theme.styleOverrideUrl(slotName) and defaultComponent/Source.
// Supports lazy slots (`when: false`), Concept Pack isolation (`strict` / `inherit`
// via Theme.isSlotEnabled), anti-lockout protection (Settings, LockScreen, Power),
// and automatic fallback + error reporting on Loader.Error. Zero timers, 0% idle CPU.
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Loader {
    id: slotLoader

    property string slotName: ""
    property Component defaultComponent: null
    property url defaultSource: ""
    property var slotProps: ({})
    property bool when: true
    property bool allowDisable: true

    property bool _overrideFailed: false
    property string _activeTarget: ""
    property bool _swapping: false
    property int _syncGen: 0

    readonly property bool slotEnabled: {
        const _id = Theme.uiStyleId;
        const _r = Theme.stylePacksRev;
        return (!allowDisable || slotName === "") ? true : Theme.isSlotEnabled(slotName);
    }
    readonly property bool slotDisabled: !slotEnabled
    readonly property string overrideUrl: {
        const _id = Theme.uiStyleId;
        const _r = Theme.stylePacksRev;
        const ovs = Theme.activeStyleOverrides;
        if (slotName === "" || !ovs || typeof ovs !== "object") return "";
        const u = ovs[slotName];
        if (typeof u !== "string" || !u.startsWith("file://")) return "";
        // Резолвим через ту же URL-схему, что и shell.qml (Qt.resolvedUrl),
        // чтобы import "../../../../services" и "../../../../theme" в overrides/
        // попадали в единые синглтоны SystemState/Theme без дублирования!
        const marker = "/styles/";
        const idx = u.indexOf(marker);
        if (idx >= 0) {
            return String(Qt.resolvedUrl("../../styles/" + u.slice(idx + marker.length)));
        }
        return u;
    }
    readonly property bool usingOverride: overrideUrl !== "" && !_overrideFailed

    active: when && slotEnabled && !_swapping

    function _hasSlotProps(): bool {
        return Boolean(slotProps && typeof slotProps === "object" && Object.keys(slotProps).length > 0);
    }

    function _applySlotProps(): void {
        if (!item || !_hasSlotProps()) return;
        const ks = Object.keys(slotProps);
        for (let i = 0; i < ks.length; i++) {
            const k = ks[i];
            if (item[k] !== undefined) item[k] = slotProps[k];
        }
    }

    function _desiredTargetKey(): string {
        const ov = overrideUrl;
        if (ov !== "" && !_overrideFailed) return "ov:" + ov;
        if (defaultComponent !== null) return "comp";
        if (String(defaultSource) !== "") return "src:" + String(defaultSource);
        return "";
    }

    function _unloadSlot(): void {
        _activeTarget = "";
        source = "";
        sourceComponent = null;
    }

    function _mountTarget(): void {
        if (!when || !slotEnabled || _swapping) {
            _unloadSlot();
            return;
        }
        const ov = overrideUrl;
        const useOv = (ov !== "" && !_overrideFailed);
        if (useOv) {
            const key = "ov:" + ov;
            if (_activeTarget === key) return;
            _activeTarget = key;
            sourceComponent = null;
            if (_hasSlotProps()) setSource(ov, slotProps);
            else source = ov;
        } else if (defaultComponent !== null) {
            if (_activeTarget === "comp") return;
            _activeTarget = "comp";
            source = "";
            sourceComponent = defaultComponent;
        } else if (String(defaultSource) !== "") {
            const ds = String(defaultSource);
            const key = "src:" + ds;
            if (_activeTarget === key) return;
            _activeTarget = key;
            sourceComponent = null;
            if (_hasSlotProps()) setSource(defaultSource, slotProps);
            else source = defaultSource;
        }
    }

    function _syncSource(): void {
        if (!when || !slotEnabled) {
            _syncGen += 1;
            _swapping = false;
            _unloadSlot();
            return;
        }
        const desired = _desiredTargetKey();
        if (desired === "") {
            _unloadSlot();
            return;
        }
        if (_activeTarget === desired && !_swapping) return;

        // Если уже смонтирован другой источник (например, override Bar <-> default Bar),
        // делаем чистую двухфазную замену через active=false + Qt.callLater, чтобы
        // QQuickLoader сбросил внутренний state и Wayland PanelWindow успел отцепиться.
        if (item !== null || _activeTarget !== "") {
            const gen = ++_syncGen;
            _swapping = true;
            _unloadSlot();
            Qt.callLater(function() {
                if (gen !== slotLoader._syncGen) return;
                slotLoader._swapping = false;
                slotLoader._mountTarget();
            });
            return;
        }

        _swapping = false;
        _mountTarget();
    }

    onOverrideUrlChanged: {
        _overrideFailed = false;
        if (slotName !== "") Theme.clearStyleError(slotName);
        _syncSource();
    }

    onSlotEnabledChanged: {
        if (!slotEnabled) {
            _syncGen += 1;
            _swapping = false;
            _unloadSlot();
            if (slotName !== "") Theme.clearStyleError(slotName);
        } else if (when) {
            _syncSource();
        }
    }

    onWhenChanged: {
        if (when && slotEnabled) _syncSource();
        else {
            _syncGen += 1;
            _swapping = false;
            _unloadSlot();
        }
    }

    onDefaultComponentChanged: if (!usingOverride) { _syncSource(); }
    onDefaultSourceChanged: if (!usingOverride) { _syncSource(); }

    Connections {
        target: Theme
        function onStylePackChanged(): void {
            slotLoader._overrideFailed = false;
            slotLoader._syncSource();
        }
    }

    onStatusChanged: {
        if (status === Loader.Error && usingOverride) {
            const shortFile = overrideUrl.split("/").slice(-2).join("/");
            const errMsg = "Failed to load " + shortFile + " (fallback active)";
            console.warn("[StyleSlot_UX] " + slotName + ": " + errMsg);
            if (slotName !== "") Theme.reportStyleError(slotName, errMsg);
            _overrideFailed = true;
            _activeTarget = "";
            _syncSource();
        } else if (status === Loader.Ready) {
            if (usingOverride && slotName !== "") Theme.clearStyleError(slotName);
            _applySlotProps();
        }
    }

    Component.onCompleted: _syncSource()
}

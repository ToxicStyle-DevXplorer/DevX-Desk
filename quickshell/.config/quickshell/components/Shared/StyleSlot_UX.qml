// =========================================================================
// [UX] DEVX STYLE SLOT — Safe Drop-in QML Override Wrapper
// Switches between Theme.styleOverrideUrl(slotName) and defaultComponent/Source.
// Automatically falls back to default on Loader.Error so broken packs never
// break the desktop. Zero timers, 0% idle CPU.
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

    property bool _overrideFailed: false
    property string _activeTarget: ""

    readonly property string overrideUrl: slotName !== "" ? Theme.styleOverrideUrl(slotName) : ""
    readonly property bool usingOverride: overrideUrl !== "" && !_overrideFailed

    function _applySlotProps(): void {
        if (!item || !slotProps || typeof slotProps !== "object") return;
        const ks = Object.keys(slotProps);
        for (let i = 0; i < ks.length; i++) {
            const k = ks[i];
            if (item[k] !== undefined) item[k] = slotProps[k];
        }
    }

    function _syncSource(): void {
        if (!active) return;
        if (usingOverride) {
            if (_activeTarget === "ov:" + overrideUrl) return;
            _activeTarget = "ov:" + overrideUrl;
            sourceComponent = null;
            setSource(overrideUrl, slotProps && typeof slotProps === "object" ? slotProps : ({}));
        } else if (defaultComponent !== null) {
            if (_activeTarget === "comp") return;
            _activeTarget = "comp";
            source = "";
            sourceComponent = defaultComponent;
        } else if (String(defaultSource) !== "") {
            const ds = String(defaultSource);
            if (_activeTarget === "src:" + ds) return;
            _activeTarget = "src:" + ds;
            sourceComponent = null;
            setSource(defaultSource, slotProps && typeof slotProps === "object" ? slotProps : ({}));
        }
    }

    onOverrideUrlChanged: {
        _overrideFailed = false;
        _syncSource();
    }

    onActiveChanged: {
        if (active) _syncSource();
        else _activeTarget = "";
    }

    onDefaultComponentChanged: if (!usingOverride) { _activeTarget = ""; _syncSource(); }
    onDefaultSourceChanged: if (!usingOverride) { _activeTarget = ""; _syncSource(); }

    onStatusChanged: {
        if (status === Loader.Error && usingOverride) {
            console.warn("[StyleSlot_UX] Failed to load override for slot '" + slotName + "' (" + overrideUrl + ") — falling back to default.");
            _overrideFailed = true;
            _activeTarget = "";
            _syncSource();
        } else if (status === Loader.Ready) {
            _applySlotProps();
        }
    }

    Component.onCompleted: _syncSource()
}

pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property bool editMode: false
    property var widgets: []
    property var templates: []

    readonly property string layoutPath: Quickshell.env("HOME") + "/.config/quickshell/config/layout.json"
    readonly property string registryPath: Quickshell.env("HOME") + "/.config/quickshell/config/registry.json"

    property FileView registryFile: FileView {
        path: root.registryPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.templates = JSON.parse(text()).templates || [];
            } catch (e) {
                console.error("[LayoutManager] Ошибка registry.json:", e);
            }
        }
    }

    property FileView layoutFile: FileView {
        path: root.layoutPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.widgets = JSON.parse(text()).widgets || [];
            } catch (e) {
                console.error("[LayoutManager] Ошибка layout.json:", e);
            }
        }
    }

    function templateFileFor(type) {
        for (let i = 0; i < templates.length; i++) {
            if (templates[i].type === type) return templates[i].file;
        }
        return "";
    }

    function addWidget(type) {
        let tpl = templates.find(t => t.type === type);
        if (!tpl) return;
        let next = widgets.slice();
        next.push({
            instanceId: "w_" + Date.now(),
            type: tpl.type,
            x: 64 + (next.length * 24) % 240,
            y: 112 + (next.length * 24) % 240,
            w: tpl.defaultW,
            h: tpl.defaultH
        });
        widgets = next;
        save();
    }

    function removeWidget(instanceId) {
        widgets = widgets.filter(w => w.instanceId !== instanceId);
        save();
    }

    function updatePosition(instanceId, newX, newY) {
        let next = widgets.slice();
        for (let i = 0; i < next.length; i++) {
            if (next[i].instanceId === instanceId) {
                next[i].x = newX;
                next[i].y = newY;
                break;
            }
        }
        widgets = next;
        save();
    }

    function save() {
        layoutFile.setText(JSON.stringify({ widgets: widgets }, null, 2));
    }
}

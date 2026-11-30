pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property color bgBase: "#060608"
    property color bgCard: "#0E0E12"
    property color bgElevated: "#17171E"
    property color borderDefault: "#25252E"
    property color borderActive: "#424250"
    property color textPrimary: "#F3F3F6"
    property color textSecondary: "#8B8B98"
    property color accentPrimary: "#E11D48"
    property color matrixOff: "#1E1E26"

    Behavior on bgBase { ColorAnimation { duration: root.animNormal } }
    Behavior on bgCard { ColorAnimation { duration: root.animNormal } }
    Behavior on bgElevated { ColorAnimation { duration: root.animNormal } }
    Behavior on borderDefault { ColorAnimation { duration: root.animNormal } }
    Behavior on borderActive { ColorAnimation { duration: root.animNormal } }
    Behavior on textPrimary { ColorAnimation { duration: root.animNormal } }
    Behavior on textSecondary { ColorAnimation { duration: root.animNormal } }
    Behavior on accentPrimary { ColorAnimation { duration: root.animNormal } }
    Behavior on matrixOff { ColorAnimation { duration: root.animNormal } }

    readonly property string fontDisplay: "JetBrainsMono Nerd Font"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property int radiusOuter: 18
    readonly property int radiusInner: 12
    readonly property int animFast: 160
    readonly property int animNormal: 260

    readonly property string colorsPath: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"

    property Timer reloadDebounce: Timer {
        interval: 80
        onTriggered: root.colorsFile.reload()
    }

    property FileView colorsFile: FileView {
        path: root.colorsPath
        watchChanges: true
        onFileChanged: root.reloadDebounce.restart()
        onLoaded: {
            let raw = text();
            if (!raw || raw.trim() === "") return;
            try {
                let c = JSON.parse(raw);
                if (c.bgBase) root.bgBase = c.bgBase;
                if (c.bgCard) root.bgCard = c.bgCard;
                if (c.bgElevated) root.bgElevated = c.bgElevated;
                if (c.borderDefault) root.borderDefault = c.borderDefault;
                if (c.borderActive) root.borderActive = c.borderActive;
                if (c.textPrimary) root.textPrimary = c.textPrimary;
                if (c.textSecondary) root.textSecondary = c.textSecondary;
                if (c.accentPrimary) root.accentPrimary = c.accentPrimary;
                if (c.matrixOff) root.matrixOff = c.matrixOff;
            } catch (e) {
                console.error("[Theme] Ошибка чтения colors.json:", e);
            }
        }
    }
}
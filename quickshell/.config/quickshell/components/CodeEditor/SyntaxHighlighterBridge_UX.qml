// =========================================================================
// [UX] SYNTAX HIGHLIGHTER BRIDGE — Optional org.kde.syntaxhighlighting Loader
// Loaded dynamically via Loader in EditorCanvas.qml so missing kf6 package
// never breaks Quickshell startup.
// =========================================================================
import QtQuick
import org.kde.syntaxhighlighting
import "../../services"

Item {
    id: bridge
    visible: false

    property var targetEdit: null
    property string fileName: ""
    property string manualLanguage: ""
    property string themeName: "auto"
    property bool isDark: true

    readonly property var resolvedDefinition: {
        if (manualLanguage && manualLanguage !== "" && manualLanguage !== "Auto" && manualLanguage !== "Normal") {
            return Repository.definitionForName(manualLanguage);
        }
        if (fileName && fileName !== "") {
            let def = Repository.definitionForFileName(fileName);
            if (def && def.name && def.name !== "") return def;
        }
        return Repository.definitionForName("Normal");
    }

    readonly property var resolvedTheme: {
        if (themeName && themeName !== "" && themeName !== "auto") {
            let t = Repository.theme(themeName);
            if (t && t.name && t.name !== "") return t;
        }
        return Repository.defaultTheme(isDark ? Repository.DarkTheme : Repository.LightTheme);
    }

    SyntaxHighlighter {
        id: highlighter
        textEdit: bridge.targetEdit
        definition: bridge.resolvedDefinition
        theme: bridge.resolvedTheme
    }

    Component.onCompleted: {
        EditorService.syntaxHighlightingAvailable = true;
        let tNames = [];
        try {
            let ts = Repository.themes;
            for (let i = 0; i < ts.length; i++) {
                if (ts[i] && ts[i].name) tNames.push(ts[i].name);
            }
            tNames.sort();
        } catch (e) {}
        EditorService.availableSyntaxThemes = tNames;

        let dNames = [];
        try {
            let ds = Repository.definitions;    
            for (let i = 0; i < ds.length; i++) {
                if (ds[i] && ds[i].name) dNames.push(ds[i].name);
            }
            dNames.sort();
        } catch (e) {}
        EditorService.availableSyntaxDefs = dNames;
    }
}
import QtQuick
import Quickshell
import "theme"
import "components"
import "components/Bar"
import "components/island"

ShellRoot {
    Bar {}
    MainIsland {}
    Osd {}
    // Notifications {}
    WallpaperPicker {}
    ControlCenter {}
    Dashboard {}
    PowerMenu {}
}

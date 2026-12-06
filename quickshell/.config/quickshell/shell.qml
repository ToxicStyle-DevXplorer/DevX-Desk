import QtQuick
import Quickshell
import "theme"
import "services"
import "components/Bar"
import "components/island"
import "components/Telemetry"
import "components/ControlCenter"
import "components/Power"
import "components/LockScreen"
import "components/Wallpaper"
import "components/Shared"

ShellRoot {
    Bar {}
    MainIsland {}
    WallpaperPicker {}
    ControlCenter {}
    Dashboard {}
    PowerMenu {}
    LockScreen {}
}

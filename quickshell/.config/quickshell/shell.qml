import QtQuick
import Quickshell
import "theme"
import "components"

ShellRoot {
    Bar {}
    Osd {}
    Notifications {}    
    property var activeTheme: Theme
}

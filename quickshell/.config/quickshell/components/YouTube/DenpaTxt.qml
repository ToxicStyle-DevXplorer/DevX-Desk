pragma ComponentBehavior: Bound
import QtQuick

Text {
    id: t
    required property var rootRef
    color: t.rootRef.fg
    font.family: t.rootRef.fontUi
    font.pixelSize: t.rootRef.fs(13)
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}

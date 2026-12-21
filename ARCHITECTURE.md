import QtQuick
import QtQuick.Window



Rectangle{
    id: btn 
    property int clickCount: 1
    property bool actionClick: false

    color: "#414044"
    width: 100
    height: 100 
    radius: 12
    
    Item{
        width: parent.width * 0.5
        height: parent.height * 0.5
        color: "blue"

    }

    Text {
        text: "Click"
    
    }

    MouseArea{

    }
    
}
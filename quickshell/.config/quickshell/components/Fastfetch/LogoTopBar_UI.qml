// =========================================================================
// [UI] DEVX FASTFETCH — TOP CONTROL, SEARCH & FILTER BAR
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell

RowLayout {
    id: topBarRoot
    required property var host
    property int gridCols: 3
    property alias searchBox: searchBox

    Layout.fillWidth: true
    spacing: 8

    component TopActionPill: Rectangle {
        id: tap
        property bool isDanger: false
        property color hoverBg: isDanger ? topBarRoot.host.cDanger22 : topBarRoot.host.cAccent18
        property color hoverBorder: isDanger ? topBarRoot.host.cDanger : topBarRoot.host.accent
        readonly property bool hovered: tapMa.containsMouse
        signal triggered()

        Layout.preferredHeight: 38
        radius: topBarRoot.host.rad19
        color: hovered ? hoverBg : topBarRoot.host.cPillBg
        border.width: 1
        border.color: hovered ? hoverBorder : topBarRoot.host.cText08
        scale: tapMa.pressed ? (isDanger ? 0.92 : 0.94) : 1.0
        Behavior on color { enabled: topBarRoot.host.animActive; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on scale { enabled: topBarRoot.host.animActive; NumberAnimation { duration: topBarRoot.host.dur(110) } }

        MouseArea {
            id: tapMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tap.triggered()
        }
    }

    // Заголовок + счётчик
    Rectangle {
        Layout.preferredWidth: Math.round(titleRow.implicitWidth + 24)
        Layout.preferredHeight: 38
        radius: topBarRoot.host.rad19
        color: topBarRoot.host.cAccent15
        border.width: 1
        border.color: topBarRoot.host.cAccent35

        Row {
            id: titleRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf120"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontMono
                font.pixelSize: topBarRoot.host.fs13
                color: topBarRoot.host.accent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Fastfetch Stage"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontUi
                font.pixelSize: topBarRoot.host.fs12
                font.bold: true
                color: topBarRoot.host.cText
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(countTxt.implicitWidth + 12)
                height: 20
                radius: topBarRoot.host.rad10
                color: topBarRoot.host.accent
                Text {
                    id: countTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: String(topBarRoot.host.filteredLogos.length)
                    textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontUi
                    font.pixelSize: topBarRoot.host.fs10
                    font.bold: true
                    color: topBarRoot.host.cOnAccent
                }
            }
        }
    }

    // Единая капсула вкладок All / Static / Animated со скользящим GPU-индикатором
    Rectangle {
        id: filterPill
        readonly property var filterTabs: [
            { id: "all",    label: "All",      icon: "" },
            { id: "static", label: "Static",   icon: "\uf03e" },
            { id: "anim",   label: "Animated", icon: "\uf03d" }
        ]
        readonly property int activeTabIndex: topBarRoot.host.filterMode === "static" ? 1 : (topBarRoot.host.filterMode === "anim" ? 2 : 0)

        Layout.preferredWidth: Math.round(tabsRow.implicitWidth + 8)
        Layout.preferredHeight: 38
        radius: topBarRoot.host.rad19
        color: topBarRoot.host.cPillBg
        border.width: 1
        border.color: topBarRoot.host.cText08

        Rectangle {
            id: slidingTabBg
            x: 0
            y: 4
            width: 82
            height: 30
            radius: topBarRoot.host.rad15
            color: topBarRoot.host.accent

            transform: Translate {
                x: 4 + filterPill.activeTabIndex * 84
                Behavior on x {
                    enabled: topBarRoot.host.animActive
                    SpringAnimation { spring: 5.5; damping: 0.36; mass: 0.55 }
                }
            }
        }

        Row {
            id: tabsRow
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: filterPill.filterTabs
                delegate: Item {
                    id: tabItem
                    required property var modelData
                    required property int index
                    readonly property bool active: topBarRoot.host.filterMode === modelData.id
                    width: 82
                    height: 30

                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            visible: tabItem.modelData.icon !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: tabItem.modelData.icon
                            textFormat: Text.PlainText
                            font.family: topBarRoot.host.fontMono
                            font.pixelSize: topBarRoot.host.fs10
                            color: tabItem.active ? topBarRoot.host.cOnAccent : topBarRoot.host.cTextDim
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tabItem.modelData.label
                            textFormat: Text.PlainText
                            font.family: topBarRoot.host.fontUi
                            font.pixelSize: topBarRoot.host.fs11
                            font.bold: tabItem.active
                            color: tabItem.active ? topBarRoot.host.cOnAccent : topBarRoot.host.cText
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            topBarRoot.host.filterMode = tabItem.modelData.id;
                            topBarRoot.host.selectedIdx = 0;
                        }
                    }
                }
            }
        }
    }

    // Поиск по коллекции (без цикла двустороннего биндинга)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 38
        radius: topBarRoot.host.rad19
        color: topBarRoot.host.cSearchBg
        border.width: searchBox.activeFocus ? 1.5 : 1
        border.color: searchBox.activeFocus ? topBarRoot.host.accent : topBarRoot.host.cText08
        Behavior on border.color { enabled: topBarRoot.host.animActive; ColorAnimation { duration: topBarRoot.host.dur(140) } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8

            Text {
                text: "\uf002"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontMono
                font.pixelSize: topBarRoot.host.fs12
                color: searchBox.activeFocus ? topBarRoot.host.accent : topBarRoot.host.cTextDim
            }

            TextInput {
                id: searchBox
                Layout.fillWidth: true
                focus: true
                selectByMouse: true
                font.family: topBarRoot.host.fontUi
                font.pixelSize: topBarRoot.host.fs12
                color: topBarRoot.host.cText
                clip: true
                onTextEdited: topBarRoot.host.searchQuery = text

                Connections {
                    target: topBarRoot.host
                    function onSearchQueryChanged() {
                        if (searchBox.text !== topBarRoot.host.searchQuery) {
                            searchBox.text = topBarRoot.host.searchQuery;
                        }
                    }
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Filter logos (/)"
                    textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontUi
                    font.pixelSize: topBarRoot.host.fs12
                    color: topBarRoot.host.cTextDim
                    opacity: 0.7
                    visible: searchBox.text === ""
                }

                Keys.onPressed: (event) => {
                    topBarRoot.host.handleGlobalKey(event, true);
                }
                Keys.onReturnPressed: {
                    if (topBarRoot.host.activeItem) topBarRoot.host.applyLogo(topBarRoot.host.activeItem);
                }
                Keys.onEnterPressed: {
                    if (topBarRoot.host.activeItem) topBarRoot.host.applyLogo(topBarRoot.host.activeItem);
                }
                Keys.onRightPressed: {
                    if (topBarRoot.host.filteredLogos.length > 0) {
                        topBarRoot.host.selectedIdx = Math.min(topBarRoot.host.filteredLogos.length - 1, topBarRoot.host.selectedIdx + 1);
                    }
                }
                Keys.onLeftPressed: {
                    if (topBarRoot.host.filteredLogos.length > 0) {
                        topBarRoot.host.selectedIdx = Math.max(0, topBarRoot.host.selectedIdx - 1);
                    }
                }
                Keys.onDownPressed: {
                    if (topBarRoot.host.filteredLogos.length > 0) {
                        topBarRoot.host.selectedIdx = Math.min(topBarRoot.host.filteredLogos.length - 1, topBarRoot.host.selectedIdx + topBarRoot.gridCols);
                    }
                }
                Keys.onUpPressed: {
                    if (topBarRoot.host.filteredLogos.length > 0) {
                        topBarRoot.host.selectedIdx = Math.max(0, topBarRoot.host.selectedIdx - topBarRoot.gridCols);
                    }
                }
            }

            Rectangle {
                visible: topBarRoot.host.searchQuery !== ""
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                radius: 10
                color: clrM.containsMouse ? topBarRoot.host.cAccent25 : topBarRoot.host.cText08
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "\uf00d"
                    textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontMono
                    font.pixelSize: topBarRoot.host.fs9
                    color: clrM.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cTextDim
                }
                MouseArea {
                    id: clrM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: topBarRoot.host.searchQuery = ""
                }
            }
        }
    }

    // Сортировка (NAME / NEWEST / SIZE)
    TopActionPill {
        id: sortBtn
        Layout.preferredWidth: 76
        hoverBg: topBarRoot.host.cAccent16
        onTriggered: {
            topBarRoot.host.sortMode = topBarRoot.host.sortMode === "name" ? "newest" : (topBarRoot.host.sortMode === "newest" ? "size" : "name");
            topBarRoot.host.selectedIdx = 0;
        }
        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: topBarRoot.host.sortMode.toUpperCase()
            textFormat: Text.PlainText
            font.family: topBarRoot.host.fontMono
            font.pixelSize: topBarRoot.host.fs10
            font.bold: true
            color: sortBtn.hovered ? topBarRoot.host.accent : topBarRoot.host.cText
        }
    }

    // Кнопка Paste из буфера обмена (Ctrl+V)
    TopActionPill {
        Layout.preferredWidth: Math.round(pasteTopRow.implicitWidth + 22)
        onTriggered: topBarRoot.host.smartPasteIntoLogos()
        Row {
            id: pasteTopRow
            anchors.centerIn: parent
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf0ea"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontMono
                font.pixelSize: topBarRoot.host.fs11
                color: topBarRoot.host.accent
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Paste"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontUi
                font.pixelSize: topBarRoot.host.fs12
                font.bold: true
                color: topBarRoot.host.cText
            }
        }
    }

    // Открыть папку logos в файловом менеджере
    TopActionPill {
        Layout.preferredWidth: 38
        onTriggered: {
            Quickshell.execDetached(["xdg-open", topBarRoot.host.logosDir]);
            Qt.quit();
        }
        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "\uf07c"
            textFormat: Text.PlainText
            font.family: topBarRoot.host.fontMono
            font.pixelSize: topBarRoot.host.fs12
            color: topBarRoot.host.accent
        }
    }

    // Закрыть окно
    TopActionPill {
        id: closeBtn
        Layout.preferredWidth: 38
        isDanger: true
        onTriggered: Qt.quit()
        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "\uf00d"
            textFormat: Text.PlainText
            font.family: topBarRoot.host.fontMono
            font.pixelSize: topBarRoot.host.fs13
            color: closeBtn.hovered ? topBarRoot.host.cDanger : topBarRoot.host.cText
        }
    }
}

// =========================================================================
// [UI] DEVX YOUTUBE — LEFT SOURCES, CHANNELS & SUBSCRIPTIONS SIDEBAR
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    id: sidebarRoot
    required property var host
    property var mainPanelRef: null
    property alias addChannelInput: addChannelInput

    readonly property var modeHeaders: ["SOURCES", "STREET INDEX", "ON AIR  /  LOCAL", "JUMP  /  棚", "SEOUL  /  웹툰"]
    readonly property var mixNavItems: ["Shuffle", "YouTube", "Anime", "Manga", "Manhwa"]
    readonly property var ytNavItems: ["Discover", "Following", "History", "Local MP4", "Street tags"]
    readonly property var animeNavItems: ["Trending", "月  Monday", "火  Tuesday", "水  Wednesday", "木  Thursday", "金  Friday", "土  Saturday", "日  Sunday"]
    readonly property var readerNavItems: ["Library", "Unread", "In progress", "Downloaded", "Browse"]
    readonly property var libFilterKeys: ["all", "unread", "inprogress", "downloaded", "browse"]

    visible: host.showSidebar && !host.expanded && (!mainPanelRef || mainPanelRef.width > 910)
    Layout.preferredWidth: 154
    Layout.maximumWidth: 154
    Layout.fillHeight: true
    spacing: 7

    DenpaTxt {
        rootRef: sidebarRoot.host
        text: sidebarRoot.modeHeaders[sidebarRoot.host.modeIndex] || "SOURCES"
        font.bold: true
        font.letterSpacing: 1.2
        opacity: 0.7
    }

    Repeater {
        model: sidebarRoot.host.modeIndex === 2
               ? sidebarRoot.animeNavItems
               : sidebarRoot.host.modeIndex >= 3
                 ? sidebarRoot.readerNavItems
                 : sidebarRoot.host.modeIndex === 1
                   ? sidebarRoot.ytNavItems
                   : sidebarRoot.mixNavItems
        DenpaChip {
            id: navChip
            rootRef: sidebarRoot.host
            required property string modelData
            required property int index
            label: navChip.modelData
            Layout.fillWidth: true
            paint: (sidebarRoot.host.modeIndex === 2 && sidebarRoot.host.weekday === navChip.index - 1)
                   || (sidebarRoot.host.modeIndex >= 3 && sidebarRoot.host.libraryFilter === sidebarRoot.libFilterKeys[navChip.index])
                   ? sidebarRoot.host.cPop45
                   : sidebarRoot.host.cFg06
            onClicked: {
                if (sidebarRoot.host.modeIndex === 0)
                    sidebarRoot.host.switchMode(sidebarRoot.host.modes[navChip.index]);
                else if (sidebarRoot.host.modeIndex === 2) {
                    sidebarRoot.host.weekday = navChip.index - 1;
                    sidebarRoot.host.clearSearch();
                    sidebarRoot.host.refresh("");
                } else if (sidebarRoot.host.modeIndex >= 3) {
                    sidebarRoot.host.extensionsOpen = false;
                    sidebarRoot.host.applyLibraryFilter(sidebarRoot.libFilterKeys[navChip.index], navChip.label);
                } else {
                    sidebarRoot.host.heading = navChip.label;
                    if (navChip.index === 0)
                        sidebarRoot.host.loadRecs(false);
                    if (navChip.index === 1)
                        sidebarRoot.host.loadFeed();
                    if (navChip.index === 2)
                        sidebarRoot.host.loadHistory();
                    if (navChip.index === 3)
                        sidebarRoot.host.loadLocal();
                    if (navChip.index === 4)
                        sidebarRoot.host.tagMode = !sidebarRoot.host.tagMode;
                }
            }
        }
    }

    // Категории Suwayomi
    Repeater {
        model: sidebarRoot.host.modeIndex >= 3 ? sidebarRoot.host.suwayomiCategories : []
        DenpaChip {
            id: catChip
            rootRef: sidebarRoot.host
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: 26
            label: (catChip.modelData.name || "Cat") + (catChip.modelData.downloadedCount > 0 ? (" ⬇" + catChip.modelData.downloadedCount) : "")
            paint: sidebarRoot.host.selectedCategoryId === String(catChip.modelData.id) ? sidebarRoot.host.cPop42 : sidebarRoot.host.cFg06
            onClicked: {
                sidebarRoot.host.extensionsOpen = false;
                sidebarRoot.host.applyCategoryFilter(catChip.modelData);
            }
        }
    }

    DenpaChip {
        rootRef: sidebarRoot.host
        visible: sidebarRoot.host.modeIndex >= 3
        Layout.fillWidth: true
        label: sidebarRoot.host.extensionUpdatesCount > 0 ? ("Extensions (" + sidebarRoot.host.extensionUpdatesCount + ")") : "Extensions"
        paint: sidebarRoot.host.extensionsOpen ? sidebarRoot.host.cPop42 : sidebarRoot.host.cFg06
        onClicked: sidebarRoot.host.extensionsOpen = !sidebarRoot.host.extensionsOpen
    }

    // Индикатор очереди загрузок Suwayomi
    Rectangle {
        visible: sidebarRoot.host.modeIndex >= 3 && sidebarRoot.host.downloadQueueCount > 0
        Layout.fillWidth: true
        Layout.preferredHeight: 26
        radius: 5
        color: sidebarRoot.host.cPop16
        border.width: 1
        border.color: sidebarRoot.host.cPop45
        DenpaTxt {
            rootRef: sidebarRoot.host
            anchors.centerIn: parent
            width: parent.width - 10
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 10
            font.bold: true
            text: "⬇ Queue: " + sidebarRoot.host.downloadQueueCount
        }
    }

    DenpaChip {
        rootRef: sidebarRoot.host
        visible: sidebarRoot.host.modeIndex === 1 && sidebarRoot.host.activeTab === "history"
        label: "Clear history"
        Layout.fillWidth: true
        onClicked: sidebarRoot.host.clearHistory()
    }

    Repeater {
        model: sidebarRoot.host.tagMode && sidebarRoot.host.modeIndex === 1 ? sidebarRoot.host.youtubeTags : []
        DenpaChip {
            id: ytTagChip
            rootRef: sidebarRoot.host
            required property string modelData
            Layout.fillWidth: true
            label: ytTagChip.modelData
            onClicked: {
                sidebarRoot.host.setSearchText(ytTagChip.label);
                sidebarRoot.host.runSearch(ytTagChip.label);
            }
        }
    }

    TextField {
        id: addChannelInput
        visible: sidebarRoot.host.modeIndex === 1 && !sidebarRoot.host.tagMode
        Layout.fillWidth: true
        selectByMouse: true
        placeholderText: "+ @channel"
        onAccepted: sidebarRoot.host.addSubscription(text)
    }

    ListView {
        id: subsListView
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 4
        reuseItems: true
        pixelAligned: true
        boundsBehavior: Flickable.StopAtBounds
        model: sidebarRoot.host.modeIndex === 1 && !sidebarRoot.host.tagMode ? sidebarRoot.host.subsList : []
        delegate: RowLayout {
            id: subRow
            required property var modelData
            width: subsListView.width
            DenpaChip {
                rootRef: sidebarRoot.host
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                label: subRow.modelData.title || subRow.modelData.name || ""
                onClicked: sidebarRoot.host.loadChannel(subRow.modelData)
            }
            DenpaChip {
                rootRef: sidebarRoot.host
                label: "−"
                onClicked: sidebarRoot.host.removeSubscription(subRow.modelData.id)
            }
        }
    }

    DenpaChip {
        rootRef: sidebarRoot.host
        visible: sidebarRoot.host.modeIndex === 1
        Layout.fillWidth: true
        label: "Open / " + sidebarRoot.host.cookieBrowser
        onClicked: sidebarRoot.host.cycleBrowser()
    }

    DenpaTxt {
        rootRef: sidebarRoot.host
        text: "SHIBUYA POP"
        font.bold: true
        opacity: 0.4
        font.letterSpacing: 2
    }
}

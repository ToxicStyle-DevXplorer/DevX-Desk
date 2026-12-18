// =========================================================================
// [UI] DEVX YOUTUBE — LEFT SOURCES, CHANNELS & SUBSCRIPTIONS SIDEBAR
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

                    ColumnLayout {
    required property var host
    readonly property var root: host
    property var mainPanelRef: null
    readonly property var mainPanel: mainPanelRef
                        visible: root.showSidebar && !root.expanded && mainPanel.width > 910
                        Layout.preferredWidth: 154
                        Layout.maximumWidth: 154
                        Layout.fillHeight: true
                        spacing: 7
                        DenpaTxt {
                    rootRef: root
                            text: ["SOURCES", "STREET INDEX", "ON AIR  /  LOCAL", "JUMP  /  棚", "SEOUL  /  웹툰"][root.modeIndex]
                            font.bold: true
                            font.letterSpacing: 1.2
                            opacity: 0.7
                        }
                        Repeater {
                            model: root.modeIndex === 2 ? ["Trending", "月  Monday", "火  Tuesday", "水  Wednesday", "木  Thursday", "金  Friday", "土  Saturday", "日  Sunday"] : root.modeIndex >= 3 ? ["Library", "Unread", "In progress"] : root.modeIndex === 1 ? ["Discover", "Following", "History", "Local MP4", "Street tags"] : ["Shuffle", "YouTube", "Anime", "Manga", "Manhwa"]
                            DenpaChip {
                    rootRef: root
                                required property string modelData
                                required property int index
                                label: modelData
                                Layout.fillWidth: true
                                paint: root.modeIndex === 2 && root.weekday === index - 1 ? Qt.alpha(root.pop, 0.45) : Qt.alpha(root.fg, 0.065)
                                onClicked: {
                                    if (root.modeIndex === 0)
                                        root.switchMode(root.modes[index]);
                                    else if (root.modeIndex === 2) {
                                        root.weekday = index - 1;
                                        searchInput.clear();
                                        root.refresh("");
                                    } else if (root.modeIndex >= 3) {
                                        if (!index)
                                            root.refresh("");
                                        else {
                                            root.videosList = (root.modeCache[root.mediaUniverse] || []).filter(v => index === 1 ? v.unread > 0 : v.progress > 0 && v.progress < 1);
                                            root.currentIndex = root.videosList.length ? 0 : -1;
                                            root.heading = label;
                                        }
                                    } else {
                                        root.heading = label;
                                        if (index === 0)
                                            root.loadRecs(false);
                                        if (index === 1)
                                            root.loadFeed();
                                        if (index === 2)
                                            root.loadHistory();
                                        if (index === 3)
                                            root.loadLocal();
                                        if (index === 4)
                                            root.tagMode = !root.tagMode;
                                    }
                                }
                            }
                        }
                        DenpaChip {
                    rootRef: root
                            visible: root.modeIndex === 1 && root.activeTab === "history"
                            label: "Clear history"
                            Layout.fillWidth: true
                            onClicked: root.clearHistory()
                        }
                        Repeater {
                            model: root.tagMode && root.modeIndex === 1 ? ["#TECH", "#GAMING", "#MUSIC", "#DEV"] : []
                            DenpaChip {
                    rootRef: root
                                required property string modelData
                                Layout.fillWidth: true
                                label: modelData
                                onClicked: {
                                    searchInput.text = label;
                                    root.runSearch(label);
                                }
                            }
                        }
                        TextField {
                            id: addChannelInput
                            visible: root.modeIndex === 1 && !root.tagMode
                            Layout.fillWidth: true
                            placeholderText: "+ @channel"
                            onAccepted: root.addSubscription(text)
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: root.modeIndex === 1 && !root.tagMode ? root.subsList : []
                            delegate: RowLayout {
                                required property var modelData
                                width: ListView.view.width
                                DenpaChip {
                    rootRef: root
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    label: parent.modelData.title || parent.modelData.name
                                    onClicked: root.loadChannel(parent.modelData)
                                }
                                DenpaChip {
                    rootRef: root
                                    label: "−"
                                    onClicked: root.removeSubscription(parent.modelData.id)
                                }
                            }
                        }
                        DenpaChip {
                    rootRef: root
                            visible: root.modeIndex === 1
                            Layout.fillWidth: true
                            label: "Open / " + root.cookieBrowser
                            onClicked: root.cycleBrowser()
                        }
                        DenpaTxt {
                    rootRef: root
                            text: "SHIBUYA POP"
                            font.bold: true
                            opacity: 0.4
                            font.letterSpacing: 2
                        }
                    }


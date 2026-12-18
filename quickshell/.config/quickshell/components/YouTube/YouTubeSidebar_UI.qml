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
    property var mainPanelRef: null
                        visible: host.showSidebar && !host.expanded && mainPanelRef.width > 910
                        Layout.preferredWidth: 154
                        Layout.maximumWidth: 154
                        Layout.fillHeight: true
                        spacing: 7
                        DenpaTxt {
                    rootRef: host
                            text: ["SOURCES", "STREET INDEX", "ON AIR  /  LOCAL", "JUMP  /  棚", "SEOUL  /  웹툰"][host.modeIndex]
                            font.bold: true
                            font.letterSpacing: 1.2
                            opacity: 0.7
                        }
                        Repeater {
                            model: host.modeIndex === 2 ? ["Trending", "月  Monday", "火  Tuesday", "水  Wednesday", "木  Thursday", "金  Friday", "土  Saturday", "日  Sunday"] : host.modeIndex >= 3 ? ["Library", "Unread", "In progress"] : host.modeIndex === 1 ? ["Discover", "Following", "History", "Local MP4", "Street tags"] : ["Shuffle", "YouTube", "Anime", "Manga", "Manhwa"]
                            DenpaChip {
                    rootRef: host
                                required property string modelData
                                required property int index
                                label: modelData
                                Layout.fillWidth: true
                                paint: host.modeIndex === 2 && host.weekday === index - 1 ? Qt.alpha(host.pop, 0.45) : Qt.alpha(host.fg, 0.065)
                                onClicked: {
                                    if (host.modeIndex === 0)
                                        host.switchMode(host.modes[index]);
                                    else if (host.modeIndex === 2) {
                                        host.weekday = index - 1;
                                        searchInput.clear();
                                        host.refresh("");
                                    } else if (host.modeIndex >= 3) {
                                        if (!index)
                                            host.refresh("");
                                        else {
                                            host.videosList = (host.modeCache[host.mediaUniverse] || []).filter(v => index === 1 ? v.unread > 0 : v.progress > 0 && v.progress < 1);
                                            host.currentIndex = host.videosList.length ? 0 : -1;
                                            host.heading = label;
                                        }
                                    } else {
                                        host.heading = label;
                                        if (index === 0)
                                            host.loadRecs(false);
                                        if (index === 1)
                                            host.loadFeed();
                                        if (index === 2)
                                            host.loadHistory();
                                        if (index === 3)
                                            host.loadLocal();
                                        if (index === 4)
                                            host.tagMode = !host.tagMode;
                                    }
                                }
                            }
                        }
                        DenpaChip {
                    rootRef: host
                            visible: host.modeIndex === 1 && host.activeTab === "history"
                            label: "Clear history"
                            Layout.fillWidth: true
                            onClicked: host.clearHistory()
                        }
                        Repeater {
                            model: host.tagMode && host.modeIndex === 1 ? ["#TECH", "#GAMING", "#MUSIC", "#DEV"] : []
                            DenpaChip {
                    rootRef: host
                                required property string modelData
                                Layout.fillWidth: true
                                label: modelData
                                onClicked: {
                                    searchInput.text = label;
                                    host.runSearch(label);
                                }
                            }
                        }
                        TextField {
                            id: addChannelInput
                            visible: host.modeIndex === 1 && !host.tagMode
                            Layout.fillWidth: true
                            placeholderText: "+ @channel"
                            onAccepted: host.addSubscription(text)
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: host.modeIndex === 1 && !host.tagMode ? host.subsList : []
                            delegate: RowLayout {
                                required property var modelData
                                width: ListView.view.width
                                DenpaChip {
                    rootRef: host
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    label: parent.modelData.title || parent.modelData.name
                                    onClicked: host.loadChannel(parent.modelData)
                                }
                                DenpaChip {
                    rootRef: host
                                    label: "−"
                                    onClicked: host.removeSubscription(parent.modelData.id)
                                }
                            }
                        }
                        DenpaChip {
                    rootRef: host
                            visible: host.modeIndex === 1
                            Layout.fillWidth: true
                            label: "Open / " + host.cookieBrowser
                            onClicked: host.cycleBrowser()
                        }
                        DenpaTxt {
                    rootRef: host
                            text: "SHIBUYA POP"
                            font.bold: true
                            opacity: 0.4
                            font.letterSpacing: 2
                        }
                    }


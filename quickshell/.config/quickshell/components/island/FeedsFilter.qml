import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "feeds"
    property string icon: "󰑫"
    property string label: "FEEDS"
    property bool expanded: false
    signal requestCollapse()

    readonly property real expandedHeight: 164

    property string sourceFilter: "ALL" // "ALL", "HN", "ARCH", "LINUX"
    property bool isRefreshing: false
    property int compactHeadlineIdx: 0

    property var allFeedItems: [
        { src: "HN", title: "Loading tech & Linux headlines...", url: "https://news.ycombinator.com", age: "now" }
    ]

    readonly property var filteredItems: {
        if (sourceFilter === "ALL") return allFeedItems;
        return allFeedItems.filter(item => item.src === sourceFilter);
    }

    readonly property var currentCompactItem: {
        let top5 = allFeedItems.slice(0, 5);
        if (top5.length === 0) return { src: "RSS", title: "No feeds", url: "" };
        return top5[compactHeadlineIdx % top5.length];
    }

    function openArticle(url) {
        if (!url || url === "") return;
        root.requestCollapse();
        Quickshell.execDetached(["xdg-open", url]);
    }

    function refreshFeeds() {
        if (isRefreshing || rssFetchProc.running) return;
        isRefreshing = true;
        rssFetchProc.running = true;
    }

    function onMiddleAction() {
        openArticle(currentCompactItem.url);
    }

    // =========================================================================
    // ЗАГРУЗКА RSS / ATOM ЛЕНТ (HACKER NEWS, ARCH LINUX NEWS, PHORONIX)
    // =========================================================================
    Process {
        id: rssFetchProc
        command: ["python3", "-c",
            "import json, urllib.request, xml.etree.ElementTree as ET\n" +
            "sources = [\n" +
            "    ('HN', 'https://hnrss.org/frontpage?count=6'),\n" +
            "    ('ARCH', 'https://archlinux.org/feeds/news/'),\n" +
            "    ('LINUX', 'https://www.phoronix.com/rss.php')\n" +
            "]\n" +
            "items = []\n" +
            "for tag, url in sources:\n" +
            "    try:\n" +
            "        req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})\n" +
            "        with urllib.request.urlopen(req, timeout=5) as r:\n" +
            "            xml_bytes = r.read()\n" +
            "        root = ET.fromstring(xml_bytes)\n" +
            "        for it in root.findall('.//item')[:5]:\n" +
            "            t = (it.findtext('title') or '').strip()\n" +
            "            l = (it.findtext('link') or '').strip()\n" +
            "            if t and l:\n" +
            "                items.append({'src': tag, 'title': t, 'url': l})\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "interleaved = []\n" +
            "by_src = {s: [x for x in items if x['src'] == s] for s, _ in sources}\n" +
            "for i in range(5):\n" +
            "    for s, _ in sources:\n" +
            "        if i < len(by_src[s]):\n" +
            "            interleaved.append(by_src[s][i])\n" +
            "print(json.dumps(interleaved))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.isRefreshing = false;
                try {
                    let arr = JSON.parse(text);
                    if (Array.isArray(arr) && arr.length > 0) {
                        root.allFeedItems = arr;
                        root.compactHeadlineIdx = 0;
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 900000 // раз в 15 минут
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshFeeds()
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (БЕЙДЖ ИСТОЧНИКА + КЛИКАБЕЛЬНЫЙ ЗАГОЛОВОК + СКРОЛЛ ТОП-5)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            width: cmpSrcTxt.implicitWidth + 6
            radius: 4
            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.2)
            border.width: 1
            border.color: Theme.accentPrimary

            Text {
                id: cmpSrcTxt
                anchors.centerIn: parent
                text: root.currentCompactItem.src
                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                color: Theme.accentPrimary
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(165, implicitWidth)
            elide: Text.ElideRight
            text: root.currentCompactItem.title
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: Theme.textPrimary

            WheelHandler {
                onWheel: (event) => {
                    let maxN = Math.min(5, root.allFeedItems.length);
                    if (maxN <= 1) return;
                    let dir = event.angleDelta.y > 0 ? -1 : 1;
                    root.compactHeadlineIdx = (root.compactHeadlineIdx + dir + maxN) % maxN;
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openArticle(root.currentCompactItem.url)
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ФИЛЬТРЫ ИСТОЧНИКОВ + СПИСОК НОВОСТЕЙ С ОТКРЫТИЕМ ПО КЛИКУ)
    // =========================================================================
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // Панель источников + Refresh
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: ["ALL", "HN", "ARCH", "LINUX"]
                    delegate: Rectangle {
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: srcBtnTxt.implicitWidth + 10
                        radius: 5
                        color: root.sourceFilter === modelData ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: root.sourceFilter === modelData ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: srcBtnTxt
                            anchors.centerIn: parent
                            text: modelData
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: root.sourceFilter === modelData ? Theme.bgBase : Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.sourceFilter = modelData
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: 24
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.fontMono; font.pixelSize: 10
                        color: Theme.accentPrimary

                        RotationAnimator on rotation {
                            running: root.isRefreshing
                            from: 0; to: 360; duration: 800; loops: Animation.Infinite
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refreshFeeds()
                    }
                }
            }

            // Список последних 4 новостей выбранного источника
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 4

                Repeater {
                    model: root.filteredItems.slice(0, 4)
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: 6
                        color: feedMa.containsMouse ? Theme.bgCard : Theme.bgElevated
                        border.width: 1
                        border.color: feedMa.containsMouse ? Theme.accentPrimary : Theme.borderDefault

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6; anchors.rightMargin: 6
                            spacing: 6

                            Rectangle {
                                height: 14
                                width: rowSrcTxt.implicitWidth + 6
                                radius: 3
                                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                                Text {
                                    id: rowSrcTxt
                                    anchors.centerIn: parent
                                    text: modelData.src
                                    font.family: Theme.fontMono; font.pixelSize: 6; font.bold: true
                                    color: Theme.accentPrimary
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: modelData.title
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.textPrimary
                            }

                            Text {
                                text: "↗"
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.accentPrimary
                            }
                        }

                        MouseArea {
                            id: feedMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openArticle(modelData.url)
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }
}
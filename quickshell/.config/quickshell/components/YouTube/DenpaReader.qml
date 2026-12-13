pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: r
    required property var host
    readonly property var book: host.selectedVideo
    readonly property bool vertical: book?.universe === "manhwa"
    property var chapters: []
    property var pages: []
    property int chapter: -1
    property int page: 0
    property int generation: 0
    property string message: ""
    property bool ready: false
    property bool interacted: false
    property int lastSaved: -1
    readonly property var entry: chapters[chapter] || null
    readonly property bool shown: visible && host.overlayVisible && host.isReader
    function load() {
        const ticket = ++generation;
        chapters = [];
        pages = [];
        chapter = -1;
        page = 0;
        ready = false;
        interacted = false;
        if (!host.isReader || !book)
            return;
        message = "Загрузка глав…";
        host.request(["suwayomi-chapters", String(book.id)], data => {
            if (ticket !== generation)
                return;
            chapters = data.items || [];
            if (!chapters.length) {
                message = data.error || (data.offline ? "Suwayomi offline" : "Главы не найдены");
                return;
            }
            const i = chapters.findIndex(e => !e.read);
            openChapter(i < 0 ? 0 : i);
        });
    }
    function openChapter(i) {
        if (i < 0 || i >= chapters.length)
            return;
        save.stop();
        const ticket = ++generation;
        chapter = i;
        pages = [];
        page = 0;
        ready = false;
        interacted = false;
        lastSaved = -1;
        message = "Загрузка страниц…";
        host.request(["suwayomi-pages", String(entry.id)], data => {
            if (ticket !== generation)
                return;
            message = data.error || (data.offline ? "Suwayomi offline" : "Нет страниц");
            const urls = data.pages || [];
            if (!urls.length)
                return;
            page = Math.max(0, Math.min(urls.length - 1, entry.read ? 0 : entry.last || 0));
            pages = urls;
            message = "";
            Qt.callLater(() => {
                if (ticket !== generation)
                    return;
                if (vertical)
                    strip.positionViewAtIndex(page, ListView.Beginning);
                ready = true;
            });
        });
    }
    function turn(delta) {
        if (!pages.length || !ready)
            return;
        interacted = true;
        if (vertical) {
            strip.contentY = Math.min(Math.max(strip.originY, strip.originY + strip.contentHeight - strip.height), Math.max(strip.originY, strip.contentY + delta * strip.height * 0.82));
            track();
        } else {
            page = Math.max(0, Math.min(pages.length - 1, page + delta));
            save.restart();
        }
    }
    function track() {
        if (!ready || !interacted || !vertical)
            return;
        const i = strip.indexAt(strip.width / 2, strip.contentY + Math.min(strip.height - 1, strip.contentHeight - 1));
        if (i >= 0)
            page = i;
        save.restart();
    }
    function persist(force) {
        if (!shown || !ready || !entry || !pages.length || (!interacted && !force))
            return;
        if (vertical) {
            const item = strip.itemAtIndex(page);
            if (!item || !item.loaded)
                return;
        } else if (single.status !== Image.Ready)
            return;
        const complete = page === pages.length - 1 && (!vertical || strip.atYEnd);
        if (force && !complete)
            return;
        const key = complete ? pages.length : page;
        if (key === lastSaved || entry.read)
            return;
        lastSaved = key;
        const ticket = generation;
        host.request([complete ? "suwayomi-mark-read" : "suwayomi-progress", String(entry.id), String(page)], data => {
            if (ticket !== generation)
                return;
            if (!data.ok) {
                lastSaved = -1;
                host.errorText = data.error || "Suwayomi offline";
                return;
            }
            entry.last = page;
            if (complete && !entry.read) {
                const copy = chapters.slice();
                copy[chapter] = Object.assign({}, entry, {
                    read: true
                });
                chapters = copy;
                host.updateRead(book.id);
            }
        });
    }
    Timer {
        id: save
        interval: 650
        onTriggered: r.persist(false)
    }
    onBookChanged: Qt.callLater(load)
    Component.onCompleted: Qt.callLater(load)
    ColumnLayout {
        anchors.fill: parent
        spacing: 7
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: r.book?.title || ""
                color: r.host.fg
                font.bold: true
                elide: Text.ElideRight
            }
            DenpaKey {
                fgColor: r.host.fg
                text: r.host.expanded ? "Свернуть" : "Развернуть"
                onClicked: r.host.expanded = !r.host.expanded
            }
        }
        RowLayout {
            ComboBox {
                id: choice
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                model: r.chapters.map(c => (c.read ? "✓  " : "") + c.title)
                currentIndex: r.chapter
                onActivated: i => r.openChapter(i)
            }
            DenpaKey {
                fgColor: r.host.fg
                text: "↻"
                onClicked: r.load()
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#090a0e"
            clip: true
            Image {
                id: single
                anchors.fill: parent
                visible: !r.vertical
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectFit
                source: visible && r.pages.length ? r.pages[r.page] || "" : ""
                onStatusChanged: if (status === Image.Ready && r.interacted)
                    save.restart()
                TapHandler {
                    onTapped: point => r.turn(point.position.x < single.width / 2 ? 1 : -1)
                }
            }
            ListView {
                id: strip
                anchors.fill: parent
                visible: r.vertical
                model: visible ? r.pages : []
                spacing: 0
                clip: true
                cacheBuffer: height * 2
                boundsBehavior: Flickable.StopAtBounds
                onMovementStarted: r.interacted = true
                onContentYChanged: if (moving)
                    r.track()
                onMovementEnded: r.track()
                ScrollBar.vertical: ScrollBar {}
                delegate: Item {
                    id: part
                    required property string modelData
                    width: strip.width
                    readonly property bool loaded: tile.status === Image.Ready
                    height: loaded ? Math.round(width * tile.sourceSize.height / Math.max(1, tile.sourceSize.width)) : width * 1.45
                    Image {
                        id: tile
                        anchors.fill: parent
                        source: part.modelData
                        asynchronous: true
                        cache: false
                        fillMode: Image.Stretch
                        onStatusChanged: if (status === Image.Ready && r.interacted)
                            Qt.callLater(r.track)
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: tile.status === Image.Error
                        color: "white"
                        text: "Ошибка страницы • нажмите ↻"
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                width: parent.width - 20
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                color: "white"
                text: !r.vertical && single.status === Image.Error ? "Ошибка страницы • нажмите ↻" : r.message
            }
        }
        RowLayout {
            DenpaKey {
                fgColor: r.host.fg
                text: r.vertical ? "↑" : "←"
                onClicked: r.turn(r.vertical ? -1 : 1)
            }
            Text {
                Layout.fillWidth: true
                text: (r.vertical ? "STRIP" : "RTL") + "   " + (r.pages.length ? r.page + 1 : 0) + " / " + r.pages.length
                color: r.host.fg
                horizontalAlignment: Text.AlignHCenter
            }
            DenpaKey {
                fgColor: r.host.fg
                visible: r.pages.length > 0 && r.page === r.pages.length - 1 && (!r.vertical || strip.atYEnd)
                text: r.entry?.read ? "✓" : "Прочитано"
                onClicked: r.persist(true)
            }
            DenpaKey {
                fgColor: r.host.fg
                text: r.vertical ? "↓" : "→"
                onClicked: r.turn(r.vertical ? 1 : -1)
            }
            DenpaKey {
                fgColor: r.host.fg
                enabled: r.chapter + 1 < r.chapters.length
                text: "Гл. +"
                onClicked: {
                    r.persist(true);
                    r.openChapter(r.chapter + 1);
                }
            }
        }
    }
}

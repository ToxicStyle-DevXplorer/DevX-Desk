pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: r
    required property var host
    readonly property var book: host.selectedVideo
    property string readMode: "rtl" // "strip" | "rtl" | "ltr" | "double"
    readonly property bool vertical: readMode === "strip"
    readonly property bool isDouble: readMode === "double"
    readonly property bool isRtl: readMode === "rtl" || readMode === "double"
    readonly property bool hasInputFocus: chapterSearchInput.activeFocus

    property var chapters: []
    property bool sortDesc: false
    property string chapterFilter: ""
    readonly property var visibleChapters: {
        const q = chapterFilter.trim().toLowerCase();
        let list = chapters.map((c, idx) => Object.assign({}, c, { _origIdx: idx }));
        if (sortDesc)
            list.reverse();
        if (q !== "")
            list = list.filter(c => (c.title || "").toLowerCase().includes(q));
        return list;
    }

    property var pages: []
    property var nextChapterPages: []
    property int prefetchedChapterId: -1
    property var _ratioMap: ({})
    property int ratioRev: 0
    property var _wideMap: ({})
    property int wideRev: 0
    property var _retryMap: ({})
    property int retryTick: 0

    property int chapter: -1
    property int page: 0
    property int generation: 0
    property string message: ""
    property bool ready: false
    property bool interacted: false
    property bool restoringScroll: false
    property int lastSaved: -1

    property real zoomLevel: 1.0
    property bool showDetails: false
    property var mangaDetails: null
    property bool detailsLoading: false
    property bool showChapterMenu: false
    property bool zenControlsVisible: false

    readonly property var entry: chapters[chapter] || null
    readonly property bool shown: visible && host.overlayVisible && host.isReader
    readonly property int nextChapterIdx: {
        if (!chapters.length || chapter < 0)
            return -1;
        const firstNum = Number(chapters[0]?.index ?? chapters[0]?.chapterNumber ?? 0);
        const lastNum = Number(chapters[chapters.length - 1]?.index ?? chapters[chapters.length - 1]?.chapterNumber ?? 0);
        const desc = chapters.length > 1 && firstNum > lastNum;
        const cand = desc ? chapter - 1 : chapter + 1;
        return (cand >= 0 && cand < chapters.length) ? cand : -1;
    }
    readonly property int prevChapterIdx: {
        if (!chapters.length || chapter < 0)
            return -1;
        const firstNum = Number(chapters[0]?.index ?? chapters[0]?.chapterNumber ?? 0);
        const lastNum = Number(chapters[chapters.length - 1]?.index ?? chapters[chapters.length - 1]?.chapterNumber ?? 0);
        const desc = chapters.length > 1 && firstNum > lastNum;
        const cand = desc ? chapter + 1 : chapter - 1;
        return (cand >= 0 && cand < chapters.length) ? cand : -1;
    }
    readonly property bool currentSpreadSingle: {
        if (!isDouble || !pages.length)
            return true;
        const _rev = wideRev;
        const u1 = pages[page] || "";
        const u2 = pages[page + 1] || "";
        return !u2 || Boolean(_wideMap[u1]) || Boolean(_wideMap[u2]);
    }

    onShownChanged: if (!shown) flushProgress()
    Component.onDestruction: {
        flushProgress();
        save.stop();
    }

    function setWide(url) {
        if (!url || _wideMap[url])
            return;
        _wideMap[url] = true;
        wideRev++;
    }

    function setRatio(url, ratio) {
        if (!url || _ratioMap[url] === ratio)
            return;
        _ratioMap[url] = ratio;
        ratioRev++;
    }

    function pageSource(url) {
        if (!url)
            return "";
        const n = (retryTick >= 0 && _retryMap[url]) ? _retryMap[url] : 0;
        if (n <= 0)
            return url;
        return url + (url.indexOf("?") >= 0 ? "&" : "?") + "retry=" + n;
    }

    function retryPageUrl(url, manual) {
        if (!url)
            return;
        const cur = _retryMap[url] || 0;
        if (!manual && cur >= 2)
            return;
        _retryMap[url] = cur + 1;
        retryTick++;
    }

    function setReadMode(m) {
        if (readMode === m)
            return;
        readMode = m;
        zoomLevel = 1.0;
        if (book)
            host.setReaderModeFor(book.id, m);
        if (m === "strip" && ready && pages.length) {
            restoringScroll = true;
            Qt.callLater(() => {
                if (viewerLoader.item && viewerLoader.item.scrollToPage)
                    viewerLoader.item.scrollToPage(page);
                Qt.callLater(() => { restoringScroll = false; });
            });
        }
    }

    function cycleReadMode() {
        const order = ["strip", "rtl", "ltr", "double"];
        const idx = order.indexOf(readMode);
        setReadMode(order[(idx + 1) % order.length]);
    }

    function resetZoom() {
        zoomLevel = 1.0;
    }

    function stepChapter(dir) {
        const target = dir > 0 ? nextChapterIdx : prevChapterIdx;
        if (target >= 0) {
            flushProgress();
            openChapter(target);
        }
    }

    function fetchDetails() {
        if (!book)
            return;
        detailsLoading = true;
        const bid = String(book.id);
        host.request(["suwayomi-manga-details", bid], data => {
            detailsLoading = false;
            if (!book || String(book.id) !== bid)
                return;
            if (data && !data.error)
                mangaDetails = data.manga || data;
        });
    }

    function fetchNewChapters() {
        if (!book)
            return;
        message = "Checking for new chapters...";
        host.request(["suwayomi-chapters-fetch", String(book.id)], data => {
            if (data && data.error) {
                host.errorText = data.error;
                message = "";
                return;
            }
            host.notice = "Chapters synced";
            load();
        });
    }

    function toggleCurrentRead() {
        if (!entry || !book)
            return;
        const nextRead = !entry.read;
        const capId = entry.id;
        const capIdx = chapter;
        const capBookId = book.id;
        const capUni = book.universe;
        host.request(["suwayomi-chapter-action", String(capId), nextRead ? "read" : "unread"], data => {
            if (data && data.error) {
                host.errorText = data.error;
                return;
            }
            if (chapters[capIdx] && chapters[capIdx].id === capId) {
                const copy = chapters.slice();
                copy[capIdx] = Object.assign({}, copy[capIdx], { read: nextRead });
                chapters = copy;
            }
            host.updateRead(capBookId, capUni, nextRead ? -1 : 1);
            host.notice = nextRead ? "Marked read" : "Marked unread";
        });
    }

    function runChapterAction(action) {
        if (!entry || !book)
            return;
        const capId = entry.id;
        const capIdx = chapter;
        if (action === "mark-below") {
            const chIndex = entry.index !== undefined ? entry.index : capIdx;
            host.request(["suwayomi-chapters-mark-below", String(book.id), String(chIndex)], data => {
                if (data && data.error) {
                    host.errorText = data.error;
                    return;
                }
                host.notice = "Marked chapters below as read";
                load();
            });
            return;
        }
        host.request(["suwayomi-chapter-action", String(capId), action], data => {
            if (data && data.error) {
                host.errorText = data.error;
                return;
            }
            if (chapters[capIdx] && chapters[capIdx].id === capId) {
                const copy = chapters.slice();
                if (action === "bookmark" || action === "unbookmark")
                    copy[capIdx] = Object.assign({}, copy[capIdx], { bookmarked: action === "bookmark" });
                else if (action === "reset")
                    copy[capIdx] = Object.assign({}, copy[capIdx], { read: false, last: 0 });
                chapters = copy;
            }
            if (action === "reset") {
                page = 0;
                lastSaved = -1;
            }
            host.notice = "Chapter: " + action;
        });
    }

    function downloadNextChapters(count) {
        if (!chapters.length)
            return;
        let ids = [];
        let cursor = chapter >= 0 ? chapter : 0;
        const firstNum = Number(chapters[0]?.index ?? chapters[0]?.chapterNumber ?? 0);
        const lastNum = Number(chapters[chapters.length - 1]?.index ?? chapters[chapters.length - 1]?.chapterNumber ?? 0);
        const desc = chapters.length > 1 && firstNum > lastNum;
        const step = desc ? -1 : 1;
        for (let k = cursor; k >= 0 && k < chapters.length && ids.length < count; k += step) {
            if (!chapters[k].isDownloaded)
                ids.push(String(chapters[k].id));
        }
        if (!ids.length) {
            host.notice = "Next chapters already downloaded";
            return;
        }
        host.request(["suwayomi-download-enqueue"].concat(ids), data => {
            if (data && data.error) {
                host.errorText = data.error;
                return;
            }
            host.notice = "Queued " + ids.length + " chapter(s) for download";
        });
    }

    function maybePrefetchNextChapter() {
        if (!pages.length || nextChapterIdx < 0)
            return;
        if (page < pages.length - 3)
            return;
        const nextEntry = chapters[nextChapterIdx];
        if (!nextEntry || prefetchedChapterId === nextEntry.id)
            return;
        prefetchedChapterId = nextEntry.id;
        host.request(["suwayomi-pages", String(nextEntry.id)], data => {
            if (prefetchedChapterId !== nextEntry.id)
                return;
            nextChapterPages = (data && data.pages) ? data.pages.slice(0, 2) : [];
        });
    }
    function load() {
        const ticket = ++generation;
        chapters = [];
        pages = [];
        nextChapterPages = [];
        prefetchedChapterId = -1;
        mangaDetails = null;
        showDetails = false;
        showChapterMenu = false;
        zoomLevel = 1.0;
        chapter = -1;
        page = 0;
        ready = false;
        interacted = false;
        if (!host.isReader || !book)
            return;
        readMode = host.readerModeFor(book);
        message = "Loading chapters...";
        host.request(["suwayomi-chapters", String(book.id)], data => {
            if (ticket !== generation)
                return;
            chapters = data.items || [];
            if (!chapters.length) {
                message = data.error || (data.offline ? "Suwayomi offline" : "No chapters found");
                return;
            }
            let unreadIdx = -1;
            const firstNum = Number(chapters[0]?.index ?? chapters[0]?.chapterNumber ?? 0);
            const lastNum = Number(chapters[chapters.length - 1]?.index ?? chapters[chapters.length - 1]?.chapterNumber ?? 0);
            const descending = chapters.length > 1 && firstNum > lastNum;
            if (descending) {
                for (let k = chapters.length - 1; k >= 0; k--) {
                    if (!chapters[k].read) {
                        unreadIdx = k;
                        break;
                    }
                }
            } else {
                unreadIdx = chapters.findIndex(e => !e.read);
            }
            openChapter(unreadIdx < 0 ? 0 : unreadIdx);
        });
    }
    function flushProgress() {
        save.stop();
        if (!ready || !interacted || !entry || !pages.length || entry.read)
            return;
        const capEntryId = entry.id;
        const capPage = page;
        const capBookId = book ? book.id : "";
        const capUniverse = book ? book.universe : "";
        const stripItem = vertical ? viewerLoader.item : null;
        const complete = capPage === pages.length - 1 && (!vertical || (stripItem && stripItem.atYEnd));
        const key = complete ? pages.length : capPage;
        if (key === lastSaved)
            return;
        lastSaved = key;
        const capChapterIdx = chapter;
        const capTicket = generation;
        host.request([complete ? "suwayomi-mark-read" : "suwayomi-progress", String(capEntryId), String(capPage)], data => {
            if (!data.ok) {
                if (capTicket === generation)
                    lastSaved = -1;
                return;
            }
            if (capTicket === generation && chapters[capChapterIdx] && chapters[capChapterIdx].id === capEntryId) {
                chapters[capChapterIdx].last = capPage;
                if (complete && !chapters[capChapterIdx].read) {
                    const copy = chapters.slice();
                    copy[capChapterIdx] = Object.assign({}, copy[capChapterIdx], { read: true });
                    chapters = copy;
                }
            }
            if (complete && capBookId !== "")
                host.updateRead(capBookId, capUniverse, -1);
        });
    }
    function openChapter(i) {
        if (i < 0 || i >= chapters.length)
            return;
        flushProgress();
        const ticket = ++generation;
        chapter = i;
        pages = [];
        nextChapterPages = [];
        prefetchedChapterId = -1;
        zoomLevel = 1.0;
        page = 0;
        ready = false;
        interacted = false;
        lastSaved = -1;
        message = "Loading pages...";
        host.request(["suwayomi-pages", String(entry.id)], data => {
            if (ticket !== generation)
                return;
            message = data.error || (data.offline ? "Suwayomi offline" : "No pages");
            const urls = data.pages || [];
            if (!urls.length)
                return;
            page = Math.max(0, Math.min(urls.length - 1, entry.read ? 0 : entry.last || 0));
            pages = urls;
            message = "";
            Qt.callLater(() => {
                if (ticket !== generation)
                    return;
                restoringScroll = true;
                if (vertical && viewerLoader.item && viewerLoader.item.scrollToPage)
                    viewerLoader.item.scrollToPage(page);
                ready = true;
                Qt.callLater(() => {
                    if (ticket === generation)
                        restoringScroll = false;
                });
            });
        });
    }
    function turn(delta) {
        if (!pages.length || !ready)
            return;
        interacted = true;
        if (vertical) {
            if (viewerLoader.item && viewerLoader.item.scrollByDelta)
                viewerLoader.item.scrollByDelta(delta);
        } else {
            let step = delta;
            if (isDouble) {
                if (delta > 0)
                    step = currentSpreadSingle ? 1 : 2;
                else if (delta < 0) {
                    const prevUrl = pages[page - 1] || "";
                    const prev2Url = pages[page - 2] || "";
                    step = (page >= 2 && !_wideMap[prevUrl] && !_wideMap[prev2Url]) ? -2 : -1;
                }
            }
            page = Math.max(0, Math.min(pages.length - 1, page + step));
            maybePrefetchNextChapter();
            save.restart();
        }
    }
    function track() {
        if (!ready || !interacted || !vertical || !viewerLoader.item || !viewerLoader.item.currentVisiblePage)
            return;
        const i = viewerLoader.item.currentVisiblePage();
        if (i >= 0)
            page = i;
        maybePrefetchNextChapter();
        save.restart();
    }
    function persist(force) {
        if (!shown || !ready || !entry || !pages.length || (!interacted && !force))
            return;
        const vItem = viewerLoader.item;
        if (vertical) {
            if (!vItem || !vItem.isPageLoaded || !vItem.isPageLoaded(page))
                return;
        } else if (!isDouble && (!vItem || vItem.imageStatus !== Image.Ready))
            return;
        const complete = page === pages.length - 1 && (!vertical || (vItem && vItem.atYEnd));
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
                host.updateRead(book.id, book.universe, -1);
            }
        });
    }
    Timer {
        id: save
        interval: 650
        onTriggered: r.persist(false)
    }
    onBookChanged: {
        flushProgress();
        Qt.callLater(load);
    }
    Component.onCompleted: Qt.callLater(load)
    // Скрытый предзагрузчик 2–3 соседних страниц + первых 2 страниц следующей главы
    Repeater {
        model: {
            if (!r.shown || !r.ready)
                return [];
            let urls = [];
            if (r.pages.length) {
                for (let k = 1; k <= 3; k++) {
                    if (r.page + k < r.pages.length)
                        urls.push(r.pages[r.page + k]);
                }
            }
            for (let j = 0; j < r.nextChapterPages.length; j++)
                urls.push(r.nextChapterPages[j]);
            return urls;
        }
        delegate: Image {
            required property string modelData
            visible: false
            width: 1
            height: 1
            asynchronous: true
            cache: true
            source: r.pageSource(modelData)
            onStatusChanged: {
                if (status === Image.Ready && sourceSize.width > 0 && sourceSize.height > 0 && sourceSize.width > sourceSize.height)
                    r.setWide(modelData);
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: r.host.isZen ? 0 : 7
        RowLayout {
            visible: !r.host.isZen || r.zenControlsVisible
            Layout.fillWidth: true
            Layout.margins: r.host.isZen ? 8 : 0
            spacing: 5
            Text {
                Layout.fillWidth: true
                text: r.book?.title || ""
                textFormat: Text.PlainText
                color: r.host.isZen ? "white" : r.host.fg
                font.bold: true
                elide: Text.ElideRight
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                text: r.readMode.toUpperCase()
                onClicked: r.cycleReadMode()
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                text: r.host.readerFitMode === "width" ? "Fit W" : "Fit H"
                onClicked: {
                    r.host.readerFitMode = r.host.readerFitMode === "width" ? "height" : "width";
                    r.host.saveDenpaState();
                }
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                text: r.showDetails ? "Info −" : "Info"
                onClicked: {
                    r.showDetails = !r.showDetails;
                    if (r.showDetails && !r.mangaDetails)
                        r.fetchDetails();
                }
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                text: r.host.isZen ? "Exit Zen" : "Zen"
                onClicked: {
                    r.host.zenReader = !r.host.zenReader;
                    r.host.expanded = r.host.zenReader;
                }
            }
            DenpaKey {
                visible: !r.host.isZen
                fgColor: r.host.fg
                text: r.host.expanded ? "Collapse" : "Expand"
                onClicked: r.host.expanded = !r.host.expanded
            }
        }
        // Компактная карточка метаданных тайтла (ленивая загрузка)
        Loader {
            active: r.showDetails && (!r.host.isZen || r.zenControlsVisible)
            visible: active
            Layout.fillWidth: true
            Layout.preferredHeight: item ? item.implicitHeight : 0
            sourceComponent: Rectangle {
                implicitHeight: detailsCol.implicitHeight + 16
                radius: 7
                color: r.host.cFg08
                border.width: 1
                border.color: r.host.cFg16
                ColumnLayout {
                    id: detailsCol
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 4
                    Text {
                        Layout.fillWidth: true
                        color: r.host.fg
                        textFormat: Text.PlainText
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                        text: r.detailsLoading ? "Loading metadata..." : [
                            r.mangaDetails?.status || "",
                            r.mangaDetails?.author ? ("By " + r.mangaDetails.author) : "",
                            r.mangaDetails?.artist && r.mangaDetails.artist !== r.mangaDetails.author ? ("Art: " + r.mangaDetails.artist) : "",
                            r.mangaDetails?.downloadedCount !== undefined ? ("⬇ " + r.mangaDetails.downloadedCount) : ""
                        ].filter(s => s !== "").join("  •  ") || "No extra metadata"
                    }
                    Text {
                        visible: !!(r.mangaDetails?.genres && r.mangaDetails.genres.length)
                        Layout.fillWidth: true
                        color: r.host.pop
                        textFormat: Text.PlainText
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        text: (r.mangaDetails?.genres || []).join("  /  ")
                    }
                    Text {
                        visible: !!(r.mangaDetails?.description)
                        Layout.fillWidth: true
                        color: Qt.alpha(r.host.fg, 0.8)
                        textFormat: Text.PlainText
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        text: r.mangaDetails?.description || ""
                    }
                    Text {
                        visible: !!(r.mangaDetails?.trackRecords && r.mangaDetails.trackRecords.length)
                        Layout.fillWidth: true
                        color: r.host.cFg72
                        textFormat: Text.PlainText
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        text: "Track: " + (r.mangaDetails?.trackRecords || []).map(tr => (tr.tracker || "Tracker") + " " + (tr.lastChapterRead || 0) + (tr.score ? (" ★" + tr.score) : "")).join("  •  ")
                    }
                }
            }
        }
        // Панель выбора глав + поиск + сортировка + действия
        RowLayout {
            visible: !r.host.isZen || r.zenControlsVisible
            Layout.fillWidth: true
            Layout.leftMargin: r.host.isZen ? 8 : 0
            Layout.rightMargin: r.host.isZen ? 8 : 0
            spacing: 5
            ComboBox {
                id: choice
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                model: r.visibleChapters.map(c => (c.isDownloaded ? "⬇ " : "") + (c.bookmarked ? "★ " : "") + (c.read ? "✓ " : "") + c.title)
                currentIndex: r.visibleChapters.findIndex(c => c._origIdx === r.chapter)
                onActivated: i => {
                    const picked = r.visibleChapters[i];
                    if (picked)
                        r.openChapter(picked._origIdx);
                }
                contentItem: Text {
                    leftPadding: 8
                    rightPadding: 22
                    text: choice.displayText
                    textFormat: Text.PlainText
                    color: r.host.fg
                    font.pixelSize: 12
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                background: Rectangle {
                    radius: 5
                    color: r.host.cFg08
                    border.width: 1
                    border.color: choice.activeFocus ? r.host.pop : r.host.cFg16
                }
                popup: Popup {
                    y: choice.height + 2
                    width: choice.width
                    implicitHeight: Math.min(260, contentItem.implicitHeight + 8)
                    padding: 4
                    background: Rectangle {
                        radius: 6
                        color: r.host.cBgCard
                        border.width: 1
                        border.color: r.host.cPop45
                    }
                    contentItem: ListView {
                        clip: true
                        reuseItems: true
                        pixelAligned: true
                        boundsBehavior: Flickable.StopAtBounds
                        implicitHeight: contentHeight
                        model: choice.popup.visible ? choice.delegateModel : null
                        ScrollBar.vertical: ScrollBar {}
                    }
                }
                delegate: ItemDelegate {
                    id: chDelegate
                    required property var modelData
                    required property int index
                    width: choice.width - 8
                    highlighted: choice.highlightedIndex === chDelegate.index
                    contentItem: Text {
                        text: chDelegate.modelData
                        textFormat: Text.PlainText
                        color: chDelegate.highlighted ? r.host.onColor(r.host.pop) : r.host.fg
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 4
                        color: chDelegate.highlighted ? r.host.pop : "transparent"
                    }
                }
            }
            TextField {
                id: chapterSearchInput
                Layout.preferredWidth: 84
                selectByMouse: true
                placeholderText: "Ch..."
                color: r.host.fg
                placeholderTextColor: r.host.cFg48
                font.pixelSize: 11
                onTextEdited: r.chapterFilter = text
                Connections {
                    target: r
                    function onChapterFilterChanged() {
                        if (chapterSearchInput.text !== r.chapterFilter)
                            chapterSearchInput.text = r.chapterFilter;
                    }
                }
                background: Rectangle {
                    radius: 5
                    color: r.host.cFg075
                    border.width: 1
                    border.color: chapterSearchInput.activeFocus ? r.host.pop : r.host.cFg15
                }
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                text: r.sortDesc ? "Desc" : "Asc"
                onClicked: r.sortDesc = !r.sortDesc
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                text: "⋯"
                onClicked: r.showChapterMenu = !r.showChapterMenu
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                text: "↻"
                onClicked: r.fetchNewChapters()
            }
        }
        // Контекстные действия для главы + ночной фильтр + загрузка (ленивая загрузка)
        Loader {
            active: r.showChapterMenu && (!r.host.isZen || r.zenControlsVisible)
            visible: active
            Layout.fillWidth: true
            Layout.leftMargin: r.host.isZen ? 8 : 0
            Layout.rightMargin: r.host.isZen ? 8 : 0
            sourceComponent: RowLayout {
                spacing: 4
                DenpaKey {
                    fgColor: r.host.fg
                    allowAnim: r.host.motion
                    text: r.entry?.read ? "Unread" : "Mark Read"
                    onClicked: r.toggleCurrentRead()
                }
                DenpaKey {
                    fgColor: r.host.fg
                    allowAnim: r.host.motion
                    text: "Below ✓"
                    onClicked: r.runChapterAction("mark-below")
                }
                DenpaKey {
                    fgColor: r.host.fg
                    allowAnim: r.host.motion
                    text: r.entry?.bookmarked ? "★ Unbm" : "☆ Bm"
                    onClicked: r.runChapterAction(r.entry?.bookmarked ? "unbookmark" : "bookmark")
                }
                DenpaKey {
                    fgColor: r.host.fg
                    allowAnim: r.host.motion
                    text: "Reset"
                    onClicked: r.runChapterAction("reset")
                }
                DenpaKey {
                    fgColor: r.host.fg
                    allowAnim: r.host.motion
                    text: "⬇ +3"
                    onClicked: r.downloadNextChapters(3)
                }
                DenpaKey {
                    fgColor: r.host.fg
                    allowAnim: r.host.motion
                    text: "Dim " + Math.round(r.host.readerNightDim * 100) + "%"
                    onClicked: {
                        const steps = [0.0, 0.15, 0.30, 0.45];
                        const next = steps.find(s => s > r.host.readerNightDim + 0.01);
                        r.host.readerNightDim = next !== undefined ? next : 0.0;
                        r.host.saveDenpaState();
                    }
                }
            }
        }
        Rectangle {
            id: viewport
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#090a0e"
            clip: true

            // Ленивая загрузка только активного режима чтения (Single / Double / Strip)
            Loader {
                id: viewerLoader
                anchors.fill: parent
                sourceComponent: r.vertical ? stripComp : (r.isDouble ? doubleComp : singleComp)
            }

            Component {
                id: singleComp
                Flickable {
                    id: singleFlick
                    property alias imageStatus: single.status
                    contentWidth: single.width
                    contentHeight: single.height
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    Image {
                        id: single
                        width: r.host.readerFitMode === "width" ? singleFlick.width * r.zoomLevel : (sourceSize.height > 0 ? Math.max(singleFlick.width, singleFlick.height * sourceSize.width / sourceSize.height) * r.zoomLevel : singleFlick.width * r.zoomLevel)
                        height: r.host.readerFitMode === "height" ? singleFlick.height * r.zoomLevel : (sourceSize.width > 0 ? Math.max(singleFlick.height, singleFlick.width * sourceSize.height / sourceSize.width) * r.zoomLevel : singleFlick.height * r.zoomLevel)
                        asynchronous: true
                        cache: true
                        fillMode: Image.PreserveAspectFit
                        readonly property string rawUrl: r.pages.length ? (r.pages[r.page] || "") : ""
                        source: r.pageSource(rawUrl)
                        onStatusChanged: {
                            if (status === Image.Ready) {
                                if (r.interacted)
                                    save.restart();
                            } else if (status === Image.Error && rawUrl !== "") {
                                r.retryPageUrl(rawUrl, false);
                            }
                        }
                        TapHandler {
                            onTapped: point => {
                                const leftHalf = point.position.x < single.width / 2;
                                r.turn(r.isRtl ? (leftHalf ? 1 : -1) : (leftHalf ? -1 : 1));
                            }
                            onDoubleTapped: r.zoomLevel = r.zoomLevel > 1.1 ? 1.0 : 2.0
                        }
                    }
                }
            }

            Component {
                id: doubleComp
                Item {
                    id: doubleWrap
                    Row {
                        anchors.centerIn: parent
                        width: parent.width * r.zoomLevel
                        height: parent.height * r.zoomLevel
                        layoutDirection: Qt.RightToLeft
                        spacing: 2
                        Image {
                            id: doubleFirst
                            width: r.currentSpreadSingle ? parent.width : (parent.width - 2) / 2
                            height: parent.height
                            asynchronous: true
                            cache: true
                            fillMode: Image.PreserveAspectFit
                            readonly property string rawUrl: r.pages.length ? (r.pages[r.page] || "") : ""
                            source: r.pageSource(rawUrl)
                            onStatusChanged: {
                                if (status === Image.Ready && sourceSize.width > sourceSize.height && rawUrl !== "")
                                    r.setWide(rawUrl);
                                else if (status === Image.Error && rawUrl !== "")
                                    r.retryPageUrl(rawUrl, false);
                            }
                        }
                        Image {
                            id: doubleSecond
                            visible: !r.currentSpreadSingle
                            width: (parent.width - 2) / 2
                            height: parent.height
                            asynchronous: true
                            cache: true
                            fillMode: Image.PreserveAspectFit
                            readonly property string rawUrl: (!r.currentSpreadSingle && r.page + 1 < r.pages.length) ? (r.pages[r.page + 1] || "") : ""
                            source: r.pageSource(rawUrl)
                            onStatusChanged: {
                                if (status === Image.Ready && sourceSize.width > sourceSize.height && rawUrl !== "")
                                    r.setWide(rawUrl);
                                else if (status === Image.Error && rawUrl !== "")
                                    r.retryPageUrl(rawUrl, false);
                            }
                        }
                    }
                    TapHandler {
                        onTapped: point => r.turn(point.position.x < doubleWrap.width / 2 ? 1 : -1)
                        onDoubleTapped: r.zoomLevel = r.zoomLevel > 1.1 ? 1.0 : 2.0
                    }
                }
            }

            Component {
                id: stripComp
                ListView {
                    id: strip
                    model: r.pages
                    spacing: 0
                    clip: true
                    reuseItems: true
                    pixelAligned: true
                    cacheBuffer: height * 2
                    boundsBehavior: Flickable.StopAtBounds

                    function scrollToPage(idx) {
                        positionViewAtIndex(idx, ListView.Beginning);
                    }
                    function scrollByDelta(delta) {
                        const minY = originY;
                        const maxY = Math.max(minY, originY + contentHeight - height);
                        const targetY = Math.min(maxY, Math.max(minY, contentY + delta * height * 0.82));
                        if (r.host.motion && !r.host.perfMode) {
                            stripScrollAnim.stop();
                            stripScrollAnim.to = targetY;
                            stripScrollAnim.start();
                        } else {
                            contentY = targetY;
                            r.track();
                        }
                    }
                    function currentVisiblePage() {
                        return indexAt(width / 2, contentY + height * 0.3);
                    }
                    function isPageLoaded(idx) {
                        const it = itemAtIndex(idx);
                        return Boolean(it && it.loaded);
                    }

                    NumberAnimation {
                        id: stripScrollAnim
                        target: strip
                        property: "contentY"
                        duration: (r.host.motion && !r.host.perfMode) ? r.host.dur(180) : 0
                        easing.type: Easing.OutCubic
                        onStopped: r.track()
                    }

                    Component.onDestruction: stripScrollAnim.stop()

                    onMovementStarted: {
                        stripScrollAnim.stop();
                        r.interacted = true;
                    }
                    onContentYChanged: if (r.ready && !r.restoringScroll) {
                        r.interacted = true;
                        r.track();
                    }
                    onMovementEnded: r.track()
                    ScrollBar.vertical: ScrollBar {}
                    footer: Item {
                        width: strip.width
                        height: r.pages.length > 0 ? 74 : 0
                        visible: r.pages.length > 0
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 24, 280)
                            height: 46
                            radius: 8
                            color: r.nextChapterIdx >= 0 ? Qt.alpha(r.host.pop, 0.22) : r.host.cFg08
                            border.width: 1
                            border.color: r.nextChapterIdx >= 0 ? r.host.pop : Qt.alpha(r.host.fg, 0.2)
                            Text {
                                anchors.centerIn: parent
                                color: "white"
                                textFormat: Text.PlainText
                                font.bold: true
                                font.pixelSize: 12
                                text: r.nextChapterIdx >= 0 ? ("Next: " + (r.chapters[r.nextChapterIdx]?.title || "Next chapter") + "  →") : "End of series"
                            }
                            HoverHandler {
                                cursorShape: r.nextChapterIdx >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                            }
                            TapHandler {
                                onTapped: if (r.nextChapterIdx >= 0) r.stepChapter(1)
                            }
                        }
                    }
                    delegate: Item {
                        id: part
                        required property string modelData
                        required property int index
                        width: strip.width
                        readonly property bool loaded: tile.status === Image.Ready
                        readonly property real cachedRatio: (r.ratioRev >= 0 && r._ratioMap[part.modelData]) ? r._ratioMap[part.modelData] : 1.45
                        height: Math.round((r.host.readerFitMode === "height" ? strip.height : width) * (loaded ? (tile.sourceSize.height / Math.max(1, tile.sourceSize.width)) : cachedRatio) * r.zoomLevel)
                        Image {
                            id: tile
                            anchors.centerIn: parent
                            width: Math.min(parent.width * r.zoomLevel, parent.width)
                            height: parent.height
                            source: r.pageSource(part.modelData)
                            asynchronous: true
                            cache: true
                            fillMode: Image.PreserveAspectFit
                            onStatusChanged: {
                                if (status === Image.Ready && sourceSize.width > 0 && sourceSize.height > 0) {
                                    r.setRatio(part.modelData, sourceSize.height / sourceSize.width);
                                    if (r.interacted)
                                        Qt.callLater(r.track);
                                } else if (status === Image.Error) {
                                    r.retryPageUrl(part.modelData, false);
                                }
                            }
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            visible: tile.status === Image.Error
                            width: retryTileTxt.implicitWidth + 20
                            height: 30
                            radius: 6
                            color: Qt.alpha("#000000", 0.72)
                            border.width: 1
                            border.color: r.host.pop
                            Text {
                                id: retryTileTxt
                                anchors.centerIn: parent
                                color: "white"
                                textFormat: Text.PlainText
                                font.pixelSize: 11
                                text: "Page error • Retry ↻"
                            }
                            TapHandler {
                                onTapped: r.retryPageUrl(part.modelData, true)
                            }
                        }
                    }
                }
            }

            // Ночной фильтр затемнения (0–50%)
            Rectangle {
                anchors.fill: parent
                visible: r.host.readerNightDim > 0.005
                color: "#000000"
                opacity: r.host.readerNightDim
                z: 8
            }

            // Кнопка ретрая битой страницы в одиночном режиме (без r.load())
            Rectangle {
                anchors.centerIn: parent
                z: 10
                visible: !r.vertical && !r.isDouble && Boolean(viewerLoader.item && viewerLoader.item.imageStatus === Image.Error)
                width: singleErrTxt.implicitWidth + 24
                height: 34
                radius: 7
                color: Qt.alpha("#000000", 0.8)
                border.width: 1
                border.color: r.host.pop
                Text {
                    id: singleErrTxt
                    anchors.centerIn: parent
                    color: "white"
                    textFormat: Text.PlainText
                    font.bold: true
                    text: "Page error • Retry ↻"
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: r.retryPageUrl(r.pages[r.page] || "", true)
                }
            }

            Text {
                anchors.centerIn: parent
                z: 9
                width: parent.width - 20
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                color: "white"
                visible: r.message !== ""
                text: r.message
            }

            // Зона наведения в Zen-режиме для показа/скрытия панелей
            HoverHandler {
                enabled: r.host.isZen
                onPointChanged: {
                    const py = point.position.y;
                    r.zenControlsVisible = py < 64 || py > viewport.height - 64;
                }
            }
        }
        // Слайдер страниц (Scrubber)
        RowLayout {
            visible: r.pages.length > 1 && (!r.host.isZen || r.zenControlsVisible)
            Layout.fillWidth: true
            Layout.leftMargin: r.host.isZen ? 10 : 0
            Layout.rightMargin: r.host.isZen ? 10 : 0
            spacing: 8
            Slider {
                id: pageScrubber
                Layout.fillWidth: true
                from: 0
                to: Math.max(0, r.pages.length - 1)
                stepSize: 1
                value: r.page
                onMoved: {
                    const target = Math.round(value);
                    r.interacted = true;
                    r.page = target;
                    if (r.vertical && viewerLoader.item && viewerLoader.item.scrollToPage) {
                        r.restoringScroll = true;
                        viewerLoader.item.scrollToPage(target);
                        Qt.callLater(() => { r.restoringScroll = false; });
                    }
                    r.maybePrefetchNextChapter();
                    save.restart();
                }
            }
            Text {
                color: r.host.isZen ? "white" : r.host.fg
                textFormat: Text.PlainText
                font.pixelSize: 11
                font.bold: true
                text: (r.page + 1) + "/" + r.pages.length
            }
        }
        RowLayout {
            visible: !r.host.isZen || r.zenControlsVisible
            Layout.fillWidth: true
            Layout.margins: r.host.isZen ? 8 : 0
            spacing: 4
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                allowAnim: r.host.motion
                enabled: r.prevChapterIdx >= 0
                text: "Ch. -"
                onClicked: r.stepChapter(-1)
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                allowAnim: r.host.motion
                text: r.vertical ? "↑" : "←"
                onClicked: r.turn(r.vertical ? -1 : (r.isRtl ? 1 : -1))
            }
            Text {
                Layout.fillWidth: true
                text: r.readMode.toUpperCase() + (r.zoomLevel > 1.05 ? (" " + r.zoomLevel.toFixed(1) + "×") : "") + "   " + (r.pages.length ? r.page + 1 : 0) + " / " + r.pages.length
                textFormat: Text.PlainText
                color: r.host.isZen ? "white" : r.host.fg
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                allowAnim: r.host.motion
                visible: r.entry !== null
                text: r.entry?.read ? "✓ Read" : "Mark ✓"
                onClicked: r.toggleCurrentRead()
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                allowAnim: r.host.motion
                text: r.vertical ? "↓" : "→"
                onClicked: r.turn(r.vertical ? 1 : (r.isRtl ? -1 : 1))
            }
            DenpaKey {
                fgColor: r.host.isZen ? "white" : r.host.fg
                allowAnim: r.host.motion
                enabled: r.nextChapterIdx >= 0
                text: "Ch. +"
                onClicked: r.stepChapter(1)
            }
        }
    }
}

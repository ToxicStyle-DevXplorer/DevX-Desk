pragma ComponentBehavior: Bound

// =========================================================================
// [UI] STUDENT COMPANION — Flashcards Trainer (Obsidian Notes & Drafts)
// Crisp LaTeX RichText rendering, zero Russian on auto-scanned card faces,
// conditional scrollbar for long cards only, and lazy inline Create/Import menu.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../services"
import "../../../../components/Settings"
import "StudentLatex.js" as Latex

ColumnLayout {
    id: fcRoot

    required property var ui
    signal openNotesRequested()

    property string selectedSubject: "ALL"
    property string queueMode: "review" // "review" | "all" | "known"
    property var sessionDeck: []
    property int currentIndex: 0
    property bool cardFlipped: false
    property bool _animBusy: false
    property var _pendingMutator: null
    property int _slideDir: 1

    // Inline Create / Import Menu State (backing buffers for lazy Loader)
    property bool creatorOpen: false
    property string creatorTab: "create" // "create" | "import"
    property string creatorMsg: ""
    property bool creatorMsgIsErr: false
    property string createSubjBuf: ""
    property string createFrontBuf: ""
    property string createBackBuf: ""
    property string previewFrontBuf: ""
    property string previewBackBuf: ""
    property string importSubjBuf: ""
    property string importPathBuf: ""
    property string importTextBuf: ""

    readonly property bool allowAnim: !ui.reduceMotion && !ui.perfMode

    Timer {
        id: previewDebounce
        interval: 120
        repeat: false
        onTriggered: {
            fcRoot.previewFrontBuf = fcRoot.createFrontBuf;
            fcRoot.previewBackBuf = fcRoot.createBackBuf;
        }
    }

    readonly property var currentCard: (currentIndex >= 0 && currentIndex < sessionDeck.length)
                                       ? sessionDeck[currentIndex] : null

    readonly property bool currentCardDeletable: currentCard !== null
                                                 && (currentCard.kind === "custom" || currentCard.kind === "import")

    readonly property string currentCardStatus: {
        if (!currentCard) return "";
        const stats = StudentService.flashcardStats || ({});
        return stats[currentCard.id] ? String(stats[currentCard.id]) : "";
    }

    readonly property var subjectCards: {
        const list = StudentService.flashcardsList || [];
        if (selectedSubject === "ALL") return list;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (c && c.subject === selectedSubject) out.push(c);
        }
        return out;
    }

    readonly property int subjectTotal: subjectCards.length
    readonly property int subjectKnown: {
        const stats = StudentService.flashcardStats || ({});
        let n = 0;
        for (let i = 0; i < subjectCards.length; i++) {
            const c = subjectCards[i];
            if (c && stats[c.id] === "known") n++;
        }
        return n;
    }
    readonly property int subjectReview: Math.max(0, subjectTotal - subjectKnown)
    readonly property real masteryRatio: subjectTotal > 0 ? (subjectKnown / subjectTotal) : 0.0

    readonly property bool hasAnyStatInSubject: {
        const stats = StudentService.flashcardStats || ({});
        for (let i = 0; i < subjectCards.length; i++) {
            const c = subjectCards[i];
            if (c && stats[c.id] !== undefined) return true;
        }
        return false;
    }

    readonly property var subjectBarItems: {
        const items = [{ value: "ALL", label: "Все" }];
        const subjects = StudentService.flashcardSubjects();
        for (let i = 0; i < subjects.length; i++) {
            items.push({ value: subjects[i], label: subjects[i] });
        }
        return items;
    }

    readonly property var modeBarItems: [
        { value: "review", label: "Повторить (" + subjectReview + ")" },
        { value: "all",    label: "Все (" + subjectTotal + ")" },
        { value: "known",  label: "Знаю (" + subjectKnown + ")" }
    ]

    readonly property var creatorTabItems: [
        { value: "create", label: "Написать карточку" },
        { value: "import", label: "Импорт .txt / .md" }
    ]

    readonly property string frontHtml: currentCard
                                        ? Latex.toRichHtml(currentCard.front, String(fcRoot.ui.accent), String(fcRoot.ui.cTextDim))
                                        : ""
    readonly property string backHtml: currentCard
                                       ? Latex.toRichHtml(currentCard.back, String(fcRoot.ui.accent), String(fcRoot.ui.cTextDim))
                                       : ""

    spacing: 12

    function _shuffleArray(arr) {
        const copy = arr.slice();
        for (let i = copy.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            const tmp = copy[i];
            copy[i] = copy[j];
            copy[j] = tmp;
        }
        return copy;
    }

    function openCreator(tabName) {
        creatorTab = tabName || "create";
        creatorMsg = "";
        creatorMsgIsErr = false;
        const defSubj = selectedSubject !== "ALL" ? selectedSubject : (StudentService.defaultNoteSubject() || "General");
        if (createSubjBuf.trim() === "") createSubjBuf = defSubj;
        if (importSubjBuf.trim() === "") importSubjBuf = defSubj;
        creatorOpen = true;
    }

    function closeCreator() {
        creatorOpen = false;
        creatorMsg = "";
        creatorMsgIsErr = false;
    }

    function focusSubject(subject) {
        closeCreator();
        const s = String(subject || "").trim();
        const available = StudentService.flashcardSubjects();
        selectedSubject = (s && available.indexOf(s) !== -1) ? s : "ALL";
        rebuildDeck(false);
    }

    function submitCustomCard() {
        const subj = createSubjBuf.trim() || (selectedSubject !== "ALL" ? selectedSubject : "General");
        const res = StudentService.addCustomFlashcard(subj, createFrontBuf, createBackBuf);
        if (!res.ok) {
            creatorMsgIsErr = true;
            creatorMsg = res.error;
            return;
        }
        createFrontBuf = "";
        createBackBuf = "";
        previewFrontBuf = "";
        previewBackBuf = "";
        creatorMsgIsErr = false;
        creatorMsg = "Карточка добавлена в «" + subj + "»";
        fcRoot.ui.notify("Карточка добавлена");
    }

    function rebuildDeck(doShuffle) {
        if (selectedSubject !== "ALL") {
            const subjects = StudentService.flashcardSubjects();
            if (subjects.indexOf(selectedSubject) < 0) {
                selectedSubject = "ALL";
            }
        }
        const stats = StudentService.flashcardStats || ({});
        const base = subjectCards;
        const filtered = [];
        for (let i = 0; i < base.length; i++) {
            const c = base[i];
            if (!c) continue;
            const st = stats[c.id] || "";
            if (queueMode === "review") {
                if (st !== "known") filtered.push(c);
            } else if (queueMode === "known") {
                if (st === "known") filtered.push(c);
            } else {
                filtered.push(c);
            }
        }
        sessionDeck = doShuffle ? _shuffleArray(filtered) : filtered;
        currentIndex = 0;
        cardFlipped = false;
        bodyFlick.contentY = 0;
        flipScale.xScale = 1.0;
        slideShift.x = 0;
        cardWrapper.opacity = 1.0;
    }

    function flipCard() {
        if (!currentCard || _animBusy) return;
        if (!allowAnim) {
            cardFlipped = !cardFlipped;
            bodyFlick.contentY = 0;
            return;
        }
        _animBusy = true;
        flipAnim.restart();
    }

    function _transitionCard(dir, mutatorFn) {
        if (_animBusy) return;
        if (!allowAnim) {
            mutatorFn();
            cardFlipped = false;
            bodyFlick.contentY = 0;
            return;
        }
        _animBusy = true;
        _slideDir = dir;
        _pendingMutator = mutatorFn;
        slideAnim.restart();
    }

    function markKnown() {
        if (!currentCard || _animBusy) return;
        const card = currentCard;
        const mode = queueMode;
        const idx = currentIndex;
        StudentService.markFlashcard(card.id, "known");

        _transitionCard(1, () => {
            const nextDeck = fcRoot.sessionDeck.slice();
            if (mode === "review") {
                nextDeck.splice(idx, 1);
                fcRoot.sessionDeck = nextDeck;
                fcRoot.currentIndex = nextDeck.length === 0 ? 0 : (idx >= nextDeck.length ? 0 : idx);
            } else if (nextDeck.length > 0) {
                fcRoot.currentIndex = (idx + 1) % nextDeck.length;
            }
        });
    }

    function markRepeat() {
        if (!currentCard || _animBusy) return;
        const card = currentCard;
        const mode = queueMode;
        const idx = currentIndex;
        StudentService.markFlashcard(card.id, "repeat");

        _transitionCard(-1, () => {
            const nextDeck = fcRoot.sessionDeck.slice();
            if (mode === "review") {
                if (nextDeck.length > 1) {
                    const removed = nextDeck.splice(idx, 1)[0];
                    nextDeck.push(removed);
                    fcRoot.sessionDeck = nextDeck;
                    fcRoot.currentIndex = idx >= nextDeck.length ? 0 : idx;
                }
            } else if (mode === "known") {
                nextDeck.splice(idx, 1);
                fcRoot.sessionDeck = nextDeck;
                fcRoot.currentIndex = nextDeck.length === 0 ? 0 : (idx >= nextDeck.length ? 0 : idx);
            } else if (nextDeck.length > 0) {
                fcRoot.currentIndex = (idx + 1) % nextDeck.length;
            }
        });
    }

    function deleteActiveCustomCard() {
        if (!currentCardDeletable || !currentCard || _animBusy) return;
        StudentService.deleteCustomFlashcard(currentCard.id);
        fcRoot.ui.notify("Карточка удалена");
    }

    function prevCard() {
        if (sessionDeck.length <= 1 || _animBusy) return;
        _transitionCard(-1, () => {
            const len = fcRoot.sessionDeck.length;
            if (len > 0) fcRoot.currentIndex = (fcRoot.currentIndex - 1 + len) % len;
        });
    }

    function nextCard() {
        if (sessionDeck.length <= 1 || _animBusy) return;
        _transitionCard(1, () => {
            const len = fcRoot.sessionDeck.length;
            if (len > 0) fcRoot.currentIndex = (fcRoot.currentIndex + 1) % len;
        });
    }

    function shuffleDeck() {
        if (subjectTotal === 0) return;
        rebuildDeck(true);
        ui.notify("Колода перемешана");
    }

    function handleKey(event) {
        if (creatorOpen) {
            if (event.key === Qt.Key_Escape) {
                closeCreator();
                return true;
            }
            return false;
        }
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            flipCard();
            return true;
        }
        if (event.key === Qt.Key_Left || event.key === Qt.Key_1) {
            markRepeat();
            return true;
        }
        if (event.key === Qt.Key_Right || event.key === Qt.Key_2) {
            markKnown();
            return true;
        }
        if (event.key === Qt.Key_R) {
            shuffleDeck();
            return true;
        }
        return false;
    }

    Component.onCompleted: rebuildDeck(false)

    Connections {
        target: StudentService
        function onFlashcardsListChanged() {
            fcRoot.rebuildDeck(false);
        }
        function onFlashcardFilePicked(path) {
            fcRoot.importPathBuf = path;
            fcRoot.creatorMsgIsErr = false;
            fcRoot.creatorMsg = "Выбран файл: " + path.split("/").pop();
        }
        function onFlashcardsImported(ok, addedCount, errorMsg) {
            if (ok) {
                fcRoot.creatorMsgIsErr = addedCount === 0;
                fcRoot.creatorMsg = addedCount > 0
                                    ? ("Импортировано карточек: " + addedCount)
                                    : (errorMsg || "Новых карточек не найдено");
                if (addedCount > 0) {
                    fcRoot.importTextBuf = "";
                    fcRoot.ui.notify("Импортировано: " + addedCount);
                }
            } else {
                fcRoot.creatorMsgIsErr = true;
                fcRoot.creatorMsg = errorMsg || "Ошибка импорта";
            }
        }
    }

    // --- Animations ---
    SequentialAnimation {
        id: flipAnim
        NumberAnimation {
            target: flipScale
            property: "xScale"
            from: 1.0
            to: 0.0
            duration: 105
            easing.type: Easing.InQuad
        }
        ScriptAction {
            script: {
                fcRoot.cardFlipped = !fcRoot.cardFlipped;
                bodyFlick.contentY = 0;
            }
        }
        NumberAnimation {
            target: flipScale
            property: "xScale"
            from: 0.0
            to: 1.0
            duration: 155
            easing.type: Easing.OutBack
            easing.overshoot: 0.72
        }
        ScriptAction {
            script: fcRoot._animBusy = false
        }
    }

    SequentialAnimation {
        id: slideAnim
        ParallelAnimation {
            NumberAnimation {
                target: slideShift
                property: "x"
                to: -fcRoot._slideDir * 28
                duration: 95
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: cardWrapper
                property: "opacity"
                to: 0.0
                duration: 90
                easing.type: Easing.InQuad
            }
        }
        ScriptAction {
            script: {
                if (typeof fcRoot._pendingMutator === "function") {
                    const fn = fcRoot._pendingMutator;
                    fcRoot._pendingMutator = null;
                    fn();
                }
                fcRoot.cardFlipped = false;
                bodyFlick.contentY = 0;
                flipScale.xScale = 1.0;
                slideShift.x = fcRoot._slideDir * 24;
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: slideShift
                property: "x"
                to: 0
                duration: 175
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: cardWrapper
                property: "opacity"
                to: 1.0
                duration: 165
                easing.type: Easing.OutCubic
            }
        }
        ScriptAction {
            script: fcRoot._animBusy = false
        }
    }

    // =========================================================================
    // 1. TOP FILTER & CONTROLS CARD
    // =========================================================================
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: topCol.implicitHeight + 28
        radius: fcRoot.ui.isManga ? fcRoot.ui.r(20) : fcRoot.ui.r(26)
        color: fcRoot.ui.cardColor
        border.width: fcRoot.ui.isManga ? 1 : fcRoot.ui.cardBorderW
        border.color: fcRoot.ui.isManga ? fcRoot.ui.inkBorder : fcRoot.ui.glass(fcRoot.ui.cText, 0.07)

        ColumnLayout {
            id: topCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            // Row 1: Summary & Actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Флеш-карточки из конспектов"
                        color: fcRoot.ui.cText
                        font.family: fcRoot.ui.fontUi
                        font.pixelSize: fcRoot.ui.fs(15)
                        font.bold: true
                    }
                    Text {
                        text: StudentService.flashcardsLoading
                              ? "Сканирование Obsidian Vault и черновиков..."
                              : ("К повторению: " + fcRoot.subjectReview + " · Знаю: " + fcRoot.subjectKnown + " · Всего: " + fcRoot.subjectTotal)
                        color: fcRoot.ui.cTextDim
                        font.family: fcRoot.ui.fontUi
                        font.pixelSize: fcRoot.ui.fs(11)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                StudentIosButton_UX {
                    ui: fcRoot.ui
                    primary: true
                    implicitHeight: 32
                    icon: fcRoot.creatorOpen ? "\uf00d" : "\uf067"
                    text: fcRoot.creatorOpen ? "Закрыть" : "Карточки"
                    onClicked: {
                        if (fcRoot.creatorOpen) fcRoot.closeCreator();
                        else fcRoot.openCreator("create");
                    }
                }

                StudentIosButton_UX {
                    ui: fcRoot.ui
                    primary: false
                    implicitHeight: 32
                    icon: "\uf074"
                    text: "Перемешать"
                    enabled: fcRoot.sessionDeck.length > 1 && !fcRoot.creatorOpen
                    onClicked: fcRoot.shuffleDeck()
                }

                StudentIosButton_UX {
                    ui: fcRoot.ui
                    primary: false
                    implicitHeight: 32
                    icon: "\uf021"
                    text: StudentService.flashcardsLoading ? "Сканирую…" : "Обновить"
                    enabled: !StudentService.flashcardsLoading
                    onClicked: {
                        StudentService.refreshFlashcards();
                        fcRoot.ui.notify("Пересканирование конспектов...");
                    }
                }

                StudentIosButton_UX {
                    ui: fcRoot.ui
                    primary: false
                    implicitHeight: 32
                    icon: "\uf0e2"
                    text: "Сброс"
                    enabled: fcRoot.hasAnyStatInSubject
                    onClicked: {
                        StudentService.resetFlashcardProgress(fcRoot.selectedSubject);
                        fcRoot.rebuildDeck(false);
                        fcRoot.ui.notify("Прогресс карточек сброшен");
                    }
                }
            }

            // Row 2: Subject Segmented Filter Bar (zero dots, proportional full width)
            StudentSegmentedBar_UX {
                ui: fcRoot.ui
                items: fcRoot.subjectBarItems
                currentValue: fcRoot.selectedSubject
                proportionalWidth: true
                trackHeight: 34
                onSelected: (val) => {
                    fcRoot.selectedSubject = String(val);
                    fcRoot.rebuildDeck(false);
                }
            }

            // Row 3: Queue Mode + Mastery Progress Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                StudentSegmentedBar_UX {
                    ui: fcRoot.ui
                    autoWidth: true
                    proportionalWidth: false
                    trackHeight: 32
                    fontSize: fcRoot.ui.fs(11)
                    items: fcRoot.modeBarItems
                    currentValue: fcRoot.queueMode
                    onSelected: (val) => {
                        fcRoot.queueMode = String(val);
                        fcRoot.rebuildDeck(false);
                    }
                }

                Item { Layout.fillWidth: true }

                RowLayout {
                    spacing: 8
                    Layout.preferredWidth: 200

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 8
                        radius: 4
                        color: fcRoot.ui.glass(fcRoot.ui.cText, 0.10)
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * fcRoot.masteryRatio)
                            radius: 4
                            color: fcRoot.ui.cSuccess
                            Behavior on width {
                                enabled: fcRoot.allowAnim
                                NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Text {
                        text: Math.round(fcRoot.masteryRatio * 100) + "%"
                        color: fcRoot.masteryRatio >= 1.0 && fcRoot.subjectTotal > 0 ? fcRoot.ui.cSuccess : fcRoot.ui.cTextDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: fcRoot.ui.fs(11)
                        font.bold: true
                        Layout.preferredWidth: 36
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. STAGE: CREATE/IMPORT MENU  OR  INTERACTIVE FLIP CARD
    // =========================================================================
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // ---------------------------------------------------------------------
        // 2A. INLINE CREATE / IMPORT CARDS MENU (lazy Loader: 0 nodes at rest)
        // ---------------------------------------------------------------------
        Loader {
            active: fcRoot.creatorOpen
            visible: active
            anchors.fill: parent
            sourceComponent: Rectangle {
                id: creatorCard
                radius: fcRoot.ui.isManga ? fcRoot.ui.r(22) : fcRoot.ui.r(28)
                color: fcRoot.ui.cardColor
                border.width: 1.5
                border.color: Qt.alpha(fcRoot.ui.accent, 0.45)
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        StudentSegmentedBar_UX {
                            ui: fcRoot.ui
                            autoWidth: true
                            proportionalWidth: false
                            trackHeight: 34
                            items: fcRoot.creatorTabItems
                            currentValue: fcRoot.creatorTab
                            onSelected: (val) => {
                                fcRoot.creatorTab = String(val);
                                fcRoot.creatorMsg = "";
                                fcRoot.creatorMsgIsErr = false;
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            implicitWidth: 30
                            implicitHeight: 30
                            radius: fcRoot.ui.r(12)
                            color: closeCrM.containsMouse ? fcRoot.ui.glass(fcRoot.ui.cText, 0.14) : fcRoot.ui.glass(fcRoot.ui.cText, 0.06)
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                textFormat: Text.PlainText
                                color: fcRoot.ui.cText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15
                                font.bold: true
                            }
                            MouseArea {
                                id: closeCrM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: fcRoot.closeCreator()
                            }
                        }
                    }

                    // CREATE TAB
                    ColumnLayout {
                        visible: fcRoot.creatorTab === "create"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "Предмет:"
                                textFormat: Text.PlainText
                                color: fcRoot.ui.cTextDim
                                font.family: fcRoot.ui.fontUi
                                font.pixelSize: fcRoot.ui.fs(11)
                            }
                            SettingsKit_UI.SField {
                                id: createSubjectInput
                                ui: fcRoot.ui
                                Layout.fillWidth: false
                                Layout.preferredWidth: 180
                                implicitHeight: 32
                                text: fcRoot.createSubjBuf
                                onTextChanged: if (text !== fcRoot.createSubjBuf) fcRoot.createSubjBuf = text
                                placeholder: "CAL1, INTRO IT..."
                            }
                            Flickable {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                contentWidth: quickSubjRow.implicitWidth
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                Row {
                                    id: quickSubjRow
                                    spacing: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    Repeater {
                                        model: StudentService.cachedUniqueSubjects
                                        delegate: Rectangle {
                                            id: qSubjChip
                                            required property var modelData
                                            height: 26
                                            width: qSubjLbl.implicitWidth + 16
                                            radius: fcRoot.ui.r(10)
                                            color: fcRoot.createSubjBuf.trim() === String(qSubjChip.modelData)
                                                   ? Qt.alpha(fcRoot.ui.accent, 0.22)
                                                   : fcRoot.ui.glass(fcRoot.ui.cText, 0.06)
                                            border.width: 1
                                            border.color: fcRoot.createSubjBuf.trim() === String(qSubjChip.modelData)
                                                          ? Qt.alpha(fcRoot.ui.accent, 0.50)
                                                          : "transparent"
                                            Text {
                                                id: qSubjLbl
                                                anchors.centerIn: parent
                                                text: String(qSubjChip.modelData)
                                                textFormat: Text.PlainText
                                                color: fcRoot.createSubjBuf.trim() === String(qSubjChip.modelData)
                                                       ? fcRoot.ui.accent : fcRoot.ui.cTextDim
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: fcRoot.createSubjBuf = String(qSubjChip.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        SettingsKit_UI.SField {
                            id: createFrontInput
                            ui: fcRoot.ui
                            Layout.fillWidth: true
                            implicitHeight: 38
                            text: fcRoot.createFrontBuf
                            onTextChanged: {
                                if (text !== fcRoot.createFrontBuf) {
                                    fcRoot.createFrontBuf = text;
                                    previewDebounce.restart();
                                }
                            }
                            placeholder: "TERM / Question (supports $LaTeX$ e.g. $\\int x\\,dx$)"
                            onAccepted: createBackEdit.forceActiveFocus()
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: fcRoot.ui.r(14)
                            color: fcRoot.ui.isDark ? Qt.alpha(fcRoot.ui.cBg, 0.72) : Qt.alpha(fcRoot.ui.cText, 0.04)
                            border.width: createBackEdit.activeFocus ? 1.5 : 1
                            border.color: createBackEdit.activeFocus ? fcRoot.ui.accent : fcRoot.ui.glass(fcRoot.ui.cText, 0.10)
                            clip: true

                            Flickable {
                                id: createBackFlick
                                anchors.fill: parent
                                anchors.margins: 10
                                contentWidth: width
                                contentHeight: Math.max(height, createBackEdit.contentHeight + 8)
                                clip: true
                                pixelAligned: true
                                TextEdit {
                                    id: createBackEdit
                                    width: createBackFlick.width
                                    height: Math.max(createBackFlick.height, contentHeight)
                                    text: fcRoot.createBackBuf
                                    textFormat: TextEdit.PlainText
                                    onTextChanged: {
                                        if (text !== fcRoot.createBackBuf) {
                                            fcRoot.createBackBuf = text;
                                            previewDebounce.restart();
                                        }
                                    }
                                    color: fcRoot.ui.cText
                                    selectionColor: fcRoot.ui.accent
                                    selectedTextColor: fcRoot.ui.onAccent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: fcRoot.ui.fs(13)
                                    wrapMode: TextEdit.Wrap
                                    selectByMouse: true
                                }
                                Text {
                                    visible: createBackEdit.text.length === 0
                                    text: "ANSWER / Definition (supports $LaTeX$ e.g. $F'(x) = f(x)$ or $$\\frac{x^2}{2} + C$$)"
                                    textFormat: Text.PlainText
                                    color: Qt.alpha(fcRoot.ui.cTextDim, 0.65)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: fcRoot.ui.fs(12)
                                    wrapMode: Text.WordWrap
                                    width: createBackFlick.width
                                }
                            }
                        }

                        // Debounced Live LaTeX Preview
                        Rectangle {
                            visible: Latex.hasLatex(fcRoot.previewFrontBuf) || Latex.hasLatex(fcRoot.previewBackBuf)
                            Layout.fillWidth: true
                            implicitHeight: Math.min(92, previewCol.implicitHeight + 16)
                            radius: fcRoot.ui.r(12)
                            color: fcRoot.ui.glass(fcRoot.ui.accent, fcRoot.ui.isDark ? 0.12 : 0.08)
                            border.width: 1
                            border.color: Qt.alpha(fcRoot.ui.accent, 0.30)
                            clip: true
                            ColumnLayout {
                                id: previewCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 4
                                Text {
                                    visible: fcRoot.previewFrontBuf.trim() !== ""
                                    Layout.fillWidth: true
                                    textFormat: Text.RichText
                                    text: Latex.toRichHtml(fcRoot.previewFrontBuf, String(fcRoot.ui.accent), String(fcRoot.ui.cTextDim))
                                    color: fcRoot.ui.cText
                                    font.family: fcRoot.ui.fontUi
                                    font.pixelSize: fcRoot.ui.fs(12)
                                    font.bold: true
                                    wrapMode: Text.WordWrap
                                }
                                Text {
                                    visible: fcRoot.previewBackBuf.trim() !== ""
                                    Layout.fillWidth: true
                                    textFormat: Text.RichText
                                    text: Latex.toRichHtml(fcRoot.previewBackBuf, String(fcRoot.ui.accent), String(fcRoot.ui.cTextDim))
                                    color: fcRoot.ui.cTextDim
                                    font.family: fcRoot.ui.fontUi
                                    font.pixelSize: fcRoot.ui.fs(12)
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: fcRoot.creatorMsg
                                textFormat: Text.PlainText
                                color: fcRoot.creatorMsgIsErr ? fcRoot.ui.cDanger : fcRoot.ui.cSuccess
                                font.family: fcRoot.ui.fontUi
                                font.pixelSize: fcRoot.ui.fs(11)
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            StudentIosButton_UX {
                                ui: fcRoot.ui
                                primary: false
                                implicitHeight: 34
                                text: "Отмена"
                                onClicked: fcRoot.closeCreator()
                            }
                            StudentIosButton_UX {
                                ui: fcRoot.ui
                                primary: true
                                implicitHeight: 34
                                icon: "\uf067"
                                text: "Добавить карточку"
                                onClicked: fcRoot.submitCustomCard()
                            }
                        }
                    }

                    // IMPORT TAB
                    ColumnLayout {
                        visible: fcRoot.creatorTab === "import"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "Предмет:"
                                textFormat: Text.PlainText
                                color: fcRoot.ui.cTextDim
                                font.family: fcRoot.ui.fontUi
                                font.pixelSize: fcRoot.ui.fs(11)
                            }
                            SettingsKit_UI.SField {
                                ui: fcRoot.ui
                                Layout.fillWidth: false
                                Layout.preferredWidth: 180
                                implicitHeight: 34
                                text: fcRoot.importSubjBuf
                                onTextChanged: if (text !== fcRoot.importSubjBuf) fcRoot.importSubjBuf = text
                                placeholder: "CAL1, AE1..."
                            }
                            SettingsKit_UI.SField {
                                ui: fcRoot.ui
                                Layout.fillWidth: true
                                implicitHeight: 34
                                text: fcRoot.importPathBuf
                                onTextChanged: if (text !== fcRoot.importPathBuf) fcRoot.importPathBuf = text
                                placeholder: "Путь к файлу (.txt, .md, .tsv, .csv)..."
                            }
                            StudentIosButton_UX {
                                ui: fcRoot.ui
                                primary: false
                                implicitHeight: 34
                                icon: "\uf07c"
                                text: "Обзор…"
                                onClicked: StudentService.pickFlashcardImportFile()
                            }
                            StudentIosButton_UX {
                                ui: fcRoot.ui
                                primary: true
                                implicitHeight: 34
                                icon: "\uf019"
                                text: "Импорт файла"
                                enabled: fcRoot.importPathBuf.trim() !== ""
                                onClicked: StudentService.importFlashcardsFromFile(fcRoot.importSubjBuf, fcRoot.importPathBuf)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: fcRoot.ui.r(14)
                            color: fcRoot.ui.isDark ? Qt.alpha(fcRoot.ui.cBg, 0.72) : Qt.alpha(fcRoot.ui.cText, 0.04)
                            border.width: importTextEdit.activeFocus ? 1.5 : 1
                            border.color: importTextEdit.activeFocus ? fcRoot.ui.accent : fcRoot.ui.glass(fcRoot.ui.cText, 0.10)
                            clip: true

                            Flickable {
                                id: importTextFlick
                                anchors.fill: parent
                                anchors.margins: 10
                                contentWidth: width
                                contentHeight: Math.max(height, importTextEdit.contentHeight + 8)
                                clip: true
                                pixelAligned: true
                                TextEdit {
                                    id: importTextEdit
                                    width: importTextFlick.width
                                    height: Math.max(importTextFlick.height, contentHeight)
                                    text: fcRoot.importTextBuf
                                    textFormat: TextEdit.PlainText
                                    onTextChanged: if (text !== fcRoot.importTextBuf) fcRoot.importTextBuf = text
                                    color: fcRoot.ui.cText
                                    selectionColor: fcRoot.ui.accent
                                    selectedTextColor: fcRoot.ui.onAccent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: fcRoot.ui.fs(12)
                                    wrapMode: TextEdit.Wrap
                                    selectByMouse: true
                                }
                                Text {
                                    visible: importTextEdit.text.length === 0
                                    text: "Вставь список карточек (одна строка = одна карточка):\n\nDerivative — rate of change of a function\nubiquitous\tвездесущий\n- **CPU** — Central Processing Unit\n| Term | Definition |\n| --- | --- |\n| **RAM** | Random Access Memory |"
                                    textFormat: Text.PlainText
                                    color: Qt.alpha(fcRoot.ui.cTextDim, 0.65)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: fcRoot.ui.fs(12)
                                    wrapMode: Text.WordWrap
                                    width: importTextFlick.width
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: fcRoot.creatorMsg
                                textFormat: Text.PlainText
                                color: fcRoot.creatorMsgIsErr ? fcRoot.ui.cDanger : fcRoot.ui.cSuccess
                                font.family: fcRoot.ui.fontUi
                                font.pixelSize: fcRoot.ui.fs(11)
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            StudentIosButton_UX {
                                ui: fcRoot.ui
                                primary: false
                                implicitHeight: 34
                                text: "Закрыть"
                                onClicked: fcRoot.closeCreator()
                            }
                            StudentIosButton_UX {
                                ui: fcRoot.ui
                                primary: true
                                implicitHeight: 34
                                icon: "\uf093"
                                text: "Импорт текста"
                                enabled: fcRoot.importTextBuf.trim() !== ""
                                onClicked: StudentService.importFlashcardsFromText(fcRoot.importSubjBuf, fcRoot.importTextBuf)
                            }
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // 2B. ACTIVE FLIP CARD (Zero Russian on card face, LaTeX RichText)
        // ---------------------------------------------------------------------
        Item {
            id: cardWrapper
            visible: !fcRoot.creatorOpen && fcRoot.currentCard !== null
            anchors.centerIn: parent
            width: Math.min(parent.width, 760)
            height: Math.min(parent.height, 420)

            transform: [
                Scale {
                    id: flipScale
                    origin.x: cardWrapper.width / 2
                    origin.y: cardWrapper.height / 2
                    xScale: 1.0
                    yScale: 1.0
                },
                Translate {
                    id: slideShift
                    x: 0
                }
            ]

            // Manga hard offset shadow
            Rectangle {
                visible: fcRoot.ui.isManga
                x: 3; y: 3
                width: parent.width
                height: parent.height
                radius: fcRoot.ui.r(22)
                color: fcRoot.cardFlipped ? fcRoot.ui.hardShadowActive : fcRoot.ui.hardShadow
            }

            Rectangle {
                id: cardFace
                anchors.fill: parent
                radius: fcRoot.ui.isManga ? fcRoot.ui.r(22) : fcRoot.ui.r(28)
                color: fcRoot.ui.cardColor
                border.width: fcRoot.cardFlipped ? 1.5 : (fcRoot.ui.isManga ? 1 : Math.max(1, fcRoot.ui.cardBorderW))
                border.color: fcRoot.cardFlipped
                              ? Qt.alpha(fcRoot.ui.cSuccess, 0.55)
                              : (fcRoot.ui.isManga ? fcRoot.ui.inkBorder : fcRoot.ui.glass(fcRoot.ui.cText, 0.08))
                clip: true

                Behavior on border.color {
                    enabled: fcRoot.allowAnim
                    ColorAnimation { duration: 160 }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop {
                            position: 0.0
                            color: Qt.alpha(fcRoot.cardFlipped ? fcRoot.ui.cSuccess : fcRoot.ui.accent, fcRoot.ui.isDark ? 0.10 : 0.06)
                        }
                        GradientStop { position: 0.45; color: "transparent" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                TapHandler {
                    onTapped: fcRoot.flipCard()
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 22
                    spacing: 14

                    // Card Top Metadata Row (English only on card face)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            radius: fcRoot.ui.r(10)
                            color: Qt.alpha(fcRoot.cardFlipped ? fcRoot.ui.cSuccess : fcRoot.ui.accent, fcRoot.ui.isDark ? 0.22 : 0.15)
                            implicitWidth: sideTxt.implicitWidth + 14
                            implicitHeight: 22
                            Text {
                                id: sideTxt
                                anchors.centerIn: parent
                                text: fcRoot.cardFlipped ? "ANSWER" : "TERM"
                                color: fcRoot.cardFlipped ? fcRoot.ui.cSuccess : fcRoot.ui.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Rectangle {
                            visible: fcRoot.currentCard !== null && (fcRoot.currentCard.subject || "") !== ""
                            radius: fcRoot.ui.r(9)
                            color: fcRoot.ui.glass(fcRoot.ui.cText, 0.08)
                            implicitWidth: cSubjTxt.implicitWidth + 12
                            implicitHeight: 22
                            Text {
                                id: cSubjTxt
                                anchors.centerIn: parent
                                text: fcRoot.currentCard ? String(fcRoot.currentCard.subject || "") : ""
                                color: fcRoot.ui.cText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Rectangle {
                            visible: fcRoot.currentCardStatus !== ""
                            radius: fcRoot.ui.r(9)
                            color: Qt.alpha(fcRoot.currentCardStatus === "known" ? fcRoot.ui.cSuccess : fcRoot.ui.cWarning, 0.18)
                            implicitWidth: cStatTxt.implicitWidth + 12
                            implicitHeight: 22
                            Text {
                                id: cStatTxt
                                anchors.centerIn: parent
                                text: fcRoot.currentCardStatus === "known" ? "KNOWN" : "REVIEW"
                                color: fcRoot.currentCardStatus === "known" ? fcRoot.ui.cSuccess : fcRoot.ui.cWarning
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            visible: fcRoot.currentCard !== null && (fcRoot.currentCard.source || "") !== ""
                            text: fcRoot.currentCard ? String(fcRoot.currentCard.source || "") : ""
                            color: fcRoot.ui.cTextDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: fcRoot.ui.fs(10)
                            elide: Text.ElideMiddle
                            Layout.maximumWidth: 220
                        }

                        Rectangle {
                            radius: fcRoot.ui.r(9)
                            color: fcRoot.ui.glass(fcRoot.ui.cText, 0.07)
                            implicitWidth: idxTxt.implicitWidth + 12
                            implicitHeight: 22
                            Text {
                                id: idxTxt
                                anchors.centerIn: parent
                                text: (fcRoot.currentIndex + 1) + " / " + fcRoot.sessionDeck.length
                                color: fcRoot.ui.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        // Delete button only for custom / imported cards
                        Rectangle {
                            visible: fcRoot.currentCardDeletable
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: fcRoot.ui.r(8)
                            color: delCustomM.containsMouse ? Qt.alpha(fcRoot.ui.cDanger, 0.22) : fcRoot.ui.glass(fcRoot.ui.cText, 0.06)
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: delCustomM.containsMouse ? fcRoot.ui.cDanger : fcRoot.ui.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                font.bold: true
                            }
                            MouseArea {
                                id: delCustomM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: fcRoot.deleteActiveCustomCard()
                            }
                        }
                    }

                    // Card Scrollable Body — scrollbar shown ONLY when content overflows!
                    Flickable {
                        id: bodyFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        readonly property bool needsScroll: bodyContentCol.implicitHeight > bodyFlick.height + 4
                        contentWidth: width
                        contentHeight: needsScroll ? bodyContentCol.implicitHeight : height
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: needsScroll
                        ScrollBar.vertical: SScrollBar {
                            ui: fcRoot.ui
                            visible: bodyFlick.needsScroll
                            enabled: bodyFlick.needsScroll
                            policy: bodyFlick.needsScroll ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                        }

                        ColumnLayout {
                            id: bodyContentCol
                            width: bodyFlick.needsScroll ? (bodyFlick.width - 22) : bodyFlick.width
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 14

                            // FRONT SIDE: Big centered term (LaTeX RichText)
                            Text {
                                visible: !fcRoot.cardFlipped
                                Layout.fillWidth: true
                                textFormat: Text.RichText
                                text: fcRoot.frontHtml
                                color: fcRoot.ui.cText
                                font.family: fcRoot.ui.fontUi
                                font.pixelSize: fcRoot.ui.fs(
                                    (fcRoot.currentCard && String(fcRoot.currentCard.front || "").length > 80) ? 19 : 26
                                )
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                lineHeight: 1.3
                            }

                            // BACK SIDE: Recap term + divider + full definition (LaTeX RichText)
                            Text {
                                visible: fcRoot.cardFlipped
                                Layout.fillWidth: true
                                textFormat: Text.RichText
                                text: fcRoot.frontHtml
                                color: fcRoot.ui.cTextDim
                                font.family: fcRoot.ui.fontUi
                                font.pixelSize: fcRoot.ui.fs(13)
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                            }

                            Rectangle {
                                visible: fcRoot.cardFlipped
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: Math.min(220, bodyContentCol.width * 0.45)
                                implicitHeight: 1
                                color: fcRoot.ui.glass(fcRoot.ui.cText, 0.12)
                            }

                            Text {
                                visible: fcRoot.cardFlipped
                                Layout.fillWidth: true
                                textFormat: Text.RichText
                                text: fcRoot.backHtml
                                color: fcRoot.ui.cText
                                font.family: fcRoot.ui.fontUi
                                font.pixelSize: fcRoot.ui.fs(18)
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                lineHeight: 1.45
                            }
                        }
                    }

                    // Bottom Shortcut Hint (English only on card face)
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: "Click / Space · Flip   ·   ← / 1 · Repeat   ·   → / 2 · Know   ·   R · Shuffle"
                        color: fcRoot.ui.cTextDim
                        opacity: 0.72
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: fcRoot.ui.fs(10)
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // 2C. EMPTY / LOADING / DONE STATE CARD (lazy Loader: 0 nodes when card active)
        // ---------------------------------------------------------------------
        Loader {
            active: !fcRoot.creatorOpen && fcRoot.currentCard === null
            anchors.centerIn: parent
            width: Math.min(parent.width, 580)
            sourceComponent: Rectangle {
                width: Math.min(fcRoot.width, 580)
                implicitHeight: emptyCol.implicitHeight + 48
                radius: fcRoot.ui.isManga ? fcRoot.ui.r(22) : fcRoot.ui.r(28)
                color: fcRoot.ui.cardColor
                border.width: fcRoot.ui.isManga ? 1 : Math.max(1, fcRoot.ui.cardBorderW)
                border.color: fcRoot.ui.isManga ? fcRoot.ui.inkBorder : fcRoot.ui.glass(fcRoot.ui.cText, 0.08)

                ColumnLayout {
                    id: emptyCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: 24
                    spacing: 12

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: StudentService.flashcardsLoading
                              ? "\uf110"
                              : ((fcRoot.subjectTotal > 0 && fcRoot.queueMode === "review") ? "\uf058" : "\uf02d")
                        textFormat: Text.PlainText
                        color: (fcRoot.subjectTotal > 0 && fcRoot.queueMode === "review")
                               ? fcRoot.ui.cSuccess : fcRoot.ui.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 32
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: StudentService.flashcardsLoading
                              ? "Загрузка карточек…"
                              : (fcRoot.subjectTotal > 0 && fcRoot.queueMode === "review"
                                 ? "Все карточки повторены!"
                                 : (fcRoot.subjectTotal > 0 && fcRoot.queueMode === "known"
                                    ? "Пока нет отмеченных карточек"
                                    : "Карточки не найдены"))
                        textFormat: Text.PlainText
                        color: fcRoot.ui.cText
                        font.family: fcRoot.ui.fontUi
                        font.pixelSize: fcRoot.ui.fs(18)
                        font.bold: true
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        color: fcRoot.ui.cTextDim
                        font.family: fcRoot.ui.fontUi
                        font.pixelSize: fcRoot.ui.fs(12)
                        text: StudentService.flashcardsLoading
                              ? "Читаем Markdown-файлы в Obsidian Vault и текущие черновики."
                              : (fcRoot.subjectTotal > 0 && fcRoot.queueMode === "review"
                                 ? ("Отлично! Вы отметили как «Знаю» " + fcRoot.subjectKnown + " из " + fcRoot.subjectTotal + " карточек.")
                                 : (fcRoot.subjectTotal > 0 && fcRoot.queueMode === "known"
                                    ? "Перейдите в «Повторить» и отмечайте изученные карточки кнопкой «Знаю»."
                                    : "Добавьте карточки вручную, импортируйте .txt/.md или добавьте определения в конспекты:"))
                    }

                    RowLayout {
                        visible: !StudentService.flashcardsLoading
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4
                        spacing: 10

                        StudentIosButton_UX {
                            visible: fcRoot.subjectTotal > 0 && fcRoot.queueMode === "review"
                            ui: fcRoot.ui
                            primary: true
                            icon: "\uf0e2"
                            text: "Пройти заново"
                            onClicked: {
                                StudentService.resetFlashcardProgress(fcRoot.selectedSubject);
                                fcRoot.rebuildDeck(true);
                            }
                        }

                        StudentIosButton_UX {
                            visible: fcRoot.subjectTotal > 0 && fcRoot.queueMode === "review"
                            ui: fcRoot.ui
                            primary: false
                            text: "Показать все"
                            onClicked: {
                                fcRoot.queueMode = "all";
                                fcRoot.rebuildDeck(false);
                            }
                        }

                        StudentIosButton_UX {
                            visible: fcRoot.subjectTotal > 0 && fcRoot.queueMode === "known"
                            ui: fcRoot.ui
                            primary: true
                            text: "Перейти к повторению"
                            onClicked: {
                                fcRoot.queueMode = "review";
                                fcRoot.rebuildDeck(false);
                            }
                        }

                        StudentIosButton_UX {
                            visible: fcRoot.subjectTotal === 0
                            ui: fcRoot.ui
                            primary: true
                            icon: "\uf067"
                            text: "Создать / Импорт"
                            onClicked: fcRoot.openCreator("create")
                        }

                        StudentIosButton_UX {
                            visible: fcRoot.subjectTotal === 0
                            ui: fcRoot.ui
                            primary: false
                            icon: "\uf249"
                            text: "Открыть Конспекты"
                            onClicked: fcRoot.openNotesRequested()
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. BOTTOM TRAINER ACTION ROW
    // =========================================================================
    RowLayout {
        visible: !fcRoot.creatorOpen && fcRoot.sessionDeck.length > 0
        Layout.fillWidth: true
        Layout.bottomMargin: 2
        spacing: 10

        StudentIosButton_UX {
            ui: fcRoot.ui
            primary: false
            implicitHeight: 38
            icon: "\uf060"
            text: "Пред."
            enabled: fcRoot.sessionDeck.length > 1 && !fcRoot._animBusy
            onClicked: fcRoot.prevCard()
        }

        Item { Layout.fillWidth: true }

        StudentIosButton_UX {
            ui: fcRoot.ui
            primary: true
            tint: fcRoot.ui.cWarning
            implicitHeight: 40
            icon: "\uf0e2"
            text: "Повторить"
            enabled: fcRoot.currentCard !== null && !fcRoot._animBusy
            onClicked: fcRoot.markRepeat()
        }

        StudentIosButton_UX {
            ui: fcRoot.ui
            primary: false
            implicitHeight: 40
            icon: "\uf021"
            text: "Перевернуть"
            enabled: fcRoot.currentCard !== null && !fcRoot._animBusy
            onClicked: fcRoot.flipCard()
        }

        StudentIosButton_UX {
            ui: fcRoot.ui
            primary: true
            tint: fcRoot.ui.cSuccess
            implicitHeight: 40
            icon: "\uf00c"
            text: "Знаю"
            enabled: fcRoot.currentCard !== null && !fcRoot._animBusy
            onClicked: fcRoot.markKnown()
        }

        Item { Layout.fillWidth: true }

        StudentIosButton_UX {
            ui: fcRoot.ui
            primary: false
            implicitHeight: 38
            icon: "\uf061"
            text: "След."
            enabled: fcRoot.sessionDeck.length > 1 && !fcRoot._animBusy
            onClicked: fcRoot.nextCard()
        }
    }
}

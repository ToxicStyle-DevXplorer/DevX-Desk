// =========================================================================
// [UI] DEVX ACTIVITYPULSE — TAB 4: WELLBEING, 4-4-4-4 BREATHING, LIMITS & MOOD
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Flickable {
    id: wbTab
    required property var host

    contentWidth: width
    contentHeight: wbCol.implicitHeight
    interactive: contentHeight > height
    pixelAligned: true
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // 60-second Box Breathing (4-4-4-4) state (timer runs ONLY while active!)
    property bool breathActive: false
    property int breathSecLeft: 60
    property int breathTickCount: 0
    readonly property int breathPhaseIdx: Math.floor((breathTickCount % 16) / 4) // 0=Inhale, 1=Hold, 2=Exhale, 3=Hold
    readonly property string breathPhaseText: {
        if (!breathActive) return "Press Start for a 60s Eye & Mind Reset";
        if (breathPhaseIdx === 0) return "INHALE · 4s";
        if (breathPhaseIdx === 1) return "HOLD · 4s";
        if (breathPhaseIdx === 2) return "EXHALE · 4s";
        return "HOLD · 4s";
    }
    readonly property real breathScale: {
        if (!breathActive) return 0.62;
        if (breathPhaseIdx === 0 || breathPhaseIdx === 1) return 1.0;
        return 0.58;
    }

    // Wellbeing check-in & forms
    property int moodPick: (host.todayMood && host.todayMood.mood) ? Number(host.todayMood.mood) : 4
    property string moodNote: ""
    property string newLimitTarget: ""
    property string newLimitMin: "60"
    property string obsidianPath: (host.cfg && host.cfg.obsidianVault) ? String(host.cfg.obsidianVault) : ""

    Component.onDestruction: {
        breathTimer.stop();
    }

    Timer {
        id: breathTimer
        interval: 1000
        repeat: true
        running: wbTab.breathActive && wbTab.host.overlayVisible && wbTab.visible
        onTriggered: {
            wbTab.breathTickCount += 1;
            if (wbTab.breathSecLeft > 1) {
                wbTab.breathSecLeft -= 1;
            } else {
                wbTab.breathActive = false;
                wbTab.breathSecLeft = 60;
                wbTab.host.setStatus("60s Box Breathing complete — eyes refreshed!", false);
            }
        }
    }

    function addLimit(): void {
        const t = newLimitTarget.trim();
        const m = Math.max(5, parseInt(newLimitMin, 10) || 60);
        if (!t) return;
        const cur = (host.cfg && Array.isArray(host.cfg.limits)) ? host.cfg.limits.slice() : [];
        cur.push({ target: t, limitMin: m });
        host.saveConfigPatch({ limits: cur });
        newLimitTarget = "";
    }

    function removeLimit(targetName: string): void {
        const cur = (host.cfg && Array.isArray(host.cfg.limits)) ? host.cfg.limits : [];
        const next = [];
        for (let i = 0; i < cur.length; i++) {
            if (cur[i].target !== targetName) next.push(cur[i]);
        }
        host.saveConfigPatch({ limits: next });
    }

    ColumnLayout {
        id: wbCol
        width: wbTab.width
        spacing: 10

        // 1. TOP ROW: 4-4-4-4 BOX BREATHING + CARE TOGGLES
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // 60-sec Box Breathing Card (GPU Scale animation)
            Rectangle {
                Layout.preferredWidth: 270
                Layout.preferredHeight: 192
                radius: wbTab.host.rad14
                color: wbTab.host.cCard
                border.width: 1
                border.color: wbTab.breathActive ? wbTab.host.cAccent : wbTab.host.cBorder

                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "4-4-4-4 BOX BREATHING"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: wbTab.host.cAccentFg }
                        Item { Layout.fillWidth: true }
                        Text { visible: wbTab.breathActive; text: wbTab.breathSecLeft + "s"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 11; font.bold: true; color: wbTab.host.cText }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            anchors.centerIn: parent
                            width: 82; height: 82; radius: 41
                            color: wbTab.host.cAccentTint
                            border.width: 2
                            border.color: wbTab.host.cAccent
                            scale: wbTab.breathScale
                            Behavior on scale {
                                enabled: wbTab.host.animOn
                                NumberAnimation { duration: 3600; easing.type: Easing.InOutSine }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: wbTab.breathActive ? String(4 - (wbTab.breathTickCount % 4)) : "60s"
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: wbTab.host.fMono; font.pixelSize: 16; font.bold: true; color: wbTab.host.cAccentFg
                            }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: wbTab.breathPhaseText
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: wbTab.breathActive; color: wbTab.host.cText
                    }

                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 28
                        radius: wbTab.host.rad8
                        color: wbTab.breathActive ? wbTab.host.cDangerTint : wbTab.host.cAccent
                        border.width: wbTab.breathActive ? 1 : 0; border.color: wbTab.host.cDanger
                        Text {
                            anchors.centerIn: parent
                            text: wbTab.breathActive ? "Stop Pause" : "Start 60s Reset"
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true
                            color: wbTab.breathActive ? (wbTab.host.isDark ? wbTab.host.cDanger : "#B91C1C") : wbTab.host.cOnAccent
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wbTab.breathActive) {
                                    wbTab.breathActive = false;
                                } else {
                                    wbTab.breathSecLeft = 60;
                                    wbTab.breathTickCount = 0;
                                    wbTab.breathActive = true;
                                }
                            }
                        }
                    }
                }
            }

            // Care Rules & Wind-Down Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 192
                radius: wbTab.host.rad14
                color: wbTab.host.cCard
                border.width: 1
                border.color: wbTab.host.cBorder

                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 8

                    Text { text: "WELLBEING GUARDIANS (GENTLE NOTIFICATIONS)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: wbTab.host.cAccentFg }

                    Repeater {
                        model: [
                            { key: "eye2020Enabled",  label: "20-20-20 Eye Care",      sub: "Every 20m: look 6m away for 20s" },
                            { key: "stretchEnabled",  label: "Posture & Water Break",  sub: "Every 50m: stand up & stretch" },
                            { key: "fatigueEnabled",  label: "Fatigue Detector",       sub: "Alert after 2.5h without a break" },
                            { key: "windDownEnabled", label: "Evening Wind-Down",      sub: "Reminder after 23:30 for sleep" }
                        ]
                        delegate: RowLayout {
                            id: careRow
                            required property var modelData
                            readonly property bool isOn: wbTab.host.cfg && wbTab.host.cfg[modelData.key] !== false
                            Layout.fillWidth: true
                            spacing: 8

                            Column {
                                Layout.fillWidth: true; spacing: 0
                                Text { text: careRow.modelData.label; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fDisplay; font.pixelSize: wbTab.host.fs11; font.bold: true; color: wbTab.host.cText }
                                Text { text: careRow.modelData.sub; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 9; color: wbTab.host.cTextDim }
                            }

                            Rectangle {
                                Layout.preferredWidth: 40; Layout.preferredHeight: 22; radius: 11
                                color: careRow.isOn ? wbTab.host.cSuccess : wbTab.host.cElevated
                                border.width: 1; border.color: careRow.isOn ? wbTab.host.cSuccess : wbTab.host.cBorder
                                Rectangle {
                                    width: 16; height: 16; radius: 8; anchors.verticalCenter: parent.verticalCenter; x: 3
                                    color: careRow.isOn ? "#FFFFFF" : wbTab.host.cTextDim
                                    transform: Translate {
                                        x: careRow.isOn ? 18 : 0
                                        Behavior on x { enabled: wbTab.host.animOn; NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const patch = {};
                                        patch[careRow.modelData.key] = !careRow.isOn;
                                        wbTab.host.saveConfigPatch(patch);
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 26; radius: wbTab.host.rad8
                            color: wbTab.host.sunsetActive ? wbTab.host.cWarnTint : wbTab.host.cElevated
                            border.width: 1; border.color: wbTab.host.sunsetActive ? wbTab.host.cWarning : wbTab.host.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: wbTab.host.sunsetActive ? "󰖔 Warm Filter 3800K ON" : "󰖔 Enable Warm Filter (hyprsunset)"
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: wbTab.host.sunsetActive
                                color: wbTab.host.sunsetActive ? (wbTab.host.isDark ? wbTab.host.cWarning : "#92400E") : wbTab.host.cText
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wbTab.host.toggleWarmFilter() }
                        }
                    }
                }
            }
        }

        // 2. DAILY APP / CATEGORY LIMITS
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: limCol.implicitHeight + 20
            radius: wbTab.host.rad12; color: wbTab.host.cCard; border.width: 1; border.color: wbTab.host.cBorder

            ColumnLayout {
                id: limCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 8

                Text { text: "DAILY DISTRACTION LIMITS"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: wbTab.host.cAccentFg }

                Repeater {
                    model: wbTab.host.limitsStatus || []
                    delegate: RowLayout {
                        id: lRow
                        required property var modelData
                        Layout.fillWidth: true; spacing: 8
                        Text { text: String(lRow.modelData.target || ""); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: wbTab.host.cText; Layout.preferredWidth: 100; elide: Text.ElideRight }
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 8; radius: 4; color: wbTab.host.cElevated
                            Rectangle {
                                height: parent.height
                                width: Math.round(parent.width * Math.min(1, (Number(lRow.modelData.pct) || 0) / 100.0))
                                radius: 4
                                color: (Number(lRow.modelData.pct) || 0) >= 90 ? wbTab.host.cDanger : wbTab.host.cWarning
                            }
                        }
                        Text { text: (lRow.modelData.usedMin || 0) + " / " + (lRow.modelData.limitMin || 60) + "m"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; color: wbTab.host.cTextDim }
                        Text {
                            text: "×"
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: wbTab.host.fMono; font.pixelSize: 12; font.bold: true; color: wbTab.host.cDanger
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wbTab.removeLimit(String(lRow.modelData.target || "")) }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 28; radius: wbTab.host.rad8; color: wbTab.host.cElevated; border.width: 1; border.color: wbTab.host.cBorder
                        TextInput {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: TextInput.AlignVCenter
                            text: wbTab.newLimitTarget; color: wbTab.host.cText; font.family: wbTab.host.fMono; font.pixelSize: 10; clip: true
                            onTextEdited: wbTab.newLimitTarget = text
                            onActiveFocusChanged: wbTab.host.setInputFocus(this, activeFocus)
                            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: wbTab.newLimitTarget === ""; text: "App or Category (e.g. Media, discord, steam)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; color: wbTab.host.cTextDim }
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 68; Layout.preferredHeight: 28; radius: wbTab.host.rad8; color: wbTab.host.cElevated; border.width: 1; border.color: wbTab.host.cBorder
                        TextInput {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: TextInput.AlignVCenter
                            text: wbTab.newLimitMin; color: wbTab.host.cText; font.family: wbTab.host.fMono; font.pixelSize: 10
                            onTextEdited: wbTab.newLimitMin = text
                            onActiveFocusChanged: wbTab.host.setInputFocus(this, activeFocus)
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 82; Layout.preferredHeight: 28; radius: wbTab.host.rad8; color: wbTab.host.cAccent
                        Text { anchors.centerIn: parent; text: "+ Add Min"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: wbTab.host.cOnAccent }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wbTab.addLimit() }
                    }
                }
            }
        }

        // 3. 1-CLICK MOOD CHECK-IN + PRIVACY & OBSIDIAN EXPORT
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Mood Journal Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: moodCol.implicitHeight + 20
                radius: wbTab.host.rad12; color: wbTab.host.cCard; border.width: 1; border.color: wbTab.host.cBorder

                ColumnLayout {
                    id: moodCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                    spacing: 8

                    Text { text: "WELLBEING CHECK-IN (SAVED TO SQLITE & OBSIDIAN)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: wbTab.host.cAccentFg }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: [
                                { v: 1, lbl: "1 Drained" },
                                { v: 2, lbl: "2 Tired" },
                                { v: 3, lbl: "3 Okay" },
                                { v: 4, lbl: "4 Focused" },
                                { v: 5, lbl: "5 Peak" }
                            ]
                            delegate: Rectangle {
                                id: mPill
                                required property var modelData
                                readonly property bool sel: wbTab.moodPick === modelData.v
                                Layout.fillWidth: true; Layout.preferredHeight: 28; radius: wbTab.host.rad8
                                color: sel ? wbTab.host.cAccent : wbTab.host.cElevated
                                Text { anchors.centerIn: parent; text: mPill.modelData.lbl; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 9; font.bold: mPill.sel; color: mPill.sel ? wbTab.host.cOnAccent : wbTab.host.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wbTab.moodPick = mPill.modelData.v }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 28; radius: wbTab.host.rad8; color: wbTab.host.cElevated; border.width: 1; border.color: wbTab.host.cBorder
                            TextInput {
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                verticalAlignment: TextInput.AlignVCenter
                                text: wbTab.moodNote; color: wbTab.host.cText; font.family: wbTab.host.fMono; font.pixelSize: 10; clip: true
                                onTextEdited: wbTab.moodNote = text
                                onAccepted: { wbTab.host.logMood(wbTab.moodPick, wbTab.moodNote); wbTab.moodNote = ""; }
                                onActiveFocusChanged: wbTab.host.setInputFocus(this, activeFocus)
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: wbTab.moodNote === ""; text: "Short note (energy, wins, blockers)…"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; color: wbTab.host.cTextDim }
                            }
                        }
                        Rectangle {
                            Layout.preferredWidth: 74; Layout.preferredHeight: 28; radius: wbTab.host.rad8; color: wbTab.host.cSuccess
                            Text { anchors.centerIn: parent; text: "Log"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: "#FFFFFF" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wbTab.host.logMood(wbTab.moodPick, wbTab.moodNote); wbTab.moodNote = ""; } }
                        }
                    }
                }
            }

            // Privacy & Obsidian Vault Card
            Rectangle {
                Layout.preferredWidth: 280
                implicitHeight: privCol.implicitHeight + 20
                radius: wbTab.host.rad12; color: wbTab.host.cCard; border.width: 1; border.color: wbTab.host.cBorder

                ColumnLayout {
                    id: privCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                    spacing: 8

                    Text { text: "PRIVACY PAUSE & OBSIDIAN"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; font.bold: true; color: wbTab.host.cAccentFg }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: [
                                { m: 15, lbl: "15m" },
                                { m: 30, lbl: "30m" },
                                { m: 60, lbl: "1h" },
                                { m: 0,  lbl: "Resume" }
                            ]
                            delegate: Rectangle {
                                id: pvBtn
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 28; radius: wbTab.host.rad8
                                color: pvBtn.modelData.m === 0 ? wbTab.host.cSuccessTint : wbTab.host.cElevated
                                border.width: 1; border.color: pvBtn.modelData.m === 0 ? wbTab.host.cSuccess : wbTab.host.cBorder
                                Text { anchors.centerIn: parent; text: pvBtn.modelData.lbl; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 10; color: wbTab.host.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wbTab.host.setPrivacy(pvBtn.modelData.m) }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 28; radius: wbTab.host.rad8; color: wbTab.host.cElevated; border.width: 1; border.color: wbTab.host.cBorder
                            TextInput {
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                verticalAlignment: TextInput.AlignVCenter
                                text: wbTab.obsidianPath; color: wbTab.host.cText; font.family: wbTab.host.fMono; font.pixelSize: 9; clip: true
                                onTextEdited: wbTab.obsidianPath = text
                                onEditingFinished: wbTab.host.saveConfigPatch({ obsidianVault: wbTab.obsidianPath.trim() })
                                onActiveFocusChanged: wbTab.host.setInputFocus(this, activeFocus)
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: wbTab.obsidianPath === ""; text: "Obsidian vault path (optional)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: wbTab.host.fMono; font.pixelSize: 9; color: wbTab.host.cTextDim }
                            }
                        }
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: wifiPanel

    required property var host

    // Локальное всплывающее окно QR-кода
    property bool qrModalOpen: false

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // 1. Верхняя панель управления (WI-FI ON | AIRPLANE ... SCAN (R))
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: 6
            color: "#EFE0BE"
            border.width: 1
            border.color: "#C4AC82"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                // Кнопка WI-FI ON / OFF
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: Math.ceil(wfRow.implicitWidth) + 22
                    radius: 5
                    color: host.wifiEnabled ? "#74A14C" : "#DFCFAF"
                    border.width: 1.5
                    border.color: host.wifiEnabled ? "#3F6224" : "#6E5233"
                    scale: wfMa.pressed ? 0.96 : 1.0
                    Behavior on scale { enabled: host.allowAnims; NumberAnimation { duration: 120 } }

                    // Светлый верхний блик
                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 2; height: 2; radius: 1
                        color: host.wifiEnabled ? "#99C470" : "#F5E9CE"
                    }

                    Row {
                        id: wfRow
                        anchors.centerIn: parent
                        spacing: 6
                        Rectangle {
                            width: 7; height: 7; radius: 3.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: host.wifiEnabled ? "#D5F7A8" : "#8E7A5C"
                            border.width: 1
                            border.color: host.wifiEnabled ? "#3F6224" : "#5C472D"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: host.wifiEnabled ? "WI-FI ON" : "WI-FI OFF"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: host.fDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: host.wifiEnabled ? "#FFFDF5" : "#4A311B"
                        }
                    }

                    MouseArea {
                        id: wfMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: host.runHelper(["radio", host.wifiEnabled ? "wifi_off" : "wifi_on"], null)
                    }
                }

                // Кнопка AIRPLANE
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: Math.ceil(airTxt.implicitWidth) + 24
                    radius: 5
                    color: host.flightMode ? "#D89A3C" : "#F3E5C4"
                    border.width: 1.5
                    border.color: "#6B4B28"
                    scale: airMa.pressed ? 0.96 : 1.0
                    Behavior on scale { enabled: host.allowAnims; NumberAnimation { duration: 120 } }

                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 2; height: 2; radius: 1
                        color: host.flightMode ? "#F0BD68" : "#FFF8E6"
                    }

                    Text {
                        id: airTxt
                        anchors.centerIn: parent
                        text: "AIRPLANE"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fDisplay
                        font.pixelSize: 11
                        font.bold: true
                        color: "#3A2311"
                    }

                    MouseArea {
                        id: airMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: host.runHelper(["radio", host.flightMode ? "flight_off" : "flight_on"], null)
                    }
                }

                Item { Layout.fillWidth: true }

                // Кнопка SCAN (R)
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: Math.ceil(scanTxt.implicitWidth) + 24
                    radius: 5
                    color: "#D89A3C"
                    border.width: 1.5
                    border.color: "#694112"
                    opacity: host.busy ? 0.65 : 1.0
                    scale: scanMa.pressed ? 0.96 : 1.0
                    Behavior on scale { enabled: host.allowAnims; NumberAnimation { duration: 120 } }

                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 2; height: 2; radius: 1
                        color: "#F0BD68"
                    }

                    Text {
                        id: scanTxt
                        anchors.centerIn: parent
                        text: host.busy ? "SCANNING…" : "SCAN (R)"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fDisplay
                        font.pixelSize: 11
                        font.bold: true
                        color: "#331D0B"
                    }

                    MouseArea {
                        id: scanMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: host.rescanWifi()
                    }
                }
            }
        }

        // Статус / ошибка (показывается только при наличии сообщения)
        Rectangle {
            visible: host.errorText !== "" || host.statusText !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            radius: 5
            color: host.errorText !== "" ? "#F2D1C9" : "#E8DAB8"
            border.width: 1
            border.color: host.errorText !== "" ? "#B83B2C" : "#B59A6B"

            Text {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: host.errorText !== "" ? host.errorText : host.statusText
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: host.fMono
                font.pixelSize: 10
                color: host.errorText !== "" ? "#8F261A" : "#3A2311"
            }
        }

        // Инлайн ввод пароля (появляется при выборе защищённой новой сети)
        Loader {
            Layout.fillWidth: true
            Layout.preferredHeight: active ? 74 : 0
            active: host.pendingSsid !== ""
            visible: active
            sourceComponent: Component {
                Rectangle {
                    id: pwCard
                    radius: 6
                    color: "#EFE0BE"
                    border.width: 1.5
                    border.color: "#8B5A2B"
                    property bool showPass: false
                    Component.onCompleted: Qt.callLater(() => pwInput.forceActiveFocus())

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: "Password for " + host.pendingSsid + " (" + host.pendingSecurity + ")"
                                textFormat: Text.PlainText
                                font.family: host.fMono; font.pixelSize: 10; font.bold: true
                                color: "#3A2311"; elide: Text.ElideRight
                            }
                            Text {
                                text: "Cancel"
                                textFormat: Text.PlainText
                                font.family: host.fMono; font.pixelSize: 10; color: "#7A5D3B"
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { pwInput.text = ""; host.pendingSsid = ""; host.inputFocused = false; }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            TextField {
                                id: pwInput
                                Layout.fillWidth: true; Layout.preferredHeight: 28
                                echoMode: pwCard.showPass ? TextInput.Normal : TextInput.Password
                                placeholderText: "Enter WPA/PSK password…"
                                font.family: host.fMono; font.pixelSize: 11; color: "#2C180B"
                                placeholderTextColor: "#8A7150"
                                background: Rectangle {
                                    radius: 4; color: "#FAF2DF"; border.width: 1
                                    border.color: pwInput.activeFocus ? "#6D9C48" : "#BFA87E"
                                }
                                onActiveFocusChanged: host.inputFocused = activeFocus
                                onAccepted: { const p = text; text = ""; host.submitPassword(p); }
                                Keys.onEscapePressed: { text = ""; host.pendingSsid = ""; host.inputFocused = false; }
                            }
                            Rectangle {
                                Layout.preferredWidth: 78; Layout.preferredHeight: 28; radius: 5
                                color: "#74A14C"; border.width: 1; border.color: "#3F6224"
                                Text {
                                    anchors.centerIn: parent; text: "CONNECT"; textFormat: Text.PlainText
                                    font.family: host.fDisplay; font.pixelSize: 10; font.bold: true; color: "#FFFDF5"
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { const p = pwInput.text; pwInput.text = ""; host.submitPassword(p); }
                                }
                            }
                        }
                    }
                }
            }
        }

        // 2. Список Wi-Fi сетей
        ListView {
            id: wifiList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: host.networks
            reuseItems: true
            cacheBuffer: 320
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Connections {
                target: wifiPanel.host
                function onScrollWifiRequested(idx: int): void {
                    wifiList.positionViewAtIndex(idx, ListView.Contain);
                }
            }

            Text {
                anchors.centerIn: parent
                visible: host.networks.length === 0
                text: host.nmcliOk
                      ? (host.wifiEnabled ? "No networks found — press R to scan" : "Wi-Fi is disabled")
                      : "nmcli not installed"
                textFormat: Text.PlainText
                font.family: host.fMono
                font.pixelSize: 11
                color: "#7A6344"
            }

            delegate: Rectangle {
                id: netRow
                required property var modelData
                required property int index
                readonly property bool isAct: Boolean(modelData && modelData.active)
                readonly property bool isSaved: Boolean(modelData && modelData.saved)
                readonly property bool isSel: host.selectedIdx === index
                readonly property int sigPct: modelData ? Number(modelData.signal || 0) : 0
                readonly property string bandStr: (modelData && modelData.band) ? String(modelData.band) : "2.4 GHz"
                readonly property string statusTag: isAct ? "CONNECTED" : (isSaved ? "SAVED" : (modelData && modelData.secured ? "SECURED" : "OPEN"))

                width: ListView.view ? ListView.view.width : 0
                height: 60
                radius: 6
                color: isAct ? "#F3DDA6" : (isSel || rowMa.containsMouse ? "#F3E5C2" : "#F8EED8")
                border.width: isAct ? 1.5 : 1
                border.color: isAct ? "#B68E46" : (isSel ? "#9A7440" : "#C9B48B")

                // Зелёная вертикальная полоска слева у подключённой сети
                Rectangle {
                    visible: netRow.isAct
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 1
                    width: 5
                    radius: 3
                    color: "#6B9C46"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 10
                    spacing: 12

                    // 4-сегментный столбиковый индикатор сигнала
                    Row {
                        Layout.preferredHeight: 18
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2
                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                required property int index
                                readonly property bool lit: netRow.sigPct >= ((index + 1) * 20)
                                width: 3.5
                                height: 6 + index * 4
                                anchors.bottom: parent.bottom
                                radius: 1
                                color: lit ? (netRow.isAct ? "#62943D" : "#C58932") : "#D4C3A1"
                            }
                        }
                    }

                    // Название сети и метаданные
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: netRow.modelData ? netRow.modelData.ssid : ""
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: host.fDisplay
                            font.pixelSize: 13
                            font.bold: true
                            color: "#2E1A0C"
                        }

                        Row {
                            spacing: 4
                            Text {
                                text: netRow.bandStr + " · " + netRow.sigPct + "% ·"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: host.fMono
                                font.pixelSize: 10
                                color: "#765E3F"
                            }
                            Text {
                                text: netRow.statusTag
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: host.fMono
                                font.pixelSize: 10
                                font.bold: netRow.isAct
                                color: netRow.isAct ? "#538632" : "#765E3F"
                            }
                        }
                    }

                    // Кнопка QR (для активной и сохранённых сетей)
                    Rectangle {
                        visible: netRow.isAct || netRow.isSaved
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 48
                        radius: 5
                        color: "#EFE1BE"
                        border.width: 1.5
                        border.color: "#6B4E2E"
                        scale: qrMa.pressed ? 0.95 : 1.0
                        Behavior on scale { enabled: host.allowAnims; NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰐲 QR"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: host.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: "#36200F"
                        }
                        MouseArea {
                            id: qrMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                host.qrLabel = netRow.modelData.ssid;
                                host.runQrRequest({
                                    mode: "active",
                                    conName: netRow.modelData.conName || netRow.modelData.ssid,
                                    ssid: netRow.modelData.ssid
                                });
                                wifiPanel.qrModalOpen = true;
                            }
                        }
                    }

                    // Кнопка FORGET (двухшаговое подтверждение)
                    Rectangle {
                        id: fgBtn
                        visible: netRow.isSaved
                        readonly property bool armed: Boolean(netRow.modelData && host.forgetConfirmCon === netRow.modelData.conName)
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: Math.ceil(fgTxt.implicitWidth) + 18
                        radius: 5
                        color: armed ? "#BA3B2C" : "#EFE1BE"
                        border.width: 1.5
                        border.color: armed ? "#6E1D14" : "#6B4E2E"
                        scale: fgMa.pressed ? 0.95 : 1.0
                        Behavior on scale { enabled: host.allowAnims; NumberAnimation { duration: 110 } }

                        Text {
                            id: fgTxt
                            anchors.centerIn: parent
                            text: fgBtn.armed ? "SURE?" : "FORGET"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: host.fDisplay
                            font.pixelSize: 10
                            font.bold: true
                            color: fgBtn.armed ? "#FFFDF5" : "#36200F"
                        }
                        MouseArea {
                            id: fgMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const cn = netRow.modelData.conName;
                                if (host.forgetConfirmCon === cn) {
                                    host.armForget("");
                                    host.runHelper(["forget", cn], null);
                                } else {
                                    host.armForget(cn);
                                }
                            }
                        }
                    }

                    // Кнопка DISC / CONN
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 54
                        radius: 5
                        color: netRow.isAct ? "#D89A3C" : "#EFE1BE"
                        border.width: 1.5
                        border.color: netRow.isAct ? "#694112" : "#6B4E2E"
                        scale: actMa.pressed ? 0.95 : 1.0
                        Behavior on scale { enabled: host.allowAnims; NumberAnimation { duration: 110 } }

                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 1.5; height: 2; radius: 1
                            color: netRow.isAct ? "#F0BD68" : "#FFF8E6"
                        }

                        Text {
                            anchors.centerIn: parent
                            text: netRow.isAct ? "DISC" : "CONN"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: host.fDisplay
                            font.pixelSize: 10
                            font.bold: true
                            color: "#2F1B0C"
                        }
                        MouseArea {
                            id: actMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: host.connectNetwork(netRow.modelData)
                        }
                    }
                }

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    z: -1
                    hoverEnabled: true
                    onClicked: host.selectedIdx = netRow.index
                    onDoubleClicked: host.connectNetwork(netRow.modelData)
                }
            }
        }
    }

    // Всплывающее окно с QR-кодом (поверх списка Wi-Fi)
    Rectangle {
        visible: wifiPanel.qrModalOpen
        anchors.fill: parent
        radius: 6
        color: Qt.rgba(0.18, 0.11, 0.05, 0.72)
        z: 20

        MouseArea {
            anchors.fill: parent
            onClicked: wifiPanel.qrModalOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: 268
            height: 306
            radius: 8
            color: "#F5E9CE"
            border.width: 2
            border.color: "#4A2E17"

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: host.qrLabel !== "" ? host.qrLabel : "Wi-Fi QR"
                        textFormat: Text.PlainText
                        font.family: host.fDisplay; font.pixelSize: 12; font.bold: true
                        color: "#2E1A0C"
                    }
                    Rectangle {
                        Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 4
                        color: "#EFE1BE"; border.width: 1; border.color: "#6B4E2E"
                        Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 11; color: "#3A2311" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wifiPanel.qrModalOpen = false }
                    }
                }

                NetworkQrCanvas_UI {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 214
                    Layout.preferredHeight: 214
                    visible: host.qrMatrix.length > 0
                    matrix: host.qrMatrix
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: host.qrLoading || host.qrError !== "" || host.qrMatrix.length === 0
                    text: host.qrLoading ? "Generating QR…" : (host.qrError !== "" ? host.qrError : "No QR data")
                    textFormat: Text.PlainText
                    font.family: host.fMono; font.pixelSize: 10
                    color: host.qrError !== "" ? "#B83B2C" : "#6F5739"
                }
            }
        }
    }
}
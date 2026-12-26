pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: hourlyDrawerBox
    required property var weatherRoot
    readonly property var sty: weatherRoot.sty
    radius: hourlyDrawerBox.sty.rad(8)
    color: hourlyDrawerBox.sty.card
    border.width: 1
    border.color: hourlyDrawerBox.sty.border
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 2

        // Компактная строка астрономии и качества воздуха внутри дровера
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "󰖜 " + hourlyDrawerBox.weatherRoot.sunriseTime + " · 󰖛 " + hourlyDrawerBox.weatherRoot.sunsetTime
                textFormat: Text.PlainText
                font.family: hourlyDrawerBox.sty.fontMono; font.pixelSize: 7; color: hourlyDrawerBox.sty.textDim
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "AQI " + hourlyDrawerBox.weatherRoot.aqiUs + " · " + hourlyDrawerBox.weatherRoot.currentProvider
                textFormat: Text.PlainText
                font.family: hourlyDrawerBox.sty.fontMono; font.pixelSize: 7; font.bold: true
                color: hourlyDrawerBox.weatherRoot.aqiColor
            }
        }

        // Сглаженный 12-часовой график температуры
        Canvas {
            id: hourlyCurveCanvas
            Layout.fillWidth: true
            Layout.fillHeight: true
            antialiasing: true
            renderStrategy: Canvas.Cooperative
            property var pts: hourlyDrawerBox.weatherRoot.hourlyPoints
            onPtsChanged: if (visible) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onWidthChanged: if (visible) requestPaint()

            onPaint: {
                if (!visible || !pts || pts.length < 2 || width <= 10 || height <= 10) return;
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);

                let minT = 999, maxT = -999;
                for (let i = 0; i < pts.length; i++) {
                    if (pts[i].temp < minT) minT = pts[i].temp;
                    if (pts[i].temp > maxT) maxT = pts[i].temp;
                }
                let span = Math.max(2, maxT - minT);

                let padX = 22;
                let usableW = width - padX * 2;
                let coords = [];

                for (let j = 0; j < pts.length; j++) {
                    let x = padX + (j / (pts.length - 1)) * usableW;
                    let norm = (pts[j].temp - minT) / span;
                    let y = (height - 9) - norm * (height - 16);
                    coords.push({ x: x, y: y, hr: pts[j].hr, temp: pts[j].temp, rain: pts[j].rain || 0 });
                }

                let acc = hourlyDrawerBox.sty.accent;
                let cardCol = hourlyDrawerBox.sty.card;
                let textCol = hourlyDrawerBox.sty.text;
                let dimCol = hourlyDrawerBox.sty.textDim;
                let rainCol = hourlyDrawerBox.sty.info;

                ctx.strokeStyle = acc;
                ctx.lineWidth = 1.6;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.moveTo(coords[0].x, coords[0].y);
                for (let k = 1; k < coords.length; k++) {
                    let cx = (coords[k - 1].x + coords[k].x) * 0.5;
                    ctx.bezierCurveTo(cx, coords[k - 1].y, cx, coords[k].y, coords[k].x, coords[k].y);
                }
                ctx.stroke();

                ctx.font = "bold 7px monospace";
                ctx.textAlign = "center";
                for (let m = 0; m < coords.length; m++) {
                    let c = coords[m];

                    ctx.fillStyle = cardCol;
                    ctx.beginPath();
                    ctx.arc(c.x, c.y, 2.3, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.lineWidth = 1.3;
                    ctx.strokeStyle = acc;
                    ctx.stroke();

                    ctx.fillStyle = textCol;
                    ctx.fillText(c.temp + "°", c.x, Math.max(7, c.y - 4));

                    ctx.fillStyle = c.rain >= 30 ? rainCol : dimCol;
                    ctx.fillText(c.hr, c.x, height - 1);
                }
            }
        }
    }
}

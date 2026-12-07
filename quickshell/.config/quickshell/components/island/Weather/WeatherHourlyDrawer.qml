import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

Rectangle {
    required property var weatherRoot
    id: hourlyDrawerBox
    Layout.fillWidth: true
    Layout.preferredHeight: weatherRoot.showHourlyChart ? 46 : 0
    visible: weatherRoot.showHourlyChart
    enabled: weatherRoot.showHourlyChart
    opacity: weatherRoot.showHourlyChart ? 1.0 : 0.0
    radius: 8
    color: Theme.bgElevated
    border.width: 1
    border.color: Theme.borderDefault
    clip: true

    Behavior on opacity { NumberAnimation { duration: weatherRoot.animFast; easing.type: Easing.OutCubic } }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 2
        transform: Translate {
            y: weatherRoot.showHourlyChart ? 0 : 6
            Behavior on y { NumberAnimation { duration: weatherRoot.animSmooth; easing.type: Easing.OutQuint } }
        }

        // Компактная строка астрономии и качества воздуха внутри дровера
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "󰖜 " + weatherRoot.sunriseTime + " · 󰖛 " + weatherRoot.sunsetTime
                font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "AQI " + weatherRoot.aqiUs + " · " + weatherRoot.currentProvider
                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                color: weatherRoot.aqiColor
            }
        }

        // Сглаженный 12-часовой график температуры
        Canvas {
            id: hourlyCurveCanvas
            Layout.fillWidth: true
            Layout.fillHeight: true
            antialiasing: true
            property var pts: weatherRoot.hourlyPoints
            onPtsChanged: if (hourlyDrawerBox.visible && weatherRoot.isCurrentTab) requestPaint()
            onVisibleChanged: if (hourlyDrawerBox.visible && weatherRoot.isCurrentTab) requestPaint()
            onWidthChanged: if (hourlyDrawerBox.visible && weatherRoot.isCurrentTab) requestPaint()

            onPaint: {
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (!pts || pts.length < 2 || width <= 10 || height <= 10) return;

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

                // Чистая одиночная кривая Безье
                ctx.strokeStyle = Theme.accentPrimary;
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

                    ctx.fillStyle = Theme.bgElevated;
                    ctx.beginPath();
                    ctx.arc(c.x, c.y, 2.3, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.lineWidth = 1.3;
                    ctx.strokeStyle = Theme.accentPrimary;
                    ctx.stroke();

                    ctx.fillStyle = Theme.textPrimary;
                    ctx.fillText(c.temp + "°", c.x, Math.max(7, c.y - 4));

                    ctx.fillStyle = c.rain >= 30 ? "#38BDF8" : Theme.textSecondary;
                    ctx.fillText(c.hr, c.x, height - 1);
                }
            }
        }
    }
}

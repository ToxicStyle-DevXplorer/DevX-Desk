import os, re, shutil
from pathlib import Path
import subprocess, tempfile

src = Path(__file__).resolve().parents[1]
temp = tempfile.TemporaryDirectory()
os.chdir(temp.name)
subprocess.run(
    [
        "ffmpeg",
        "-loglevel",
        "error",
        "-f",
        "lavfi",
        "-i",
        "testsrc2=size=400x320",
        "-frames:v",
        "1",
        "-threads",
        "1",
        "test.png",
    ],
    check=True,
)
subprocess.run(
    [
        "ffmpeg",
        "-loglevel",
        "error",
        "-f",
        "lavfi",
        "-i",
        "color=c=blue:size=320x180:rate=5",
        "-t",
        "110",
        "-c:v",
        "libx264",
        "-threads",
        "1",
        "clip.mp4",
    ],
    check=True,
)
picture = Path("test.png").resolve().as_uri()

os.environ.update(
    QT_QPA_PLATFORM="offscreen",
    QT_QUICK_BACKEND="software",
    QT_QUICK_CONTROLS_STYLE="Basic",
)
from PySide6.QtCore import QUrl, Qt, QPoint
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

p = Path("ymock")
p.mkdir(exist_ok=True)
for f in (src / "components/YouTube").glob("*.qml"):
    shutil.copy(f, p)
q = (p / "YouTubeOverlay.qml").read_text()
q = re.sub(r'import (Quickshell.*|".*")', "", q).replace(
    "PanelWindow {", "Rectangle {\n width:1240;height:740"
)
q = q[: q.index("    WlrLayershell.namespace")] + q[q.index("    MediaPlayer {") :]
q = re.sub("Theme\\.\\w+", '"#4587de"', q.replace('Quickshell.env("HOME")', '"/tmp"'))
q = q[: q.index("    function request(")] + """    function request(args,callback){
 if(args[0]==="suwayomi-chapters")callback({items:[{id:1,title:"Chapter 01",read:false,last:0}]})
 if(args[0]==="suwayomi-pages")callback({pages:["file:///tmp/test.png","file:///tmp/test.png"]})
 }
""" + q[q.index("    function runHelper(") :]
q = q.replace("file:///tmp/test.png", picture)
q = q.replace(
    "id: root",
    'id: root;property string lastWrite:"";function tryVideo(path){playInline({url:path,isLocal:true,title:"Sample",universe:"youtube"})}',
    1,
)
q = q.replace(
    'if(args[0]==="suwayomi-chapters")',
    'if(args[0]==="suwayomi-mark-read"){lastWrite=args[1];callback({ok:true})}else if(args[0]==="suwayomi-chapters")',
)
(p / "YouTubeOverlay.qml").write_text(q)
for name, body in dict(
    Process="property var command;property bool running;property QtObject stdout",
    FileView="property string path;property bool watchChanges;signal loaded();signal fileChanged();function reload(){}",
    StdioCollector="property string text;signal streamFinished()",
).items():
    (p / (name + ".qml")).write_text("import QtQuick\nQtObject{" + body + "}")
app = QGuiApplication([])
v = QQuickView()
v.setSource(QUrl.fromLocalFile(str((p / "YouTubeOverlay.qml").resolve())))
o = v.rootObject()
if not o:
    exit(1)
v.show()
o.setProperty("overlayVisible", True)
for u in ["mix", "youtube", "anime", "manga", "manhwa"]:
    o.setProperty("mediaUniverse", u)
    data = []
    for i in range(8):
        k = ["youtube", "anime", "manga", "manhwa"][i % 4] if u == "mix" else u
        data.append(
            dict(
                universe=k,
                title="Signal / " + str(i + 1),
                badge=k.upper(),
                channel="Studio",
                duration="4:03",
                thumbnail=picture,
                id=str(i),
                progress=0.5,
                episodes=[],
            )
        )
    o.setProperty("videosList", data)
    o.setProperty("currentIndex", 0)
    QTest.qWait(400)
    from PySide6.QtCore import QObject

    reader = o.findChild(QObject, "reader")
    assert o.property("isReader") == (u in ["manga", "manhwa"])
    if u == "manga":
        assert reader.property("page") == 0
        QTest.keyClick(v, Qt.Key_Left)
        QTest.qWait(810)
        assert reader.property("page") == 1
        assert o.property("lastWrite") == "1"
        QTest.keyClick(v, Qt.Key_Right)
        QTest.qWait(100)
        assert reader.property("page") == 0
    if u == "manhwa":
        assert reader.property("vertical")
        QTest.keyClick(v, Qt.Key_Down)
        QTest.qWait(180)
        assert reader.property("page") == 1
    print(u, "OK")
o.setProperty("mediaUniverse", "youtube")
o.setProperty(
    "videosList",
    [
        dict(
            id="77",
            title="Demo",
            channel="Local",
            universe="youtube",
            thumbnail="",
            url="",
        )
    ],
)
QTest.qWait(100)
o.tryVideo(str(Path("clip.mp4").resolve()))
QTest.qWait(700)
player = o.findChild(QObject, "inlinePlayer")
assert o.property("inlineHasMedia")
o.seek(85)
QTest.qWait(150)
assert player.property("position") >= 85000
print("PASS • QML inline MP4, seek +85")

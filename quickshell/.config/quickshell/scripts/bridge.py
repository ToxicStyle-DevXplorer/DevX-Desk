"""Offline integration tests. Uses generated media, no external accounts."""

import sys, tempfile, os, threading, json, subprocess, socket
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from unittest.mock import patch
from graphql import parse

base = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(base / "scripts"))
tmp = tempfile.TemporaryDirectory()
os.environ["XDG_STATE_HOME"] = tmp.name
os.environ["DENPA_VIDEO_DIR"] = tmp.name + "/media"
os.environ["XDG_RUNTIME_DIR"] = tmp.name
import yt_helper as h

h.STATE.mkdir()
titles = [
    dict(
        id=1,
        title="Paper",
        genre=["Action"],
        unreadCount=2,
        chapters=dict(totalCount=4),
    ),
    dict(
        id=2,
        title="Tower",
        genre=["Long Strip"],
        unreadCount=3,
        chapters=dict(totalCount=4),
    ),
]
ch = dict(
    id=55, sourceOrder=1, name="Start", chapterNumber=1, lastPageRead=0, isRead=False
)
an = dict(
    id=11,
    siteUrl="https://anilist.co/anime/11",
    title=dict(english="Signal"),
    coverImage=dict(large=""),
    streamingEpisodes=[],
    episodes=8,
)
writes = []


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=tmp.name, **k)

    def log_message(self, *a):
        pass

    def reply(self, obj):
        body = json.dumps(obj).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        msg = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        q = msg["query"]
        parse(q)
        if "/rest/" in self.path:
            return self.reply(dict(errors=[{"message": "REST only"}]))
        if "mangas(" in q:
            data = dict(mangas=dict(nodes=titles))
        elif "manga(" in q:
            data = dict(manga=dict(chapters=dict(nodes=[ch])))
        elif "fetchChapterPages" in q:
            data = dict(fetchChapterPages=dict(pages=["/p/1", "/p/2"]))
        elif "updateChapter" in q:
            writes.append(msg["variables"]["input"])
            data = dict(updateChapter=dict(chapter=dict(id=55)))
        elif "airingSchedules" in q:
            data = dict(
                Page=dict(
                    airingSchedules=[dict(media=an, episode=1, airingAt=1700000000)]
                )
            )
        else:
            data = dict(Page=dict(media=[an]))
        self.reply(dict(data=data))

    def do_GET(self):
        if self.path.startswith("/rest/"):
            return self.reply(
                {
                    "category": [{"id": 0}],
                    "category/0": titles,
                    "manga/1/chapters": [ch],
                    "manga/1/chapter/1": dict(pageCount=2),
                }[self.path.split("/v1/")[1]]
            )
        super().do_GET()

    def do_PATCH(self):
        writes.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        self.reply({})


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
url = "http://127.0.0.1:" + str(server.server_port)
h.ANI = url + "/anilist"
for backend in ("", "/rest"):
    h.SERVER = url + backend
    assert [v["universe"] for v in h.main("suwayomi-library")["items"]] == [
        "manga",
        "manhwa",
    ]
    assert h.main("suwayomi-chapters", "1")["items"][0]["id"] == "55"
    assert len(h.main("suwayomi-pages", "55")["pages"]) == 2
    assert h.main("suwayomi-progress", "55", "1")["ok"]
    assert h.main("suwayomi-mark-read", "55", "1")["ok"]
assert writes[1]["patch"]["isRead"] and writes[-1]["read"]
h.SERVER = url
for cmd in ("anime-feed", "anime-search", "anime-schedule"):
    assert h.main(cmd, "1")["items"][0]["universe"] == "anime"
with patch.object(
    h,
    "yt",
    return_value=json.dumps(
        dict(id="123", title="Studio", channel="ABC", duration=185)
    ),
):
    assert h.main("search", "q")["items"][0]["duration"] == "3:05"
    items = h.main("denpa-mix")["items"]
    assert {x["universe"] for x in items} == {"youtube", "anime", "manga", "manhwa"}
    h.main("add-history", json.dumps(items[0]))
    assert h.main("history")["items"] == items[:1]
    h.main("clear-history")
    assert not h.main("history")["items"]
print("PASS • GraphQL, REST, progress, schedule, Mix, history")
media = tmp.name + "/clip.mp4"
subprocess.run(
    [
        "ffmpeg",
        "-loglevel",
        "error",
        "-f",
        "lavfi",
        "-i",
        "testsrc2=size=320x180:rate=10",
        "-f",
        "lavfi",
        "-i",
        "sine=frequency=440",
        "-t",
        "2",
        "-c:v",
        "libx264",
        "-threads",
        "1",
        "-c:a",
        "aac",
        media,
    ],
    check=True,
)
link = url + "/clip.mp4"
assert h.main("stream-url", link, "720p")["streamUrl"] == link
result = h.main("download", link, "720p")
assert Path(result["filename"]).read_bytes() == Path(media).read_bytes()
assert h.main("local")["items"][0]["isLocal"]
print("PASS • yt-dlp local HTTP MP4 + local library")
import io
from unittest.mock import MagicMock

mock_socket = MagicMock()
mock_socket.__enter__.return_value = mock_socket
mock_socket.makefile.return_value = io.BytesIO(b'{"request_id":1,"data":true}\n')
with patch.object(h.socket, "socket", return_value=mock_socket), patch.object(
    h, "status", return_value={"running": True}
):
    h.main("mpv-cmd", "seek", "85")
assert json.loads(mock_socket.sendall.call_args.args[0])["command"] == [
    "seek",
    85,
    "relative",
]
with patch.object(h, "status", return_value={"running": False}), patch.object(
    h.shutil, "which", return_value="/usr/bin/mpv"
), patch.object(h.subprocess, "Popen") as popen:
    for mode in ["normal", "audio", "pip"]:
        h.main("play", link, mode, "1080p", "Sample", "sub")
        cmd = popen.call_args.args[0]
        assert cmd[-1] == link and "--alang=jpn,ja" in cmd
server.shutdown()
server.server_close()
assert h.main("suwayomi-library") == {"offline": True, "items": []}
print("PASS • mpv commands, mock IPC +85, offline response")

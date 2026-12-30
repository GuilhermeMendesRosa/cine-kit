"""Serves a playlist with a live stream, a dead one, one that hangs and two that need headers."""
import struct, subprocess, sys, time, zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = 9911
BASE = f"http://127.0.0.1:{PORT}"
# Apple's test stream, with the time burned into the picture.
SOURCE = "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/v5/"
WINDOW = 5
START = time.time()


def segments():
    text = subprocess.run(["curl", "-sSf", "--retry", "5", "--retry-all-errors", SOURCE + "prog_index.m3u8"], capture_output=True, text=True, check=True).stdout
    return [("#EXTINF:6.0,", SOURCE + line) for line in text.split() if line.endswith(".ts")]


SEGMENTS = segments()


def live():
    first = int((time.time() - START) / 6)
    head = f"#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:6\n#EXT-X-MEDIA-SEQUENCE:{first}\n"
    return head + "".join(f"{info}\n{url}\n" for info, url in SEGMENTS[first:first + WINDOW])


def png(pixel, width=300, height=120):
    rows = b"".join(b"\0" + b"".join(bytes(pixel(x, y)) for x in range(width)) for y in range(height))
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


STRIPES = lambda color: png(lambda x, y: (*color, 255) if x % 60 < 24 else (0, 0, 0, 0))

PLAYLIST = f"""#EXTM3U
#EXTINF:-1 tvg-id="a" tvg-logo="{BASE}/white.png" group-title="Outdoor;News",Alfa Rural (720p) [Not 24/7]
{BASE}/live.m3u8
#EXTINF:-1 tvg-id="b" tvg-logo="{BASE}/red.png" group-title="Outdoor",Beta Morto (1080p)
http://127.0.0.1:9/dead.m3u8
#EXTINF:-1 tvg-id="c" group-title="Outdoor",Gama Pendurado
{BASE}/hang.m3u8
#EXTINF:-1 tvg-id="d" tvg-logo="{BASE}/missing.png" group-title="Outdoor",Delta Referer
#EXTVLCOPT:http-referrer=https://referer.example/
{BASE}/referer.m3u8
#EXTINF:-1 tvg-id="e" group-title="Outdoor",Epsilon Agente
#EXTVLCOPT:http-user-agent=CineKitCheck/1.0
{BASE}/agent.m3u8
#EXTINF:-1 tvg-id="f" group-title="Education",Zeta Escola
{BASE}/live.m3u8
"""


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, kind, body):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = self.path.split("?")[0]
        hls = "application/vnd.apple.mpegurl"
        print(path, self.headers.get("Referer"), self.headers.get("User-Agent"), file=sys.stderr, flush=True)
        if path == "/lista.m3u":
            return self.reply(200, "audio/x-mpegurl", PLAYLIST.encode())
        if path == "/hang.m3u8":
            return time.sleep(120)
        allowed = {
            "/live.m3u8": True,
            "/referer.m3u8": self.headers.get("Referer") == "https://referer.example/",
            "/agent.m3u8": self.headers.get("User-Agent") == "CineKitCheck/1.0",
        }
        if allowed.get(path):
            return self.reply(200, hls, live().encode())
        if path in ("/white.png", "/red.png"):
            return self.reply(200, "image/png", STRIPES((255, 255, 255) if path == "/white.png" else (200, 30, 40)))
        self.reply(403 if path in allowed else 404, "text/plain", b"no")

    def log_message(self, *args):
        pass


ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()

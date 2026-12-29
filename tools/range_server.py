#!/usr/bin/env python3
"""Serves the current folder on 127.0.0.1:8000 like GitHub's file store: answers questions for
a part of a file and keeps the line open. For tools/download_test.sh; Python's own server can
do neither."""
import http.server
import os
import re


class Files(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        part = re.fullmatch(r"bytes=(\d+)-(\d*)", self.headers.get("Range", ""))
        path = self.translate_path(self.path)
        if not part or not os.path.isfile(path):
            return super().do_GET()
        size = os.path.getsize(path)
        start = int(part[1])
        end = min(int(part[2]) if part[2] else size - 1, size - 1)
        if start > end:
            return self.send_error(416)
        self.send_response(206)
        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.send_header("Content-Length", str(end - start + 1))
        self.end_headers()
        with open(path, "rb") as f:
            f.seek(start)
            left = end - start + 1
            while left:
                some = f.read(min(left, 1 << 20))
                self.wfile.write(some)
                left -= len(some)


http.server.ThreadingHTTPServer(("127.0.0.1", 8000), Files).serve_forever()

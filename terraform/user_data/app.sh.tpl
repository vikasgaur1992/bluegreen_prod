#!/bin/bash
set -euxo pipefail

mkdir -p /opt/app
cat > /opt/app/app.py <<'PY'
import socket
from http.server import BaseHTTPRequestHandler, HTTPServer

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            body = b"ok\n"
        else:
            body = ("app response from %s (${set_name})\n" % socket.gethostname()).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

HTTPServer(("0.0.0.0", ${app_port}), Handler).serve_forever()
PY

cat > /etc/systemd/system/app.service <<'UNIT'
[Unit]
Description=Sample app
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/app/app.py
Restart=always

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now app

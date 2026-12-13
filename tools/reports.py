"""Local web page for the F9 playtest reports in reports/.

Run from the project root: python3 tools/reports.py [--port 8765], then open the printed URL.
The page writes report_NNN.json ({"note", "label"}); Claude writes report_NNN.claude.md.
"""
import argparse
import json
import os
import re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
REPORTS = os.path.join(HERE, "..", "reports")
ID = re.compile(r"^\d{3,}$")


def _read(path, default=""):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return default


def _meta(dir, id):
    try:
        m = json.loads(_read(os.path.join(dir, f"report_{id}.json"), "{}"))
        return str(m.get("note", "")), str(m.get("label", ""))
    except (ValueError, AttributeError):
        return "", ""


def _exists(dir, id):
    return bool(ID.match(id)) and os.path.isfile(os.path.join(dir, f"report_{id}.txt"))


def list_reports(dir):
    ids = [m.group(1) for f in os.listdir(dir) if (m := re.match(r"^report_(\d{3,})\.txt$", f))]
    out = []
    for id in sorted(ids, key=int, reverse=True):
        note, label = _meta(dir, id)
        out.append({"id": id, "txt": _read(os.path.join(dir, f"report_{id}.txt")), "note": note, "label": label,
                    "claude": _read(os.path.join(dir, f"report_{id}.claude.md")),
                    "has_png": os.path.isfile(os.path.join(dir, f"report_{id}.png"))})
    return out


def save_meta(dir, id, note, label):
    if not _exists(dir, id):
        return False
    with open(os.path.join(dir, f"report_{id}.json"), "w", encoding="utf-8") as f:
        json.dump({"note": note, "label": label.strip()}, f, ensure_ascii=False, indent=1)
    return True


def delete_report(dir, id):
    if not _exists(dir, id):
        return False
    for ext in ("png", "json", "claude.md", "txt"):  # txt last: it is what makes the report show up
        path = os.path.join(dir, f"report_{id}.{ext}")
        if os.path.isfile(path):
            os.remove(path)
    return True


def make_server(dir, port):
    class Handler(BaseHTTPRequestHandler):
        def _send(self, code, body=b"", ctype="text/plain"):
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            path = self.path.split("?")[0]
            if path == "/":
                self._send(200, _read(os.path.join(HERE, "reports.html")).encode(), "text/html; charset=utf-8")
            elif path == "/api/reports":
                self._send(200, json.dumps(list_reports(dir)).encode(), "application/json")
            elif path.startswith("/img/") and ID.match(id := path[5:]) \
                    and os.path.isfile(png := os.path.join(dir, f"report_{id}.png")):
                with open(png, "rb") as f:
                    self._send(200, f.read(), "image/png")
            else:
                self._send(404, b"not found")

        def do_POST(self):
            id = self.path[len("/api/reports/"):] if self.path.startswith("/api/reports/") else ""
            try:
                body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
                ok = save_meta(dir, id, str(body.get("note", "")), str(body.get("label", "")))
            except (ValueError, AttributeError):
                return self._send(400, b"bad json")
            self._send(204 if ok else 404)

        def do_DELETE(self):
            id = self.path[len("/api/reports/"):] if self.path.startswith("/api/reports/") else ""
            self._send(204 if delete_report(dir, id) else 404)

        def log_message(self, *args):
            pass  # keep the terminal quiet

    return ThreadingHTTPServer(("127.0.0.1", port), Handler)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--port", type=int, default=8765)
    port = ap.parse_args().port
    os.makedirs(REPORTS, exist_ok=True)
    server = make_server(REPORTS, port)
    print(f"Reports: http://localhost:{port}  (Ctrl+C to stop)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()

"""Tests for tools/reports.py. Run from the project root: python3 tools/test_reports.py"""
import json
import os
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.request

sys.dont_write_bytecode = True  # keep tools/ free of __pycache__
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import reports  # noqa: E402


def write(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


class ReportsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = self.tmp.name

    def tearDown(self):
        self.tmp.cleanup()

    def add(self, n, png=True):
        write(os.path.join(self.dir, f"report_{n}.txt"), f"state {n}\n")
        if png:
            write(os.path.join(self.dir, f"report_{n}.png"), "png")

    def test_lists_newest_first_with_meta_and_claude(self):
        self.add("001")
        self.add("002")
        write(os.path.join(self.dir, "report_001.json"), json.dumps({"note": "tank idle", "label": "combat"}))
        write(os.path.join(self.dir, "report_001.claude.md"), "The tank had no target.")
        got = reports.list_reports(self.dir)
        self.assertEqual([r["id"] for r in got], ["002", "001"])
        self.assertEqual(got[1], {"id": "001", "txt": "state 001\n", "note": "tank idle", "label": "combat",
                                  "claude": "The tank had no target.", "has_png": True})
        self.assertEqual((got[0]["note"], got[0]["label"], got[0]["claude"]), ("", "", ""))

    def test_missing_png_and_bad_json(self):
        self.add("003", png=False)
        write(os.path.join(self.dir, "report_003.json"), "{not json")
        r = reports.list_reports(self.dir)[0]
        self.assertFalse(r["has_png"])
        self.assertEqual((r["note"], r["label"]), ("", ""))

    def test_save_trims_label_and_keeps_unicode(self):
        self.add("001")
        self.assertTrue(reports.save_meta(self.dir, "001", "tank <b>&</b> ğüş", "  combat  "))
        r = reports.list_reports(self.dir)[0]
        self.assertEqual((r["note"], r["label"]), ("tank <b>&</b> ğüş", "combat"))
        self.assertTrue(reports.save_meta(self.dir, "001", "x", "   "))
        self.assertEqual(reports.list_reports(self.dir)[0]["label"], "")

    def test_save_rejects_bad_or_unknown_id(self):
        self.add("001")
        self.assertFalse(reports.save_meta(self.dir, "../x", "n", "l"))
        self.assertFalse(reports.save_meta(self.dir, "01", "n", "l"))
        self.assertFalse(reports.save_meta(self.dir, "999", "n", "l"))
        self.assertEqual(sorted(os.listdir(self.dir)), ["report_001.png", "report_001.txt"])

    def test_delete_removes_all_files_of_one_report(self):
        self.add("001")
        self.add("002")
        reports.save_meta(self.dir, "001", "n", "l")
        write(os.path.join(self.dir, "report_001.claude.md"), "reading")
        self.assertTrue(reports.delete_report(self.dir, "001"))
        self.assertEqual(sorted(os.listdir(self.dir)), ["report_002.png", "report_002.txt"])
        self.assertFalse(reports.delete_report(self.dir, "001"))
        self.assertFalse(reports.delete_report(self.dir, "../report_002"))

    def test_http_roundtrip(self):
        self.add("001")
        server = reports.make_server(self.dir, 0)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        base = f"http://127.0.0.1:{server.server_address[1]}"
        try:
            req = urllib.request.Request(base + "/api/reports/001", method="POST",
                                         data=json.dumps({"note": "hi", "label": "ideas"}).encode())
            self.assertEqual(urllib.request.urlopen(req).status, 204)
            got = json.load(urllib.request.urlopen(base + "/api/reports"))
            self.assertEqual((got[0]["note"], got[0]["label"]), ("hi", "ideas"))
            self.assertEqual(urllib.request.urlopen(base + "/img/001").read(), b"png")
            self.assertIn(b"<html", urllib.request.urlopen(base + "/").read())
            delete = urllib.request.Request(base + "/api/reports/001", method="DELETE")
            self.assertEqual(urllib.request.urlopen(delete).status, 204)
            self.assertEqual(json.load(urllib.request.urlopen(base + "/api/reports")), [])
            with self.assertRaises(urllib.error.HTTPError) as e:
                urllib.request.urlopen(delete)
            self.assertEqual(e.exception.code, 404)
            for path in ["/img/../x", "/img/002", "/nope"]:
                with self.assertRaises(urllib.error.HTTPError) as e:
                    urllib.request.urlopen(base + path)
                self.assertEqual(e.exception.code, 404)
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    unittest.main()

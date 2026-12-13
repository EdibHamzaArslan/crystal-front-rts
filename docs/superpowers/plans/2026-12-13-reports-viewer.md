# Reports Viewer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A local web page to browse F9 reports by label, write a note per report, and read Claude's reading of each.

**Architecture:** `tools/reports.py` is a standard-library `http.server` that serves one static page and a small JSON API over the files in `reports/`. `tools/reports.html` is plain HTML/JS with no build step.

**Tech Stack:** Python 3 standard library only. Vanilla HTML/CSS/JS.

**Spec:** `docs/superpowers/specs/2026-12-13-reports-viewer-design.md`

## Global Constraints
- No new dependencies. Bind to 127.0.0.1. Default port 8765.
- The page writes only `report_NNN.json` `{"note", "label"}`. Claude writes only `report_NNN.claude.md`.
- A report ID must match `^\d{3,}$`. Anything else gets a 404.

## Review Focus
- A report with a `.txt` but no `.png` (the game closed during the shot): the row still shows, and the image cell says "no screenshot".
- A broken or hand-edited `report_NNN.json`: treated as an empty note and label, no crash.
- Notes and labels with `<`, `&` or Unicode: shown as plain text (use `textContent`, never `innerHTML` with data) and saved exactly as typed.
- A POST for an ID that has no `.txt`, or a path like `../x`: 404, and no file is written.
- A label typed with surrounding spaces: trimmed. A label that is only spaces counts as Unlabelled.

---

### Task 1: Server and API

**Files:** Create `tools/reports.py`, `tools/test_reports.py`

**Interfaces (produces):**
- `list_reports(dir: str) -> list[dict]`: one dict `{id, txt, note, label, claude, has_png}` per `report_NNN.txt`, newest ID first
- `save_meta(dir: str, id: str, note: str, label: str) -> bool`: False when the ID is invalid or has no `.txt`
- `make_server(dir: str, port: int) -> ThreadingHTTPServer`
- Routes: `GET /` (reports.html), `GET /api/reports`, `GET /img/<id>`, `POST /api/reports/<id>` (body `{note, label}`, returns 204 on success)

- [ ] Write `tools/test_reports.py` (unittest, temp directory) with: `test_lists_newest_first_with_meta_and_claude`, `test_missing_png_and_bad_json`, `test_save_trims_label_and_keeps_unicode`, `test_save_rejects_bad_or_unknown_id`, `test_http_roundtrip` (a server on port 0: POST, then GET shows the new note; GET `/img/../x` returns 404)
- [ ] Run `python3 tools/test_reports.py`. Expect it to fail on import.
- [ ] Implement `tools/reports.py`. `main()` takes `--port`, prints the URL and serves `<repo>/reports`.
- [ ] Run `python3 tools/test_reports.py`. Expect it to pass.

### Task 2: Page, docs, end-to-end check

**Files:** Create `tools/reports.html`. Modify `CLAUDE.md`, `README.md`, `CREDITS.md` only if needed (no new assets).

- [ ] Write the page: a sidebar (Unlabelled + labels with counts, Unlabelled selected first) and rows of 3 columns (img linked to `/img/id` | `<pre>` txt in a scroll box | Claude text or "Not read yet"). Under each row: a note textarea and a label input with a datalist of existing labels. Save on `change` by POST, then re-fetch the list so the counts update.
- [ ] Add a `CLAUDE.md` section "Playtest reports": run command, and the "read the new reports" steps (for every `report_NNN.json` with a note and no `.claude.md`, read the txt + png + note, then write `report_NNN.claude.md`: what the user saw, what the state shows, the likely cause and which code, and the planned change. Don't implement until the user says so).
- [ ] Add a README line under Playtest reports.
- [ ] End-to-end: start the server on sample reports, load the page in a browser, change a note and label, and check that the JSON file and the counts update.
- [ ] Commit, push, open a PR.

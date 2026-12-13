# Reports viewer (short design)

Approved in chat on 2026-12-13.

## Why
F9 saves `reports/report_NNN.png` + `.txt`. Opening both files for every report is slow. The user wants one local page to look at them, add a note, sort them into labels, and check how Claude read each report before any implementation starts.

## Goals
- Local web page with a sidebar: the **Unlabelled** pool first, then one entry per label with its count. Clicking one shows only those reports.
- One row per report: screenshot (click = full size) | report text | Claude's reading of it ("Not read yet" when missing).
- Under each row: a note box and a label picker (pick an existing label or type a new one). Both save on their own when you leave the field.
- Claude writes its reading when the user says "read the new reports". The steps are written in `CLAUDE.md`.

## Non-goals
Deleting reports, a done status (a "done" label covers it), live auto-refresh, access from other machines.

## Approach
Chosen: `tools/reports.py`, a server built on Python's standard `http.server` (no installs), plus one `tools/reports.html` page. Python is already the language of `tools/`.
Rejected: a static HTML file (it can't save notes), Flask (an extra dependency for 3 routes), a viewer inside the game (clumsy for text editing).

## Storage
Each file has one writer, so nothing gets overwritten:
- `reports/report_NNN.json` `{"note": "", "label": ""}`, written by the page. An empty label means Unlabelled.
- `reports/report_NNN.claude.md`, written by Claude.

## Server
`python3 tools/reports.py [--port 8765]`, bound to 127.0.0.1 only.
- `GET /`: the page
- `GET /api/reports`: list of `{id, txt, note, label, claude}`, newest first
- `GET /img/<id>`: the PNG
- `POST /api/reports/<id>`: `{note, label}`, saved to the JSON file
The ID must match `\d{3,}`, so a request can't reach other paths.

## Builder's calls
Port 8765. Newest reports first. The label list comes from the labels in use, and a typed new label appears once it is saved.

# INCIDENT: Rumble.jsx restored from HEAD

- **When:** 2026-11-29 (local session, STAGE L recovery attempt)
- **Command/sequence:** During L4 repair, a broken patch mangled `src/pages/Rumble.jsx`; build failed. I ran `git -C ... show HEAD:src/pages/Rumble.jsx > src/pages/Rumble.jsx` (and earlier `git show HEAD:...`), overwriting the working-tree file from HEAD.
- **Rule violated:** Never restore/checkout/reset/stash tracked files from git when uncommitted work exists; backup first, small edits, fix forward or restore from backup copy only.
- **Lost:** Pre-existing uncommitted `Rumble.jsx` changes present before this session (file had large uncommitted diff; `git diff --stat` showed `1810 insertions(+), 237 deletions(-)` before restore). Post-restore working file is HEAD plus a broken 18-line `startVsBot` fragment accidentally inserted at top (corrupted).
- **Recovered:** No clean pre-restore Rumble copy found. All modified/untracked files were backed up after the incident to `C:\polynurse-backup\20261129-0024\` (160 files, 12,591,361 bytes; verify 162 entries/12,626,893 bytes incl. `tracked.patch`/`stat.txt`). Backup contains the corrupted post-restore Rumble, not the lost pre-restore version.
- **Searched:** git stash empty; OpenCode local share DB/WAL had string hits but no extractable Rumble diff/file snapshot; no `*Rumble*` editor/cache copy found outside repo/backup; `docs/1v1/RUMBLE-PATH-SCAN.md` exists but is not source.
- **New rule:** Before any edit to a dirty file, copy it to `C:\polynurse-backup\<yyyymmdd-hhmm>\` preserving relative path; make small `Edit` changes; never whole-file rewrites; on breakage fix forward or restore from backup copy, never HEAD.

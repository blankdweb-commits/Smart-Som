# FILE-INTEGRITY (Q1)

## 1.1 Zero-byte / all-NUL scan (repo, excluding node_modules/.git)

### Zero-byte files
- `./dev-fix.err.log`
- `./dev-smoke3.err.log`
- `./plan.md`
- `./vite.err`

### All-NUL files
- `./src/data/flashcards/1v1-questions/pharmacology_tournament_500.json` ? 421394 bytes, all NUL

## 1.2 Pharmacology recovery search
File: `src/data/flashcards/1v1-questions/pharmacology_tournament_500.json`

### a. Git history
- `git log --all --follow -- <path>`: `72bb0e1036fa7f1833034cffc98b1bd0a105148b` (2026-11-21 10:15:14 -0800) "1v1 upgrade"
- `git show 72bb0e1:<path>`: size 421394, allZero true, JSON parse bad (all NUL bytes). No other version found.

### b. Gitignore
- `git check-ignore -v` for file and folder: no match (not ignored).

### c. User profile search
Searched Desktop/Documents/Downloads/OneDrive for `*pharmacology*500*`: no matches found.

### d. Actions
- No files copied, moved, or overwritten.

## 1.3 Generator detection / re-run
- `scripts/dev/gen-1v1-seed.mjs` reads the file; if bytes are all zero it records `ALL_ZERO_BYTES` and skips. Once replaced with valid readable JSON matching a known schema (auto-detect), it emits rows for Pharmacology; subject re-derived from the file `course` field. Pharmacology mapping status: `UNCONFIRMED until the file is restored; the generator re-derives it from the file's course field`. S2 not triggered (blocked file); no inserts for Pharmacology = 0.
- Re-run: `node scripts/dev/gen-1v1-seed.mjs` (from repo root). Run twice and compare SHA256 of `scripts/migration-v119-1v1-seed-blitz-bank.sql`. Stage A verified equal SHA256 across two runs. No question file in `src/data/flashcards/1v1-questions` is modified/moved/overwritten.
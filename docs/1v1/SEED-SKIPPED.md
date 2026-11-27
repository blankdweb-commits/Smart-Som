# SEED-SKIPPED

## Blocked / skipped files

- pharmacology_tournament_500.json: ALL_ZERO_BYTES

## Per-file validity

| file | status | subject | total | valid | invalid | unverified | in-run-dedup | reasons |
|---|---|---:|---:|---:|---:|---:|---:|---|
| anat_bank_FINAL_1000_all_hard.json | LIVE_PARITY_ONLY | Anatomy & Physiology | 1000 | 1000 | 0 | 0 | 0 |  |
| Foundation_Tournament_Pool_500.json | LIVE_PARITY_ONLY | Foundation of Nursing | 500 | 500 | 0 | 0 | 0 |  |
| medsurg_tournament_500.json | LIVE_PARITY_ONLY | Medical-Surgical Nursing | 500 | 500 | 0 | 0 | 0 |  |
| reproductive_health_500.json | SEED | Reproductive Health and Maternity Nursing | 500 | 441 | 1 | 58 | 0 | UNVERIFIED:58, BAD_CORRECT_ANSWER:1 |
| pharmacology_tournament_500.json | BLOCKED |  | 0 | 0 | 0 | 0 | 0 |  |

## Mapping

| picker | subject string | status | rows live | rows to insert | note |
|---|---|---|---:|---:|---|
| Anatomy & Physiology | Anatomy & Physiology | live | 1000 | 0 |  |
| Foundation of Nursing | Foundation of Nursing | live | 500 | 0 |  |
| Medical-Surgical Nursing | Medical-Surgical Nursing | live | 500 | 0 |  |
| Reproductive Health | Reproductive Health and Maternity Nursing | new | 0 | 441 |  |
| Pharmacology | Pharmacology | UNCONFIRMED until the file is restored; the generator re-derives it from the file's course field | 0 | 0 | ALL_ZERO_BYTES |

## Notes
- verify_flag: any non-empty/non-false/non-zero value treated as unverified unless explicitly whitelisted; excluded rows counted above.
- Pharmacology excluded until file is restored/readable and schema auto-detected.

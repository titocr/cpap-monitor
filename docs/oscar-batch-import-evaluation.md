# OSCAR batch-import evaluation — 2026-10-13

The batch-import approach works for real ResMed and native O2Ring VLD inputs,
but the available upstream branch is not ready for unattended production use.
No imports or schema upgrades were applied to the live profile in this evaluation.

## Upstream status and tested revision

- [OSCAR-SQL merge request 5](https://gitlab.com/CrimsonNape/oscar-sql/-/merge_requests/5)
  is **closed, unmerged**. Its recorded head is
  `300feb27552759c0da7579c42da9836395879d25`.
- The author's newer `auto-import-non-cpap` branch was tested at
  `ca685d7db8c53d80eb038ca39e75e691032e88fb` (September 29).
- Source: <https://gitlab.com/gerhofer/oscar-sql>.
- Installed OSCAR 2.0.1's `--help` has no batch/import options.
- The tested branch identifies itself as **2.1.0-beta-1** and requires schema
  **19**, whereas the baseline database used schema **17**. It is not a drop-in
  change to the installed 2.0.1 executable.

## Isolation and evidence

Built ARM64 with Debian 13, Qt 6.8.2 and GCC 14.2, in a separate image:
`cpap-monitor/oscar-batch-test:ca685d7`.

The rehearsal used a SQLite backup plus copied profile files in a private
temporary directory. Runtime networking was disabled and native card and ring
inputs were mounted read-only. The test containers used isolated configuration
storage. Only OSCAR's loaders wrote the test database.

Copied runtime lock files were moved aside in the isolated copy before testing.
Sequential containers used the stable hostname `oscar-batch-rehearsal` because
the profile lock records the hostname. An initial test with a copied foreign
profile lock blocked on an interactive prompt despite batch mode. Forced stopping
that test also left a database-folder lock; subsequent runs refused to open it
but returned exit code zero. Those runs are not counted as import validation.

The final sequence was repeated from a fresh baseline copy:

| Test | Observed result |
|---|---|
| Schema upgrade omitted | Refused import; schema stayed 17; incorrectly returned 0 |
| Explicit upgrade + ResMed card import | Schema 17 → 19; added PAP sessions; returned 0 |
| Viatom directory import | Added native VLD recordings; returned 0 |
| Repeat both imports | Added no duplicate sessions; returned 0 |
| Missing VLD path | Logged missing path; incorrectly returned 0 |
| Unknown loader | Logged unknown loader; incorrectly returned 0 |
| Invalid profile | Logged no valid profile, then crashed with exit 139 |

New sessions had stored channel entries, and the event-data row count increased.
SQLite integrity checks returned `ok` after every test. The baseline schema and
session count were unchanged at the end of the rehearsal. Raw evidence was
retained in private temporary storage at the time of evaluation.

## Invocation proven in the isolated environment

```sh
OSCAR20 --datadir /config/Documents/OSCAR20_Data \
  --profile "$REHEARSAL_PROFILE" --language en_US --batch --upgrade-database \
  --import-cpap /sdcard

OSCAR20 --datadir /config/Documents/OSCAR20_Data \
  --profile "$REHEARSAL_PROFILE" --language en_US --batch --import Viatom /ring
```

The binary used `QT_QPA_PLATFORM=offscreen`. It still constructs GUI objects;
successful import required no desktop interaction. This is not evidence that
every error path is free of modal dialogs. Charts were not visually verified.

The VLD tests used native recordings already held by the host collector.
They do **not** prove import of the latest SomnoTrace `vitals.snt` recording:
OSCAR needs a native VLD or another supported export, not that canonical track.

## Required before enabling automation

1. Propagate loader/import failures into nonzero process exit codes, while treating
   a verified duplicate-only import as success. Report imported/skipped/failed counts.
2. Fix the invalid-profile shutdown crash and fail explicitly for missing/locked
   profiles or databases; never wait on a modal dialog in batch mode.
3. Abort schema upgrades if the prerequisite backup fails. Source inspection found
   the automatic upgrade path currently logs backup failure and proceeds.
4. Select a supported release baseline or review a narrowly scoped backport. Test
   backup restoration and compatibility before changing the live schema.
5. Secure a repeatable native VLD export from SomnoTrace or the ring, including the
   latest night, and verify its import and timestamps on another isolated copy.

The next implementation slice is hardening this CLI path and its integration tests,
not additional desktop automation. Production deployment and scheduling remain pending.

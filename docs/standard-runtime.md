# Real-data status update — 2026-09-19

The user authorized copying the inserted SD card and importing it into OSCAR.
**The standard config and card directories now contain real health data and must
not be treated as disposable or reset wholesale.** Only Disposable-Test is test data.

Full CPAP card backup: `/Users/titocr/container-data/cpap-monitor-card-backups/20260919T101502/card`.
Adjacent `manifest.json` records file sizes and SHA256. Verified 1,796 files,
310,245,044 bytes against source and existing read-only import mirror. Only macOS
indexing/trash metadata was excluded. No application writes to the source card;
card safely ejected after verified copy.

Separate real OSCAR profile AirSense11 (normalized airsense11) created and imported
from /sdcard. Interactive Daily charts verified. No clinical interpretation or
therapy settings changes performed. Original full backup retained outside Git.
Infrastructure notified that current runtime storage is no longer disposable.

---

# Working standard OSCAR container

Verified 2026-09-19 UTC. User selected a straightforward private Mac Studio setup
and authorized disposable test data. Standard Docker bridge networking and built-in
browser password replace the retired custom relay.

- Browser: http://127.0.0.1:8089/ (Chrome sign-in and interactive GUI verified).
- Username `oscar`; private password file:
  `/Users/titocr/container-data/cpap-monitor-candidate/standard-20260919/browser.env`.
- Image implementation `874d22b7e0819a3cd728915371b28a3f76eaf052`.
- Image ID `sha256:dbe5b3609e48f04c255c2f7692e53c79564aacab49f429a8d4472f075ee06fb7`.
- Infrastructure Compose `/Users/titocr/code/infrastructure/compose.cpap-monitor.yaml`.
- Operations `/Users/titocr/code/infrastructure/docs/projects/cpap-monitor-runtime.md`.

## What was fixed and verified

OSCAR would not launch because libQt6Network.so.6 was missing. Install
libqt6network6 explicitly and fail the build on unresolved linked libraries.
Autostart now logs to /config/oscar-startup.log; the existing candidate's copied
Openbox autostart was refreshed. No custom relay/helper is installed in this image.

Infrastructure verified running/healthy, OSCAR20 process, HTTP401 without password
and HTTP200 with password, only host-loopback8089 publication, authenticated direct
container3000 access, and unchanged existing service responses. Host probes to
Studio LAN addresses on8089 did not connect; no public routing was added. This is
not a claim that every container backend is inaccessible on a trusted host/network.

Application verified interactive OSCAR2.0.1 startup in Chrome, English selection,
data directory /config/Documents/OSCAR20_Data, new profile creation, and opening
the profile to the Welcome page. No prior profile was migrated. Real import/charts
are not tested yet. Candidate remains running for user access.

## Disposable test data

Profile display name `Disposable-Test`, stored under
/config/Documents/OSCAR20_Data/Profiles/disposable-test, with shared SQLite data
in /config/Documents/OSCAR20_Data/oscar.db. Optional personal fields left blank;
OSCAR's default placeholder values are test-only. No real CPAP sessions imported.

To remove just the test profile, use OSCAR's Profile tab, select it and choose
Destroy Profile. Prefer the app's removal operation rather than deleting a profile
folder alone because metadata also lives in SQLite. Do not reset or delete the full config: it now contains the real profile too.
Do not delete shared SQLite data manually.

Known base feature/configuration quirks and unresolved scanner findings remain
follow-up items. No Wi-Fi/global networking changes or ez Share downloader yet.

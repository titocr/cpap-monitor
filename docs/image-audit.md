# OSCAR image and downloader audit

Verified: 2026-09-19 UTC. Methods: public source checkout and remote OCI manifest
and image-configuration inspection; no container execution or image-layer pull.

## Identity and provenance

- Upstream: https://github.com/rogerrum/docker-oscar
- Reviewed revision: `5ff034a622c61e84d8df6a3c51e34cd845373b04`.
- Observed `latest` index: `sha256:890ea0b2dc38c59b1e0ebe5c74acb3f5128d9feafee4648c34dee0c0ee914971`.
- ARM64 manifest: `sha256:357457cb726adaea44a01341530d0edf6eb00b13a5874e1ba26a1ba809f5b961`.
- Platform: `linux/arm64`; separate AMD64 and attestation manifests also exist.
- Image revision label matches the reviewed source revision.
- Image created: `2026-03-07T03:30:30.087357111Z`.
- OSCAR version label and build history: `1.7.1`. Actual installed package and
  About dialog have not been inspected. The official download page reviewed in
  this task lists OSCAR 2.0.1: https://www.sleepfiles.com/OSCAR/.
- Source base: `ghcr.io/linuxserver/baseimage-kasmvnc:debianbookworm`, unpinned.
  Inherited build label: `876361b9-ls121`, dated 2025-07-12. Exact base digest is
  not established. ARM64 package download uses a RasPiOS 12 Qt5 package without
  an explicit checksum check in the Dockerfile.

These observations establish published ARM64 metadata, not successful native
execution, package integrity, security acceptance, or AirSense 11 compatibility.

## Runtime observations

Image configuration declares `/init`, `HOME=/config`, volume `/config`, and ports
3000 and 3001. No explicit runtime User or health check appears in the inspected
configuration. Startup therefore defaults to root; source refers to an `abc`
application account. Actual process identities must be verified in a candidate.
The inherited environment includes `START_DOCKER=true`; resolve and disable
unnecessary nested-Docker behavior before acceptance. Never mount the host Docker
socket or grant privileged mode for this application.

The README mounts only the OSCAR profile and card directories. Persist the whole
`/config` home to retain settings outside the profile, then verify durable paths
by restart and restore tests. Mount the completed card mirror separately at
`/sdcard` read-only: the upstream init script attempts recursive ownership changes
to `/config/SDCARD`, making that location unsuitable for a read-only mirror without
changing the init script. Select `/sdcard` explicitly in OSCAR's import dialog.

The UI includes an xterm menu entry. Browser access therefore grants interactive
container access as well as access to health data. Infrastructure must verify
loopback-only exposure and OrbStack direct-access behavior.

## Bundled downloader: not selected

Audited file at the revision above:
`root/etc/s6-overlay/s6-rc.d/ez-share-cron/ezShareDownloader.sh`.

1. Removes local `STR.edf` before confirming the card is reachable, then renames
   `STR.EDF` after transfer. A failed synchronization can remove the previous
   usable summary file.
2. Uses `wget -O` directly on final destination files, with no staging or atomic
   publication. Interrupted transfer can leave truncated import files.
3. Update detection compares remote time with local download time while explicitly
   disabling server timestamps. Card clock differences can cause missed updates.
4. Hardcodes `http://192.168.4.1` and uses 16 parallel downloads. Actual card
   address, response format, and reliable concurrency remain unverified.
5. Uses whitespace-split HTML parsing and xargs, with no demonstrated path
   confinement, URL encoding, or safe handling of unexpected filenames.
6. No explicit whole-run deadline, lock, integrity validation, or reliable
   aggregate failure status. Its final completion message can conceal failures.
7. Its allowlist omits `.JNL`, so it does not preserve the complete card contents.
8. Cron points at `/root/etc/...`, whereas `COPY /root /` installs the script at
   `/etc/...`. Scheduled operation is suspect even before transfer correctness.

Do not set `CRON_HOUR` or `CRON_MIN`; remove this downloader from a replacement
image. Do not repair it by merely wrapping the current script in a scheduler.

## Selected direction and open work

Use a dedicated OSCAR GUI image, with a separate application-owned downloader.
The community digest is retained only as an auditable baseline. Prefer a current
official ARM64 OSCAR package in a pinned GUI base, checksum verification, no
embedded sync/cron, and a documented build before candidate execution.

Downloader acceptance requires configurable card URL, validated relative paths,
bounded retries/deadlines, one synchronization at a time, private staging on the
same filesystem as completed data, complete-transfer checks, preservation of the
last good copy, and no deletion propagation. Preserve original names and bytes;
any required import adaptation belongs in a separate derived copy. Publish a
consistent generation or prevent imports during publication: per-file atomic
rename alone does not make a whole card snapshot consistent. Recheck source
metadata for files that change during transfer. Report last successful sync and
failure independently from GUI health. No host Wi-Fi management or cloud upload.

Before implementation is accepted, test interrupted/changed transfers, card
absence, unsafe paths, concurrent runs, and repeat imports. Card-specific HTML
fixtures and real AirSense 11 data are not available yet.

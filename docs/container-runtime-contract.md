# Current operating model

User explicitly selected a straightforward private-host container setup, superseding
strict network-none/relay requirements below. Standard bridge networking, loopback
host port8089, built-in browser password, private candidate config and empty read-only
card mapping. Infrastructure owns `compose.cpap-monitor.yaml` and
`docs/projects/cpap-monitor-runtime.md`. No custom relay. Disposable test profiles
are authorized; real card data/Wi-Fi work remain separate.

Image implementation `874d22b7e0819a3cd728915371b28a3f76eaf052`, image
`sha256:dbe5b3609e48f04c255c2f7692e53c79564aacab49f429a8d4472f075ee06fb7`.
Adds required libqt6network6, checks missing shared libraries at build, logs app
startup to /config/oscar-startup.log. Health accepts HTTP200 or auth401 plus OSCAR20.
Known base feature/bind quirks are recorded for follow-up, not asserted disabled.

---

## Historical draft (superseded where different above)

# OSCAR container runtime contract — draft, not accepted

**2026-09-19: Gate 1 permits only the bounded empty-data diagnostic.**
See [helper-bearing image review](networkless-security-review.md). Infrastructure must review the
replacement and complete its containment preflight before launch.
The [previous Kasm review](security-review.md) remains a historical rejection, not
a review of this replacement.

Last verified: 2026-09-19 UTC (source, registry metadata and candidate build; no application execution).
Application repository: `/Users/titocr/code/cpap-monitor`.
Application commit: resolve the implementation commit with `git log -1 --format=%H -- Dockerfile container/`; Infrastructure must record that full commit and build with `APP_REVISION` set to it. The handoff records the named implementation commit.

This draft records established facts and proposed requirements. It is not a
deployment-ready contract. Infrastructure must review a named implementation
commit and candidate evidence before accepting it. See [audit](image-audit.md).

## Image

- Build: `docker build --platform linux/arm64 --build-arg APP_REVISION="$(git rev-parse HEAD)" --tag cpap-monitor/oscar:2.0.1-networkless-review .`
- Dockerfile: repository `Dockerfile`; context: repository root with allowlist in
  `.dockerignore`. No patient files or host configuration are included.
- Supported platform: `linux/arm64` only, enforced in build. No emulation fallback.
- Base: `ghcr.io/linuxserver/baseimage-selkies@sha256:3d99d34dab0520a667f03a9c2b8e7af817f6565ff3159083f732c611780f1bea`.
- Base source revision: `0bd500a32b29e0b234361ce0977b97fea54e7c83`.
- Base version `2c60087f-ls134`, built 2026-09-12, Debian Trixie. Upstream
  actively develops Selkies as the Kasm replacement. Build applies Debian package
  upgrades before installing OSCAR. Apt inputs are not snapshot-pinned; retain
  the final image, package inventory and scan. A recent date alone is not security
  acceptance; scan bundled Python/Go/native components as well as Debian packages.
- OSCAR: official `oscar20_2.0.1-Debian13_arm64-Qt6.deb`, SHA256
  `a19967d464dfb4ba46de5a283345be5bff1b5f6667c2f2412db088e857a7d564`.
  Build asserts package version `2.0.1-Debian13`, ARM64 and `/usr/bin/OSCAR20`.
- Final image identity: local tag above; capture image ID after build and registry
  digest if published. Do not substitute the audited community image.
- Runtime: inherited root initialization, GUI under `abc` according to pinned
  base source; actual process identities require candidate verification. No
  privileged mode, host socket/network, or host home mount. `START_DOCKER=false`.
- No embedded downloader, cron configuration or cloud-upload integration added.

## Process and network

- Startup: inherited `/init`; desktop autostart invokes `OSCAR20`.
- Candidate network: `network_mode: none`, no ports or routable endpoints.
  Temporary Infrastructure relay binds host IPv4 `127.0.0.1:8089`, invoking the
  fixed helper through Docker exec. See [design and helper protocol](networkless-candidate-design.md).
- Browser endpoint: HTTP container port 3000. Selkies requires a browser secure
  context for WebCodecs: loopback HTTP may qualify, but actual browser rendering
  must be tested. Inherited HTTPS 3001 remains unpublished under the existing plan.
- Pinned source runs Selkies with `--addr=localhost --mode=websockets`; data
  backend defaults to 8082. Xvfb uses `-nolisten tcp`. Secure-mode control plane
  defaults to 8083 but is not enabled. No Kasm 6901 backend exists in this image.
  Runtime listener inventory still required. Nginx listens on 3000/3001 inside
  the container; network-none isolation and absence of OrbStack ingress require live verification.
- Health: HTTP success alone proves desktop transport, not OSCAR readiness.
  Image check `/usr/local/bin/cpap-healthcheck` requires HTTP success and an exact
  `OSCAR20` process. It is a liveness check, not proof that a modal is dismissed
  or data is usable. Acceptance requires rendered charts and real import. Closing
  OSCAR deliberately makes this check unhealthy; do not add an auto-heal restart loop.
- Shutdown: close OSCAR normally before stopping; proposed SIGTERM with 60-second
  grace period, subject to verification of signal forwarding and data integrity.

## Configuration and secrets

| Variable | Required | Secret | Purpose | Safe default |
| --- | --- | --- | --- | --- |
| TZ | proposed | no | Display/schedule timezone | Infrastructure chooses |
| PUID / PGID | pending validation | no | GUI file ownership | No assumed host UID |
| CRON_HOUR / CRON_MIN | no | no | Not used in this image | Unset |
| START_DOCKER | yes | no | Disable inherited nested Docker | false |
| HARDEN_DESKTOP | yes | no | Disable sudo, terminals, open tools | true |
| RESTART_APP | yes | no | Avoid app auto-restart after deliberate close | false |
| PIXELFLUX_WAYLAND / PELORUS | yes | no | Use X11, disable agent control layer | false |
| SELKIES_COMMAND_ENABLED | yes | no | Disable browser command execution | false |
| SELKIES_FILE_TRANSFERS | yes | no | Disable browser file transfer | empty |
| SELKIES_UI_SIDEBAR_SHOW_FILES / SHOW_APPS | yes | no | Hide unused UI features | false |
| SELKIES_AUDIO_ENABLED / MICROPHONE_ENABLED / GAMEPAD_ENABLED | yes | no | Disable unused forwarding features | false |
| NO_GAMEPAD | yes | no | Disable gamepad interposer injection | true |

The loopback-only candidate assumes no browser password. Do not enable inherited
`PASSWORD` without adapting and retesting the HTTP health probe.

OSCAR itself has no required cloud credentials in this proposed local workflow.
Wi-Fi credentials remain in macOS network configuration, not the GUI image.
Downloader configuration is not implemented; card URL must be explicit and
validated. Any future secrets use Infrastructure's secret delivery, never Git.

## Persistent data

| Container path | Contents | Backup consistency requirement | Restore notes |
| --- | --- | --- | --- |
| /config | Entire GUI home, OSCAR profiles and settings | Close OSCAR and stop GUI | Restore entire directory with matching image and ownership |
| /sdcard | Completed original card mirror, read-only to GUI | Pause publication/downloader | Restore original names, bytes and structure |
| Downloader staging path, not implemented | Incomplete transfers | Exclude from usable mirror | Discard/retry incomplete files; preserve last good mirror |

Infrastructure maps isolated candidate and production roots separately. The selected OSCAR 2.x profile/database location must be observed at first launch;
keep all data under `/config` and retain the entire directory. Never select a path
outside `/config` for its database. Card import uses `/sdcard`. Temporary `/tmp`, `/run`, and `/dev/shm` are not archival data;
measure their use and verify no durable files escape `/config`. Host directories
should be private; exact container ownership remains an acceptance prerequisite.

## Database and migrations

- OSCAR 2.0.1 uses SQL storage per official release notes; SQLite Qt driver is
  explicitly installed. Actual database filenames, SQLite library version, and
  profile creation/import/migration behavior require candidate observation.
- Start with a new profile and copied SD card. Do not migrate an existing profile
  in place. OSCAR advertises an integrity check at startup and in Troubleshooting;
  exercise it and document the actual files before backup acceptance.
- Never assume downgrade compatibility. Retain full pre-upgrade config/profile
  with its matching image. Rollback restores that copy; original card files alone
  do not preserve annotations and settings.

## External dependencies and trust boundaries

- Runtime: OrbStack and local browser. Downloader additionally needs card HTTP
  reachability through macOS; test host and container paths separately.
- No public access, proxy trust, cloud upload, or remote authentication planned.
  Local desktop access must be treated as interactive container access even though
  the supplied menu lists only OSCAR.
- Build/pull needs trusted registry/package endpoints. Runtime internet needs
  are unverified and must be recorded; no host networking changes from containers.

## Resource expectations

- Candidate budget proposed by Infrastructure: 2 CPUs, 2 GiB RAM, bounded logs.
- Idle, import peak, chart peak, startup time, shared memory and storage growth:
  not measured. No production sizing assertion until candidate measurement.
- Candidate manual start; final startup policy belongs to Infrastructure.

## Candidate verification

1. Record the named implementation commit, built image ID, package inventory and
   replacement security review. Package checksum/version and base digest are above.
2. Complete both helper/relay synthetic tests and exact-image scan. Obtain revised
   network-none/host-relay execution authorization; Infrastructure rechecks free loopback port,
   separate storage, exposure and existing service baseline, then starts it.
3. Confirm native ARM64 execution, package version and About dialog, browser
   rendering, GUI process health, and absence of unnecessary privileged services.
4. **Later separately authorized real-data stage only:** import a copied real AirSense 11 card; inspect detailed charts and repeat import
   behavior. Start with manually supplied card copy before adding Wi-Fi complexity.
5. Change a harmless preference, restart, and verify profile/settings persistence.
6. Close OSCAR, stop gracefully, snapshot, restore into a second isolated root,
   then reopen charts and settings with the same image.
7. Verify browser inaccessible through Studio LAN addresses and OrbStack direct
   access paths. Verify other services remain healthy.
8. Separately authorize Wi-Fi association; preserve baseline routing/DNS and test
   reachability, disconnection and recovery from host and downloader container.
9. Verify downloader failure tests and consistent mirror publication before any
   schedule. Card absence must not restart OSCAR or change host networking.

## Operations and rollback

- Logs: container stdout/stderr under Infrastructure's bounded log policy; avoid
  logging patient identifiers, card listings, raw health data, or credentials.
- Backup: pause downloader, close/stop OSCAR, snapshot complete config and completed
  card mirror. Record matching image/version. Infrastructure specifies schedule,
  retention, encryption, off-host destination and integrity checks.
- Restore test: isolated storage and endpoint; reopen actual charts/settings.
- Known-good rollback image/commit: none yet; baseline digest is not known-good.
- Rollback trigger: failed persistence, import, exposure, shutdown, integrity or
  network checks. Stop candidate, retain evidence, restore original Wi-Fi state if
  changed, verify existing services. Exact Compose/network commands belong in
  Infrastructure's reviewed candidate runbook before execution.
- Potentially irreversible action: profile-format migration; use copied profiles
  and retain pre-migration snapshots. No deletion of card data is authorized.

## Acceptance blockers

GUI candidate: replacement security review; effective user and durable-path validation;
health check behavior; real import; shutdown/restart/restore tests; resource
measurements; exposure evidence; Infrastructure backup and rollback runbook.
Wireless stage additionally needs a downloader implementation and separately
authorized network tests. No wireless implementation is required to evaluate a
manually copied card. Update this contract with evidence before production review.

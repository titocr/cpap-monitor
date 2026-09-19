# Selkies review: bounded empty-data diagnostic only

Reviewed 2026-09-19 UTC. Implementation:
`b55951c332bf95c90d79afa0169ba9f931832bde`.
Final image:
`sha256:8a0036e1a75f1d7c938c53293fd26cb913bcbe5792dee808a94ca7690030885c`.

## Decision and scope

Gate 1 passes **only for the authorized short, empty-data exposure diagnostic**,
with fresh private storage, an internal network, no real data/import, no remote
sites, no transfers or microphone/audio, no host socket/devices/privileged mode,
no-new-privileges, manual start and immediate stop on exposure. This is not a
clean vulnerability scan or approval for routine/personal-data use. Existing
services and global networking must remain unchanged.

The maintained-base criterion is met: Selkies is LinuxServer's actively developed
[replacement desktop stack](https://github.com/linuxserver/docker-baseimage-selkies).
The pinned Debian 13 ARM64 image was built 2026-09-12 from source revision
`0bd500a32b29e0b234361ce0977b97fea54e7c83`. Source revision matches the downloaded
upstream checkout. The application build updates Debian packages, verifies the
official OSCAR package checksum, version and architecture, and disables unused
desktop features. Shell syntax, menu XML and build passed.

## Scan and interpretation

Trivy 0.74.0, ARM64 digest
`sha256:55ad20f8a239a3e95427e60b8aaea38788550c18a3f1772976bebf732e6ae166`, scanned
the exported image without starting it. DB v2 updated 2026-09-19 01:16 UTC, still
current at scan time. Coverage includes 617 Debian packages, bundled Python
packages and Go binaries. No blanket ignore list or `--ignore-unfixed` was used.

Reported occurrences: 7 critical, 295 high, 1,289 medium, 1,103 low, 498 unknown.
These are package/advisory occurrences, not distinct exploitable paths. No high
or critical findings were reported for Nginx or the bundled Python packages;
three high language-component findings concern the unused Docker buildx binary.
Full machine summary: [selkies-security-summary.json](selkies-security-summary.json).
Raw scan/identity/DB evidence is retained in ignored
`security-artifacts/20260919-selkies/`. Native custom components are not proven
exhaustively covered by package scanners; functional and containment tests remain.

## Applicability to the diagnostic

| Finding group | Why it does not establish an exploitable diagnostic path | Remaining boundary |
| --- | --- | --- |
| Kernel CVEs attributed to linux-libc-dev (107 high and one critical occurrence) | These are headers, not a kernel running in this image | No conclusion about OrbStack's kernel; no host modifications |
| Xwayland critical/high issues | Explicit X11/Xvfb mode, Wayland disabled | Verify process inventory; stop if unexpected backend starts |
| Xvfb CVE-2023-5574 | Requires legacy multiple protocol screens; pinned launcher creates one screen | Confirm runtime arguments; not a general waiver for multiscreen |
| libunbound DNSSEC/cache issues | No resolver service is launched by pinned s6 service tree; no remote DNS workloads are part of test | Internal network, inventory listeners; no internet use |
| OpenSSH client critical/high issues | No SSH workload, host-key exchange, agent socket or remote host is part of test | No SSH use permitted |
| libxml2 / Expat / Python parser issues | Empty profile/config; only image-supplied XML, no external XML/HTML/archive inputs | Not accepted for importing untrusted documents or real card data |
| FFmpeg, TIFF, libsndfile media parsing | No imported media, microphone, audio forwarding, GPU device or file transfer | Encoding local empty GUI is distinct from parsing attacker media |
| Mount/util-linux, ACL and homed issues | No host paths except fresh private config/empty read-only card; no SYS_ADMIN/host namespace or homed service | no-new-privileges and no privileged mode; check effective processes |
| GnuPG/TPM, ncurses, Perl archives, setuptools archive helpers, xdg mail handling | No TPM, terminal, mail, archive extraction or runtime package-install workload | Desktop hardening disables terminals/open tools/commands |
| libcups scheduler issue | No shared print queue/cupsd service in pinned service tree | Do not print or enable network printing |
| Docker buildx/Go archive findings | Nested Docker disabled; no Docker socket or image/archive input | Do not invoke Docker tooling in GUI container |

Primary-source checks confirm [Xvfb CVE-2023-5574](https://security-tracker.debian.org/tracker/CVE-2023-5574)
requires the legacy multiscreen configuration. Debian classifies
[libxml2 CVE-2026-6653](https://security-tracker.debian.org/tracker/CVE-2026-6653)
as a minor issue despite the scanner's critical rating; absence of untrusted XML
input is the diagnostic mitigation, not that severity disagreement alone.
[Unbound CVE-2026-81642](https://security-tracker.debian.org/tracker/CVE-2026-81642)
remains affected: this report does not claim it is patched.

No unmitigated material exploit path was identified for the specific diagnostic
inputs and restrictions above. Any unexpected process, input requirement or
network behavior invalidates this narrow decision and requires stopping/review.
General security acceptance for data-bearing use remains open.

## New transport and acceptance limits

Pinned source runs `selkies --addr=localhost --mode=websockets` and Xvfb with
`-nolisten tcp`. Hardened-desktop init disables sudo, terminals and open tools;
environment also disables command execution, file transfers, audio, microphone
and gamepads. These source checks must be confirmed at runtime.

Nginx still listens on container 3000/3001. Docker loopback publication does not
prove OrbStack direct-IP isolation. Gate 2 must test that path first and stop on
any unintended access. Do not quietly accept authenticated direct access or alter
global OrbStack/firewall settings. Real data remains explicitly unauthorized.

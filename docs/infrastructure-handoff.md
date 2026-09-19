# Infrastructure handoff: OSCAR GUI candidate

**2026-09-19: Gate 1 failed. Do not execute this image.** See
[security review](security-review.md) for evidence and the next authorization.

## Next action owner

Infrastructure owns candidate preparation and host-side evaluation next. The
user relays this handoff to the intended Infrastructure task. Application work
has produced a build, not a running service. Candidate execution still needs
the user's explicit authorization under Infrastructure's requested gate.

Application implementation commit:
`8d9dfb7eddfcede2091eb76fbf5d72f469de32c7`.

Runtime contract: [container-runtime-contract.md](container-runtime-contract.md).
Repository: `/Users/titocr/code/cpap-monitor`.
Image tag: `cpap-monitor/oscar:2.0.1-candidate` (local only, not published).

## Completed here

- Built for `linux/arm64` with official OSCAR 2.0.1 Debian 12 ARM64 package.
- Verified downloaded bytes against upstream SHA256; build asserts installed
  package version and architecture and checks the OSCAR20 executable exists.
- Pinned GUI base digest; disabled nested Docker; no embedded downloader/cron.
- Included browser/process health probe and OSCAR desktop launcher/menu.
- Limited build context to explicit application build files.
- Checked shell syntax, menu XML and documentation whitespace.
- No GUI launched, SD card files read, Wi-Fi association, or production changes.

## Request to Infrastructure

Review the named application commit and contract. Propose the isolated candidate
Compose definition and runbook in Infrastructure before execution. Use a fresh
configuration directory and manually supplied card copy for the first import.
Mount all `/config` persistently and mount the card copy at `/sdcard:ro`.

Recheck proposed port 8089, publish only the verified browser endpoint on loopback,
use manual start and the provisional 2-CPU/2-GiB budget. No public/private proxy,
host socket, privileged mode or host networking. Document actual process users,
database paths, startup/shutdown, resource usage and backup/restore behavior.

Explicit acceptance concerns:

1. Base tag resolves to a July 2025 image. Review security/maintenance suitability;
   no vulnerability scan or production-security approval has been claimed. If
   unacceptable, return a requirement here for replacing the GUI base before run.
2. Base includes additional listeners, including unauthenticated transport on
   6901. Verify LAN and OrbStack direct-IP/domain paths, not just published ports.
3. OSCAR20 process plus HTTP health is only liveness; evaluate real AirSense 11
   import and interactive charts, repeated import, restart, and restored backup.
4. Closing OSCAR intentionally makes health unhealthy. No auto-heal restart loop.
5. New SQL profiles must live under `/config`. Never migrate the only existing
   profile or downgrade an upgraded profile in place.

Return the candidate review, host plan, remaining questions, and exact requested
execution authorization. Do not perform Wi-Fi association or production cutover
as part of this review. Infrastructure should record final built image ID and
source revision in its candidate record before running it.

## Later application action

After the GUI candidate is accepted, this application task owns the separate
downloader. It will need the actual card interface/address and non-sensitive
directory-response fixtures, obtained during an independently authorized Wi-Fi
test. The user will need to make a real card copy available for import validation;
no health data should be committed to either repository.

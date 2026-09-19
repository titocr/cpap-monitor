# Infrastructure handoff: Selkies replacement

Implementation: `b55951c332bf95c90d79afa0169ba9f931832bde`.
Repository: `/Users/titocr/code/cpap-monitor`.
Runtime contract: [container-runtime-contract.md](container-runtime-contract.md).

The user authorized replacement of the rejected GUI base and renewed security
review. The earlier empty-data diagnostic authorization remains conditional on
Gate 1 passing; real data, Wi-Fi, global networking and production remain excluded.

## Application changes

- Debian 13 Selkies ARM64 base built 2026-09-12, pinned by manifest digest.
- Official OSCAR 2.0.1 Debian 13 ARM64 package verified against upstream checksum.
- Build-time Debian upgrades; preserve final image bytes/inventory because apt
  inputs are not snapshot-pinned.
- Desktop hardening disables sudo, terminals, open tools, browser commands/file
  transfers, microphone/audio/gamepad forwarding and application auto-restart.
- Pinned source binds Selkies backend to localhost and Xvfb to Unix sockets.
- No downloader, host integration, real data or published service added.

## Infrastructure review delta

The old implementation `8d9dfb7` and Kasm image remain rejected; do not use them.
The new image is `cpap-monitor/oscar:2.0.1-selkies-review`; execute only the exact
scanned image ID once the current security decision permits it.

Source backend ports are now 8082 (data) and optionally 8083 (control plane),
not Kasm's 6901. Inspect all runtime listeners. Nginx still uses 3000/3001, so
OrbStack direct-IP/domain exposure requires the same stop-on-exposure test.
Loopback HTTP must be tested for browser secure-context/WebCodecs compatibility;
do not silently add HTTPS publication or external proxies if it does not work.

Retain all existing plan limits: manual start, isolated empty config/card,
internal bridge, 2 CPUs/2 GiB, no-new-privileges if initialization permits it,
verified PUID/PGID, bounded logs, no global network changes. Do not mount health
data. Stop immediately on unintended access; ask for a reviewed containment
change rather than accepting authentication as a substitute.

## Next action owner

The [renewed Gate 1 review](selkies-security-review.md) permits only the bounded
empty-data diagnostic. The exact image is
`sha256:8a0036e1a75f1d7c938c53293fd26cb913bcbe5792dee808a94ca7690030885c`.
Infrastructure
owns host Compose/runbook and must review this named replacement implementation
and the resulting security decision before diagnostic execution. One preflight
requirement remains unresolved: the plan calls for a verified per-container
automatic-proxy disable mechanism. Official OrbStack docs reviewed here describe
port overrides but do not establish such a disable switch. Do not invent a label
or change global settings; resolve this requirement before launching. The existing
conditional execution authorization need not be requested again for unchanged
scope. Subsequent real-data evaluation needs a later authorization and a supplied
card-copy path.

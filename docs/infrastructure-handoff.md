# Infrastructure handoff: network-none helper-bearing image

Application implementation: `27c2d794a42faeaa9e83033c3a06759e4a3c0afd`.
Repository: `/Users/titocr/code/cpap-monitor`.
Image: `cpap-monitor/oscar:2.0.1-networkless-review`;
inspect ID `sha256:b52d47004e4a15029d3ff2080112471cc6cabf24b01e695e30d127537064deab`.
See [exact image review](networkless-security-review.md), [runtime contract](container-runtime-contract.md)
and [helper protocol / reviewed design](networkless-candidate-design.md).

The Kasm image is rejected. The earlier Selkies internal-bridge diagnostic is
superseded because a reliable per-container OrbStack proxy-disable control was
not established. No GUI or host relay has run. Global settings remain untouched.

## Ready for Infrastructure

- Maintained pinned ARM64 Debian13/Selkies base, official checksum-verified OSCAR2.0.1.
- Fixed `/usr/bin/python3 -I /usr/local/bin/cpap-stream-bridge`, no arguments,
  executed as verified abc UID/GID with cwd `/`, no shell/TTY.
- Numeric container-loopback 127.0.0.1:3000 only; 64KiB directional buffers,
  10-second connect/EOF drain, 960-second lifetime. Exit codes documented in design.
- 19 synthetic helper tests pass without sockets, listener or Docker execution.
- Exact rebuilt image scanned: no finding delta from prior narrowly accepted
  Selkies image. Remaining CVEs are not waived for real-data operation.

## Next action owner

Infrastructure completes and reviews its host relay synthetic tests, network-none
Compose, identity reconciliation and runbook. Application supplies helper/image
review above and answers integration questions. Once both implementations are
concrete and verified, ask user for one changed-scope execution approval covering
network-none candidate plus temporary host loopback relay. The relay is a new host
process outside the original bridge-network plan; execution is not yet authorized.

After approval, Infrastructure owns the bounded empty-data diagnostic and cleanup.
No real card data, Wi-Fi, global networking, existing-service changes, production,
downloader, persistent host agent or scheduled execution. Stop on exposure.

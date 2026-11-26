# Historical infrastructure handoff — superseded

This file records the retired network-none/relay evaluation. Its approval requests,
next actions and pre-import claims are historical and must not be executed as current
instructions. Start with [current real-data status](standard-runtime.md) and the
infrastructure repository's current CPAP runtime runbook. Standard config/card storage
contains real health data and is not disposable. Earlier authorization applies only
to the historical experiment it names.

---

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

## Host implementation review completed

Infrastructure commit `8de966334be21fb955792baf1ec512d1155b7b7c` reviewed
2026-09-19 UTC, including relay, manual entry point, Compose and runbook.
Independent rerun: 29 synthetic relay tests pass under installed Node24.18.0.
Review found an escalation/CLI-close ambiguity: fixed to accept remote completion
only on un-escalated zero exit without a signal. Regression verifies SIGTERM-close
before second timer stops the session/candidate instead of freeing a reusable slot.
No remaining source-review blocker was identified for the bounded diagnostic.

Both implementations and synthetic evidence are ready. **User has the next action:**
approve one revised network-none/temporary host-relay empty-data diagnostic.
Infrastructure executes only after that approval and preserves all exclusions above.
Live behavior, containment, Compose CLI validation and runtime identity remain
unverified until the authorized preflight/diagnostic; no service has been started.

## Revised execution authorized

The user explicitly approved the reviewed 15-minute network-none/temporary
127.0.0.1:8089 relay empty-data diagnostic. Approval was relayed directly to
Infrastructure task `01a0b811-eb59-7053-bf90-6f0a4a24fdc6`. This supersedes the
pending approval status above. Infrastructure owns execution and complete cleanup;
application task coordinates and reviews evidence. All exclusions persist.
Execution results are pending; authorization is not a claim of successful isolation.

## Current handoff: standard container working

User superseded the strict network-none design with ordinary private-host operation.
Working image, browser/profile evidence, known limitations and test-data cleanup:
[standard-runtime.md](standard-runtime.md). Candidate remains running; custom relay
retired. Infrastructure owns normal operations. Next functional stage is card import
and ez Share collection; no real card data or Wi-Fi change performed yet.

# Helper-bearing image review: runtime acceptance withdrawn

**Runtime preflight failed on 2026-09-19. Do not restart this image.**
The diagnostic stopped before relay/browser access. See
[diagnostic findings](diagnostic-20260919.md). The earlier narrow source/scan
acceptance below is historical and is superseded by the observed runtime mismatch.

Reviewed 2026-09-19 UTC. Implementation `27c2d794a42faeaa9e83033c3a06759e4a3c0afd`.
Docker image inspect identity:
`sha256:b52d47004e4a15029d3ff2080112471cc6cabf24b01e695e30d127537064deab`.
Tag `cpap-monitor/oscar:2.0.1-networkless-review`.

The newly exported image was scanned with pinned Trivy 0.74.0 and the same current
2026-09-19 vulnerability database. Findings are identical to the prior Selkies
image: 7 critical and 295 high occurrences; zero added or removed finding tuples
(target, advisory, package, installed/fixed version, severity). This is not a clean
scan. The [existing narrow applicability analysis](selkies-security-review.md)
continues to apply only to the empty-data diagnostic, now requiring network none
instead of the superseded internal bridge. It does not accept real data or routine use.

The only new executable is the fixed Python stream helper. Source review and 19
pure in-memory tests cover fixed numeric loopback destination, no command/target
arguments, isolated imports, binary transfer, bounded buffers, partial writes,
EOF/half-close, failure cleanup, and hard deadlines. It adds no third-party Python
packages. The Dockerfile copies it root-owned mode 0555 outside mutable /config.
Live identity, permissions and behavior remain execution checks, not test claims.

Gate 1 permits this exact image for a bounded empty-data diagnostic subject to
Infrastructure's reviewed relay, preflight and changed-scope execution approval.
No GUI candidate or host relay was launched. Stop on unexpected processes,
interfaces, ingress, external-input requirements or effects on existing services.

Machine summary: [networkless-security-summary.json](networkless-security-summary.json).
Raw report, image inspect, scanner version and DB metadata retained in ignored
`security-artifacts/20260919-networkless/`. Report SHA256:
`4e9cc8763ac65a9e3291b6ee1a48a164fc38b97a9973b16942f429f0bce6e663`.
Build log `/private/tmp/cpap-networkless-build.log`; scan log
`/private/tmp/cpap-security-networkless-20260919/scan.log`.

Docker's containerd image store reports an image-index digest above. Exported
platform manifest is `sha256:c7642632b0a7d6a3f8a01d12fb08547021535e75a5b75ed4ec9b2b3a9d0adb0e`;
config digest is `sha256:3f432e574e838c11b19ffe8d978c921ecc28fc6407c7e20212590d4f2d314ff1`.
Infrastructure must reconcile actual container.Image with the inspected immutable
image/platform/config relationship; do not weaken identity checks to a mutable tag.

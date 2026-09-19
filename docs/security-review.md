# Gate 1 security review — failed

Reviewed 2026-09-19 UTC under the user's authorization for image review and,
only on success, the empty-data diagnostic candidate. Gate 2 was not entered.

## Identity and method

- Implementation: `8d9dfb7eddfcede2091eb76fbf5d72f469de32c7`.
- Image: `sha256:80e2d51f0bf0e6cd9fc6e490d186249ccd67eedcf355b4e542d663e818bd9b77`.
- Confirmed `linux/arm64`, matching revision label, image configuration/history.
- Exported image without starting it. Read package inventory statically from its
  layers: 656 installed Debian packages, including oscar20 2.0.1-Debian12.
- Trivy 0.74.0, ARM64 scanner digest
  `sha256:55ad20f8a239a3e95427e60b8aaea38788550c18a3f1772976bebf732e6ae166`.
- Fresh DB v2 updated `2026-09-19T01:16:14.465196782Z`, downloaded
  `2026-09-19T05:37:50.805194958Z`. Report created 05:38 UTC.
- Scan: `trivy image --input /scan/image.tar --scanners vuln --list-all-pkgs
  --format json --output /results/trivy.json --timeout 10m`.
- Disposable scanner: 2 CPUs/2 GiB, dropped capabilities, no-new-privileges,
  read-only input archive, no Docker socket, no published ports. Scanner exited
  and was removed automatically. Scanner needed ordinary outbound DB access;
  no host network configuration or existing application container was changed.

## Decision

The July 2025 KasmVNC base does not satisfy the maintained-base requirement.
LinuxServer's [transition announcement](https://www.linuxserver.io/blog/spring-cleaning-new-images-and-rebasing)
says it will no longer offer new builds based on the legacy stack, and describes
the move to Selkies. This is independently sufficient to reject Gate 1.

The scan returned 84 critical and 869 high package/advisory occurrences,
representing 32 distinct critical IDs and 306 distinct high IDs. Counts include
repeated advisories across packages/binaries and are not exploit counts. No claim
is made that all findings are reachable or applicable to this configuration.
The scan covered Debian packages, Node dependencies, and Go binaries rather than
OS packages alone. See [machine-readable summary](security-review-summary.json).

## Applicability review and limits

- Browser transport: Nginx 1.22.1-9+deb12u2 has multiple high findings with fixed
  Debian package versions reported. Nginx is an intended runtime entry point;
  dismissing all findings as unused dependencies would be unjustified. Individual
  module/configuration exploitability has not been exhaustively established.
- Desktop helper: `kclient/node_modules/ws/package.json` identifies ws 8.17.1.
  Trivy reports CVE-2026-48779 (WebSocket memory-exhaustion DoS), fixed in 8.21.0
  for that release line. This is in the browser desktop helper dependency tree,
  not solely a dormant build tool. No exploit was attempted.
- Root/privilege boundary: inherited init runs as root and the base advertises
  passwordless sudo. Installed sudo 1.9.13p3-1+deb12u2 also has a high finding
  (CVE-2026-35535). Running GUI as abc alone is not a complete privilege boundary.
- GUI/media libraries have reported critical findings; some require particular
  formats/features or architectures. For example, a scanner-reported 32-bit Perl
  issue is not evidence of an ARM64 exploit. This review rejects the maintained
  image as a whole rather than asserting every library finding is exploitable.
- Nested Docker is disabled and no socket/privilege is granted in the plan.
  Findings in bundled Docker/Go tooling are therefore lower direct applicability
  than transport findings, but unnecessary vulnerable components remain present.
- Custom Kasm binaries and all native dependencies are not proven comprehensively
  covered by scanner package detection. Scanner success does not prove security.

## Evidence and outcome

Full report, DB metadata, version, package inventory, image metadata and history
are retained locally under `security-artifacts/20260919/` (ignored by Git). The
summary records the full report SHA256. Temporary exported image and scan cache
remain under `/private/tmp/cpap-security-20260919/`; no cleanup was authorized.

No OSCAR candidate was created or started. No candidate storage, network,
published port, Wi-Fi change, exposure probe or real card access occurred.
Final container listing showed only the four existing services: GTD Mind,
cloudflared, Home Assistant and Infrastructure guide. GTD Mind and the guide
reported healthy; no new end-to-end tests of those applications were performed.

## Next action and authorization

The application task owns replacement of the GUI base and renewed image review.
Infrastructure has no candidate to run until that passes. The reviewed
[Infrastructure plan](/Users/titocr/code/infrastructure/docs/projects/cpap-monitor-candidate-plan.md)
explicitly says to stop before changing application code. Therefore this review
does not replace the base under the current authorization.

Required next authorization: replace the GUI base with a maintained compatible
implementation, rebuild and repeat Gate 1. Do not waive exposure requirements;
review the new implementation commit with Infrastructure before Gate 2. Wi-Fi,
real data and production remain separate later stages.

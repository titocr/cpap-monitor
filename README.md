# CPAP monitor

Application-side evaluation of OSCAR and ez Share for a ResMed AirSense 11,
running locally on an Apple Silicon Mac Studio with OrbStack.

- [Image and downloader audit](docs/image-audit.md)
- [Draft runtime contract](docs/container-runtime-contract.md)

Status: candidate rejected at Gate 1 security review; do not run. See
[security review](docs/security-review.md). OSCAR 2.0.1 ARM64 build is retained for evidence. Application execution, real
card import, and networking tests belong to the authorized Infrastructure candidate
stage. No card data has been downloaded and no host networking has been changed. Infrastructure
owns Compose deployment, host storage, ports, backups, and operating procedures.

The candidate uses an official checksum-verified OSCAR package and a digest-pinned
GUI base. It contains no ez Share downloader. A first import uses a manually
supplied card copy; wireless downloading is a separate application work item.

Build (does not launch the application):

```sh
docker build --platform linux/arm64 --build-arg APP_REVISION="$(git rev-parse HEAD)" --tag cpap-monitor/oscar:2.0.1-candidate .
```

Only `container/` and the Dockerfile enter the build context. Infrastructure owns
all Compose files and host mappings. See [handoff](docs/infrastructure-handoff.md)
for the next action and candidate authorization boundary.

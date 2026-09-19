# CPAP monitor

Application-side evaluation of OSCAR and ez Share for a ResMed AirSense 11,
running locally on an Apple Silicon Mac Studio with OrbStack.

- [Image and downloader audit](docs/image-audit.md)
- [Draft runtime contract](docs/container-runtime-contract.md)

Status: empty-data diagnostic stopped at runtime preflight. Current image
acceptance is withdrawn; do not restart. See [findings](docs/diagnostic-20260919.md).
Maintained Selkies/Debian 13 replacement was built and reviewed for the
bounded empty-data diagnostic only. See [current security review](docs/networkless-security-review.md).
Infrastructure owns containment preflight and candidate execution. The
[previous Kasm image failed review](docs/security-review.md) and must not run.
The replacement retains OSCAR 2.0.1, uses its official checksum-verified ARM64
package, and disables unused desktop privileges/features. No downloader is
included. No real card data or Wi-Fi changes are authorized.

Infrastructure owns Compose deployment, host storage, ports and backup procedures.

Build (does not launch the application):

```sh
docker build --platform linux/arm64 --build-arg APP_REVISION="$(git rev-parse HEAD)" --tag cpap-monitor/oscar:2.0.1-networkless-review .
```

Only `container/` and the Dockerfile enter the build context. Infrastructure owns
all Compose files and host mappings. See [handoff](docs/infrastructure-handoff.md)
for the next action and candidate authorization boundary.

The bridge-network diagnostic is blocked by unverified OrbStack proxy isolation.
The [reviewed replacement design](docs/networkless-candidate-design.md) uses a
network-none container and a temporary host loopback relay. Application helper
is implemented; Infrastructure implements the relay. No revised execution yet.

Synthetic helper tests (no network or Docker access):

```sh
python3 -m unittest discover -s tests -v
```

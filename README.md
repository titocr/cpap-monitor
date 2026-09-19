# OSCAR on the Mac Studio

OSCAR 2.0.1 runs in a standard ARM64 Linux desktop container under OrbStack.
Open **http://127.0.0.1:8089/** in Chrome. Infrastructure manages the Compose
service, private storage and browser password. No custom relay is used.

Current setup and operating commands:
`/Users/titocr/code/infrastructure/docs/projects/cpap-monitor-runtime.md`.
Browser username is `oscar`; the generated password is in the private file
`/Users/titocr/container-data/cpap-monitor-candidate/standard-20260919/browser.env`.
Do not commit or share that file.

The app image uses a pinned LinuxServer Selkies/Debian13 base and the official
checksum-verified OSCAR ARM64 package. We explicitly install its missing Qt
network runtime and check linked libraries during build. Application startup
output is retained under `/config/oscar-startup.log`.

```sh
docker build --platform linux/arm64 --build-arg APP_REVISION="$(git rev-parse HEAD)" --tag cpap-monitor/oscar:2.0.1-standard .
```

## Scope and follow-up

This is a private-host evaluation. Disposable test profiles are permitted and live
in the isolated candidate config directory. Real card import is working in the AirSense11 profile; the config and card folders
now contain real health data. See [storage/import record](docs/standard-runtime.md).
ez Share Wi-Fi collection is not set up yet. No host Wi-Fi or global network changes were made.

Known desktop-base findings are recorded in [diagnostic findings](docs/diagnostic-20260919.md).
File-transfer and optional desktop-feature flags do not reliably enforce the
previous strict restrictions. Use the authenticated desktop as a trusted local
application; these are follow-up items, not a reason to maintain a custom relay.
The package scan has unresolved findings; this is not a claim of a vulnerability-free
image or public-service suitability.

The old network-none relay design and its implementation/tests are retained as
historical evaluation artifacts. They are not used or copied into the standard image.

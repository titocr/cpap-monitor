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
See [device collection](docs/device-collection.md) for the incremental ez Share and O2Ring tools.
For card setup and password troubleshooting, see [ez Share configuration](docs/ezshare-configuration.md).

Known desktop-base findings are recorded in [diagnostic findings](docs/diagnostic-20260919.md).
File-transfer and optional desktop-feature flags do not reliably enforce the
previous strict restrictions. Use the authenticated desktop as a trusted local
application; these are follow-up items, not a reason to maintain a custom relay.
The package scan has unresolved findings; this is not a claim of a vulnerability-free
image or public-service suitability.

The old network-none relay design and its implementation/tests are retained as
historical evaluation artifacts. They are not used or copied into the standard image.

The proposed first product layer beyond OSCAR is a deliberately narrow,
read-only [synchronized PAP and oximetry viewer](docs/synchronized-viewer-spec.md).

## O2Ring discovery

The macOS Bluetooth menu does not normally list a classic Wellue O2Ring. The ring
is discovered directly through Bluetooth Low Energy and should not be paired in
System Settings. A read-only scanner is included for this first connectivity check:

```sh
swift tools/o2ring-scan.swift 15
```

Before scanning, put the ring on a finger so its display is awake, keep it near
the Mac, and disconnect ViHealth or O2 Insight Pro on other devices. On first
use, macOS may request Bluetooth access for Terminal or the invoking agent host app. The scanner only
reads advertisements; it does not connect, pair, download data, or change the
ring. Use the advertised name shown by the scanner as `DEVICE_NAME` below.

After discovery succeeds, query the ring's device information and stored-file
list without downloading or changing anything. This also compares the ring's
`CurTIME` with the Mac's local clock and reports the offset:

```sh
swift tools/o2ring-info.swift "$DEVICE_NAME"
```

The ring may require standby mode for this request: remove it from your finger,
wait for the recording countdown to finish, and run the command before the ring
powers off. If the Mac's date, time, and time zone are correct, synchronize the
ring before the next recording with an explicit serial-number check. Set
`EXPECTED_SERIAL` to the serial of your own device:

```sh
swift tools/o2ring-info.swift "$DEVICE_NAME" --sync-time "$EXPECTED_SERIAL"
```

The command only writes `SetTIME` when the measured offset exceeds three
seconds and the ring reports standby mode. It then reads `CurTIME` again and
fails if the result is still outside that tolerance. It never rewrites stored
recordings or OSCAR data, so correcting the clock does not retroactively fix
old session timestamps. The time-setting packet follows the
[o2r protocol implementation](https://github.com/MackeyStingray/o2r/blob/master/o2r/o2cmd.py);
[Wellue also documents clock synchronization](https://getwellue.com/pages/faqs-o2ring).

Download one named session without deleting or modifying the ring's copy:

```sh
swift tools/o2ring-download.swift "$DEVICE_NAME" SESSION OUTPUT.vld
```

Use a session name returned by `o2ring-info.swift`. Existing output files are
never overwritten, and a completed download must pass its packet checks and
contain a VLD version 3 header before it is saved.

# Incremental device collection

Run on the Mac Studio. With no options, the collector reads the last 14 days of
ez Share DATALOG folders plus summary, identification, and settings files from
`http://192.168.4.1` into the private OSCAR card mirror. Import `/sdcard` in
OSCAR to update the profile.

Private storage defaults to
`~/container-data/cpap-monitor-candidate/standard-20260919`. Pass both
`--card-dir` and `--state-dir` to use separate staging storage. Use `--days N`
to recover a longer gap. The collector checks EDF record lengths and JSON
syntax, replaces files atomically, and archives changed versions. A process
lock protects a shared state directory from concurrent collectors.

## O2Ring setup

From the checkout, compile the tools into the selected private state directory:

```sh
state_dir="$HOME/container-data/cpap-monitor-candidate/standard-20260919/collection"
(umask 077; mkdir -p "$state_dir/bin")
swiftc tools/o2ring-info.swift -o "$state_dir/bin/o2ring-info"
swiftc tools/o2ring-download.swift -o "$state_dir/bin/o2ring-download"
```

Recompile after changing either tool. Set `DEVICE_NAME` in the invoking shell
to the name shown by the [BLE scanner](../README.md#o2ring-discovery).

```sh
python3 scripts/collect_devices.py --ring "$DEVICE_NAME"
```

The probe measures the ring clock and reads its file list. Wake the ring and
leave it in standby near the Studio with other Bluetooth clients disconnected.
The invoking process may need macOS Bluetooth permission. A discovery timeout
is expected for a sleeping ring. A timeout after discovery counts as a failure.
A VLD download is staged privately. After a successful transfer and header
check, the collector publishes it atomically and records its SHA-256. Existing
files without a matching hash are downloaded again when the ring lists them.
The collector archives the prior copy when the replacement has different bytes.

## Optional host and device changes

- `--reconnect-card-wifi "$SAVED_CARD_SSID"` allows reconnection to a saved
  macOS network if the card is unreachable and the expected default interface
  is active. The Wi-Fi and default-route interfaces default to `en1` and `en0`.
  Override them with `--wifi-interface` and `--default-route-interface`.
- `--sync-ring-clock --ring-serial "$EXPECTED_SERIAL"` with `--ring` allows the
  probe to set the clock if the offset exceeds three seconds and the ring
  reports standby. The probe verifies the serial before writing and reads
  back the time afterward. Stored recordings retain their timestamps.

Keep the device name, serial, and saved network name in private host
configuration. Any existing hourly invocation must pass `--ring` to collect
oximetry and opt in separately to authorized Wi-Fi reconnection or clock sync.

## Notifications

Pass `--notify` to send a generic Discord alert after three consecutive runs
with the same failing device set. Delivery uses the Infrastructure-owned Studio
sender with the existing SSH sender as a fallback. Failed notification delivery
is retried on the next run. An ambiguous timeout can lead to a duplicate.
Alert messages contain operational status and device types only. Recording data
and the probe log stay in private storage.

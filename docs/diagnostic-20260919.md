# Empty-data diagnostic: stopped at runtime preflight

Infrastructure reports candidate ran 06:18:10–06:18:49 UTC on 2026-09-19,
then exited 0, PID 0, OOMKilled false. Independent supervisor also exited 0.
No relay/helper/browser session occurred. Existing four container identities and
service HTTP responses were unchanged; default-route and DNS outputs matched
exactly. Port 8089 was closed and the card directory remained empty.

Infrastructure evidence and full cleanup report:
`/Users/titocr/code/infrastructure/docs/projects/cpap-monitor-diagnostic-20260919.md`,
commit `7b40a83`. Private run evidence:
`/Users/titocr/container-data/cpap-monitor-candidate/20260919T061700Z`.
Only loopback addresses and no routes/published ports were observed. No external
exposure was demonstrated; broader ingress/egress probes were not reached.

## Application source investigation

Source copied read-only from stopped container
`66add58d8829198bb8f25bf618a8dbc9bf67d07465cf2febaf80b56ad975a428`
into `/private/tmp/cpap-runtime-audit/selkies`. No process was started for extraction.

- WebSocket server `selkies.py:2705` hardcodes `0.0.0.0` rather than using the
  launcher --addr=localhost argument. This matches observed 8082 wildcard bind.
- `settings.py` list parser replaces any override with no recognized items with
  its defaults. Both empty and `none` therefore become upload/download, contrary
  to help text. An environment-only substitution is insufficient.
- `input_handler.py` unconditionally initializes four persistent gamepad instances.
  Their sockets alone do not prove gamepad input is enabled; enforcement needs review.
- Boolean `false` produces `(False, False)`: disabled but not locked. Parser supports
  `false|locked`; assess each actual input path, not merely sidebar visibility.
- Clipboard and sharing remained enabled by default. They need explicit effective
  restrictions before a further diagnostic.
- OSCAR20 was absent from the initial process snapshot. Openbox had started;
  its launcher suppresses output. Application startup has not been validated.

## Decision and next action

Withdraw the current image's runtime acceptance. Preserve stopped evidence.
Do not retry using only a different file-transfer environment value. A corrected
upstream version or narrowly reviewed source patches, effective-feature tests,
a new immutable build/scan and Infrastructure review are prerequisites to any
new candidate run. The original image review did not catch these upstream behavior
mismatches; live preflight correctly prevented browser use.

The authorized diagnostic is complete with a failed preflight, not a successful
GUI/container evaluation. Real data, Wi-Fi changes and production remain excluded.

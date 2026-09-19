# Proposed networkless empty-data diagnostic

Status: Infrastructure reviewed the design for implementation and synthetic tests.
Application helper is implemented; host relay is Infrastructure-owned. Neither
relay nor candidate is authorized for execution under the old bridge-network plan.
No candidate has run. Obtain changed-scope approval only after both implementations
and their tests are concrete and reviewed.

## Problem and proposed path

The reviewed Selkies image has internal-loopback desktop backends, but its Nginx
listeners still have potential direct OrbStack IP/domain ingress. A verified
per-container automatic-proxy disable control has not been established. The
original bridge diagnostic is therefore blocked at its mandatory preflight.

Proposed path:

`browser -> macOS 127.0.0.1:8089 relay -> Docker exec stdin/stdout -> container 127.0.0.1:3000`

- Run the GUI with `network_mode: none`, no `ports`, no `networks`, no sidecar.
  Docker documents that [none supplies only loopback](https://docs.docker.com/engine/network/drivers/none/).
  The candidate cannot obtain a routable container address under that contract;
  confirm actual OrbStack behavior before using the UI.
- Keep the exact newly scanned helper-bearing OSCAR image and fresh private `/config`/empty read-only
  `/sdcard` mappings, no-new-privileges, 2 CPUs/2 GiB/256 MiB shm, bounded logs,
  manual startup, and no host socket/device mounts.
- Infrastructure owns a small manually started macOS HTTP/WebSocket relay, bound
  exclusively to IPv4 `127.0.0.1:8089`. It is a new host process, not a published
  container port or global networking change. No login daemon or schedule.
- Each HTTP request (or upgraded WebSocket) uses a fixed `docker exec -i --user abc CONTAINER_ID`
  command to run a small fixed full-duplex bridge to container loopback port 3000.
  No TTY, shell expansion, caller-selected command/target/port, or host Docker
  socket passed into the container. [Docker exec](https://docs.docker.com/reference/cli/docker/container/exec/)
  provides stdin/stdout access independently of the container's network driver.
- Do not assume a Unix-domain socket created inside the Linux VM can be used by
  a macOS process just because its pathname is bind-mounted. That compatibility
  is unproven here; the exec stream avoids dependence on cross-kernel AF_UNIX.

This is a proposed transport, not demonstrated functionality or containment.
Docker/OrbStack control-plane access is required by the trusted host relay. Local
users/processes remain trusted to the same extent as the earlier loopback UI;
the design does not sandbox a hostile Docker administrator.

## Relay requirements before it is run

Use a maintained HTTP implementation (for example Node's built-in HTTP server),
not a hand-written permissive HTTP parser. Application owns the fixed container
byte-stream helper; Infrastructure owns host relay/lifecycle and Compose.

1. Resolve and verify the full candidate container ID, implementation revision,
   image ID, `NetworkMode=none`, no routable network endpoints (a named `none` entry is allowed) and exact mounts before
   binding the host port. Refuse mutable name retargeting; capture StartedAt/restart count and monitor lifecycle events. Stop on restart,
   recreation, identity drift or monitor failure. Revalidate before each exec.
2. Fixed absolute Docker executable and existing runtime executable, minimal
   environment, no shell invocation. Browser bytes cannot affect exec arguments.
3. Validate Host on every HTTP request and WebSocket upgrade: only
   `127.0.0.1:8089` and `localhost:8089`. Reject other hostnames, absolute-form
   requests, CONNECT, and proxy/tunnel destinations.
4. Require allowed same-origin Origin for WebSocket upgrades; reject cross-site
   origins and cross-site Fetch Metadata on HTTP. Handle direct browser navigation
   with no Origin without permitting DNS rebinding. No permissive CORS headers.
5. Parse and reconstruct every HTTP request and response using maintained server
   and client parsers; never tunnel unchecked keep-alive requests. Strip forwarded
   and hop-by-hop headers, reject ambiguous framing, disable pooling. Upgrade only
   after valid upstream 101; forward upgrade head bytes exactly once.
   Relay HTTP and upgraded WebSocket bytes with backpressure and correct close/
   half-close behavior. Do not merge helper stderr into response bytes. Pass the
   fixed trusted origin/host correctly to Nginx without accepting forwarding
   headers from the browser as authentication.
6. Bound requests/headers, active exec subprocesses and memory. Proposed diagnostic
   limit: 16 active backend connections, 16 KiB headers, 10-second startup/connect
   timeout; idle policy must preserve desktop WebSocket while bounding abandoned
   processes. Reject excess connections rather than spawning without limit.
7. SIGTERM/Ctrl-C closes listener and terminates/reaps all child processes. Killing
   Docker CLI alone does not prove the in-container helper exited: close stdin,
   bound drain/escalation, verify helper exit, and stop the dedicated candidate if
   cleanup cannot be established. Detect
   candidate exit/restart and stop the relay. No respawn loop, system installation,
   shared credentials, request-body or medical-data logging.

## Revised diagnostic sequence

1. Review and test relay/helper using synthetic bytes: malformed/oversized headers,
   disallowed Host/Origin, arbitrary-target attempts, HTTP and WebSocket upgrades,
   bidirectional streaming, backpressure, abrupt disconnect, subprocess failure,
   limits and cleanup. No real card data is needed.
2. Capture existing service/network/DNS/listener baseline read-only. Verify 8089
   free; no global OrbStack setting changes.
3. Start only the GUI with no network and fresh private empty storage. Inspect
   network namespaces/interfaces/listeners/process identities/hardening first.
   Stop if a routable address, external listener path or unexpected service appears.
4. Start the host relay only after identity/isolation checks. Verify intended
   loopback HTTP/WebSocket access and GUI rendering; do not create a real profile,
   import files, print, enable transfers, or open external links.
5. Probe candidate OrbStack domains/direct paths, Studio LAN addresses including
   IPv6, and a disposable unrelated container. Off-host LAN checks need an
   independently authorized available client. Never infer an unperformed check.
6. Verify candidate has no outbound network; stop relay then candidate. Check
   subprocess cleanup, port closure and original services. Retain config/evidence.
7. Stop immediately on unintended exposure or existing-service impact. No fallback
   to bridge/host networking, public proxy, global firewall change or authentication
   exception. Any changed containment design requires review again.

## Ownership and requested scope

- Application (this task): fixed helper and focused synthetic tests after design
  review; update contract/build/scan if helper changes image bytes.
- Infrastructure: host relay, Compose/runbook, lifecycle/security review, test
  evidence and host-side execution. Review this proposal before approval request.
- User: authorize the revised networkless container plus temporary macOS relay
  execution after the implementation/design is concrete and reviewable.
- Existing exclusions persist: no real card data, Wi-Fi, global network changes,
  existing-service modification or production. Downloader is still separate.

Tradeoff: adds a small host process and exec transport overhead. It avoids
depending on undocumented proxy-disable settings and avoids a networked sidecar
that would itself have a direct OrbStack ingress address. If this is unacceptable,
return the concern rather than silently weakening isolation.

## Implemented application helper

Invocation: `/usr/bin/python3 -I /usr/local/bin/cpap-stream-bridge`, no arguments,
no shell/TTY, as verified `abc` UID/GID, cwd `/`. Root-owned image file mode 0555,
outside `/config`. Only destination is numeric IPv4 `127.0.0.1:3000`. No environment
or stdin bytes select a command, path or destination. Python isolated mode avoids
user-site/PYTHONPATH imports. stdin/stdout carry binary bytes; stderr only fixed
short diagnostics. Two buffers are each bounded to 64 KiB.

Connect timeout 10 seconds; lifetime 960 seconds including connect. stdin EOF
starts a 10-second drain deadline: send queued bytes, SHUT_WR, flush response.
Backend EOF flushes queued response then exits; unsent queued input is failure.
Exit codes: 0 complete, 2 invalid arguments, 3 connection failure, 4 deadline,
5 transport failure, 6 incomplete transfer. No daemonization or subprocesses.

`python3 -m unittest discover -s tests -v`: 19 pure in-memory tests pass, including
binary/partial writes, buffer bounds, half-close, errors, cleanup, fixed address,
and deadlines. No live socket, listener or Docker exec is used by these tests.

Host limits agreed with Infrastructure: 32 front sockets, 16 backend execs,
16 KiB headers, 1 MiB HTTP body, 10-second header/connect, 30-second HTTP request,
15-minute relay lifetime, 5-second child shutdown drain. Execution still requires
the Infrastructure relay tests and a fresh scan of the exact helper-bearing image.

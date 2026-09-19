# Proposed networkless empty-data diagnostic

Status: design only; not implemented or authorized for execution under the old
bridge-network plan. No candidate has run. Infrastructure must review this design
and the user must approve the changed execution scope before launch.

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
- Keep the exact reviewed OSCAR image and fresh private `/config`/empty read-only
  `/sdcard` mappings, no-new-privileges, 2 CPUs/2 GiB/256 MiB shm, bounded logs,
  manual startup, and no host socket/device mounts.
- Infrastructure owns a small manually started macOS HTTP/WebSocket relay, bound
  exclusively to IPv4 `127.0.0.1:8089`. It is a new host process, not a published
  container port or global networking change. No login daemon or schedule.
- Each proxied connection uses a fixed `docker exec -i --user abc CONTAINER_ID`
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
   image ID, `NetworkMode=none`, empty network endpoints and exact mounts before
   binding the host port. Refuse mutable name retargeting; never follow a new
   container automatically after restart/recreation.
2. Fixed absolute Docker executable and existing runtime executable, minimal
   environment, no shell invocation. Browser bytes cannot affect exec arguments.
3. Validate Host on every HTTP request and WebSocket upgrade: only
   `127.0.0.1:8089` and `localhost:8089`. Reject other hostnames, absolute-form
   requests, CONNECT, and proxy/tunnel destinations.
4. Require allowed same-origin Origin for WebSocket upgrades; reject cross-site
   origins and cross-site Fetch Metadata on HTTP. Handle direct browser navigation
   with no Origin without permitting DNS rebinding. No permissive CORS headers.
5. Relay HTTP and upgraded WebSocket bytes with backpressure and correct close/
   half-close behavior. Do not merge helper stderr into response bytes. Pass the
   fixed trusted origin/host correctly to Nginx without accepting forwarding
   headers from the browser as authentication.
6. Bound requests/headers, active exec subprocesses and memory. Proposed diagnostic
   limit: 16 active backend connections, 16 KiB headers, 10-second startup/connect
   timeout; idle policy must preserve desktop WebSocket while bounding abandoned
   processes. Reject excess connections rather than spawning without limit.
7. SIGTERM/Ctrl-C closes listener and terminates/reaps all child processes. Detect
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

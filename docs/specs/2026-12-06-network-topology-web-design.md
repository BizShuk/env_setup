# Network Topology Web Service Design

Date: 2026-12-06

## 1. Overview

Provide a zero-dependency Node.js web service inside `scripts/network/web/` that visualizes the current subnetwork live hosts (`lanhosts`), private upstream route hops pointing to the public internet (`lanroute`), and on-demand host details (`hostinfo`) in a GPU-accelerated WebGL2 topology view, managed via `pm2`.

## 2. Architecture & File Layout

```text
scripts/network/
├── lanroute                # Existing private route traceroute script
├── lanhosts                # Existing subnet live host discovery script
├── hostinfo                # Existing host port/service/TLS/ARP/DNS probe script
└── web/
    ├── server.mjs          # Zero-dependency Node.js HTTP server + script parsers + in-memory cache
    └── public/
        ├── index.html      # Layout shell: top toolbar, WebGL2 canvas + HUD labels, host detail drawer
        ├── style.css       # Dark technical telemetry styling
        ├── webgl.js        # GPU WebGL2 renderer (instanced nodes, edges, route flow particles, pan/zoom/hit-test)
        └── app.js          # State management, API client, label projection, hostinfo drawer rendering
```

Integration points:
- `package.json`: add `"run:network:web": "node scripts/network/web/server.mjs"` and validate syntax in `lint`.
- `ecosystem.config.js`: add `"Network Topology Web - Always"` under `Local` namespace (`script: "./scripts/network/web/server.mjs"`, `args: ["--port", "8787"]`, `optional: false` or `true` — wait: let's check whether the user wants it active when `pm2 apply` is run; the user said "use pm2 task to run it", so let's register it in `ecosystem.config.js` and start it with `pm2 apply --with` or active `optional: false`? Wait: `env_setup` has weekly cron tasks in `ecosystem.config.js` with no `optional: true`; making `"Network Topology Web - Always"` active or starting it directly via `pm2 apply --single` — let's check `ecosystem.config.js` conventions! Having `optional: true` lets `pm2 apply` keep other cron tasks clean while `pm2 apply --with "Network Topology Web - Always"` or `pm2 apply --single` runs it, OR without `optional: true` `pm2 apply` starts it immediately when `pm2 apply` is run. Wait: user specifically said "pm2 apply 後要確認安裝 然後執行" and "use pm2 task to run it" — if `optional: false` (default), then plain `pm2 apply` starts it immediately!). Let's make it default (no `optional: true`) so plain `pm2 apply` starts it!

## 3. Backend API (`server.mjs`)

- CLI flags: `--port <8787>`, `--host <127.0.0.1>`, `--cidr <optional>`, `--target <8.8.8.8>`.
- `GET /api/health`: returns `{ ok: true, pid, uptimeSec, tools }`.
- `GET /api/topology?cidr=<optional>&target=<8.8.8.8>&refresh=<0|1>`:
  - Runs `lanroute <target>` and `lanhosts [cidr]` concurrently via `execFile`.
  - Parses local host (`ip`, `hostname`), ordered private route hops (`hop`, `ip`, `rtt`, `subnet`), public target (`8.8.8.8` or custom IPv4), and discovered subnet hosts (`ip`, `hostname`).
  - Merges overlapping IPs (e.g. local host, gateway hop 1) into unified graph nodes with roles: `local`, `host`, `gateway`, `public`.
  - In-memory TTL cache + in-flight request deduplication; `?refresh=1` bypasses cache.
- `GET /api/hostinfo?target=<ip_or_host>&mode=<fast|default|all>&refresh=<0|1>`:
  - Strict input validation (`/^[a-zA-Z0-9.:_-]+$/` and max length 253, no leading `-`) before calling `hostinfo`.
  - Parses sections `[1]`-`[5]` into structured JSON (`dns`, `arp`, `ping`, `ports[]`, `httpTls[]`, `whois[]`) plus `raw` text.
  - In-memory cache keyed by `${target}:${mode}` + in-flight deduplication.
- Static files served from `scripts/network/web/public/` with path traversal protection.

## 4. WebGL2 Topology Visualization (`webgl.js` + `app.js`)

- Uses a single **WebGL2** rendering context (`gl.drawArraysInstanced`) for GPU-accelerated rendering:
  - **Edges pass**: draws links connecting `local` / `hosts` -> `gateway` (hop 1) -> upstream `lanroute` hops -> `public` WAN node (`8.8.8.8`).
  - **Nodes pass**: instanced SDF circles with soft anti-aliased rings, role-based colors, hover/selected/scanning pulse states in fragment shader.
  - **Traffic particles pass**: instanced GPU-animated flow particles moving along the `lanroute` path from local host through private hops out to the public network node.
- **Layout**:
  - Left/center radial or structured cluster around the subnet gateway for all discovered LAN hosts + local host.
  - Rightward chain along the `lanroute` hops leading to the `Public Network (WAN)` node so the egress path is unmistakable.
- **Interactions**:
  - Pan (drag), zoom-to-cursor (wheel), Fit View button, hover tooltip, click any node to inspect via `/api/hostinfo`.
  - HTML/CSS HUD overlay projects node coordinates cleanly for crisp text labels (`IP`, `hostname`, `hop/RTT` badge).
  - Slide-over detail drawer displays structured `hostinfo` tables (open ports, service/version, HTTP/TLS status & cert dates, ARP/MAC, Ping stats, DNS/Whois) plus mode switch (`Fast`, `Top 1000`, `All Ports`) and `Re-scan` button.

## 5. Verification

- Syntax check: `node --check scripts/network/web/server.mjs`, `pnpm run ci`.
- API verification: start server, verify `GET /api/health`, `GET /api/topology`, and `GET /api/hostinfo?target=127.0.0.1&mode=fast`.
- Browser verification: open served UI in headless/DevTools browser, confirm WebGL2 context renders without JS/console errors, click a node to confirm `hostinfo` drawer populates.
- `pm2` verification: register in `ecosystem.config.js`, run `pm2 apply`, verify `pm2 list` shows `online` and HTTP `200 OK`.

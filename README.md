<p align="center">
  <h1 align="center">MTProxyMax</h1>
  <p align="center"><b>The Ultimate Telegram MTProto Proxy Manager</b></p>
  <p align="center">
    One script. Full control. Zero hassle.
  </p>
  <p align="center">
    <img src="https://img.shields.io/badge/version-1.5--LTS-brightgreen" alt="Version"/>
    <img src="https://img.shields.io/badge/license-MIT-blue" alt="License"/>
    <img src="https://img.shields.io/badge/engine-Rust_(telemt_3.x)-orange" alt="Engine"/>
    <img src="https://img.shields.io/badge/platform-Linux-lightgrey" alt="Platform"/>
    <img src="https://img.shields.io/badge/bash-4.2+-yellow" alt="Bash"/>
    <img src="https://img.shields.io/badge/docker-multi--arch-blue" alt="Docker"/>
  </p>
  <p align="center">
    <a href="#-quick-start">Quick Start</a> &bull;
    <a href="#-web-ui--self-service-portal">Web UI &amp; Portal</a> &bull;
    <a href="#-telemt-web-proxy">Telemt WEB</a> &bull;
    <a href="#-features">Features</a> &bull;
    <a href="#-telegram-bot-27-commands">Telegram Bot</a> &bull;
    <a href="#-comparison">Comparison</a> &bull;
    <a href="#-cli-reference">CLI Reference</a> &bull;
    <a href="#-changelog">Changelog</a> &bull;
    <a href="https://www.samnet.dev/learn/networking/mtproto-proxy-telegram/">Full Guide ↗</a>
  </p>
</p>

<p align="center">
  <a href="https://packetspan.com">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/SamNet-dev/SamNet-dev/main/assets/packetspan-dark.png">
      <img src="https://raw.githubusercontent.com/SamNet-dev/SamNet-dev/main/assets/packetspan-light.png" width="640" alt="PacketSpan: learn networking with free CCNA labs in your browser">
    </picture>
  </a>
  <br>
  <sub>From the maker of MTProxyMax: <a href="https://packetspan.com">packetspan.com</a> &nbsp;·&nbsp; <a href="https://packetspan.com/fa">نسخه فارسی</a></sub>
</p>

---

MTProxyMax is a full-featured Telegram MTProto proxy manager powered by the **telemt 3.x Rust engine**. It wraps the raw proxy engine with an interactive TUI, a complete CLI, a Telegram bot for remote management, per-user access control, traffic monitoring, proxy chaining, and automatic updates — all in a single bash script.

<img src="main.png" width="600" alt="MTProxyMax Main Menu"/>

```bash
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/SamNet-dev/MTProxyMax/main/install.sh)"
```

---

## Why MTProxyMax?

Most MTProxy tools give you a proxy and a link. That's it. MTProxyMax gives you the **absolute maximum of features possible** from a proxy manager with a Rust engine (`telemt`) — providing **everything you need** in one single script:

- 🖥️ **Token-Protected Admin Web UI (`webui`) & Self-Service Portal v2 (`portal`)** — Manage MTProto and Telemt WEB users, inspect live audit logs, and export HTML/CSV reports from a local web console, paired with a zero-enumeration SHA-256 user lookup portal and QR cards.
- 🌐 **Telemt WEB Proxy Manager & Verified Backups (`web`)** — Opt-in discovery and 3-way TOML preservation for `[[web.vhosts]]` and `[web]` listeners, NGINX/Caddy/HAProxy snippet generation, Telegram/CLI user controls, and SHA-256 verified rollback-safe backup/restore.
- 🏎️ **Real-Time QoS Bandwidth Shaping (`speed-limit`)** — Linux kernel `tc` and `htb` hierarchical rate limits dynamically mapped to active per-user IP sessions without container restarts.
- 🌐 **Multi-Server Fleet Federation (`fleet`)** — Centralized Master-Slave telemetry aggregation, global concurrent connection health, and pooled Gbps/TB bandwidth tracking across your entire server mesh.
- 🔐 **Automated Let's Encrypt / SSL Shield (`ssl-shield`)** — Automated `openssl` certificate issuance and domain TLS SNI validation.
- ☁️ **Automated Off-Site Cloud Backups (`backup-cloud`)** — 1-click & cron tarball offloading directly to a Telegram admin chat (`sendDocument`) or multi-cloud storage (`rclone`/S3/R2).
- 🤖 **Dual-Tier Self-Service Telegram Bot (`telegram`)** — Public unauthenticated tier for end-users (`/start`, `/my_status <label>`, `/voucher`) and a protected Admin Control Plane (`/mp_fleet`, `/mp_secrets`, `/mp_lockdown`).
- 🏆 **Comprehensive Enterprise Platform** — Over 35 enterprise features across Networking, Quota Governance, DevOps Automation, and Live Telemetry.
- 👥 **Shared Quota Pools & Calendar Schedules** — Group users under shared bandwidth ceilings (`pool`) and offer unmetered weekend/holiday data passes (`calendar`).
- ⚡ **Autonomous Failover & SNI Hunter** — Self-healing upstream watchdog (`failover`), automated cover domain hunting (`auto-sni`), and TLS fingerprint randomization (`cert-shield`).
- 🚑 **1-Click Emergency Evacuation & Webhooks** — Instant SSH/rsync server migration (`evacuate`) and multi-channel JSON notifications for Discord, Slack, and DingTalk (`webhook`).
- 📊 **Live Telemetry & Audit Reports** — Real-time ASCII traffic dashboard (`live-diag`), printable QR onboarding sheets (`qr-sheet`), and monthly billing export reports (`export-report`).
- 🏢 **Enterprise Commercial Suite** — Batch gift code vouchers (`voucher create/redeem`), Role-Based Access Control (`admin add`), and static glassmorphism Status Portal (`portal`).
- 🛡️ **Automated Hostile Threat Shield** — Live Shodan/Censys scanner blacklisting via `ipset` (`scanner-shield`)
- 🛡️ **Next-Gen Anti-DPI & Stealth Suite** — BBRv3 congestion control (`bbr`), Anti-DPI packet padding (`shield`), Reverse-proxy probe trapdoor (`cover-shield`), and active forensic inspection (`dpi-inspect`)
- 🏎️ **Bandwidth Shaping & Quotas** — Linux `tc` per-IP QoS limits, off-peak Happy Hours quota exclusions, and automated Telegram abuse/expiry alerts
- 🚨 **Emergency Lockdown Switch** — Instant panic posture hardening via CLI or Telegram bot (`/mp_lockdown`)
- 🌐 **DevOps & Clustering Automation** — HAProxy/Nginx load balancer config exporter, Cloudflare DDNS updater, and forensic snapshots
- 🔐 **Multi-user secrets** with individual bandwidth quotas, device limits, and expiry dates
- 🏷️ **Tags & templates** — group users by category, onboard in seconds with reusable limit sets
- 📅 **Monthly quota reset** — subscription-style automatic traffic resets per user
- 🤖 **Telegram bot** with 21 administrative commands — manage users, view health digests, and trigger lockdowns from chat
- 🗂️ **Replication** — sync config to slave servers automatically via rsync+SSH
- 📦 **Server migration** — tarball-based export/import with one command
- 💾 **Encrypted backups** — AES-256 backups with autoclean policy
- 🖥️ **Interactive TUI** — no need to memorize commands, menu-driven setup
- 📊 **Prometheus metrics** — real per-user traffic stats, not just iptables guesses
- 🔗 **Proxy chaining** — route through SOCKS5 upstreams for extra privacy
- 🚨 **Maintenance mode + IP banlist** — graceful pre-restart, fine-grained blocking
- 🩺 **Doctor, verify, audit log** — comprehensive diagnostics and change history
- ⚙️ **Engine tuning** — whitelisted parameter tuning without editing raw TOML
- 🔄 **Auto-recovery + auto-rotate** — detects downtime, rotates aging secrets automatically
- 🐳 **Pre-built Docker images** — installs in seconds, not minutes

---

## 🚀 Quick Start

### One-Line Install

```bash
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/SamNet-dev/MTProxyMax/main/install.sh)"
```

The interactive wizard walks you through everything: port, domain, first user secret, and optional Telegram bot setup.

### After Install

```bash
mtproxymax           # Open interactive TUI
mtproxymax status    # Check proxy health
```

<details>
<summary><b>📦 Manual Install</b></summary>

### Manual Install

```bash
curl -fsSL https://raw.githubusercontent.com/SamNet-dev/MTProxyMax/main/mtproxymax.sh -o mtproxymax
chmod +x mtproxymax
sudo ./mtproxymax install
```

</details>

<details>
<summary><b>🐳 Official Docker Image &amp; Registry</b></summary>

### 🐳 Official Docker Image & Registry

MTProxyMax is powered by pre-compiled multi-architecture (`linux/amd64`, `linux/arm64`) Docker images hosted on GitHub Container Registry (GHCR):

```bash
docker pull ghcr.io/samnet-dev/mtproxymax-telemt:latest
```

#### How it Works:
- **Pre-compiled High Performance Engine**: Packages the high-performance Rust/Tokio `telemt` MTProto engine built with Link-Time Optimization (`LTO`).
- **Multi-Arch Support**: Runs natively on `x86_64` (AMD64) servers and `aarch64` (ARM64 / Raspberry Pi / Ampere Cloud) instances.
- **Automated Container Orchestration**: During `mtproxymax install` or `mtproxymax start`, MTProxyMax automatically pulls `ghcr.io/samnet-dev/mtproxymax-telemt:latest` and manages it inside an isolated Docker container with host network permissions.
- **Offline / Source Fallback**: If internet access to GHCR is restricted, MTProxyMax automatically compiles `telemt` from Rust source locally.

</details>

<details>
<summary><b>⚡ Post-Install Performance &amp; Anti-DPI Setup Guide (Tradeoff Matrix)</b></summary>

### ⚡ Post-Install Performance & Anti-DPI Setup Guide

**Why aren't advanced kernel & Anti-DPI settings asked during the initial setup wizard (`mtproxymax install`)?**  
Our installation philosophy prioritizes **zero-friction speed**. The initial wizard gets a secure, fully functional proxy running in under 30 seconds without overwhelming new users with Linux kernel tuning, TCP window scaling, or netfilter conntrack concepts.

**How easy is it to configure advanced enhancements after setup?**  
It is **ultra-easy (1-Click or 1-Line)**! All 13 advanced network, kernel, and anti-censorship features can be toggled instantly without restarting your server or breaking active user connections.

1. **Interactive Menu:** Run `mtproxymax` -> Select **`[p] Performance & Self-Healing Suite`** -> Press `[1]`, `[2]`, `[a]`, `[b]`, or `[c]` to toggle any shield or booster instantly.
2. **Direct CLI Commands:** Run `mtproxymax bbr on`, `mtproxymax shield on`, or `mtproxymax syn-shield on` directly from your terminal.

#### 📊 Enhancement Tradeoff & Recommendation Matrix

| Enhancement Command / Option | What It Does to the Proxy | Recommended Use Case | System Impact |
| :--- | :--- | :--- | :--- |
| **`mtproxymax bbr on`**<br>*(BBRv3 & ECN Auto-Tuning)* | Activates Google's TCP BBRv3 congestion control, Fair Queueing (`fq`), Explicit Congestion Notification (`tcp_ecn=1`), and expands TCP buffer memory to 16MB. Prevents packet drop bottlenecks on high-latency international links. | **Recommended for ALL servers.** Dramatically improves user download speeds and voice/video call quality across long-distance routes. | **Negligible CPU**, uses up to ~16MB extra RAM during peak concurrent traffic bursts. |
| **`mtproxymax shield on`**<br>*(Anti-DPI Packet Padding)* | Randomizes TCP MSS clamping (`1360`) and injects dynamic FakeTLS record padding variations to scrub packet size distributions, defeating heuristic Deep Packet Inspection (DPI) classifiers. | **Recommended for strict censorship regions** (GFW, TSPU, TIC). Essential when ISPs throttle or block standard FakeTLS connections based on statistical packet sizes. | **Zero CPU overhead** (enforced natively by kernel netfilter hooks). Slight (~1–2%) increase in header bandwidth. |
| **`mtproxymax syn-shield on`**<br>*(Kernel SYN Shield)* | Engages OS-level `conntrack` and `recent` netfilter rules to tarpit and drop aggressive active probes (>15 SYN handshakes / 5s per IP) before they reach user space or the application layer. | **Recommended for public proxies or servers under scan attack.** Protects your proxy engine from handshake exhaustion and hostile censorship discovery bots. | **Reduces CPU load** during SYN flood attacks by dropping packets in kernel space. |
| **`mtproxymax cover-shield on`**<br>*(Reverse-Proxy Cover Shield)* | Acts as an active trapdoor: when non-MTProto HTTP GET requests or invalid TLS handshakes arrive, they are silently forwarded to your primary website (`cloudlfare.com`) without closing the TCP socket. | **Recommended when facing active forensic probes.** Ensures ISP censorship bots see a real, working HTTPS website when inspecting your proxy port. | **Low CPU**, requires a few kilobytes of bandwidth when forwarding probe traffic to the fallback domain. |
| **`mtproxymax tcp-fastpath on`**<br>*(TCP Fast-Path & SACK)* | Enables RFC-compliant TCP Window Scaling, Selective Acknowledgments (SACK), and automatic Path MTU Discovery (`tcp_mtu_probing=1`). | **Recommended for mobile users (4G/LTE/5G)** whose networks frequently change cell towers or suffer from variable MTU fragmentation. | **Zero overhead**, improves connection recovery after packet drops. |
| **`mtproxymax cpu-tune on`**<br>*(Multi-Core IRQ Spreading)* | Distributes incoming encrypted network packets evenly across all available CPU cores using Linux Receive Packet Steering (RPS/RFS). | **Recommended for multi-core servers (2+ cores)** serving >500 concurrent users. Eliminates single-core bottlenecks under heavy traffic loads. | **Optimizes CPU utilization** across cores. Automatically skipped safely on single-core or LXC containers. |

</details>

---

## 🖥️ Web UI & Self-Service Portal

### Admin Web UI (`mtproxymax webui`)

<p align="center">
  <img src="assets/admin-webui.png" alt="MTProxyMax Admin Web UI" width="840"/>
</p>

The built-in **Admin Web UI** provides a fast, lightweight browser console for day-to-day fleet and user administration — binding strictly to `127.0.0.1:8440` by default and protected with a `0600` 64-hex API token (`X-MTProxyMax-Token`).

```bash
mtproxymax webui start              # Start local admin dashboard (127.0.0.1:8440)
mtproxymax webui token              # Show current X-MTProxyMax-Token (add --rotate to cycle)
mtproxymax webui status             # Check listener status & bind address
mtproxymax webui stop               # Stop the Admin Web UI service
```

<details>
<summary><b>SSH Tunneling, Remote Binding & Security Defaults</b></summary>

- **Recommended remote access (SSH local forward, zero public exposure):**
  ```bash
  ssh -N -L 8440:127.0.0.1:8440 root@your-server-ip
  # Open http://127.0.0.1:8440 in your local browser and paste your token
  ```
- **What you can manage from the UI:**
  - Live server KPIs (`Running/Stopped`, Engine version, Port, Native/WEB user counts, Portal v2 status)
  - Searchable unified user roster covering both **MTProto** secrets and **Telemt WEB** users
  - One-click **Add User**, **Copy Link**, **Enable/Disable**, **Rotate Secret**, and **Remove**
  - Live Telemt WEB listener status, recent `audit.log` viewer, and instant **Export HTML / Export CSV** reports
- **Optional reverse proxy:** If exposing over HTTPS, terminate TLS in NGINX/Caddy with IP allowlisting while keeping `mtproxymax webui` bound to `127.0.0.1:8440`.

</details>

---

### Self-Service Portal v2 (`mtproxymax portal`)

<p align="center">
  <img src="assets/portal-v2.png" alt="MTProxyMax Self-Service Portal v2" width="420"/>
</p>

**Portal v2** lets subscribers check their own bandwidth usage, IP device ceiling, expiration date, connection link, and scannable QR code — without exposing any usernames or subscriber lists.

```bash
mtproxymax portal enable            # Enable static Portal v2 generation
mtproxymax portal port 8080         # Set built-in HTTP server port
mtproxymax portal generate          # Rebuild static portal files & hashed user JSONs
mtproxymax portal serve             # Start background HTTP server (stop with: portal stop)
```

<details>
<summary><b>How Portal v2 Zero-Enumeration Hashing Works</b></summary>

- **Zero cleartext roster:** Portal v2 eliminates any global `data.json` dump. Instead, `portal generate` writes individual hashed payloads under `u/<sha256(token)>.json` plus a directory-listing guard (`u/index.html`).
- **Client-side SHA-256 (HTTP & HTTPS safe):** Built with pure-JS SHA-256 so lookups work identically behind HTTPS domains or plain HTTP reverse proxies (`crypto.subtle` is not required).
- **Direct link or secret pasting:** Users can paste either their `ee...` / `dd...` / `tg://webproxy` token or full `tg://proxy?server=...&secret=...` link, or open a prefilled URL via `#<token>`.
- **Zero-downtime static hosting:** Point NGINX, Caddy, or Cloudflare Tunnel at `${PORTAL_WWW}` for zero-CPU static delivery.

</details>

---

## 🌐 Telemt WEB Proxy

### What Is Telemt WEB?

**Telemt WEB** is an HTTP/HTTPS + WebSocket transport mode built into the upstream `telemt` Rust engine. Instead of connecting directly to raw MTProto TCP ports (`tg://proxy?...`), Telegram clients connect over standard HTTPS/WebSocket (`tg://webproxy?...`) through your existing web server or CDN reverse proxy (**NGINX**, **Caddy**, or **HAProxy**).

In MTProxyMax, Telemt WEB is **100% opt-in**: classic MTProto setups stay completely untouched unless you enable or import a WEB endpoint.

### Why Choose Telemt WEB Over Classic MTProto?

| Feature | Classic MTProto (`tg://proxy`) | Telemt WEB (`tg://webproxy`) |
|---|---|---|
| **Port 443 Sharing** | Requires dedicated proxy port or FakeTLS trapdoor | Shares `443` natively alongside your real website on a path (e.g. `/telegram/web`) |
| **TLS Fingerprint** | Emulated FakeTLS handshake to mimic an SNI domain | **Real TLS certificate** terminated cleanly by NGINX, Caddy, or HAProxy |
| **Strict DPI / CDN Paths** | Can be blocked on networks that reject non-HTTP TCP streams | Travels as genuine HTTPS/WebSocket traffic behind your TLS frontend |
| **User Lifecycle & Safety** | Native CLI, Telegram Bot, WebUI, Portal v2 | Full CLI, Telegram Bot (`Users → WEB`), WebUI, Portal v2 + SHA-256 verified rollback backups |

### How to Enable & Use It

#### Option A: Stage a Brand-New Telemt WEB Endpoint

1. Open the interactive menu via **`mtproxymax menu` → `[w] WEB Proxy` → `Prepare a new WEB endpoint`**, or stage one from the CLI:
   ```bash
   sudo mtproxymax web prepare proxy.example.com PUBLIC_IP 127.0.0.1 127.0.0.1 http://127.0.0.1:18081 web-user --base-path /telegram/web
   ```
2. This creates a private candidate `config.toml`, `link.txt` (`tg://webproxy?...`), and validated reverse-proxy snippets without disturbing your live container.
3. Add the generated snippet to your HTTPS frontend (below), validate your web server config, apply the candidate config, and restart Telemt cleanly.

#### Option B: Adopt an Existing Telemt WEB Config

If your `config.toml` already defines `[web]` or `[[web.vhosts]]`:
```bash
mtproxymax web status               # Inspect detected WEB endpoints, listeners, and users
sudo mtproxymax web import          # Adopt safely via 3-way TOML merge (.web-import.json)
```
Once imported, MTProxyMax preserves your WEB listeners, routes, credentials, and permissions automatically across every future `config.toml` regeneration, backup, and server migration.

#### Managing WEB Users

```bash
sudo mtproxymax web users                           # List imported Telemt WEB users
sudo mtproxymax web add alice [domain]              # Provision a new WEB user
sudo mtproxymax web setlimit alice quota 50G        # Enforce quota, max IPs, or expiry
sudo mtproxymax web link alice                      # Print tg://webproxy connection link
sudo mtproxymax web rotate alice                    # Rotate key (re-issues tg://webproxy link)
sudo mtproxymax web disable alice                   # Suspend (or enable / remove)
```
WEB users are also visible in **Telegram Bot (`Users → 🌐 WEB`)**, **Admin Web UI (`mtproxymax webui`)**, **Portal v2**, `mtproxymax traffic`, and SHA-256 verified backups (`mtproxymax backup` / `restore`).

<details>
<summary><b>Reverse-Proxy Flags & TLS Frontend Setup (NGINX / Caddy / HAProxy)</b></summary>

- **Carrier & Port Options:** `web prepare` defaults to `--carrier https` and root `/` path. Pass `--carrier websocket` for WebSocket transport or `--port <PORT>` to change the private Telemt HTTP listener port (keep it bound to `127.0.0.1` only).
- **NGINX:** Include `nginx-http.conf` once inside `http {}` and `nginx-server.conf` inside the HTTPS `server {}` for your public domain (before broader regex locations). Validate with `nginx -t`.
- **Caddy 2.8+:** Import `caddy-site.conf` inside your domain's HTTPS block and validate with `caddy validate --config /path/to/Caddyfile --adapter caddyfile`.
- **HAProxy:** Insert `haproxy-frontend.cfg` in your HTTPS HTTP-mode frontend before catch-all rules and append `haproxy-backend.cfg` (keep `option forwardfor` disabled on this path so only the explicit header is forwarded). Validate with `haproxy -c -f /path/to/haproxy.cfg`.

</details>

---

## ✨ Features

MTProxyMax ships with full anti-DPI defenses, multi-user governance, enterprise clustering, diagnostics, and encrypted backups. Expand any category below:

<details>
<summary><b>🛡️ Anti-DPI, FakeTLS V2, Scanner Shield &amp; Censorship Emergency Playbook</b></summary>

### 🛡️ FakeTLS V2 & Advanced Anti-DPI Defenses

Your proxy traffic looks identical to normal HTTPS traffic. The **Fake TLS V2** engine mirrors real TLS 1.3 sessions — per-domain profiles, real cipher suites, dynamic certificate lengths, and realistic record fragmentation.

- **Multi-Domain SNI Pool (`tls_domains`):** Rotate between multiple high-reputation cover domains (e.g., `cloudflare.com,www.microsoft.com,www.google.com`) within the same proxy engine instance to evade single-domain DPI throttling and SNI blacklisting (`mtproxymax domain-pool <domains>`).
- **Kernel SYN Shield:** Built-in iptables/nftables rate limiter (`conntrack` + `recent` module) that tarpits aggressive DPI active scanners (>15 SYN packets in 5 seconds per IP) before they reach the application layer (`mtproxymax syn-shield on`).
- **Anti-DPI Packet Padding Shield (`mtproxymax shield on`):** Randomizes TCP MSS clamping (`1360`) and scrubs FakeTLS packet size distributions to defeat GFW, TSPU, and TIC heuristic analysis.
- **Reverse-Proxy Cover Shield (`mtproxymax cover-shield on`):** Active scanner trapdoor that seamlessly forwards non-MTProto HTTP GETs and invalid TLS handshakes directly to a fallback website (e.g., `https://cloudflare.com`) instead of closing or resetting the TCP socket.
- **Stealth Presets (`normal` vs `ultra`):** Hot-swappable anti-replay hardening (`mtproxymax stealth ultra`). `ultra` tightens the replay window to 180 seconds, expands the nonce cache to 131,072 entries, and drops unknown SNI probes immediately.
- **TCP MSS Clamping:** Prevents MTU black hole drops and packet fragmentation by aligning kernel TCP Maximum Segment Size `--clamp-mss-to-pmtu` (`mtproxymax clamp-mss on`).
- **Telemt Client MSS Control:** Configure Telemt's internal anti-censorship segment sizing (`mtproxymax client-mss status|off|tspu`). Defaults to `off` (normal TCP behavior for maximum throughput across WireGuard/policy-routed networks), with optional `tspu` mode for DPI evasion in heavily censored regions.
- **Multi-Port Listener Pool:** Listen on multiple fallback TCP ports simultaneously (e.g., 443, 8443, 2053) using automated kernel NAT redirection without spawning extra container instances (`mtproxymax port-pool add <port>`).

---

### 🔬 Active DPI Forensics & Self-Healing Cover Watchdog

- **DPI Readiness Inspector (`mtproxymax dpi-inspect`):** Runs an automated 5-point heuristic network forensic scan (cover domain reachability, certificate length parity, kernel SYN shield state, engine replay hardening preset, and TCP MSS clamping state) to assign your server a live **Anti-DPI Hardening Score out of 100**.
- **Automated Cover Watchdog (`mtproxymax cover-watchdog auto`):** A self-healing background daemon. If state firewalls or ISP censors block or throttle your primary cover domain (returning HTTP 5xx or connection timeouts), the watchdog automatically rotates to the next available backup domain in your pool and reloads the proxy engine.

---

### 🚨 Emergency Panic Lockdown Switch

Instantly harden server posture under active censorship or DDoS attacks:
```bash
mtproxymax lockdown on
```
Activating lockdown instantly engages the **Kernel SYN Shield**, activates **Ultra-Stealth** conntrack hardening, enforces **TCP MSS Clamping**, and sends a priority broadcast alert to your Telegram administrator bot chat. You can also toggle lockdown remotely from Telegram via `/mp_lockdown on`.

---

### 🛡️ Automated Hostile Threat Scanner Shield

- **Proactive Shodan & Censys Threat Blocking (`mtproxymax scanner-shield [enable|disable|update|status]`):** Protects your proxy server from automated Internet-wide discovery engines and hostile security scanners.
  - Initializes high-performance kernel memory hash sets (`ipset` table `mtproxymax-scanners`) with capacity for up to 65,536 network CIDRs.
  - Automatically imports and blacklists well-known hostile mass scanning subnets (including Shodan, Censys, and Shadowserver probe networks such as `162.142.125.0/24`, `167.94.138.0/24`, `71.6.135.0/24`, etc.).
  - Incoming packets from scanner IPs are silently dropped at the Netfilter kernel boundary before reaching the Docker proxy container or triggering SYN cookie thresholds, keeping your server completely invisible to threat discovery feeds.

---

### 🌐 High-Performance Networking & Security Suite

- **Lightweight Eco-Mode (`mtproxymax eco-mode [on|off|status]`):** Optimizes Linux kernel TCP memory allocations (`rmem_max`/`wmem_max` to `131072`), reducing RAM footprint by up to 45% for stable operation on 256MB/512MB micro-servers. Persistent watchdog re-enforces buffers during background sweeps.
- **Active Probe Decoy Routing (`mtproxymax decoy [set|clear|status]`):** Configures kernel redirection so unauthorized HTTP/TLS scanners lacking a valid MTProto secret are cleanly forwarded to a custom fallback URL or honeypot.
- **Country Geo-Fencing (`mtproxymax geofence [add|remove|list]`):** High-speed CIDR country-level firewall blocking or allowing specific nation-state subnets via automated Cloudflare/GeoIP feeds.
- **Network Resilience Chaos Engineering (`mtproxymax chaos-test [latency|packet-loss|disconnect]`):** Simulates high latency, packet loss, or abrupt socket drops using Linux `tc netem` to verify client reconnect resilience and failover behavior.
- **IP Reputation & Clean-Score Inspector (`mtproxymax ip-score [ip|self]`):** Checks server public IP against global blacklists (Spamhaus, AbuseIPDB, Russian/Iranian censorship blocks) to calculate an instant clean score.

---

### 🚨 Censorship Emergency Playbook (When ISPs Block Your Proxy)

If users report sudden connection drops or severe DPI throttling during internet disruptions, execute this 3-step recovery posture:

1. **Engage Instant Lockdown & Check Posture Score:**
   ```bash
   mtproxymax lockdown on
   mtproxymax dpi-inspect
   ```
2. **Add Backup Cover Domains & Fallback Ports:**
   ```bash
   mtproxymax domain-pool add www.microsoft.com,www.google.com
   mtproxymax port-pool add 8443
   ```
3. **Activate Automated Watchdog & Bandwidth Shaping:**
   ```bash
   mtproxymax cover-watchdog auto
   mtproxymax qos set 5
   ```

</details>

<details>
<summary><b>🏢 Enterprise Commercial Suite (Vouchers, RBAC), QoS Shaping &amp; Quota Pools</b></summary>

### 🏎️ Per-IP Bandwidth Shaping (QoS) & Quota Intelligence

- **Kernel Traffic Shaping (`mtproxymax qos set <mbps>`):** Uses Linux `tc` (Traffic Control) hierarchical token buckets and kernel firewall hashlimits to enforce strict per-IP speed limits (e.g., 5 Mbps per IP), preventing single users from saturating server uplink bandwidth.
- **Off-Peak Happy Hours (`mtproxymax happy-hours set 02:00-08:00`):** Define unmetered schedule windows. Any traffic consumed during Happy Hours completely bypasses user monthly bandwidth quota depletion.
- **Proactive Expiry Notifications (`mtproxymax notify-expiry`):** Scans active user accounts and dispatches automated direct Telegram reminder alerts 7 days, 3 days, and 24 hours prior to subscription expiration.
- **Abnormal Bandwidth Watchdog (`mtproxymax abuse-watch`):** Monitors rolling 24-hour traffic consumption and flags suspicious accounts exceeding 50GB/day.

---

### 🏢 Enterprise Commercial Suite (Vouchers, RBAC & Status Portal)

- **Commercial Voucher & Gift Code System (`mtproxymax voucher [create|list|revoke|redeem]`):** Monetize or distribute proxy access cleanly without requiring manual administrator intervention for each user.
  - Generates secure batch voucher codes formatted as `MTP-XXXX-XXXX` with customizable data quotas (e.g., `10G`, `50G`, `0` for unlimited) and validity durations (e.g., `30` days).
  - Vouchers are tracked in `${INSTALL_DIR}/vouchers.conf` with full audit metadata (`ACTIVE`, `REDEEMED`, `REVOKED`, creation timestamp, and redemption account label).
  - Users or resellers can redeem vouchers locally via `mtproxymax voucher redeem <code> [label]` or remotely via Telegram bot command `/redeem <code>`, instantly provisioning a dedicated proxy secret with exact quota and device ceilings enforced.
- **Role-Based Access Control (`mtproxymax admin [add|remove|list]`):** Multi-tier administrative access governance for your Telegram management bot.
  - Configures role hierarchies stored in `${INSTALL_DIR}/admins.conf`:
    - **`superadmin`**: Full access to all 21 administrative commands, including destructive engine restarts (`/mp_restart`), emergency lockdowns (`/mp_lockdown`), bot removals (`/mp_remove`), and self-updates (`/mp_update`).
    - **`reseller`**: Delegated commercial management rights restricted to voucher redemption (`/redeem`), voucher batch generation (`/mp_voucher create <cnt> <qta> <dys>`), and voucher inventory auditing (`/mp_voucher list`). Destructive engine commands are automatically blocked with security violation logging.
    - **Any other value** is treated as a misconfiguration and refused rather than granted access, so a typo in `admins.conf` fails closed.
- **Decoupled Self-Service Status Portal v2 (`mtproxymax portal [enable|disable|port|generate|serve|stop|status]`):** Lightweight, token-hashed static web dashboard designed for client self-service without leaking the subscriber list.
  - Generates `${PORTAL_WWW}/index.html` with pure-JS client-side SHA-256 token hashing (works over both HTTP and HTTPS), `meta.json`, and individual `u/<sha256>.json` records (no cleartext `data.json` roster dump or directory index).
  - Supports both MTProto secrets (`ee`/`dd`) and Telemt WEB users (`tg://webproxy`), full-link pasting (`tg://proxy?...` / `tg://webproxy?...`), `#<token>` prefill, Enter-to-submit, live quota progress bars, and local QR codes (when `qrencode` is installed).
  - Can be managed via built-in PID-tracked server (`mtproxymax portal serve` / `stop`) or hosted statically behind NGINX/Caddy/HAProxy.
- **Token-Protected Admin Web UI (`mtproxymax webui [start|stop|status|token [--rotate]]`):** Self-contained Python 3 HTTP admin console bound to `127.0.0.1:8440` by default (opt-in `--bind`) and authenticated with a `0600` 64-hex token (`X-MTProxyMax-Token`).
  - Displays live telemetry, unified MTProto + Telemt WEB user tables with search and quota bars, user provisioning/enable/disable/rotate/remove actions, WEB listener status, audit logs, and HTML/CSV report exports.

---

### 👥 Advanced User & Quota Governance Suite

- **Shared Quota Pools (`mtproxymax pool [create|add|remove|list]`):** Group multiple member accounts under a single shared bandwidth ceiling (e.g. 100GB shared among a 5-person team). When the pool limit is reached, all member links are automatically paused without spamming alerts.
- **Dynamic Calendar Quota Scheduling (`mtproxymax calendar [weekend|holiday|status]`):** Provide unmetered free data passes on weekends or major holidays (with automatic +5GB Holiday Airdrop integration into traffic calculations).
- **Custom Expiry Action Policies (`mtproxymax expire-action [disable|delete|archive]`):** Define automated lifecycle policies for expired accounts — choose between temporary disablement, soft-deletion to archive, or permanent purging.
- **Real-Time Interactive Leaderboard (`mtproxymax top-users [traffic|conns|speed]`):** Live ASCII ranking display identifying top bandwidth consumers, most active concurrent connections, and highest real-time transfer rates.
- **Automated High-Velocity Traffic Alerts (`mtproxymax traffic-alert [set|clear|status]`):** Monitors rolling transfer speeds and dispatches instant warnings when a single account exceeds configurable burst thresholds (e.g. >10GB/hour).

---

### ⚡ Operations, Briefings & Onboarding Suite

- **Direct Telegram Cloud Backups (`mtproxymax backup send-tg`):** Pushes your latest server backup archive (`.tar.gz`) directly to your Telegram bot admin chat as a file attachment, ensuring offsite disaster recovery even if your VPS disk fails.
- **Morning Executive Briefing (`mtproxymax daily-report on 08:00`):** Schedules an automated morning summary message detailing 24h traffic volume, active user counts, SYN shield interceptions, and expiring subscriptions.
- **SSH Intrusion Shield (`mtproxymax ssh-shield on`):** Configures fail2ban kernel jails tuned specifically for MTProto proxy servers, automatically banning IP addresses attempting SSH password brute-force attacks.
- **Network Quality Grade (`mtproxymax net-grade`):** Benchmarks DNS ping timers and TCP reachability against Telegram Datacenters (DC1–DC5) to calculate an instant server quality grade (`A+`, `A`, `B`, `C/D`).
- **Smart User Onboarding Wizard (`mtproxymax onboard <label>`):** Step-by-step interactive command automating user creation, device tier assignment, monthly data quotas, expiry windows, and Telegram QR link generation.

</details>

<details>
<summary><b>👥 Multi-User Secrets, Access Control, Recipes, Bulk Ops, Ad-Tags &amp; Auto-Rotate</b></summary>

### 👥 Multi-User Secret Management

Each user gets their own **secret key** with a human-readable label:

- **Add/remove** users instantly — config regenerates and proxy hot-reloads
- **Enable/disable** access without deleting the key
- **Rotate** a user's secret — new key, same label, old link stops working
- **QR codes** — scannable directly in Telegram

---

### 🔒 Per-User Access Control

Fine-grained limits enforced at the engine level:

| Limit | Description | Example | Best For |
|-------|-------------|---------|----------|
| **Max Connections** | Concurrent TCP connections (~3 per device) | `15` | **Device limiting** |
| **Max IPs** | Unique IP addresses allowed | `5` | Anti-sharing / abuse |
| **Data Quota** | Lifetime bandwidth cap | `10G`, `500M` | Fair usage |
| **Expiry Date** | Auto-disable after date | `2026-12-31` | Temporary access |

> **Tip:** Each Telegram app opens **~3 TCP connections** (one per DC). So for device limiting, multiply by 3: `conns 15` ≈ max 5 devices. Setting below 5 will likely break even a single device. IP limits are less reliable because mobile users roam between cell towers (briefly showing 2 IPs for 1 device), and multiple devices behind the same WiFi share 1 IP. Use `ips` as a secondary anti-sharing measure.
>
> **Traffic and quotas are cumulative by default.** Use `mtproxymax secret quota-reset <label> <day>` for a recurring monthly quota period, or `mtproxymax secret reset-traffic <label>` to start a new period manually. `mtproxymax traffic` shows usage since each counter's most recent reset; its server-wide `Total` is independent from per-user resets.

```bash
mtproxymax secret setlimits alice 100 5 10G 2026-12-31
```

---

### 📋 User Management Recipes

#### Limit Devices Per User (Recommended)

```bash
mtproxymax secret setlimit alice conns 5    # Single device (~3 conns per device, with headroom)
mtproxymax secret setlimit family conns 15  # Family — up to 5 devices
```

Each Telegram app opens ~3 TCP connections. Setting `conns 5` allows one device with headroom. If someone shares their link, the second device will hit the limit.

#### Device Limit Tiers

| Scenario | `conns` | `ips` (optional) |
|----------|---------|-------------------|
| Single person, one device | `1` | `2` (allow roaming) |
| Single person, multiple devices | `3` | `5` |
| Small family | `5` | `10` |
| Small group / office | `30` | `50` |
| Public/open link | `0` | `0` (unlimited) |

> Set `ips` slightly higher than `conns` to allow for mobile roaming (cell tower switches temporarily show 2 IPs for 1 device).

#### Time-Limited Sharing Link

```bash
mtproxymax secret add shared-link
mtproxymax secret setlimits shared-link 50 30 10G 2026-06-01
```

When the expiry date hits, the link stops working automatically.

#### Per-Person Keys (Recommended)

```bash
mtproxymax secret add alice
mtproxymax secret add bob
mtproxymax secret add charlie

# Each person gets their own link — revoke individually
mtproxymax secret setlimit alice conns 10   # ~3 devices
mtproxymax secret setlimit bob conns 5     # 1 device
mtproxymax secret setlimit charlie conns 15 # ~5 devices
```

#### Disable, Rotate, Remove

```bash
mtproxymax secret disable bob    # Temporarily cut off
mtproxymax secret enable bob     # Restore access

mtproxymax secret rotate alice   # New key, old link dies instantly

mtproxymax secret remove bob     # Permanent removal
```

---

### 📦 Bulk Operations & Search

Managing many users? These commands scale to hundreds of secrets:

```bash
mtproxymax secret info <label>              # Full view of one user
mtproxymax secret search <query>            # Find by label or notes
mtproxymax secret top [traffic|conns]       # Top 5 users right now
mtproxymax secret sort [traffic|conns|date|name]  # Reorder list
mtproxymax secret stats                     # Compact overview: traffic/quota/expiry %
mtproxymax secret generate-links [txt|html] # Bulk export all links (HTML includes QR codes)
mtproxymax secret export > backup.csv       # Export to CSV
mtproxymax secret import backup.csv         # Import from CSV
mtproxymax secret archive <label>           # Soft-delete (restorable)
mtproxymax secret unarchive <label>         # Restore from archive
mtproxymax secret clone <src> <new>         # Duplicate with all limits
mtproxymax secret bulk-extend <days>        # Extend all expiry dates
mtproxymax secret disable-expired           # Auto-disable all expired secrets
mtproxymax secret purge-disabled            # Permanently purge disabled/expired secrets
mtproxymax secret sub                       # Generate Base64 subscription link feed
mtproxymax secret export-json               # Export user database formatted as JSON
mtproxymax secret rename-prefix <old> <new> # Bulk rename labels matching prefix
mtproxymax secret adtag <label> <tag|clear> # Set per-secret Telegram promotion ad-tag
```

---

### 💰 Ad-Tag Monetization

```bash
mtproxymax adtag set <hex_from_MTProxyBot>
```

Get your ad-tag from [@MTProxyBot](https://t.me/MTProxyBot). Users see a pinned channel — you earn from the proxy.

---

### 📣 Per-Secret Telegram AdTags (`@MTProxybot`)

Host multiple communities or customers on a single server without running separate instances or ports. Assign unique 32-hex character promotion channel tags (`ad_tag` from `@MTProxybot`) to individual proxy secrets while keeping a global fallback tag for others:

```bash
mtproxymax secret adtag alice 0123456789abcdef0123456789abcdef  # Assign custom promotion tag
mtproxymax secret adtag bob clear                               # Revert to global default tag
```

Also available in **TUI: Secrets > [b] Set/clear per-secret AdTag**.

---

### 🏷️ Tags & Templates

Tag users to group them logically (family, work, beta, premium), then run bulk operations by tag:

```bash
mtproxymax secret tag alice family,premium    # Assign tags
mtproxymax secret list --tag family            # Filter by tag
mtproxymax secret tags                         # Show all tags
mtproxymax secret untag alice                  # Clear tags
```

Save reusable limit templates to quickly onboard users:

```bash
mtproxymax template save premium 15 5 50G 2026-12-31 "Premium tier"
mtproxymax template list
mtproxymax secret add alice --template premium    # Apply at creation
mtproxymax template apply premium bob             # Apply to existing secret
```

Also available in **TUI: Secrets > [y] Tags / [k] Templates**.

---

### 📅 Monthly Quota Reset & Auto-Rotate

Automatic scheduled operations — no cron setup required (runs from the Telegram bot's 5-min maintenance loop):

```bash
# Per-secret monthly reset — resets traffic counter on day N of each month (handles short months)
mtproxymax secret quota-reset alice 1          # Reset on the 1st
mtproxymax secret quota-reset bob 15           # Reset on the 15th
mtproxymax secret quota-reset alice off        # Disable

# Reset traffic counters
mtproxymax traffic reset-all -y                 # Reset BOTH server-wide total and all user counters
mtproxymax traffic reset-users                  # Reset all per-user traffic counters (alias for secret reset-traffic all)
mtproxymax traffic reset-global                 # Reset independent server-wide total counter only

# Daily resource consumption monitoring via cron:
# 0 0 * * * /opt/mtproxymax/mtproxymax traffic reset-all -y >/dev/null 2>&1

# Global auto-rotate — rotates secrets older than N days
mtproxymax auto-rotate 90                      # Rotate every 90 days
mtproxymax auto-rotate off                     # Disable

# Bulk rotate with dry-run
mtproxymax secret rotate --all --dry-run       # Preview
mtproxymax secret rotate --all                 # Do it
```

TUI: **Secrets > [q] Monthly reset** and **[r] Rotate all**, **Settings > [a] Auto-rotate policy**.

</details>

<details>
<summary><b>🚀 DevOps Clustering, Master-Slave Replication &amp; Proxy Chaining</b></summary>

### 🌐 DevOps Clustering & Load Balancing Export

- **Layer-4 Load Balancer Exporter (`mtproxymax export-lb [haproxy|nginx]`):** Generates production-ready HAProxy (`haproxy.cfg`) and Nginx Stream (`nginx.conf`) configuration snippets configured with TCP pass-through and PROXY Protocol v2 headers.
- **Cloudflare Dynamic DNS (`mtproxymax ddns set <token> <zone_id> <record>`):** Automatically detects server public IP changes and updates Cloudflare DNS A records via API v4 (`mtproxymax ddns run`).
- **Forensic Diagnostics Dump (`mtproxymax diag-dump`):** Bundles kernel networking state, routing tables, active iptables rules, container inspect logs, and a redacted settings archive into a clean `.tar.gz` diagnostic package.
- **Configuration Snapshots (`mtproxymax snapshot create <name>`):** Creates self-contained point-in-time tarball snapshots of all proxy settings, secrets, upstreams, domain pools, and geoblocks with one-click restoration (`mtproxymax snapshot restore <name>`).

---

### 🚀 Enterprise DevOps & Multi-Server Automation Suite

- **1-Click Emergency Server Evacuation (`mtproxymax evacuate [ip|bundle]`):** Instantly packs all secrets, pools, and configuration files into an encrypted portable archive and transfers it via SSH/rsync to a standby backup server in under 5 seconds.
- **Multi-Channel Enterprise Webhook Dispatcher (`mtproxymax webhook [add|remove|list|test]`):** Sends RFC-compliant, markdown-stripped, escaped JSON event notifications to Discord, Slack, Mattermost, or DingTalk when lockdowns, failovers, or quota breaches occur.
- **Printable QR Code Onboarding Sheets (`mtproxymax qr-sheet [export|pdf]`):** Generates a styled, printable HTML/PDF catalog of user QR codes and connection instructions for physical distribution or corporate onboarding.
- **Executive Monthly Audit Reports (`mtproxymax export-report [csv|html|json]`):** Produces comprehensive compliance and billing reports summarizing monthly bandwidth usage, active users, and system uptime.
- **Telegram Datacenter Route Optimizer (`mtproxymax dc-optimize [dc1-dc5|auto]`):** Actively probes TCP handshake timers to Telegram DCs (DC1–DC5) and tunes kernel routing tables and MSS clamping for optimal regional routing.

---

### 🗂️ Replication (Master-Slave Config Sync)

Keep multiple proxy servers in sync automatically. The master pushes config changes to all slaves via rsync+SSH on a configurable interval. Slaves receive `secrets.conf`, `upstreams.conf`, `instances.conf`, and `config.toml` — their own role settings and local state are never overwritten.

**Setup takes two commands:**

```bash
# On master — run wizard, select Master, add slave
mtproxymax replication setup

# On slave — run wizard, select Slave
mtproxymax replication setup
```

**How it works:**
- Master generates a self-contained sync script at `/opt/mtproxymax/mtproxymax-sync.sh`
- A systemd timer fires every N seconds (default: 60) and runs the sync
- On change — proxy container on slave is automatically restarted
- `settings.conf` and `replication.conf` are always excluded — slave role is never overwritten

```bash
mtproxymax replication status     # Show role, timer state, last sync
mtproxymax replication sync       # Trigger immediate sync
mtproxymax replication logs       # View sync log
mtproxymax replication test       # Test SSH connectivity to all slaves
mtproxymax replication promote    # Promote slave to master (failover)
```

**Roles:**

| Role | Description |
|------|-------------|
| **Master** | Pushes config to slaves on schedule |
| **Slave** | Receives config, read-only. Changes must be made on master |
| **Standalone** | Replication disabled (default) |

---

### 🔗 Proxy Chaining (Upstream Routing)

Route traffic through intermediate servers:

```bash
# Route 20% through Cloudflare WARP
mtproxymax upstream add warp socks5 127.0.0.1:40000 - - 20

# Route through a backup VPS
mtproxymax upstream add backup socks5 203.0.113.50:1080 user pass 80

# Hostnames are supported (resolved by the engine)
mtproxymax upstream add remote socks5 my-proxy.example.com:1080 user pass 50
```

Supports **SOCKS5** (with auth), **SOCKS4**, and **direct** routing with weight-based load balancing. Addresses can be IPs or hostnames.

<br>

#### 📖 Comprehensive Guide: How to Route MTProto Traffic through V2Ray, Xray, Sing-box, WARP, or Master DNS

<br>

Route your outgoing Telegram (`MTProto`) traffic through upstream proxy cores (V2Ray, Xray, Sing-box, 3X-UI panels, Cloudflare WARP, or SSH tunnels) to bypass IP filtering, avoid local datacenter blocks, or chain proxy connections.

#### 1️⃣ Architecture & How it Works
When an upstream proxy is configured, the `Telemt` engine intercepts user connections and forwards the upstream `MTProto` handshakes directly through your local/remote SOCKS5/SOCKS4 proxy instead of sending them directly from the server's public IP.

```text
┌─────────────────┐       MTProto        ┌──────────────────┐      SOCKS5 Tunnel     ┌───────────────────────┐       MTProto        ┌──────────────────┐
│ Telegram Client ├─────────────────────►│ MTProxyMax Core  ├───────────────────────►│ Local V2Ray/Xray Core │─────────────────────►│ Telegram Servers │
│   (App/Desktop) │    inbound :443      │ (Telemt Engine)  │     127.0.0.1:1080     │  (Outbound to Relay)  │  Bypasses IP Blocks  │ (149.154.xxx.xx) │
└─────────────────┘                      └──────────────────┘                        └───────────────────────┘                      └──────────────────┘
```

#### 2️⃣ Step-by-Step Setup

##### Step A: Create an Inbound SOCKS5 Listener on your Proxy Engine
Before `MTProxyMax` can forward traffic, your proxy core must listen on a local port (e.g., `1080` on `127.0.0.1`).

* **In V2Ray / Xray / Sing-box (`config.json`):**
  Add a `socks` protocol inbound alongside your existing inbound configurations:
  ```json
  {
    "inbounds": [
      {
        "port": 1080,
        "listen": "127.0.0.1",
        "protocol": "socks",
        "settings": {
          "auth": "noauth",
          "udp": true
        },
        "tag": "socks-inbound"
      }
    ]
  }
  ```
  *(If your V2Ray/Xray config routes specific tags to specific outbounds, make sure routing rules direct `"socks-inbound"` to your preferred relay outbound).*

* **In 3X-UI / X-UI Panels:**
  1. Go to **Inbounds** → Click **Add Inbound**.
  2. **Protocol:** Select `SOCKS`.
  3. **Listen IP:** Enter `127.0.0.1` (so it only accepts local traffic from MTProxyMax).
  4. **Port:** Enter `1080` (or any custom port).
  5. **Authentication:** Leave blank (or set a username/password if desired).
  6. Click **Create** and ensure the core restarts cleanly.

* **With Cloudflare WARP (`wireproxy` / `warp-cli`):**
  If running WARP locally on port `40000`, MTProxyMax can route directly into it: `127.0.0.1:40000`.

* **With SSH Tunneling (Remote Relay):**
  Create an encrypted local SOCKS5 tunnel pointing to a clean upstream VPS:
  ```bash
  ssh -f -N -D 127.0.0.1:1080 -o ServerAliveInterval=60 user@clean-vps-ip.example.com
  ```

##### Step B: Connect MTProxyMax to the Upstream Listener
Once your SOCKS5 port (`127.0.0.1:1080`) is ready, connect `MTProxyMax` to it using the CLI or the interactive terminal menu:

* **Method 1: Terminal CLI (Recommended)**
  ```bash
  # Command syntax:
  # mtproxymax upstream add <label> <socks5|socks4|direct> <host:port> [username] [password] [weight] [interface]
  
  # Example 1: Local unauthenticated SOCKS5 proxy (V2Ray / X-UI)
  mtproxymax upstream add v2ray-tunnel socks5 127.0.0.1:1080 "" "" 10

  # Example 2: Local authenticated SOCKS5 proxy
  mtproxymax upstream add secure-relay socks5 127.0.0.1:1080 myuser mypass 10

  # Example 3: Route 30% of traffic via WARP and 70% via direct IP (Load Balancing)
  mtproxymax upstream add direct-route direct - - - 70
  mtproxymax upstream add warp-route socks5 127.0.0.1:40000 "" "" 30
  ```

* **Method 2: Interactive TUI Menu**
  1. Run `mtproxymax` in your terminal.
  2. Press `[r]` to open **Upstream Proxy / Outbound Routing**.
  3. Select **Add Upstream**.
  4. Enter your label (`v2ray-tunnel`), type (`socks5`), and address (`127.0.0.1:1080`).

##### Step C: Verify & Test Connectivity
After adding an upstream, test live latency and check active routing chains:
```bash
# View all registered upstreams and their weights
mtproxymax upstream list

# Perform a real-time TCP/MTProto handshake test over the upstream
mtproxymax upstream test v2ray-tunnel
```

#### 3️⃣ Pro-Tips & Autonomous Health Watchdog
* **Autonomous Failover (`mtproxymax failover on`):** Enable our built-in watchdog! If your V2Ray/WARP upstream drops or experiences high packet loss, `MTProxyMax` will automatically detect the failure within 30 seconds and failover cleanly to backup upstreams or direct routing without dropping active user connections.
* **MasterDNS & Custom Resolvers:** If your upstream uses a custom DNS or MasterDNS configuration, MTProxyMax automatically uses `socks5h://` protocol internally when resolving remote Telegram datacenter IPs through your SOCKS5 chain, ensuring full compatibility with remote DNS resolvers.

</details>

<details>
<summary><b>📊 Traffic Monitoring, Geo-Blocking, Diagnostics, Engine Tuning, Backups &amp; Security</b></summary>

### 🚀 Performance, Diagnostics & Self-Healing Suite

- **Linux Kernel TCP BBR & Fast Open Booster (`mtproxymax tcp-boost on`):** Activates Google's TCP BBR congestion control algorithm and TCP Fast Open (`tfo=3`), doubling transfer speeds and eliminating packet-loss bottlenecks on international routes.
- **Dead Mobile Socket Keep-Alive Reaper (`mtproxymax tcp-clean on`):** Configures aggressive low-latency kernel keep-alive timers (`keepalive_time=300`, `intvl=15`), automatically detecting and purging orphaned mobile 4G/LTE sockets within 45 seconds.
- **Ultra-Low Latency Kernel Socket Booster (`mtproxymax socket-boost on`):** Expands listen backlog queues (`somaxconn=65535`) and optimizes buffer limits (`notsent_lowat=16384`) to eliminate packet bloat and reduce TCP handshake delays under burst concurrency.
- **Dynamic FakeTLS Record Padding & Jitter (`mtproxymax tls-pad auto`):** Randomizes certificate payload lengths between 1500 and 3800 bytes dynamically during periodic maintenance cycles, evading AI/ML statistical packet size analysis.
- **Active Probe Honeypot & Decoy Protection (`mtproxymax honeypot on`):** Engages kernel redirection posture so active censorship crawler bots without a valid MTProto secret are cleanly routed to your decoy cover domain.
- **Subscription Leak & Account Sharing Scanner (`mtproxymax leak-scan 3`):** Scans active connection tables to identify and flag subscription keys connecting from more than 3 distinct IP subnets simultaneously.
- **TLS Cover Domain Health & Verifier (`mtproxymax cert-check <domain>`):** Performs a deep SSL/TLS inspection of your FakeTLS cover domain (`PROXY_DOMAIN`), verifying HTTP status codes, expiration dates, and issuer chains to prevent ISP blocking.
- **One-Line VPS Cloner & Replication Bundle (`mtproxymax clone-link` / `bootstrap`):** Compresses your upstreams, tuning profiles, ad-tag, and templates into a secure Base64 string and outputs a single one-line command (`mtproxymax bootstrap <base64>`) that mirrors your server onto any new node in 5 seconds.
- **Emergency RAM & Socket Auto-Healer (`mtproxymax heal` / `auto-heal on`):** Reclaims dead OS pagecache, prunes orphaned `TIME_WAIT` sockets, and expands Netfilter conntrack headroom (`nf_conntrack_max=262144`) with **zero disruption to active proxy users**.
- **TCP Fast-Path Window Scaling & MTU Probing (`mtproxymax tcp-fastpath on`):** Enables RFC-compliant TCP window scaling, Selective Acknowledgments (SACK), and automatic Path MTU discovery to maximize throughput on variable-MTU international links.
- **Dynamic RAM Auto-Tuning (`mtproxymax ram-tune auto`):** Inspects total server physical memory and auto-calculates safe TCP read/write buffer ceilings and kernel `min_free_kbytes` thresholds, preventing OOM crashes on small VPS while unlocking full throughput on large servers.
- **Multi-Core IRQ Packet Spreading (`mtproxymax cpu-tune on`):** Distributes incoming encrypted packet processing across all available CPU cores via Linux Receive Packet Steering (RPS/RFS), with automatic containerization fallback detection for LXC/OpenVZ environments.
- **TCP BBRv3 Congestion Control & ECN Auto-Tuning (`mtproxymax bbr on`):** Activates Google's TCP BBRv3 congestion control (`bbr`), Fair Queueing (`fq`), Explicit Congestion Notification (`tcp_ecn=1`), and 16MB buffer expansion with container-resilient sysctl persistence.
- **Anti-DPI Packet Padding & Fingerprint Scrubbing (`mtproxymax shield on`):** Randomizes TCP MSS clamping (`1360`) across FORWARD, OUTPUT, and POSTROUTING chains while scrubbing FakeTLS packet size distributions to defeat GFW, TSPU, and TIC DPI heuristics.
- **Reverse-Proxy Cover Shield & Active Probe Defense (`mtproxymax cover-shield on`):** Engages an active scanner trapdoor that seamlessly forwards non-MTProto HTTP GET requests and invalid TLS handshakes directly to a fallback website (e.g., `https://cloudflare.com`) without resetting the TCP socket.

---

### 🩺 Diagnostic, Resiliency & TUI Dashboard Suite

- **Interactive Live Telemetry Dashboard (`mtproxymax live-diag`):** Real-time ASCII dashboard displaying rolling traffic graphs, CPU/RAM usage, active connection counts, and SYN shield tarpit interceptions.
- **Autonomous SNI Cover Domain Hunter (`mtproxymax auto-sni [on|off|status]`):** Automatically scans and benchmarks high-reputation TLS cover domains in your region to replace blocked SNIs without human intervention.
- **Autonomous Upstream Failover Watchdog (`mtproxymax failover [on|off|status]`):** Monitors upstream proxy health every minute and automatically switches upstreams or rotates backend IPs after 3 consecutive ping failures.
- **TLS Certificate Fingerprint Randomizer (`mtproxymax cert-shield [on|off|status]`):** Dynamically mutates TLS extension ordering, ALPN banners, and record padding intervals every 12 hours to evade statistical AI/ML packet inspection.
- **Customizable TUI Color Themes (`mtproxymax tui-theme [dark|matrix|cyan|classic]`):** Choose your preferred ASCII interface aesthetic — Cyberpunk Matrix Green, Electric Cyan, Dark Mode, or Classic Retro.

---

### 📊 Real-Time Traffic Monitoring

Prometheus metrics give you real per-user stats:

```bash
mtproxymax traffic       # Per-user breakdown
mtproxymax status        # Overview with connections count
```

- Bytes uploaded/downloaded per user
- Active connections per user
- Cumulative tracking across restarts

Cumulative counters only ever grow, so they cannot answer *"how much moved
today, and is that more or less than yesterday?"*. For that the Telegram bot
records a rolling history of 5-minute samples (see
[Traffic history](#traffic-history)) and reports **windowed** figures — 24h/7d/30d
totals, period-over-period change, peak and average rate, top talkers, and an
hourly sparkline — both in the periodic report and in the 📈 Traffic view.

The periodic report is activity-aware: with no traffic in the window it
collapses to a one-line heartbeat rather than repeating a dashboard of zeroes.

---

### 🌍 Geo-Blocking

```bash
mtproxymax geoblock add ir    # Block Iran
mtproxymax geoblock add cn    # Block China
mtproxymax geoblock list      # See blocked countries
```

IP-level CIDR blocklists enforced via iptables — traffic is dropped before reaching the proxy.

---

### ⚙️ Engine Management

```bash
mtproxymax engine status              # Current engine version
mtproxymax engine rebuild             # Force rebuild engine image
mtproxymax rebuild                    # Force rebuild from source
```

Engine updates are delivered through `mtproxymax update`. Pre-built multi-arch Docker images (amd64 + arm64) are pulled automatically. Source compilation is the automatic fallback.

---

### 🌐 Custom Telegram URLs (Restricted Regions)

For regions where `core.telegram.org` is blocked, the engine can fetch proxy configuration from a custom mirror:

```bash
mtproxymax tg-urls                                                    # Show current URLs
mtproxymax tg-urls set secret https://mirror.example.com/getProxySecret
mtproxymax tg-urls set config-v4 https://mirror.example.com/getProxyConfig
mtproxymax tg-urls set config-v6 https://mirror.example.com/getProxyConfigV6
mtproxymax tg-urls clear                                              # Reset to defaults
```

Also available in **TUI: Settings > [u] Custom Telegram URLs**.

---

### 🩺 Doctor & Diagnostics

Single command that checks everything — Docker, engine, port, metrics, TLS cert, secrets, disk space, Telegram bot:

```bash
mtproxymax doctor
```

More targeted checks:

```bash
mtproxymax port-check     # Test if port is reachable from outside
mtproxymax connections    # Live active connections per user
mtproxymax uptime         # One-line status (scriptable)
mtproxymax config         # Display current engine config
```

---

### 💾 Config Profiles

Save and restore entire configurations (settings + secrets + upstreams) as named snapshots. Useful for switching between stealth/debug/production setups:

```bash
mtproxymax profile save stealth       # Snapshot current config
mtproxymax profile list               # List saved profiles
mtproxymax profile load stealth       # Restore + auto-restart
mtproxymax profile delete stealth
```

---

### 🚨 Maintenance Mode & IP Banlist

**Maintenance mode** rejects new connections with TCP RST while keeping existing sessions alive. Perfect for graceful pre-restart announcements:

```bash
mtproxymax maintenance on          # Reject new clients
mtproxymax maintenance status      # Check current state
mtproxymax maintenance off         # Restore
```

**IP banlist** — block specific IPs/CIDRs at the firewall level (survives reboots):

```bash
mtproxymax ban 192.0.2.0/24        # Ban a subnet
mtproxymax ban 1.2.3.4              # Ban a single IP
mtproxymax bans                     # List all bans
mtproxymax unban 1.2.3.4            # Remove ban
```

Different from geo-blocking (which works by country). Both can run together.

---

### 💾 Encrypted Backups & Server Migration

**Encrypted backups** — AES-256-CBC with PBKDF2 key derivation (100k iterations). Password entered interactively, passed to openssl via environment variable (hidden from `ps aux`):

```bash
mtproxymax backup --encrypt                # Create (password prompt)
mtproxymax backup restore-encrypted file.tar.gz.enc
mtproxymax backup autoclean 30             # Delete backups older than 30 days
```

Set `BACKUP_RETENTION_DAYS` in settings.conf for automatic cleanup via the bot's sweep loop.

**Server migration** — pack everything into a tarball and transfer:

```bash
# On old server
mtproxymax migrate export                      # → /tmp/mtproxymax-migrate-YYYYMMDD-HHMMSS.tar.gz
scp /tmp/mtproxymax-migrate-*.tar.gz new-server:/tmp/

# On new server
mtproxymax migrate import /tmp/mtproxymax-migrate-*.tar.gz
# Auto-backs up current state first, then restarts
```

Includes: settings, secrets, upstreams, instances, tags, archives, banlist, profiles. Replication role is preserved per-server.

---

### ⚙️ Engine Tuning

Expose advanced engine parameters without editing raw TOML — changes are merged into the generated `config.toml` on every reload:

```bash
mtproxymax tune list                       # Show whitelisted params + current overrides
mtproxymax tune set fake_cert_len 4096     # Larger fake cert
mtproxymax tune set log_level debug        # Verbose logging
mtproxymax tune set mask_relay_timeout_ms 120000   # 2-minute mask relay timeout
mtproxymax tune clear log_level            # Revert one to default
mtproxymax tune clear all                  # Revert all
```

Whitelisted params are regex-validated on input. Invalid values are rejected. Also available in **TUI: Settings > [n] Engine tuning**.

#### Middle-End NAT address with policy routing

If Telegram traffic leaves through a VPN gateway while ordinary IP discovery uses
the server's WAN, ME key derivation may use the wrong public address. Persist the
actual IPv4 egress address and disable probing through the existing tuning commands:

```bash
mtproxymax tune set middle_proxy_nat_ip 203.0.113.10
mtproxymax tune set middle_proxy_nat_probe false
```

Replace the example with the public IPv4 address seen by Telegram. These overrides
are saved in `/opt/mtproxymax/tunings.conf` and reapplied when primary or additional
instance configs are generated. Each command can restart the running proxy. NAT
must also preserve the source TCP port for a direct ME connection; an IP override
alone cannot repair port translation or an unreachable route. With a compatible
SOCKS upstream, a valid public `BND.ADDR/BND.PORT` tuple supplies the ME endpoint.

Restore automatic engine behavior with:

```bash
mtproxymax tune clear middle_proxy_nat_ip
mtproxymax tune clear middle_proxy_nat_probe
```

---

### ✅ Verify & Audit

**`verify`** runs an end-to-end install check — Docker running, port bound, TLS handshake succeeds, domain reachable, Telegram API reachable, bot token valid:

```bash
mtproxymax verify
```

**`history`** shows an audit log of config changes (secret add/remove/rotate, domain changes, etc.) with timestamps:

```bash
mtproxymax history 100        # Last 100 events
```

**`speedtest`** measures outbound bandwidth and latency:

```bash
mtproxymax speedtest
```

**`digest`** displays an executive summary dashboard of uptime, sockets, traffic totals, and bot status:

```bash
mtproxymax digest
```

**`ping-dc`** benchmarks TCP handshake latency to global Telegram datacenters (DC1–DC5):

```bash
mtproxymax ping-dc
```

---

### 🐚 Bash Completion

Get tab-completion for all commands:

```bash
sudo mtproxymax completion > /etc/bash_completion.d/mtproxymax
source /etc/bash_completion.d/mtproxymax
# Now: mtproxymax <TAB> or mtproxymax secret <TAB> works
```

</details>

---

## 🤖 Telegram Bot (27 Commands)

Full proxy management from your phone. Setup takes 60 seconds:

```bash
mtproxymax telegram setup
```

The bot registers its commands with Telegram, so tapping the **`/` menu button** in
the chat lists everything you are allowed to run — no need to memorise them. The
menu is scoped to your role: everyone sees the public self-service commands, admins
see the Admin Control Plane, and superadmins additionally see `/mp_remove`,
`/mp_restart`, `/mp_update` and `/mp_lockdown`. The list is re-synced whenever the
bot service starts; to refresh it by hand use:

```bash
mtproxymax telegram sync-commands
```

<details>
<summary><b>📱 View All 27 Telegram Bot Commands &amp; Automatic Alerts</b></summary>

**Public self-service** — every user, including ones with no admin role:

| Command | Description |
|---------|-------------|
| `/start` | Self-service onboarding |
| `/my_status <label>` | Your data quota and expiry |
| `/redeem <code> [label]` | Redeem a voucher |
| `/voucher <code> [label]` | Alias for `/redeem` |
| `/support <message>` | Send a ticket to the admins |

**Admin Control Plane** (`admin` and above):
| Command | Description |
|---------|-------------|
| `/mp_status` | Proxy status, uptime, connections |
| `/mp_secrets` | List all users with active connections |
| `/mp_link` | Get proxy details + QR code image |
| `/mp_add <label>` | Add new user |
| `/mp_rotate <label>` | Generate new key for user |
| `/mp_enable <label>` | Re-enable disabled user |
| `/mp_disable <label>` | Temporarily disable user |
| `/mp_limits` | Show all user limits |
| `/mp_setlimit` | Set user limits |
| `/mp_traffic` | Per-user traffic breakdown |
| `/mp_upstreams` | List proxy chains |
| `/mp_health` | Run diagnostics |
| `/mp_digest` | View live executive health, posture, and traffic digest box |
| `/mp_broadcast <msg>` | Message every known bot user |
| `/mp_fleet` | Global federation fleet dashboard |
| `/mp_voucher create\|list` | Generate or list vouchers |
| `/reply <chat_id> <msg>` | Answer a support ticket |
| `/mp_help` | Show all commands |

**Superadmin only:**

| Command | Description |
|---------|-------------|
| `/mp_remove <label>` | Delete user (`/mp_revoke` is an alias, handled but not listed in the `/` menu) |
| `/mp_restart` | Restart proxy |
| `/mp_update` | Check for updates |
| `/mp_lockdown [on\|off]` | Toggle emergency panic lockdown defensive posture |

#### Inline menu buttons

Replies carry buttons, so most of the above is reachable by tapping rather than
typing. Tapping **👥 Users** opens a paginated list; tapping a user opens a card
showing its live connections, unique IPs, quota bar and expiry, with actions
attached. Tapping **📈 Traffic** opens the analytics view with 24h / 7d / 30d
windows.

Anything that destroys state is behind a confirmation step — the ⏸ Disable,
♻️ Rotate and 🗑 Remove buttons only *ask*; a second tap on **✅ Yes** performs
it. Nothing destructive is ever one mis-tap away.

The buttons you see are filtered by your role: a `reseller` gets the public
views only, and a button never grants more than typing the equivalent command
would.

#### Traffic history

The bot records rolling traffic samples under
`/opt/mtproxymax/relay_stats/history/` (5-minute samples, 7-day retention) and
uses them for the analytics view and the periodic report. Samples are stored as
**deltas**, so an engine restart or a traffic reset cannot corrupt a window.

History is separate from cumulative traffic totals: recording starts when the
history sampler is enabled and cannot reconstruct earlier daily usage from a
total. If all available samples are less than 24 hours old, the 24-hour, 7-day,
and 30-day windows can show the same traffic. A full 30-day window requires
`TELEGRAM_HISTORY_RETENTION_DAYS=30` (or higher) and 30 days of collected samples.

```bash
mtproxymax telegram history status   # sample counts, date range, retention
mtproxymax telegram history prune    # apply retention now
mtproxymax telegram history reset    # delete all recorded history
```

#### Report settings

| Setting | Default | Meaning |
|---------|---------|---------|
| `TELEGRAM_INTERVAL` | `6` | Hours between periodic reports |
| `TELEGRAM_REPORT_DETAIL` | `auto` | `auto` sends a full report only when there was traffic, otherwise a one-line heartbeat. `full` and `summary` force the two behaviours. |
| `TELEGRAM_HISTORY_ENABLED` | `true` | Record traffic samples |
| `TELEGRAM_HISTORY_INTERVAL_MIN` | `5` | Minutes between samples |
| `TELEGRAM_HISTORY_RETENTION_DAYS` | `7` | Days of history to keep |

#### 🎛 Running the proxy from buttons

Every command above also exists as a button, so day-to-day management needs no
typing. Send any command — or tap **🏠 Menu** on any reply — to open the hub:

| Section | What it covers |
|---------|----------------|
| 👥 **Users** | Paginated list → per-user card with live connections, traffic, quota bar, expiry, note and quota-reset day, plus link/QR, enable, disable, rotate and remove |
| 📊 **Per-user traffic** | What that user moved over the last 24h / 7d / 30d, with a 24-hour sparkline, beside their quota and expiry |
| ⚙️ **Manage** (per user) | Quota, connection cap, IP cap, expiry, monthly quota-reset day, note, ad-tag, and applying a saved limit template to that user |
| 🧩 **Templates** | Create, edit every field of, apply and delete limit templates |
| 📈 **Traffic** | Windowed totals (24h / 7d / 30d) with a sparkline, peak and average rate, and top talkers |
| 🖥 **Server** | Engine health, posture digest, upstreams, fleet, vouchers, updates |
| 🛠 **Tools** | Add user, broadcast, rotate-all, lockdown, restart, apply update |
| ⚙️ **Settings** | Port, domain, metrics port, report interval |

Limits are edited with preset buttons for the common values, plus a **✏️ Custom…**
prompt for anything else. Anything that affects live users — removing, rotating,
disabling, restarting, locking down — asks for confirmation first, and the
confirmation is the only path that performs the write.

**Typed input.** Adding a user, setting a custom limit, saving a template name,
broadcasting and writing a note all need text, which buttons cannot supply. Tapping
one of those sends a prompt; your next message is taken as the answer. The prompt is
always escapable: sending any `/command` cancels it, and so does the **❌ Cancel**
button. An unanswered prompt expires after five minutes.

**Automatic alerts & announcements:**
- 🚨 Emergency Lockdown activated → immediate posture alert
- 📢 System Broadcasts (`mtproxymax broadcast <msg>`) sent directly to admin chat
- ⏰ Proactive Expiry Alerts sent 7d, 3d, and 24h prior to account expiration
- 🔴 Proxy down → instant notification + auto-restart attempt
- 🟢 Proxy started → sends connection details + QR codes
- 📊 Periodic traffic reports at your chosen interval

</details>

---

## 📊 Comparison

### MTProxyMax vs Other Solutions

| Feature | **MTProxyMax v1.3** | **mtg v2** (Go) | **Official MTProxy** (C) | **Bash Installers** |
|---------|:-:|:-:|:-:|:-:|
| **Engine** | telemt 3.x (Rust) | mtg (Go) | MTProxy (C) | Various |
| **Shared Quota Pools (`pool`)** | ✅ | ❌ | ❌ | ❌ |
| **Weekend/Holiday Data Passes (`calendar`)** | ✅ | ❌ | ❌ | ❌ |
| **Autonomous Upstream Failover Watchdog** | ✅ (3x ping check) | ❌ | ❌ | ❌ |
| **Autonomous SNI Cover Hunter (`auto-sni`)** | ✅ | ❌ | ❌ | ❌ |
| **1-Click Emergency Evacuation (`evacuate`)** | ✅ (<5s bundle) | ❌ | ❌ | ❌ |
| **Multi-Channel JSON Webhooks** | ✅ (Discord/Slack/etc.) | ❌ | ❌ | ❌ |
| **Interactive Live Dashboard (`live-diag`)** | ✅ | ❌ | ❌ | ❌ |
| **Network Chaos Engineering (`chaos-test`)** | ✅ (Linux `tc netem`) | ❌ | ❌ | ❌ |
| **IP Reputation Clean-Score Inspector** | ✅ | ❌ | ❌ | ❌ |
| **FakeTLS V2** | ✅ | ✅ | ❌ (needs patches) | Varies |
| **Active DPI Forensics (`dpi-inspect`)** | ✅ (Score /100) | ❌ | ❌ | ❌ |
| **Self-Healing Cover Watchdog** | ✅ | ❌ | ❌ | ❌ |
| **Emergency Lockdown Switch** | ✅ | ❌ | ❌ | ❌ |
| **Kernel SYN Shield (Tarpit)** | ✅ (>15 SYN/5s) | ❌ | ❌ | ❌ |
| **Per-IP Bandwidth Shaping (QoS)** | ✅ (Linux `tc`) | ❌ | ❌ | ❌ |
| **Off-Peak Happy Hours** | ✅ | ❌ | ❌ | ❌ |
| **Multi-Port Pool Listeners** | ✅ (Kernel NAT) | ❌ | Multi-process | Varies |
| **Multi-Domain SNI Pools** | ✅ | ❌ | ❌ | ❌ |
| **TCP MSS Clamping** | ✅ | ❌ | ❌ | ❌ |
| **Layer-4 LB Exporter (HAProxy/Nginx)** | ✅ | ❌ | ❌ | ❌ |
| **Cloudflare Dynamic DNS (DDNS)** | ✅ | ❌ | ❌ | ❌ |
| **Configuration Snapshots** | ✅ | ❌ | ❌ | ❌ |
| **Traffic Masking** | ✅ | ✅ | ❌ | ❌ |
| **Multi-User Secrets** | ✅ (unlimited) | ❌ (1 secret) | Multi-secret | Usually 1 |
| **Per-User Limits** | ✅ (conns, IPs, quota, expiry) | ❌ | ❌ | ❌ |
| **Per-User Traffic Stats** | ✅ (Prometheus) | ❌ | ❌ | ❌ |
| **Telegram Bot** | ✅ (21 commands) | ❌ | ❌ | ❌ |
| **Interactive TUI** | ✅ | ❌ | ❌ | ❌ |
| **Proxy Chaining** | ✅ (SOCKS5/4, weighted) | ✅ (SOCKS5) | ❌ | ❌ |
| **Master-Slave Replication** | ✅ (rsync+SSH, systemd) | ❌ | ❌ | ❌ |
| **Geo-Blocking** | ✅ | IP allowlist/blocklist | ❌ | ❌ |
| **Ad-Tag Support** | ✅ | ❌ (removed in v2) | ✅ | Varies |
| **QR Code Generation** | ✅ | ❌ | ❌ | Some |
| **Auto-Recovery** | ✅ (with alerts) | ❌ | ❌ | ❌ |
| **Auto-Update** | ✅ | ❌ | ❌ | ❌ |
| **Docker** | ✅ (multi-arch) | ✅ | ❌ | Varies |
| **User Expiry Dates** | ✅ | ❌ | ❌ | ❌ |
| **Bandwidth Quotas** | ✅ | ❌ | ❌ | ❌ |
| **Device Limits** | ✅ | ❌ | ❌ | ❌ |
| **Tags & Templates** | ✅ | ❌ | ❌ | ❌ |
| **Encrypted Backups** | ✅ (AES-256) | ❌ | ❌ | ❌ |
| **Server Migration** | ✅ (tarball export/import) | ❌ | ❌ | ❌ |
| **Maintenance Mode** | ✅ (graceful RST) | ❌ | ❌ | ❌ |
| **Audit Log** | ✅ | ❌ | ❌ | ❌ |
| **Engine Tuning UI** | ✅ (whitelisted params) | ❌ | Raw files | ❌ |
| **Active Development** | ✅ | ✅ | Abandoned | Varies |

<details>
<summary><b>Why Not mtg?</b></summary>

[mtg](https://github.com/9seconds/mtg) is solid and minimal — by design. It's **"highly opinionated"** and intentionally barebones. Fine for a single-user fire-and-forget proxy.

But mtg v2 dropped ad-tag support, only supports one secret, has no user limits, no management interface, and no auto-recovery.

</details>

<details>
<summary><b>Why Not the Official MTProxy?</b></summary>

[Telegram's official MTProxy](https://github.com/TelegramMessenger/MTProxy) (C implementation) was **last updated in 2019**. No FakeTLS, no traffic masking, no per-user controls, manual compilation, no Docker.

</details>

<details>
<summary><b>Why Not a Simple Bash Installer?</b></summary>

Scripts like MTProtoProxyInstaller install a proxy and give you a link. That's it. No user management, no monitoring, no bot, no updates, no recovery.

MTProxyMax is not just an installer — it's a **management platform** that happens to install itself.

</details>

---

## 🏗️ Architecture

<details>
<summary><b>🧱 View Architecture Diagram &amp; Component Roles</b></summary>

```
Telegram Client
      │
      ▼
┌─────────────────────────┐
│  Your Server (port 443) │
│  ┌───────────────────┐  │
│  │  Docker Container  │  │
│  │  ┌─────────────┐  │  │
│  │  │   telemt     │  │  │  ← Rust/Tokio engine
│  │  │  (FakeTLS)   │  │  │
│  │  └──────┬──────┘  │  │
│  └─────────┼─────────┘  │
│            │             │
│     ┌──────┴──────┐     │
│     ▼             ▼     │
│  Direct      SOCKS5     │  ← Upstream routing
│  routing     chaining   │
└─────────┬───────────────┘
          │
          ▼
   Telegram Servers

Master-Slave Replication (optional):

  Master Server              Slave Server(s)
  ┌──────────────┐           ┌──────────────┐
  │ mtproxymax   │──rsync──▶ │ mtproxymax   │
  │ (systemd     │   +SSH    │ (receives    │
  │  timer 60s)  │           │  config)     │
  └──────────────┘           └──────────────┘
```

| Component | Role |
|-----------|------|
| **mtproxymax.sh** | Single bash script: CLI, TUI, config manager |
| **telemt** | Rust MTProto engine running inside Docker |
| **Telegram bot service** | Independent service polling Bot API (systemd or OpenRC) |
| **Replication sync service** | systemd timer pushing config to slave servers |
| **Prometheus endpoint** | `/metrics` on port 9090 (localhost only) |

</details>

---

## 📖 CLI Reference

<details>
<summary><b>Proxy Management</b></summary>

```bash
mtproxymax install              # Run installation wizard
mtproxymax uninstall            # Remove everything
mtproxymax start                # Start proxy
mtproxymax stop                 # Stop proxy
mtproxymax restart              # Restart proxy
mtproxymax status               # Show proxy status
mtproxymax digest               # Executive summary report
mtproxymax ping-dc              # Telegram DC latency benchmark
mtproxymax menu                 # Open interactive TUI
```

**Prepare a new Telemt WEB endpoint**

From an installed MTProxyMax instance, use **[w] WEB Proxy → Prepare a new WEB endpoint** or run the command below with your domain and addresses.

~~~bash
sudo mtproxymax web prepare proxy.example.com PUBLIC_IP 127.0.0.1 127.0.0.1 http://127.0.0.1:18081 web-user --base-path /telegram/web
~~~

The default carrier is HTTPS and the default path is the domain root. Use `--carrier websocket` to request WebSocket explicitly, and `--port` to change the private Telemt listener port. The command writes a private candidate `config.toml`, `link.txt`, and reverse-proxy fragments. Applying the candidate requires an HTTPS frontend with a certificate for the public domain and a planned Telemt restart.

- **NGINX** — include `nginx-http.conf` once inside `http` and `nginx-server.conf` in the matching HTTPS `server`. Place the path location before broader regex locations and check for conflicting `^~` prefixes. Validate with `nginx -t`.
- **Caddy 2.8+** — import `caddy-site.conf` inside the HTTPS site for the public domain. Preserve the path if the site already has routing or rewrite rules. Validate with `caddy validate --config /path/to/Caddyfile --adapter caddyfile`.
- **HAProxy** — insert `haproxy-frontend.cfg` into the existing HTTP-mode HTTPS frontend before broader backend rules and append `haproxy-backend.cfg` as a backend section. Keep `option forwardfor` out of this frontend, backend, and their inherited defaults so only the explicit header is sent. If other backends need that option, configure it there. Validate with `haproxy -c -f /path/to/haproxy.cfg`.

These fragments assume the TLS frontend receives direct client connections. Keep the Telemt HTTP listener private and use the correct trusted frontend IP. Check for access or debug logs that record WEB query strings or WebSocket headers before use.

</details>

<details>
<summary><b>Telemt WEB Users</b></summary>

For an existing Telemt WEB endpoint, inspect it with `web status` and adopt it with `web import` first. Use an exact domain with `web add` when more than one WEB endpoint is configured.

```bash
sudo mtproxymax web users
sudo mtproxymax web add <user> [domain]
sudo mtproxymax web info <user>
sudo mtproxymax web link <user>
sudo mtproxymax web enable <user>
sudo mtproxymax web disable <user>
sudo mtproxymax web setlimit <user> <quota|ips|expires> <value>
sudo mtproxymax web rotate <user>
sudo mtproxymax web remove <user>
```

Rotation issues a new key for the same endpoint. Removal deletes the user's WEB profiles and access entry. The Telegram bot exposes these controls, links and QR codes in **Users → WEB** in the superadmin's private chat. The `mtproxymax traffic` report includes imported WEB users.

With managed WEB state present, `backup` and `migrate export` validate and capture the import snapshot, the live Telemt configuration, and any native secret file together. WEB archives include SHA-256 checksums for these files. Install `flock` and a Python TOML reader (Python 3.11+ or `tomli`) for managed WEB backup. Archives contain active credentials and keys from the import snapshot.

WEB restore and migration verify the archive's SHA-256 manifest before applying changes. Use archives from trusted sources. If an older WEB archive lacks the manifest, create a fresh backup on the source host. Restoring a native-only archive over managed WEB state is refused.

</details>

<details>
<summary><b>User Secrets</b></summary>

**Core operations:**
```bash
mtproxymax secret add <label>           # Add user (optional: --template <name>)
mtproxymax secret remove <label>        # Remove user (supports --dry-run)
mtproxymax secret list                  # List all users
mtproxymax secret list --tag <tag>      # Filter list by tag
mtproxymax secret list --csv            # Output as CSV for spreadsheets
mtproxymax secret info <label>          # Full detail view (limits, traffic, link, QR)
mtproxymax secret search <query>        # Find secrets by label or notes
mtproxymax secret rotate <label>        # New key, same label
mtproxymax secret rotate --all          # Bulk rotate (supports --dry-run)
mtproxymax secret clone <src> <new>     # Duplicate with all limits
mtproxymax secret rename <old> <new>    # Rename a secret
mtproxymax secret enable <label>        # Re-enable user
mtproxymax secret disable <label>       # Temporarily disable
mtproxymax secret disable-expired       # Disable all expired secrets
mtproxymax secret link [label]          # Show proxy link
mtproxymax secret qr [label]            # Show QR code
mtproxymax secret generate-links [txt|html]  # Bulk export all links
mtproxymax secret sub                   # Base64 subscription link feed
mtproxymax secret export-json           # Export users as clean JSON
mtproxymax secret purge-disabled        # Permanently purge disabled/expired
mtproxymax secret rename-prefix <o> <n> # Bulk rename matching prefix
mtproxymax secret note <label> [text]   # Attach notes/description
mtproxymax secret logs <label> [lines]  # Per-user activity log
mtproxymax secret adtag <label> <tag|clear> # Per-secret Telegram ad-tag
```

**Limits & Quotas:**
```bash
mtproxymax secret setlimit <label> <type> <value>          # Set individual limit
mtproxymax secret setlimits <label> <conns> <ips> <quota> [expires]  # Set all limits
mtproxymax secret extend <label> <days>   # Extend one secret's expiry
mtproxymax secret bulk-extend <days>      # Extend all secrets' expiry
mtproxymax secret quota-reset <label> <day|off>  # Monthly quota reset on day N
mtproxymax secret reset-traffic <label|all>      # Reset traffic counters
```

**Tags & Templates:**
```bash
mtproxymax secret tag <label> <tag1,tag2>  # Assign tags to a secret
mtproxymax secret untag <label>            # Clear all tags
mtproxymax secret tags [label]             # Show all tags or for one secret
mtproxymax template save <name> <conns> <ips> <quota> [expires] [notes]
mtproxymax template list                   # List saved templates
mtproxymax template apply <name> <label>   # Apply template to existing secret
mtproxymax template delete <name>
mtproxymax secret add alice --template premium  # Add with preset limits
```

**Organization & Lifecycle:**
```bash
mtproxymax secret sort [traffic|conns|date|name]  # Reorder the list
mtproxymax secret top [traffic|conns] [N]  # Top N users (default 5)
mtproxymax secret stats                 # Compact per-user overview
mtproxymax secret archive <label>       # Soft-delete (restorable)
mtproxymax secret unarchive <label>     # Restore from archive
mtproxymax secret archives              # List archived secrets
mtproxymax secret export > file.csv     # Export to CSV
mtproxymax secret import file.csv       # Import from CSV
mtproxymax secret add-batch <l1> <l2> ...     # Add many at once
mtproxymax secret remove-batch <l1> <l2> ...  # Remove many at once
mtproxymax auto-rotate [N|off]          # Global policy: auto-rotate older than N days
```

</details>

<details>
<summary><b>Configuration</b></summary>

```bash
mtproxymax port [get|<number>]          # Get/set proxy port
mtproxymax ip [get|auto|<address>]      # Get/set custom IP for proxy links
mtproxymax domain [get|clear|<host>]    # Get/set FakeTLS domain
mtproxymax mask-backend [host:port]     # Set mask backend for non-proxy traffic
mtproxymax mask-relay-bytes [N|0|clear] # Max bytes per dir on mask relay (0=unlimited)
mtproxymax tg-urls [get|set <field> <url>|clear]  # Custom Telegram infra URLs
mtproxymax adtag set <hex>              # Set ad-tag
mtproxymax adtag remove                 # Remove ad-tag
mtproxymax config                       # Show current engine config
```

**Engine Tuning (advanced):**
```bash
mtproxymax tune list                    # Show whitelisted tunable params + current values
mtproxymax tune get <param>             # Show current value
mtproxymax tune set <param> <value>     # Set a tunable (e.g. fake_cert_len, mask_relay_timeout_ms, log_level)
mtproxymax tune clear <param|all>       # Clear one or all tunings
```

Tunings are applied via sed post-processing on the generated config.toml — no TOML duplicate-key issues. Whitelisted params include: `fake_cert_len`, `client_handshake`, `tg_connect`, `client_keepalive`, `client_ack`, `replay_check_len`, `replay_window_secs`, `ignore_time_skew`, `listen_backlog`, `max_connections`, `accept_permit_timeout_ms`, `prefer_ipv6`, `fast_mode`, `log_level`, `mask_relay_timeout_ms`, `mask_relay_idle_timeout_ms`.

</details>

<details>
<summary><b>Profiles</b></summary>

```bash
mtproxymax profile save <name>          # Snapshot current config
mtproxymax profile load <name>          # Restore profile (auto-restarts)
mtproxymax profile list                 # List all saved profiles
mtproxymax profile delete <name>        # Delete a profile
```

</details>

<details>
<summary><b>Backup, Restore & Migration</b></summary>

```bash
# Regular (unencrypted) backups
mtproxymax backup                       # Create a timestamped backup
mtproxymax restore <file>               # Restore from a backup file
mtproxymax backups                      # List available backups
mtproxymax backup autoclean [days]      # Delete backups older than N days

# Encrypted backups (AES-256 + PBKDF2)
mtproxymax backup --encrypt             # Create encrypted backup (password prompt)
mtproxymax backup restore-encrypted <file>  # Restore encrypted backup
# Or: mtproxymax restore --encrypted <file>

# Server migration (tarball-based — all settings, secrets, tags, bans, archives, profiles)
mtproxymax migrate export [file]        # Export all state to a tarball
mtproxymax migrate import <file>        # Import state from a tarball (auto-backs up current first)
```

The migrate workflow is perfect for server pivots: run `migrate export` on the old server, `scp` the tarball, run `migrate import` on the new server. Replication config is preserved per-role.

</details>

<details>
<summary><b>Notifications & Bot</b></summary>

```bash
mtproxymax notify <message>             # Send custom message via Telegram bot
mtproxymax telegram setup               # Interactive bot setup
mtproxymax telegram status              # Show bot status
mtproxymax telegram test                # Send test message
mtproxymax telegram interval <hours>    # Change report interval (1-168h)
mtproxymax telegram label <name>        # Change server label in notifications
mtproxymax telegram alerts <on|off>     # Enable/disable down/recovery alerts
mtproxymax telegram disable             # Disable bot
mtproxymax telegram remove              # Remove bot completely
```

</details>

<details>
<summary><b>Periodic Maintenance</b></summary>

```bash
mtproxymax sweep                        # Run all periodic tasks (called by bot loop every 5 min)
mtproxymax auto-rotate [N|off]          # Auto-rotate secrets older than N days
# Monthly quota reset is per-secret: see `secret quota-reset` in User Secrets
```

Periodic tasks run automatically via the Telegram bot daemon's 5-min loop when installed. Can be triggered manually via `sweep` or scheduled via cron.

</details>

<details>
<summary><b>Polish & Completion</b></summary>

```bash
mtproxymax completion                   # Emit bash tab-completion script
mtproxymax changelog                    # Show GitHub release notes since installed version

# Install bash completion (root):
sudo mtproxymax completion > /etc/bash_completion.d/mtproxymax
# Or in your shell:
eval "$(mtproxymax completion)"
```

</details>

<details>
<summary><b>Replication</b></summary>

```bash
mtproxymax replication setup            # Interactive wizard (master/slave/standalone)
mtproxymax replication status           # Role, timer state, last sync, slave list
mtproxymax replication add <host> [port] [label]   # Register a slave server
mtproxymax replication remove <host_or_label>      # Remove a slave
mtproxymax replication list             # List all slaves
mtproxymax replication enable           # Enable sync timer
mtproxymax replication disable          # Disable sync timer
mtproxymax replication sync             # Trigger immediate sync
mtproxymax replication test [host]      # Test SSH connectivity to slave(s)
mtproxymax replication logs             # Show sync log
mtproxymax replication reset            # Remove all replication config
mtproxymax replication promote          # Promote slave to master (failover)
```

</details>

<details>
<summary><b>Enterprise Commercial & Shield Suite</b></summary>

```bash
mtproxymax voucher create <cnt> <qta> <dys> # Generate batch voucher codes
mtproxymax voucher list [active|all]        # List vouchers and redemption status
mtproxymax voucher revoke <code>            # Revoke a voucher code
mtproxymax voucher redeem <code> [label]    # Redeem voucher code locally
mtproxymax admin add <chat_id> <role>       # Add role-based Telegram admin (superadmin/reseller)
mtproxymax admin remove <chat_id>           # Remove role-based Telegram admin
mtproxymax admin list                       # List configured Telegram admins
mtproxymax portal [enable|disable|port|generate|serve|stop|status] # Manage Self-Service Portal v2
mtproxymax webui [start|stop|status|token]  # Manage Token-Protected Admin Web UI
mtproxymax scanner-shield [enable|disable]  # Manage Automated Shodan/Censys Threat Shield
```

</details>

<details>
<summary><b>Security & Routing</b></summary>

**Geo-Blocking:**
```bash
mtproxymax geoblock add <CC>            # Block country
mtproxymax geoblock remove <CC>         # Unblock country
mtproxymax geoblock list                # List blocked countries
```

**IP Banlist:**
```bash
mtproxymax ban <ip|cidr>                # Ban a specific IP/CIDR (iptables, survives reboots)
mtproxymax unban <ip|cidr>              # Remove ban
mtproxymax bans                         # List banned IPs
```

**Maintenance Mode:**
```bash
mtproxymax maintenance on               # Reject new connections gracefully (RST), keep existing alive
mtproxymax maintenance off              # Restore normal operation
mtproxymax maintenance status           # Check current state
```

**Upstream Routing:**
```bash
mtproxymax upstream list                # List upstreams
mtproxymax upstream add <name> <type> <host:port> [user] [pass] [weight]
mtproxymax upstream remove <name>       # Remove upstream
mtproxymax upstream test <name>         # Test connectivity
mtproxymax sni-policy [mask|drop]       # Unknown SNI action (mask=permissive, drop=strict)
```

</details>

<details>
<summary><b>Next-Gen Anti-DPI, QoS & DevOps Suite</b></summary>

**Anti-DPI & Posture Hardening:**
```bash
mtproxymax syn-shield [on|off|status]   # Toggle Kernel SYN Shield (>15 SYN/5s tarpit)
mtproxymax shield [on|off|status]       # Toggle Anti-DPI Packet Padding Shield
mtproxymax cover-shield [on|off|target] # Toggle Reverse-Proxy Cover Shield (Active Probe Defense)
mtproxymax bbr [on|off|status]          # Toggle TCP BBRv3 Congestion Control & ECN tuning
mtproxymax stealth [ultra|normal|status] # Hot-swap engine replay window and cache size
mtproxymax clamp-mss [on|off|status]    # Align TCP MSS to PMTU preventing packet drops
mtproxymax client-mss [status|off|tspu] # Telemt client-side MSS (off=max speed, tspu=DPI evasion)
mtproxymax domain-pool [add|remove|list] # Manage multi-domain SNI rotation pool
mtproxymax port-pool [add|remove|list]  # Listen on multi-port fallback pool via kernel NAT
mtproxymax lockdown [on|off|status]     # Engage emergency panic defense posture
```

**Forensics & Watchdogs:**
```bash
mtproxymax dpi-inspect                  # Run active 5-point Anti-DPI readiness scan (/100 score)
mtproxymax cover-watchdog [test|auto]   # Probe cover domain pool & auto-rotate on censorship
mtproxymax abuse-watch                  # Scan users for abnormal bandwidth spikes (>50GB/day)
```

**Bandwidth Shaping & Quotas:**
```bash
mtproxymax qos [set <mbps>|off|status]  # Linux tc token bucket per-IP bandwidth limiter
mtproxymax happy-hours [set <win>|off]  # Define off-peak unmetered traffic windows
mtproxymax notify-expiry                # Trigger proactive Telegram reminders (7d, 3d, 24h)
mtproxymax broadcast <message>          # Send system announcement via Telegram bot
```

**DevOps & Clustering Automation:**
```bash
mtproxymax export-lb [haproxy|nginx]    # Generate Layer-4 TCP load balancer config snippets
mtproxymax ddns [set|run|status|off]    # Manage Cloudflare Dynamic DNS public IP updater
mtproxymax diag-dump                    # Create full forensic diagnostic bundle (.tar.gz)
mtproxymax snapshot [create|restore|list] # Manage point-in-time configuration tarballs
```

**Operations, Briefings & Onboarding Suite:**
```bash
mtproxymax backup send-tg [file]        # Push backup archive directly to Telegram bot chat
mtproxymax daily-report [on|off|run]    # Schedule automated morning executive briefing
mtproxymax ssh-shield [on|off|status]   # Enable fail2ban SSH brute-force intrusion shield
mtproxymax net-grade                    # Benchmark international routing & calculate A+/A/B/C grade
mtproxymax onboard [label]              # Interactive step-by-step user onboarding wizard
```

**Performance, Diagnostics & Self-Healing Suite:**
```bash
mtproxymax tcp-boost [on|off|status]    # Activate Linux Kernel TCP BBR & Fast Open booster
mtproxymax tcp-clean [on|off|status]    # Activate aggressive keep-alive dead mobile socket reaper
mtproxymax socket-boost [on|off]        # Apply ultra-low latency kernel socket queue expansion
mtproxymax tls-pad [auto|off|rotate]    # Dynamic FakeTLS certificate length jitter & randomization
mtproxymax honeypot [on|off|status]     # Enable active probe decoy redirection & protection
mtproxymax leak-scan [thresh]           # Detect multi-IP subscription sharing anomalies
mtproxymax cert-check [domain]          # Inspect cover domain SSL/TLS certificate health
mtproxymax clone-link                   # Export one-line Base64 server replication bundle
mtproxymax bootstrap <base64>           # Deploy cloned config bundle on a fresh node
mtproxymax heal                         # Run emergency RAM & dead socket cleanup immediately
mtproxymax auto-heal [on|off|status]    # Enable background automated RAM/socket self-healer
mtproxymax tcp-fastpath [on|off]        # TCP window scaling, SACK & path MTU probing optimizer
mtproxymax ram-tune [auto|off]          # Auto-detect RAM & apply optimal TCP memory buffers
mtproxymax resources [status|clear|set] # Configure or reset container CPU/memory limits
mtproxymax port-hop [add|remove|list]   # Dynamic multi-port NAT range redirection
mtproxymax cpu-tune [on|off|status]     # Multi-core IRQ packet spreading (RPS/RFS)
mtproxymax eco-mode [on|off|status]     # Lightweight RAM & TCP kernel tuning for micro-servers
mtproxymax decoy [set|clear|status]     # Active probe decoy routing to fallback URL/honeypot
mtproxymax geofence [add|remove|list]   # Country-level CIDR firewall blocking/allowing
mtproxymax chaos-test [action]          # Simulate latency/loss/disconnects for resilience testing
mtproxymax ip-score [ip|self]           # Check proxy IP against global blacklists & censorship feeds
mtproxymax pool [create|add|remove|list]# Shared Quota Pools for teams & organizations
mtproxymax calendar [action]            # Weekend & holiday unmetered free data passes
mtproxymax expire-action [action]       # Custom expiry policies (disable, delete, archive)
mtproxymax top-users [metric]           # Live interactive leaderboard ranking users
mtproxymax traffic-alert [action]       # Automated high-velocity burst anomaly alerts
mtproxymax evacuate [ip|bundle]         # 1-Click emergency server migration & data bundle
mtproxymax webhook [add|remove|list]    # Multi-channel JSON alerts for Discord/Slack/DingTalk
mtproxymax qr-sheet [export|pdf]        # Printable QR code onboarding sheet generator
mtproxymax export-report [format]       # Executive monthly audit & billing report generator
mtproxymax dc-optimize [dc|auto]        # Telegram Datacenter route & latency optimizer
mtproxymax live-diag                    # Interactive real-time ASCII telemetry dashboard
mtproxymax auto-sni [on|off|status]     # Autonomous SNI cover domain hunter & benchmark
mtproxymax failover [on|off|status]     # Autonomous upstream failover & DNS health watchdog
mtproxymax cert-shield [on|off|status]  # TLS certificate fingerprint randomizer
mtproxymax tui-theme [theme]            # Switch TUI color themes (dark, matrix, cyan, classic)
```

</details>

<details>
<summary><b>Monitoring</b></summary>

```bash
mtproxymax traffic                      # Per-user traffic breakdown and server total
mtproxymax traffic reset-all [-y]       # Reset both server-wide total and all user counters
mtproxymax traffic reset-users          # Reset all per-user traffic counters
mtproxymax traffic reset-global [-y]    # Reset server-wide total counter only
mtproxymax connections                  # Live active connections per user
mtproxymax metrics                      # Engine metrics dashboard
mtproxymax metrics live [seconds]       # Auto-refresh metrics (default: 5s)
mtproxymax logs                         # Stream live logs
mtproxymax health                       # Quick health check
mtproxymax doctor                       # Comprehensive diagnostics (port, TLS, secrets, disk, bot)
mtproxymax upload-test                  # Audit proxy upload mechanisms, socket write buffers & DC egress
mtproxymax verify                       # End-to-end install check (port, TLS, Telegram API, metrics)
mtproxymax port-check                   # Test if proxy port is reachable from outside
mtproxymax speedtest                    # Outbound bandwidth/latency test from server
mtproxymax uptime                       # One-line status (scriptable)
mtproxymax status [--json]              # Proxy status (JSON for monitoring integrations)
mtproxymax info                         # Comprehensive server overview (OS, IPv4/IPv6, users, services)
mtproxymax history [lines]              # Audit log of config changes
```

</details>

<details>
<summary><b>Engine & Updates</b></summary>

```bash
mtproxymax engine status                # Show current engine version
mtproxymax engine rebuild               # Force rebuild engine image
mtproxymax rebuild                      # Force rebuild from source
mtproxymax update                       # Check for script + engine updates
```

</details>

---

## 💻 System Requirements

| Requirement | Details |
|-------------|---------|
| **OS** | Ubuntu, Debian, CentOS, RHEL, Fedora, Rocky, AlmaLinux, Alpine |
| **Docker** | Auto-installed if not present |
| **RAM** | 256MB minimum |
| **Access** | Root required |
| **Bash** | 4.2+ |

---

## 📁 Configuration Files

<details>
<summary><b>📂 View All Configuration &amp; Data File Paths</b></summary>

| File | Purpose |
|------|---------|
| `/opt/mtproxymax/settings.conf` | Proxy settings (port, domain, limits, tunings prefs) |
| `/opt/mtproxymax/secrets.conf` | User keys, limits, expiry dates |
| `/opt/mtproxymax/secrets_archive.conf` | Archived secrets (soft-deleted, restorable) |
| `/opt/mtproxymax/secrets_tags.conf` | User tags (label → comma-separated tags) |
| `/opt/mtproxymax/secrets_quota_reset.conf` | Per-secret monthly quota reset days |
| `/opt/mtproxymax/templates.conf` | Reusable limit templates |
| `/opt/mtproxymax/tunings.conf` | Engine parameter overrides (from `tune set`) |
| `/opt/mtproxymax/banlist.conf` | Banned IPs/CIDRs (iptables-backed) |
| `/opt/mtproxymax/upstreams.conf` | Upstream routing rules |
| `/opt/mtproxymax/instances.conf` | Multi-port instance config |
| `/opt/mtproxymax/profiles/` | Saved config profiles (named snapshots) |
| `/opt/mtproxymax/audit.log` | Config change history |
| `/opt/mtproxymax/connection.log` | Per-user activity log |
| `/opt/mtproxymax/mtproxy/config.toml` | Generated telemt engine config |
| `/opt/mtproxymax/pools.conf` | Shared Quota Pools definitions and membership tracking |
| `/opt/mtproxymax/calendar.conf` | Weekend and holiday dynamic scheduling rules |
| `/opt/mtproxymax/webhooks.conf` | Multi-channel webhook endpoint URLs |
| `/opt/mtproxymax/geofence.conf` | Country-level geo-fencing rules and CIDR cache |
| `/opt/mtproxymax/decoy.conf` | Active probe decoy routing and honeypot fallback targets |
| `/opt/mtproxymax/failover.conf` | Autonomous upstream failover status and check policies |
| `/opt/mtproxymax/eco_mode.conf` | Lightweight memory conservation mode status |
| `/opt/mtproxymax/backups/` | Automatic backups (auto-cleaned via `BACKUP_RETENTION_DAYS`) |

</details>

---

## 📋 Changelog

### v1.5-LTS — Telemt 3.5.17, Admin Web UI, Portal v2, Telemt WEB Proxy & Full-Codebase Hardening

- **Admin Web UI (`mtproxymax webui`) & Reporting Overhaul:**
  - Added self-contained Python 3 **Admin Web UI** (`127.0.0.1:8440` default, constant-time `X-MTProxyMax-Token` auth) with unified MTProto + Telemt WEB user tables, search/filter, user lifecycle controls, WEB status viewer, `audit.log` tail, and one-click HTML/CSV exports.
  - Fixed `export-report html` literal `$(date)` heredoc bug, added HTML escaping and KPI/quota progress cards, fixed `qr-sheet` raw secret formatting via `build_faketls_secret()`, and expanded TUI `[w] WEB Proxy` menu (`show_web_menu`).
- **Decoupled Self-Service Portal v2 (`mtproxymax portal`):**
  - Replaced cleartext `data.json` roster with zero-enumeration `u/<sha256>.json` lookups + directory index guard, pure-JS HTTP-compatible SHA-256, `tg://webproxy` Telemt WEB support, `#<token>` URL prefill, Copy Link/QR UI, PID-tracked `portal stop`, and bash completion.
- **Telemt WEB Proxy Lifecycle, Backups & Rollback ([#166](https://github.com/SamNet-dev/MTProxyMax/issues/166), [#167](https://github.com/SamNet-dev/MTProxyMax/pull/167), [#168](https://github.com/SamNet-dev/MTProxyMax/pull/168), [#169](https://github.com/SamNet-dev/MTProxyMax/pull/169), [#170](https://github.com/SamNet-dev/MTProxyMax/pull/170)):**
  - **Discovery & Import (#167):** Added `web status`, `web import [--dry-run]`, and 3-way TOML merge (`.web-import.json`) preserving existing WEB listeners, routes, credentials, and permissions across config regenerations under `.config.lock`.
  - **User & Bot Controls (#168):** Added full `web` CLI (`users`, `add`, `link`, `info`, `enable|disable`, `setlimit`, `rotate`, `remove`), daemon traffic accounting, and Telegram bot **Users → 🌐 WEB** controls.
  - **Endpoint Provisioning (#169):** Added `web prepare` (`https` default carrier, `--port`, `--base-path`) plus validated NGINX, Caddy 2.8+, and HAProxy reverse-proxy snippets.
  - **Verified WEB Backups & Rollback (#170):** Preserved WEB state in `backup`/`restore` and `migrate`, computed SHA-256 verification checksums (`tar.gz.sha256`) & pre-restore snapshots with automatic rollback on extraction/checksum/post-check failure, and fixed same-second backup collision bugs.
- **Telemt Engine Upgrades (`3.5.14` → `3.5.16` → `3.5.17`) & Build Hardening ([#157](https://github.com/SamNet-dev/MTProxyMax/pull/157), [#162](https://github.com/SamNet-dev/MTProxyMax/issues/162), [#165](https://github.com/SamNet-dev/MTProxyMax/pull/165)):**
  - Upgraded core Rust engine through `3.5.14` (ME pool/writer starvation fix #949, conntrack recovery, replay-safe downlink), `3.5.16` (retry jitter, RPC ping-pong validation, stalled ME relay fix #879, dual-stack metrics allowlist #849), to **3.5.17** (`66708d2`, clean short tag layout `3.5.17-66708d2`, JSON API capabilities/schema, dry-run validation, scoped DNS overrides, access policy deny rules).
  - Removed unsafe `:latest` registry relabeling (#157), fixed POSIX `dash` Dockerfile `printf '%.7s'` substitution (#162/#165), preserved running proxy containers on failed builds, and added concurrency cancellation to `build-engine.yml`.
- **Network, Diagnostics, Traffic & Telegram Bot Fixes ([#158](https://github.com/SamNet-dev/MTProxyMax/pull/158), [#159](https://github.com/SamNet-dev/MTProxyMax/issues/159), [#160](https://github.com/SamNet-dev/MTProxyMax/issues/160), [#161](https://github.com/SamNet-dev/MTProxyMax/issues/161), [#163](https://github.com/SamNet-dev/MTProxyMax/issues/163)):**
  - Persisted `middle_proxy_nat_ip` and `middle_proxy_nat_probe` through config regenerations (#158).
  - Added `traffic reset-all` and `traffic reset-users` aliases for daily monitoring (#159).
  - Restored Telegram bot confirmation callback routing (#160), user link generation + accompanying URL with QR (#161), and `_fetch_metrics` resolution in `upload-test` (#163).
- **Full-Codebase Audit Hardening & 4-Suite CI:** Resolved edge cases across core/locking, secrets, portal, webui, telegram, replication, `clamp-mss`/`dpi-inspect` `grep -c` handling, `evacuate` archive guards & SSH TOFU (`accept-new`), `_save_traffic_locked` mktemp checks, and expanded automated regression coverage (`4` dedicated bash suites across an 8-job Debian/Alpine/Ubuntu/Fedora matrix).

### v1.4.2-LTS — Telemt 3.5.9, Safe Self-Healing & Alpine Matrix CI

- **Telemt Engine 3.5.9 / 3.5.8:** Multi-call firewall binary `argv[0]` support (`xtables-nft-multi`), transactional conntrack reconciler with rollback, fenced ME lifecycle, per-incarnation user admission authority, and `direct_relay_buffer_budget_max_bytes` / `conntrack_control` tunables.
- **Self-Healing & Portability ([#146](https://github.com/SamNet-dev/MTProxyMax/pull/146)–[#156](https://github.com/SamNet-dev/MTProxyMax/pull/156)):** Non-destructive retryable `run_heal` liveness probes (#152), BusyBox FD `flock` locking & 100% green Alpine Linux support (#146), atomic voucher state transitions & aliases (#155/#156), `SIGPIPE` pipeline hardening (#151), pure-bash civil calendar arithmetic (#148/#150), Prometheus `telemt_user_octets_*_total` scraper fix (#149), accurate init detection (#147), multi-distro CI matrix (#153), and native Telegram `setMyCommands` inline menus (#140–#143).

<details>
<summary><b>Older Releases (v1.0.0 – v1.4.1-LTS)</b></summary>

- **v1.4.1-LTS:** Telemt `3.5.7` (`4ca7418`), atomic `[p, p+1]` multi-instance port pair isolation (#135), masking backend priority & loop defense (#128), in-place hot-reload inode preservation (#134), Telegram reseller RBAC (#132), Alpine OpenRC service support (#130), LXC container RAM detection (#127), `upload-test` diagnostics (#126), and atomic restart confirmations (#125).
- **v1.4.0-LTS:** QoS per-user `tc`/`htb` bandwidth shaping (`speed-limit`), multi-server fleet federation (`fleet`), automated Let's Encrypt `ssl-shield`, cloud/Telegram backups (`backup-cloud`), dual-tier Telegram bot with scoped `setMyCommands`, and full strict-mode audit across 18.3k lines.
- **v1.3.1:** TCP BBRv3 & ECN tuning (`bbr`), Anti-DPI packet padding shield (`shield`), and reverse-proxy cover shield (`cover-shield`).
- **v1.3.0:** Eco-mode (`eco-mode`), active probe decoy routing (`decoy`), shared quota pools (`pool`), calendar scheduling (`calendar`), 1-click evacuation (`evacuate`), multi-channel webhooks (`webhook`), and autonomous SNI hunter (`auto-sni`).
- **v1.2.0:** Batch commercial vouchers (`voucher`), RBAC (`admin`), static Status Portal (`portal`), Shodan/Censys scanner shield (`scanner-shield`), and HAProxy/NGINX exporter (`export-lb`).
- **v1.1.0:** Kernel SYN shield (`shield`), stealth presets (`stealth`), TCP MSS clamping (`clamp-mss`), and multi-domain SNI pool (`domain-pool`).
- **v1.0.10:** Executive digest (`digest`), DC latency benchmark (`ping-dc`), Base64 subscriptions (`secret sub`), and JSON database export.
- **v1.0.0 – v1.0.9:** Initial launch with `telemt` Rust engine, interactive TUI & CLI, FakeTLS masking, master-slave `rsync+SSH` replication, tags, templates, soft-delete archives, and persistent traffic accounting.

</details>

---

## 🙏 Credits

Built on top of **telemt** — a high-performance MTProto proxy engine written in Rust/Tokio. All proxy protocol handling, FakeTLS, traffic masking, and per-user enforcement is powered by telemt.

---

## 📖 Documentation & Guides

For step-by-step tutorials with screenshots and detailed explanations, visit our guides on SamNet:

- **[Complete MTProto Proxy Setup Guide](https://www.samnet.dev/learn/networking/mtproto-proxy-telegram/)** — Full walkthrough: install, multi-user management, FakeTLS, Telegram bot, proxy chaining, geo-blocking, replication, and ad-tag monetization.
- **[3X-UI Panel Setup Guide](https://www.samnet.dev/learn/networking/xui-setup/)** — If you need VLESS/VMess/Reality/Trojan protocols alongside MTProto.
- **[Server Hardening Guide](https://www.samnet.dev/learn/security/server-hardening/)** — Secure your proxy server: SSH hardening, firewall rules, fail2ban.
- **[iptables Cheat Sheet](https://www.samnet.dev/learn/cheatsheets/iptables-guide/)** — Firewall rules reference for protecting your proxy.
- **[VPN Leak Test](https://www.samnet.dev/tools/vpn-leak-test/)** — Verify your proxy is hiding your real IP.
- **[Port Scanner](https://www.samnet.dev/tools/port-scanner/)** — Check if your proxy port is accessible from the internet.

---

## 💖 Donate

If you find MTProxyMax useful, consider supporting its development:

[**samnet.dev/donate**](https://www.samnet.dev/donate/)

---

## 📄 License

MIT License — see [LICENSE](LICENSE) for details.

The **telemt engine** (included as a Docker image) is licensed under the [Telemt Public License 3 (TPL-3)](https://github.com/telemt/telemt/blob/main/LICENSE) — a permissive license that allows use, redistribution, and modification with attribution.

Copyright (c) 2026 SamNet Technologies

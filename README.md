<p align="center">
  <h1 align="center">MTProxyMax</h1>
  <p align="center"><b>The Ultimate Telegram MTProto Proxy Manager</b></p>
  <p align="center">
    One script. Full control. Zero hassle.
  </p>
  <p align="center">
    <img src="https://img.shields.io/badge/version-1.5.1--LTS-brightgreen" alt="Version"/>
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
    <a href="#-telegram-bot-29-commands">Telegram Bot</a> &bull;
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
- 🎟️ **Charts, vouchers and backups in the Web UI (`webui`)** — Live connections and speed, traffic of the last 30 days, create and revoke vouchers, create and download backups.
- 🔎 **Reach check from other countries (`reach`)** — Asks test servers in Iran, Russia or other countries whether they can open your proxy port, and can alert you when that changes. Uses the outside service check-host.net, only after you agree.
- 📈 **Traffic per day (`traffic daily`)** — Up to 90 days for the server and each user, with a bar chart in the terminal or as JSON.
- 🌍 **Portal and bot for customers in English, Persian and Russian (`language`)** — Customers get the language of their browser or Telegram app and can switch.
- 🔔 **Reminders for customers (`remind`)** — The bot tells customers who used `/redeem` before their data or time runs out. Off by default.
- 🧪 **Faster anti-DPI packets (`client-mss tspu-fast`)** — Experimental: only the first answer of the server is cut into small packets.
- 🌐 **Telemt WEB Proxy Manager & Verified Backups (`web`)** — Opt-in discovery and 3-way TOML preservation for `[[web.vhosts]]` and `[web]` listeners, NGINX/Caddy/HAProxy snippet generation, Telegram/CLI user controls, and SHA-256 verified rollback-safe backup/restore.
- 🏎️ **QoS Bandwidth Shaping (`speed-limit`)** — Linux kernel `tc` and `htb` rate limits for the server or for single ports, without container restarts.
- 🌐 **Multi-Server Fleet Federation (`fleet`)** — Centralized Master-Slave telemetry aggregation, global concurrent connection health, and pooled Gbps/TB bandwidth tracking across your entire server mesh.
- 🔐 **Self-Signed Certificates (`ssl`)** — Creates a self-signed certificate for your own reverse proxy or tests. It is not a Let's Encrypt certificate, and the proxy itself does not need one.
- ☁️ **Automated Off-Site Cloud Backups (`backup-cloud`)** — Sends a backup once a day, and after every backup you make, to a Telegram admin chat or to cloud storage (`rclone`/S3/R2).
- 🤖 **Dual-Tier Telegram Bot (`telegram`)** — Public tier for end-users (`/start`, `/my_status <label>`, `/voucher`) and a protected Admin Control Plane (`/mp_fleet`, `/mp_secrets`, `/mp_lockdown`).
- 👥 **Shared Quota Pools & Calendar Schedules** — Group users under shared bandwidth ceilings (`pool`) and offer unmetered weekend/holiday data passes (`calendar`).
- ⚡ **Upstream Failover & Cover Domain Test** — Replaces a dead upstream with a working one (`failover`) and measures which cover domain answers fastest (`auto-sni`).
- 🚑 **Emergency Evacuation & Webhooks** — Encrypted archive copied to a new server over SSH (`evacuate`) and JSON notifications for Discord, Slack, and DingTalk (`webhook`).
- 📊 **Live Telemetry & Reports** — Live traffic view in the terminal (`top`), printable QR onboarding sheets (`qr-sheet`), and HTML or CSV reports (`export-report`).
- 🏢 **Enterprise Commercial Suite** — Batch gift code vouchers (`voucher create/redeem`), Role-Based Access Control (`admin add`), and static glassmorphism Status Portal (`portal`).
- 🛡️ **Scanner Shield** — Known Shodan/Censys scanner networks blocked with `ipset` (`scanner-shield`)
- 🛡️ **Anti-DPI & Stealth Suite** — BBR congestion control (`bbr`), smaller TCP packets (`shield`), probes forwarded to a real website (`cover-shield`), and a hardening check (`dpi-inspect`)
- 🏎️ **Bandwidth Shaping & Quotas** — Per-IP speed limits, off-peak Happy Hours quota exclusions, and Telegram expiry alerts
- 🚨 **Emergency Lockdown Switch** — Instant panic posture hardening via CLI or Telegram bot (`/mp_lockdown`)
- 🌐 **DevOps & Clustering Automation** — HAProxy/Nginx load balancer config exporter, Cloudflare DDNS updater, and forensic snapshots
- 🔐 **Multi-user secrets** with individual bandwidth quotas, device limits, and expiry dates
- 🏷️ **Tags & templates** — group users by category, onboard in seconds with reusable limit sets
- 📅 **Monthly quota reset** — subscription-style automatic traffic resets per user
- 🤖 **Telegram bot** with 29 commands — manage users, view health digests, and trigger lockdowns from chat
- 🗂️ **Replication** — sync config to slave servers automatically via rsync+SSH
- 📦 **Server migration** — tarball-based export/import with one command
- 💾 **Encrypted backups** — AES-256 backups with autoclean policy
- 🖥️ **Interactive TUI** — no need to memorize commands, menu-driven setup
- 📊 **Prometheus metrics** — real per-user traffic stats, not just iptables guesses
- 🔗 **Proxy chaining** — route through SOCKS5 upstreams for extra privacy
- 🚨 **Maintenance mode + IP banlist** — graceful pre-restart, fine-grained blocking
- 🩺 **Doctor, verify, audit log** — comprehensive diagnostics and change history
- ⚙️ **Engine tuning** — whitelisted parameter tuning without editing raw TOML
- 🔄 **Auto-recovery + auto-rotate** — restarts a proxy that went down (with the Telegram bot or `auto-heal on`) and can rotate old secrets
- 🐳 **Pre-built Docker images** — installs in seconds, not minutes

---

## 🚀 Quick Start

### One-Line Install

```bash
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/SamNet-dev/MTProxyMax/main/install.sh)"
```

The interactive wizard walks you through everything: port, domain, first user secret, and optional Telegram bot setup.

Running the installer again on the same server keeps your users and settings by default. Deleting everything is a separate choice, and you must type `delete` to confirm it.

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
docker pull ghcr.io/samnet-dev/mtproxymax-telemt:3.5.18-70e3ecc
```

#### How it Works:
- **Pre-compiled High Performance Engine**: Packages the high-performance Rust/Tokio `telemt` MTProto engine built with Link-Time Optimization (`LTO`).
- **Multi-Arch Support**: Runs natively on `x86_64` (AMD64) servers and `aarch64` (ARM64 / Raspberry Pi / Ampere Cloud) instances.
- **Automated Container Orchestration**: During `mtproxymax install` or `mtproxymax start`, MTProxyMax automatically pulls the exact engine version that the script was tested with (never `:latest`) and manages it inside an isolated Docker container with host network permissions.
- **Offline / Source Fallback**: If internet access to GHCR is restricted, MTProxyMax automatically compiles `telemt` from Rust source locally.

</details>

<details>
<summary><b>⚡ Post-Install Performance &amp; Anti-DPI Setup Guide (Tradeoff Matrix)</b></summary>

### ⚡ Post-Install Performance & Anti-DPI Setup Guide

**Why aren't advanced kernel & Anti-DPI settings asked during the initial setup wizard (`mtproxymax install`)?**  
Our installation philosophy prioritizes **zero-friction speed**. The initial wizard gets a secure, fully functional proxy running in under 30 seconds without overwhelming new users with Linux kernel tuning, TCP window scaling, or netfilter conntrack concepts.

**How easy is it to configure advanced enhancements after setup?**  
It is **ultra-easy (1-Click or 1-Line)**! All 13 advanced network, kernel, and anti-censorship features can be switched while your server runs. Kernel settings apply at once. Settings that the engine reads only at start (`stealth`, `cover-shield`, `tune`, `domain`) restart the proxy, which drops connections for a few seconds; Telegram reconnects by itself.

1. **Interactive Menu:** Run `mtproxymax` -> Select **`[p] Performance & Self-Healing Suite`** -> Press `[1]`, `[2]`, `[a]`, `[b]`, or `[c]` to toggle any shield or booster instantly.
2. **Direct CLI Commands:** Run `mtproxymax bbr on`, `mtproxymax shield on`, or `mtproxymax syn-shield on` directly from your terminal.

#### 📊 Enhancement Tradeoff & Recommendation Matrix

| Enhancement Command / Option | What It Does to the Proxy | Recommended Use Case | System Impact |
| :--- | :--- | :--- | :--- |
| **`mtproxymax bbr on`**<br>*(BBR & ECN Tuning)* | Activates the kernel's TCP BBR congestion control, Fair Queueing (`fq`), Explicit Congestion Notification (`tcp_ecn=1`), and expands TCP buffer memory to 16MB. Prevents packet drop bottlenecks on high-latency international links. | **Recommended for ALL servers.** Dramatically improves user download speeds and voice/video call quality across long-distance routes. | **Negligible CPU**, uses up to ~16MB extra RAM during peak concurrent traffic bursts. |
| **`mtproxymax shield on`**<br>*(Smaller TCP packets)* | Lowers the TCP segment size (MSS) of proxy connections to `1360`, so packets are smaller than usual. It does not pad packets and does not change the TLS handshake. | **Worth a try in strict censorship regions** when connections stall on some networks. | **No CPU cost** (kernel netfilter rule). Slight (~1–2%) increase in header bandwidth. |
| **`mtproxymax syn-shield on`**<br>*(Kernel SYN Shield)* | Kernel firewall rule that drops new connections from one IP above 25 per second (burst 60) before they reach the engine. | **Recommended for public proxies or servers under scan attack.** Protects your proxy engine from handshake exhaustion and hostile censorship discovery bots. | **Reduces CPU load** during SYN flood attacks by dropping packets in kernel space. |
| **`mtproxymax cover-shield on`**<br>*(Reverse-Proxy Cover Shield)* | Connections without a valid secret are forwarded to a real website (your cover domain, or the site you set with `cover-shield target <url>`) instead of being closed. | **Recommended when facing active forensic probes.** Ensures ISP censorship bots see a real, working HTTPS website when inspecting your proxy port. | **Low CPU**, requires a few kilobytes of bandwidth when forwarding probe traffic to the fallback domain. |
| **`mtproxymax tcp-fastpath on`**<br>*(TCP Fast-Path & SACK)* | Enables RFC-compliant TCP Window Scaling, Selective Acknowledgments (SACK), and automatic Path MTU Discovery (`tcp_mtu_probing=1`). | **Recommended for mobile users (4G/LTE/5G)** whose networks frequently change cell towers or suffer from variable MTU fragmentation. | **Zero overhead**, improves connection recovery after packet drops. |
| **`mtproxymax cpu-tune on`**<br>*(Multi-Core IRQ Spreading)* | Distributes incoming encrypted network packets evenly across all available CPU cores using Linux Receive Packet Steering (RPS/RFS). | **Recommended for multi-core servers (2+ cores)** serving >500 concurrent users. Eliminates single-core bottlenecks under heavy traffic loads. | **Optimizes CPU utilization** across cores. Automatically skipped safely on single-core or LXC containers. |

</details>

---

## 🖥️ Web UI & Self-Service Portal

### Admin Web UI (`mtproxymax webui`)

<p align="center">
  <img src="assets/admin-webui.png" alt="MTProxyMax Admin Web UI, overview with live connections, speed and the traffic of the last 30 days" width="840"/>
</p>

<details>
<summary><b>📸 More screenshots: users, vouchers, backups</b></summary>

<p align="center">
  <img src="assets/webui-users.png" alt="Web UI: users with traffic, quota and expiry date" width="840"/>
  <br><br>
  <img src="assets/webui-vouchers.png" alt="Web UI: create, copy and revoke vouchers" width="840"/>
  <br><br>
  <img src="assets/webui-backups.png" alt="Web UI: create and download backups" width="840"/>
</p>

</details>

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
  - **Overview:** server status, connections and speed of the last 15 minutes, and a chart of the last 30 days for the server or one user. The 15 minutes are collected by the open page and start again when you reload it.
  - Searchable unified user roster covering both **MTProto** secrets and **Telemt WEB** users
  - One-click **Add User**, **Copy Link**, **Enable/Disable**, **Rotate Secret**, and **Remove**
  - **Vouchers:** list and filter, create up to 50 at once, copy, and revoke unused codes. A replication slave refuses changes here too.
  - **Backups:** list, create and download. The files hold all keys, and only `.tar.gz.enc` files are encrypted. The browser stores a download on your computer. Restoring is only possible on the server: `mtproxymax restore <file>`, or `mtproxymax backup restore-encrypted <file>` for a `.tar.gz.enc` file.
  - Live Telemt WEB listener status, recent `audit.log` viewer, and instant **Export HTML / Export CSV** reports
- **Optional reverse proxy:** If exposing over HTTPS, terminate TLS in NGINX/Caddy with IP allowlisting while keeping `mtproxymax webui` bound to `127.0.0.1:8440`.

</details>

---

### Self-Service Portal v2 (`mtproxymax portal`)

<p align="center">
  <img src="assets/portal-v2.png" alt="MTProxyMax Self-Service Portal v2 in English" width="400"/>
  &nbsp;&nbsp;
  <img src="assets/portal-fa.png" alt="MTProxyMax Self-Service Portal v2 in Persian on a phone" width="250"/>
</p>

**Portal v2** lets subscribers check their own bandwidth usage, IP device ceiling, expiration date, connection link, and scannable QR code — without exposing any usernames or subscriber lists.

```bash
mtproxymax portal enable            # Enable static Portal v2 generation
mtproxymax portal port 8080         # Set built-in HTTP server port
mtproxymax portal generate          # Rebuild static portal files & hashed user JSONs
mtproxymax portal serve             # Enable the portal and start its web server (stop with: portal stop)
mtproxymax portal serve 8080 --bind 127.0.0.1   # Only reachable from this server (all = every address)
mtproxymax portal disable           # Stop the server and delete all user pages
mtproxymax language [en|fa|ru]      # Default language of the portal and of the bot for customers
```

**English, Persian and Russian:** the page opens in the language of the visitor's browser when it is one of the three, otherwise in your default (`mtproxymax language`). A visitor can switch at the top of the page, and the browser keeps that choice. Persian is shown from right to left; keys, links and dates stay from left to right. The page loads no fonts or scripts from other sites. Dates are Gregorian and in UTC.

<details>
<summary><b>How Portal v2 Zero-Enumeration Hashing Works</b></summary>

- **Service:** The portal and the Admin Web UI run as services and come back after a reboot. The background service refreshes the user pages every minute while the proxy runs.
- **Use HTTPS:** The built-in server speaks plain HTTP, so anybody on the way can read the links of your users. Better: `mtproxymax portal serve --bind 127.0.0.1` with NGINX or Caddy and HTTPS in front.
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

**Before you start:** `web prepare`, `web import` and changes to WEB users need Python 3.11+ (or `tomli`) and `tomli-w`: `sudo apt install python3-tomli-w` on Debian/Ubuntu, `apk add py3-tomli-w` on Alpine.

#### Option A: Stage a Brand-New Telemt WEB Endpoint

1. Open the interactive menu via **`mtproxymax menu` → `[w] WEB Proxy` → `Prepare a new WEB endpoint`**, or stage one from the CLI:
   ```bash
   sudo mtproxymax web prepare proxy.example.com PUBLIC_IP 127.0.0.1 127.0.0.1 http://127.0.0.1:18081 web-user --base-path /telegram/web
   ```
2. This creates a private candidate `config.toml`, `link.txt` (`tg://webproxy?...`), and validated reverse-proxy snippets without disturbing your live container. The command prints the folder of these files.
3. Add the generated snippet to your HTTPS frontend (below) and validate your web server config.
4. Put the endpoint into service. This imports the candidate, keeps your normal MTProto users, and restarts the proxy:
   ```bash
   sudo mtproxymax web apply <folder from step 2>
   ```
   Do not copy the candidate `config.toml` over the live one and restart: the next restart writes the config again from the saved settings, and an endpoint that was never imported is lost.

#### Option B: Adopt an Existing Telemt WEB Config

If your `config.toml` already defines `[web]` or `[[web.vhosts]]`:
```bash
mtproxymax web status               # Inspect detected WEB endpoints, listeners, and users
sudo mtproxymax web import          # Adopt safely via 3-way TOML merge (.web-import.json)
sudo mtproxymax web open-port       # Only if status says "closed, WEB only": open the port for normal links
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

Your proxy traffic looks like normal HTTPS traffic. The **Fake TLS V2** engine imitates the TLS 1.3 session of your cover domain: its cipher suites, its certificate length, and its record sizes.

- **Multi-Domain SNI Pool (`tls_domains`):** Accept several cover domains (e.g., `cloudflare.com,www.microsoft.com,www.google.com`) in one proxy: `mtproxymax domain-pool <d1,d2,...>` sets the whole list. New links use the first domain; links with another domain of the list keep working. A probe that asks for one of these domains is forwarded to that domain, unless you set one site for all with `mask-backend` or `cover-shield target`. Do not use a domain that points to this server itself: behind NAT the proxy would connect to itself again and again.
- **Kernel SYN Shield:** Kernel rate limit that drops new connections from one IP above 25 per second (burst 60) before they reach the engine (`mtproxymax syn-shield on`).
- **Anti-DPI Shield (`mtproxymax shield on`):** Lowers the TCP segment size (MSS) to `1360`, which makes packets smaller. It changes nothing in the TLS handshake.
- **Reverse-Proxy Cover Shield (`mtproxymax cover-shield on`):** Forwards HTTP requests and TLS handshakes without a valid secret to your cover domain instead of closing the connection. Set another site with `mtproxymax cover-shield target <url>`; it must accept a TLS handshake for your cover domain, otherwise the proxy is easier to detect (`cover-shield status`, `verify` and `doctor` warn). `cover-shield off` brings back the site from before, and `mtproxymax mask-backend default` goes back to your cover domain. **Turned on with v1.5 or older?** That version used `https://cloudflare.com` for everybody, and an update does not change it: check `mtproxymax cover-shield status`.
- **Stealth Presets (`normal` vs `ultra`):** Anti-replay hardening (`mtproxymax stealth ultra`, restarts the proxy). `ultra` tightens the replay window to 180 seconds, expands the nonce cache to 131,072 entries, and drops unknown SNI probes immediately.
- **TCP MSS Clamping:** Prevents MTU black hole drops and packet fragmentation by aligning kernel TCP Maximum Segment Size `--clamp-mss-to-pmtu` (`mtproxymax clamp-mss on`).
- **Telemt Client MSS Control:** Configure Telemt's internal anti-censorship segment sizing (`mtproxymax client-mss status|off|tspu|tspu-fast`). Defaults to `off` (normal TCP behavior for maximum throughput across WireGuard/policy-routed networks), with optional `tspu` mode for DPI evasion in heavily censored regions.
  - `tspu` cuts everything into 92-byte packets, in both directions. That hides the most and is slow: in our test about 18 times as many packets, and a third of the speed at 60 ms delay.
  - `tspu-fast` **(experimental)** cuts only the first answer of the server and then uses packets of up to 1400 bytes, at about the speed of `off`. The first packet of the client, which contains the cover domain, is **not** cut. So it can fail where `tspu` works: if users cannot connect with it, go back to `client-mss tspu`.
- **Multi-Port Listener Pool:** Listen on multiple fallback TCP ports simultaneously (e.g., 443, 8443, 2053) using automated kernel NAT redirection without spawning extra container instances (`mtproxymax port-pool add <port>`). SSH ports and ports that another program uses are refused, here and in `port-hop`. The other way round, the portal, a public Web UI and `instance add` refuse a port that leads to the proxy.

---

### 🔬 Active DPI Forensics & Self-Healing Cover Watchdog

- **DPI Readiness Inspector (`mtproxymax dpi-inspect`):** Checks the cover domain and which protections of this script are switched on, and gives a **hardening score out of 100**. It cannot test whether a censor blocks your server.
- **Cover Watchdog (`mtproxymax cover-watchdog auto`):** Tests the domains of your pool. If the first one does not answer, it switches to the next one that does and reloads the proxy. Run it when you suspect a block, or from cron.

---

### 🚨 Emergency Panic Lockdown Switch

Instantly harden server posture under active censorship or DDoS attacks:
```bash
mtproxymax lockdown on
```
Lockdown switches on the **Kernel SYN Shield**, the **ultra** stealth preset and **TCP MSS Clamping**, and sends an alert to the admin chat of your Telegram bot. The proxy restarts once. `mtproxymax lockdown off` brings back the settings from before and restarts it again. You can also toggle lockdown remotely from Telegram via `/mp_lockdown on`.

---

### 🛡️ Automated Hostile Threat Scanner Shield

- **Shodan & Censys Blocking (`mtproxymax scanner-shield [enable|disable|update|status]`):** Blocks known scanner networks in the firewall.
  - Uses a built-in list of 7 networks of Shodan, Censys and similar scanners (`ipset` table `mtp_scanners`), such as `162.142.125.0/24`, `167.94.138.0/24` and `71.6.135.0/24`. There is no online feed: the list is updated together with MTProxyMax.
  - Packets from these networks are dropped by the kernel before they reach the proxy. Scanners that use other addresses are not affected.

---

### 🌐 High-Performance Networking & Security Suite

- **Eco-Mode (`mtproxymax eco-mode [on|off|status]`):** Limits the kernel socket buffers (`rmem_max`/`wmem_max` to `131072`) to save memory on 256MB/512MB servers. It stays on after a reboot.
- **Decoy (`mtproxymax decoy [status|off]`):** Shows what scanners without a valid secret get as an answer. MTProxyMax has no decoy website of its own; use `mtproxymax cover-shield` to send probes to a real one.
- **Country Geo-Fencing (`mtproxymax geofence [allow|block|add|remove|status|off] <codes>`):** `geofence allow DE,FR` lets only these countries in, `geofence block CN` lets all but these in. It is another way to set the same list as [Geo-Blocking](#-geo-blocking). `geofence off` clears the list, and the next country you `add` is blocked again.
- **Network Fault Test (`mtproxymax chaos-test [drop|latency|restore|status]`):** Adds 5% packet loss or 100 ms latency to the loopback interface with Linux `tc netem`. Only for test servers; `chaos-test restore` removes it.
- **IP Reputation (`mtproxymax ip-score [check|status]`):** Asks the Spamhaus blocklist about the server's public IPv4 address and shows whether the proxy port is open. It cannot tell whether a country blocks the address; `mtproxymax reach` can give a hint.
- **Reach (`mtproxymax reach [ir|ru|tr|all|<country codes>]`):** Asks test servers in other countries whether they can open your proxy port. See [Can people in Iran or Russia reach the server?](#-can-people-in-iran-or-russia-reach-the-server)

#### 🔎 Can People in Iran or Russia Reach the Server?

```bash
mtproxymax reach                        # Iran and Russia, plus 2 other countries to compare
mtproxymax reach tr de                  # Other countries, by their two-letter code
mtproxymax reach --port 8443 --json     # Another port, output for scripts
mtproxymax reach watch on 6             # Check every 6 hours, alert when it changes
mtproxymax reach watch off
```

<p align="center">
  <img src="assets/reach.png" alt="mtproxymax reach: the port is blocked in Iran and Russia and open in Turkey, Germany and the Netherlands (example data)" width="720"/>
</p>

> **This uses an outside service.** `reach` sends the address and port of your proxy to [check-host.net](https://check-host.net), and everybody who has the link of the report can read it. It asks before the first time; scripts say yes with `--yes`. The regular check is off until you switch it on. Users and secrets are never sent.

- Each country gets up to 5 test servers. The answer is *reachable*, *partly reachable* or *NOT reachable*.
- If the 2 comparison countries cannot open the port either, it is closed for everybody. Then look at the server and its firewall; it is not a block by a country.
- If Geo-Blocking on this server refuses a country, `reach` says so and does not ask there. Test servers that this server refuses itself (ban list, scanner shield) are left out.
- **What it cannot prove:** an open port does not prove that Telegram works through it. The test servers are in data centres, and home and mobile networks are often blocked more. A country with one test server is weak evidence.
- Exit code: `0` reachable everywhere you asked, `1` not reachable somewhere, `2` could not check.
- **Regular check (`reach watch`):** looks at Iran and Russia. It sends an alert to the Telegram admin and the webhooks only when two checks in a row, about 10 minutes apart, show the same change, and again when the country can connect again. A check that fails, or a port that is closed for everybody, sends nothing; `reach watch status` shows it.
  - If Geo-Blocking on this server lets in none of the comparison countries (for example `geofence allow IR`), a block and a closed port look the same. Then the alert says only that nobody there can connect any more. A country that this server refuses itself is not checked.
- In the bot: `/mp_reach`, or the button on the server card (superadmin only). Only IPv4 addresses and domains can be checked.

---

### 🚨 Censorship Emergency Playbook (When ISPs Block Your Proxy)

If users report sudden connection drops or severe DPI throttling during internet disruptions, execute this 3-step recovery posture:

1. **Engage Instant Lockdown & Check Posture Score:**
   ```bash
   mtproxymax lockdown on
   mtproxymax dpi-inspect
   ```
2. **Add Backup Cover Domains & Fallback Ports** (the pool is the whole list, so put your current domain first to keep existing links working):
   ```bash
   mtproxymax domain-pool cloudflare.com,www.microsoft.com,www.google.com
   mtproxymax port-pool add 8443
   ```
3. **Test the Cover Domains & Limit the Speed per IP:**
   ```bash
   mtproxymax cover-watchdog auto
   mtproxymax qos set 5
   ```

</details>

<details>
<summary><b>🏢 Enterprise Commercial Suite (Vouchers, RBAC), QoS Shaping &amp; Quota Pools</b></summary>

### 🏎️ Per-IP Bandwidth Shaping (QoS) & Quota Intelligence

- **Kernel Traffic Shaping (`mtproxymax qos set <mbps>`):** A speed limit per IP address and direction in Mbit/s, enforced by the kernel firewall (needs iptables). Up to v1.5 the real limit was 8 times the number you typed. The update keeps the speed and corrects the number, so `qos set 5` becomes `40`; run `qos set 5` again if you want a real 5 Mbit/s.
- **Speed per Port (`mtproxymax speed-limit set <port|global> <down_kbps> [up_kbps]`):** One limit for a port, or for all proxy ports together (`global`). Not per user. The limit follows a change of the proxy port. Ports of `port-pool` and `port-hop` only lead to the proxy port and share its limit. Refused when the network interface already has traffic shaping of its own.
- **Off-Peak Happy Hours (`mtproxymax happy-hours set 02:00-08:00`):** Define unmetered schedule windows. Traffic during Happy Hours does not count towards user quotas and is left out of the per-user usage; it still appears in `connection.log`.
- **Expiry Notifications:** The background service sends one message to the admin chat and webhooks 7 days, 3 days and 24 hours before an account expires, and one after it. `mtproxymax notify-expiry` sends a list of all accounts that expire within 7 days, whenever you run it.
- **Abnormal Bandwidth Check (`mtproxymax abuse-watch`):** Lists accounts with more than 50GB of traffic. Run it when you want to check.

---

### 🏢 Enterprise Commercial Suite (Vouchers, RBAC & Status Portal)

- **Commercial Voucher & Gift Code System (`mtproxymax voucher [create|list|revoke|redeem]`):** Monetize or distribute proxy access cleanly without requiring manual administrator intervention for each user.
  - Generates secure batch voucher codes formatted as `MTP-XXXXXXXX-XXXXXXXX` with customizable data quotas (e.g., `10G`, `50G`, `0` for unlimited) and validity durations (e.g., `30` days).
  - Vouchers are tracked in `${INSTALL_DIR}/vouchers.conf` with full audit metadata (`ACTIVE`, `REDEEMED`, `REVOKED`, creation timestamp, and redemption account label).
  - Users or resellers can redeem vouchers locally via `mtproxymax voucher redeem <code> [label]` or remotely via Telegram bot command `/redeem <code>`, instantly provisioning a dedicated proxy secret with exact quota and device ceilings enforced.
  - Redeeming another code renews the account: the days are added to the days left, unused quota is kept on top of the new quota, and usage starts at 0. Unlimited or never-expiring plans stay so, and the larger device limits win. After the expiry date the account gets exactly what the new code offers. An account that you turned off yourself is not renewed.
  - `voucher revoke` works only on unused codes. To cut off a redeemed one, disable its user.
  - A used code never makes a second account, also when its account was removed, purged or archived. Only for a code that an old version marked as used without making the account: `mtproxymax voucher redeem <code> <label> --recreate` on the server.
- **Customer Reminders (`mtproxymax remind [on|off|status]`), off by default:** the bot writes to customers who made their account with `/redeem` in a private chat (users with the name `tg_<chat id>`).
  - One message each at 80% and 95% of the data, 3 days and 1 day before the end, and when the access ended, with the usage, the end date and days left (not when the data is used up), and how to renew, in the language of the customer.
  - Checked every 5 minutes, sent at about one per second and at most 100 per check. Turning it on sends nothing about the past: the present state is noted first. After more than two days without a check, everything is only noted again. When the clock of the server is set back by up to two days, the bot waits until the time of the last check is reached again, and then sends what is due; `remind status` says so. After a larger clock error everything is only noted again.
  - A renewal, another quota or a traffic reset starts the steps again. A customer who blocked the bot gets nothing more until they write to it again.
  - No message for users whom you turned off yourself, for a full shared pool, and for renamed users. A reminder is noted before it is sent, so a power cut or a lost connection in that second can cost one message but never repeats one.
  - A replication slave sends none. Your own admin alerts are not changed by this.
- **Role-Based Access Control (`mtproxymax admin [add|remove|list]`):** Multi-tier administrative access governance for your Telegram management bot.
  - Configures role hierarchies stored in `${INSTALL_DIR}/admins.conf`:
    - **`superadmin`**: Full access to all administrative commands, including destructive engine restarts (`/mp_restart`), emergency lockdowns (`/mp_lockdown`), bot removals (`/mp_remove`), and self-updates (`/mp_update`).
    - **`reseller`**: Delegated commercial management rights restricted to voucher redemption (`/redeem`), voucher batch generation (`/mp_voucher create <cnt> <qta> <dys>`), and voucher inventory auditing (`/mp_voucher list`). Destructive engine commands are automatically blocked with security violation logging.
    - **Any other value** is treated as a misconfiguration and refused rather than granted access, so a typo in `admins.conf` fails closed. `mtproxymax admin add` refuses unknown roles.
    - **In a group** only the administrators of the group and people in `admins.conf` can control the proxy. Every member can still read what the bot posts there, links included.
- **Decoupled Self-Service Status Portal v2 (`mtproxymax portal [enable|disable|port|generate|serve|stop|status]`):** Lightweight, token-hashed static web dashboard designed for client self-service without leaking the subscriber list.
  - Generates `${PORTAL_WWW}/index.html` with pure-JS client-side SHA-256 token hashing (works over both HTTP and HTTPS), `meta.json`, and individual `u/<sha256>.json` records (no cleartext `data.json` roster dump or directory index).
  - Supports both MTProto secrets (`ee`/`dd`) and Telemt WEB users (`tg://webproxy`), full-link pasting (`tg://proxy?...` / `tg://webproxy?...`), `#<token>` prefill, Enter-to-submit, live quota progress bars, and local QR codes (when `qrencode` is installed).
  - Can be managed via built-in PID-tracked server (`mtproxymax portal serve` / `stop`) or hosted statically behind NGINX/Caddy/HAProxy.
- **Token-Protected Admin Web UI (`mtproxymax webui [start|stop|status|token [--rotate]]`):** Self-contained Python 3 HTTP admin console bound to `127.0.0.1:8440` by default (opt-in `--bind`) and authenticated with a `0600` 64-hex token (`X-MTProxyMax-Token`).
  - Displays live telemetry, unified MTProto + Telemt WEB user tables with search and quota bars, user provisioning/enable/disable/rotate/remove actions, WEB listener status, audit logs, and HTML/CSV report exports.

---

### 👥 Advanced User & Quota Governance Suite

- **Shared Quota Pools (`mtproxymax pool [create|add|remove|delete|list]`):** Give several accounts one shared traffic limit (e.g. 100GB for a 5-person team): `pool create team 100G`, then `pool add team alice,bob`. When the limit is reached, all members are paused. `pool create` on an existing pool changes only its limit. `pool remove team bob` takes out a member, `pool delete team` removes the pool.
- **Calendar (`mtproxymax calendar [weekend-pass <on|off>|holiday-bonus <on|off>|status|off]`):** Traffic on weekends does not count (`weekend-pass on`), and neither does traffic on 1 January, 21 March, 31 October, 25 and 31 December (`holiday-bonus on`).
- **Expired Accounts:** The engine refuses an expired account by itself. `mtproxymax secret disable-expired` switches all of them off, `secret archive <label>` puts one away (restorable), and `secret purge-disabled` deletes them for good.
- **Live Leaderboard (`mtproxymax top [loop|once]`):** Live ranking of users by traffic. `mtproxymax secret top [traffic|conns] [N]` prints a short list once.

---

### ⚡ Operations, Briefings & Onboarding Suite

- **Direct Telegram Cloud Backups (`mtproxymax backup send-tg`):** Sends a server backup archive (`.tar.gz`) to your Telegram bot admin chat as a file. The archive contains all user keys and is not encrypted.
- **Morning Briefing (`mtproxymax daily-report on 08:00`):** Sends a summary to the Telegram admin chat once a day, within 5 minutes after the set time (server time): traffic of the last 24 hours, active users, and accounts that expire within 3 days.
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

Connections, IPs and expiry dates are enforced by the engine. In the default `manager` mode, data quotas are checked by the MTProxyMax background service about every 5 minutes, so a fast user can pass the quota by what fits into that time. `mtproxymax quota-mode engine` lets the engine itself stop the user on the main port.

Traffic on extra ports (`mtproxymax instance add <port>`) counts towards the same quotas and pools. In both quota modes the 5-minute check stops users there. Connection and IP limits apply to each port separately.

A user who was stopped by a quota, a shared pool or the expiry date comes back by itself when that is over: monthly reset, higher quota, extension or voucher. A user that you turn off yourself stays off until you enable them. `mtproxymax secret info <label>` shows the reason.


| Limit | Description | Example | Best For |
|-------|-------------|---------|----------|
| **Max Connections** | Concurrent TCP connections (~3 per device) | `15` | **Device limiting** |
| **Max IPs** | Unique IP addresses allowed | `5` | Anti-sharing / abuse |
| **Data Quota** | Lifetime bandwidth cap | `10G`, `500M` | Fair usage |
| **Expiry Date** | Auto-disable after date | `2030-12-31` | Temporary access |

> **Tip:** Each Telegram app opens **~3 TCP connections** (one per DC). So for device limiting, multiply by 3: `conns 15` ≈ max 5 devices. Setting below 5 will likely break even a single device. IP limits are less reliable because mobile users roam between cell towers (briefly showing 2 IPs for 1 device), and multiple devices behind the same WiFi share 1 IP. Use `ips` as a secondary anti-sharing measure.
>
> **Traffic and quotas are cumulative by default.** Use `mtproxymax secret quota-reset <label> <day>` for a recurring monthly quota period, or `mtproxymax secret reset-traffic <label>` to start a new period manually. `mtproxymax traffic` shows usage since each counter's most recent reset; its server-wide `Total` is independent from per-user resets.

```bash
mtproxymax secret setlimits alice 100 5 10G 2030-12-31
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
| Single person, one device | `5` | `2` (allow roaming) |
| Single person, multiple devices | `10` | `5` |
| Small family | `15` | `10` |
| Small group / office | `100` | `50` |
| Public/open link | `0` | `0` (unlimited) |

> Set `ips` higher than the number of devices to allow for mobile roaming (cell tower switches temporarily show 2 IPs for 1 device).

#### Time-Limited Sharing Link

```bash
mtproxymax secret add shared-link
mtproxymax secret setlimits shared-link 50 30 10G
mtproxymax secret extend shared-link 30    # ends 30 days from now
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
mtproxymax secret top [traffic|conns]       # Top 5 by stored traffic, or by connections now
mtproxymax secret sort [traffic|conns|date|name]  # Reorder list
mtproxymax secret stats                     # Compact overview: traffic/quota/expiry %
mtproxymax secret generate-links [txt|html] # Bulk export all links (HTML includes QR codes)
mtproxymax secret export > backup.csv       # Export to CSV
mtproxymax secret import backup.csv         # Import from CSV (sizes such as 10G work; invalid rows are reported)
mtproxymax secret archive <label>           # Soft-delete (restorable)
mtproxymax secret unarchive <label>         # Restore from archive
mtproxymax secret clone <src> <new>         # Duplicate with all limits
mtproxymax secret bulk-extend <days>        # Extend all expiry dates
mtproxymax secret disable-expired           # Auto-disable all expired secrets
mtproxymax secret purge-disabled            # Delete disabled/expired secrets for good (asks first; --force or -y skips it)
mtproxymax secret sub                       # Print a Base64 list of all links
mtproxymax secret export-json               # Export user database formatted as JSON
mtproxymax secret rename-prefix <old> <new> # Bulk rename labels matching prefix
mtproxymax secret adtag <label> <tag|clear> # Set per-secret Telegram promotion ad-tag
```

---

### 💰 Ad-Tag Monetization

```bash
mtproxymax adtag set <hex_from_MTProxyBot>
```

Get your ad-tag from [@MTProxyBot](https://t.me/MTProxyBot). Telegram shows your channel to the users of the proxy.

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
mtproxymax template save premium 15 5 50G 30 "Premium tier"   # Expiry: days from use, or a date
mtproxymax template list
mtproxymax secret add alice --template premium    # Apply at creation
mtproxymax template apply premium bob             # Apply to existing secret
```

Also available in **TUI: Secrets > [y] Tags / [k] Templates**.

---

### 📅 Monthly Quota Reset & Auto-Rotate

Automatic scheduled operations — no cron setup required (the MTProxyMax background service runs them every 5 minutes, also without a Telegram bot):

```bash
# Per-secret monthly reset — resets traffic counter on day N of each month (handles short months)
mtproxymax secret quota-reset alice 1          # Reset on the 1st
mtproxymax secret quota-reset bob 15           # Reset on the 15th
mtproxymax secret quota-reset alice off        # Disable

# Reset traffic counters
mtproxymax traffic reset-all -y                 # Reset BOTH server-wide total and all user counters
mtproxymax traffic reset-users                  # Reset all per-user traffic counters (same as secret reset-traffic all)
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

In v1.5 only the Telegram bot did this work. If `auto-rotate` was set on a server without the bot, no key is rotated right after the update: keys from before it count from the day of the update. `mtproxymax auto-rotate` and `status` name the date.

</details>

<details>
<summary><b>🚀 DevOps Clustering, Master-Slave Replication &amp; Proxy Chaining</b></summary>

### 🌐 DevOps Clustering & Load Balancing Export

- **Layer-4 Load Balancer Exporter (`mtproxymax export-lb [haproxy|nginx]`):** Prints HAProxy (`haproxy.cfg`) and Nginx Stream (`nginx.conf`) snippets with TCP pass-through for a **separate** load balancer machine, plus PROXY protocol headers if you switched them on. They forward to the public address of this server; adjust address and port to your network. With the PROXY protocol on, set the addresses of your load balancer as trusted (Settings menu): an empty list there means that nobody can connect.
- **Cloudflare Dynamic DNS (`mtproxymax ddns set <token> <zone_id> <record>`):** Automatically detects server public IP changes and updates Cloudflare DNS A records via API v4. The background service checks it about every 5 minutes; `ddns run` checks it now, `ddns status` shows the last result. v1.5 never checked by itself: if the record points to another address after the update, it stays so until you run `ddns run` once.
- **Forensic Diagnostics Dump (`mtproxymax diag-dump`):** Bundles kernel networking state, routing tables, active iptables rules, container inspect logs, and a redacted settings archive into a clean `.tar.gz` diagnostic package.
- **Configuration Snapshots (`mtproxymax snapshot create <name>`):** Creates self-contained point-in-time tarball snapshots of all proxy settings, secrets, upstreams, domain pools, and geoblocks with one-click restoration (`mtproxymax snapshot restore <name>`, see [Config Profiles](#-config-profiles) for what a restore does).

---

### 🚀 Enterprise DevOps & Multi-Server Automation Suite

- **Emergency Server Evacuation (`mtproxymax evacuate [ip] [user]`):** Packs users and settings into an encrypted archive (AES-256) and shows its password once. With an address it also copies the archive to `/tmp` on that server over SSH. `mtproxymax evacuate bundle` only makes the local archive. Nothing starts on the new server by itself: install MTProxyMax on the new server and run `mtproxymax backup restore-encrypted <file>`.
- **Webhooks (`mtproxymax webhook [add|remove|list|test] [url]`):** Sends alerts as JSON to Discord, Slack, Mattermost, or DingTalk: proxy down or back, quota, expiry, failover and lockdown. Bot replies, reports, links and keys are never sent there.
- **Printable QR Code Sheets (`mtproxymax qr-sheet [output.html]`):** Writes a printable HTML page with the QR codes and links of all users. Use the browser's print dialog for paper or PDF.
- **Reports (`mtproxymax export-report [html|csv]`):** Writes a report of users, traffic and quotas as an HTML page or a CSV table.
- **Telegram Datacenter Latency (`mtproxymax dc-optimize [benchmark|apply|status]`):** Measures the connect time to the Telegram datacenters (DC1–DC5). `apply` sets two kernel TCP options (Fast Open, no slow start after idle) until the next reboot; `tcp-boost on` keeps them. It cannot change the route to a datacenter.

---

### 🗂️ Replication (Master-Slave Config Sync)

Keep multiple proxy servers in sync automatically. The master pushes config changes to all slaves via rsync+SSH on a configurable interval. Slaves receive users, limits, upstreams and extra ports; vouchers, tags, templates, bans and tuning come along. Settings (port, domain), WEB endpoints, admins, the portal, the audit log and the role of a slave stay its own.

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
- On change — the slave applies the new users without a restart where the engine allows it
- `settings.conf` and `replication.conf` are never copied, and a server with the master role is never overwritten
- A slave refuses changes to users, upstreams, extra ports and every other file that came from the master (vouchers, bans, pools, tags, templates, tuning, webhooks, ...), because the next sync would undo them
- Update the master, not the slaves: the next sync copies its version to them
- The SSH user on the slaves is `root` by default. Another user needs `sudo` without a password on the slave, because `/opt/mtproxymax` is open to root only; `replication test` checks this
- When you stop the proxy on a slave, it stays stopped and `replication list` on the master shows `stopped`
- A slave sends a daily cloud backup only if you turn it on there (`mtproxymax backup-cloud ...` on the slave). Versions up to v1.5 copied this setting from the master; such a copy does not start it, and `backup-cloud status` says so
- Webhooks that came from the master get the expiry alerts from the master only. Alerts that the proxy is down still come from each server
- `replication promote` makes a slave the master and removes the SSH key of the old master, so the old one cannot overwrite it when it comes back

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

# Test a connection through the upstream
mtproxymax upstream test v2ray-tunnel
```

#### 3️⃣ Pro-Tips & Upstream Failover
* **Upstream Failover (`mtproxymax failover on`):** Switch on the built-in check. If your V2Ray/WARP upstream stops answering, `MTProxyMax` will detect the failure and switch to another upstream that works. It checks every 5 minutes and switches after 3 failed checks in a row. The switch restarts the proxy, so users reconnect. It needs at least one second upstream as a standby.
* **DNS:** Telegram datacenters are addressed by IP, so the proxy needs no DNS through the SOCKS5 chain.

</details>

<details>
<summary><b>📊 Traffic Monitoring, Geo-Blocking, Diagnostics, Engine Tuning, Backups &amp; Security</b></summary>

### 🚀 Performance, Diagnostics & Self-Healing Suite

- **Linux Kernel TCP BBR & Fast Open Booster (`mtproxymax tcp-boost on`):** Activates Google's TCP BBR congestion control algorithm and TCP Fast Open (`tfo=3`), which can raise the speed on long routes with packet loss.
- **Dead Mobile Socket Keep-Alive Reaper (`mtproxymax tcp-clean on`):** Configures aggressive low-latency kernel keep-alive timers (`keepalive_time=300`, `intvl=15`), so sockets of phones that vanished are closed after about 6 minutes instead of hours.
- **Ultra-Low Latency Kernel Socket Booster (`mtproxymax socket-boost on`):** Expands listen backlog queues (`somaxconn=65535`) and optimizes buffer limits (`notsent_lowat=16384`) to eliminate packet bloat and reduce TCP handshake delays under burst concurrency.
- **Fallback Certificate Length (`mtproxymax tls-pad [auto|off|rotate|status]`):** The engine copies the certificate length of your cover domain. This sets the length that is used while the cover domain cannot be reached. It does not pad records.
- **Active Probe Honeypot (`mtproxymax honeypot on`):** Makes sure that traffic masking is on, so that probes without a valid secret are forwarded to your cover domain.
- **Account Sharing Check (`mtproxymax leak-scan 3`):** Lists users who are connected from more than 3 different IP addresses right now.
- **TLS Cover Domain Health & Verifier (`mtproxymax cert-check <domain>`):** Performs a deep SSL/TLS inspection of your FakeTLS cover domain (`PROXY_DOMAIN`), showing its HTTP status, expiration date and issuer.
- **One-Line Server Cloner (`mtproxymax clone-link` / `bootstrap`):** Prints one line that installs a new server with the same settings, upstreams and tuning. Users are not included. Tokens and passwords are left out; `clone-link --with-passwords` includes them, and then the line must be kept secret, because Base64 is not encryption.
- **RAM & Socket Clean-Up (`mtproxymax heal` / `auto-heal on`):** Drops the OS page cache, lets the kernel reuse `TIME_WAIT` sockets, raises a small conntrack limit (`nf_conntrack_max`), and starts the proxy if it went down. Stricter values of yours are left alone; `auto-heal off` and uninstall put the changed kernel values back, and so does a reboot. A proxy that you stopped yourself stays stopped. Connections of users stay up.
- **TCP Fast-Path Window Scaling & MTU Probing (`mtproxymax tcp-fastpath on`):** Enables RFC-compliant TCP window scaling, Selective Acknowledgments (SACK), and automatic Path MTU discovery to maximize throughput on variable-MTU international links.
- **Dynamic RAM Auto-Tuning (`mtproxymax ram-tune auto`):** Inspects total server physical memory and auto-calculates safe TCP read/write buffer ceilings and kernel `min_free_kbytes` thresholds, preventing OOM crashes on small VPS while unlocking full throughput on large servers.
- **Multi-Core IRQ Packet Spreading (`mtproxymax cpu-tune on`):** Distributes incoming encrypted packet processing across all available CPU cores via Linux Receive Packet Steering (RPS/RFS), with automatic containerization fallback detection for LXC/OpenVZ environments.
- **TCP BBR Congestion Control & ECN Tuning (`mtproxymax bbr on`):** Activates the BBR version of your kernel (`bbr`), Fair Queueing (`fq`), Explicit Congestion Notification (`tcp_ecn=1`), and 16MB buffers, and keeps the settings after a reboot.
- **Anti-DPI Shield (`mtproxymax shield on`):** Lowers the TCP MSS to `1360`, so packets are smaller.
- **Reverse-Proxy Cover Shield (`mtproxymax cover-shield on`):** Forwards connections without a valid secret to a real website (your cover domain, or the site you set) instead of closing them.

The kernel boosters stay on after a reboot. `off` brings back the kernel values from before, except those that another booster still uses.

---

### 🩺 Live View, Cover Domain Test & Upstream Failover

- **Live Traffic View (`mtproxymax top`):** Users, traffic and connections in the terminal, refreshed until you press Ctrl+C. `mtproxymax metrics live [seconds]` shows the engine metrics in the same way.
- **Cover Domain Test (`mtproxymax auto-sni [test|apply|status]`):** Measures the TLS handshake time to well-known cover domains from your server. `apply` puts the fastest one into new links; the domains you used before stay accepted, so old links keep working. It never changes the domain by itself.
- **Upstream Failover (`mtproxymax failover [on|off|status]`):** Checks every enabled upstream every 5 minutes. After 3 failed checks in a row a working one takes over.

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

**Traffic per day**, for the server and each user, for 90 days:

```bash
mtproxymax traffic daily                  # Last 30 days with a bar chart, and the users with the most traffic
mtproxymax traffic daily alice --days 7   # One user
mtproxymax traffic daily --days 90 --json # For scripts
```

<p align="center">
  <img src="assets/traffic-daily.png" alt="mtproxymax traffic daily: download and upload per day with a bar chart (example data)" width="720"/>
</p>

- Recording starts with the update to this version. Days before that are not known, so traffic that was not counted yet at the update goes to the totals only.
- The days get the same bytes as the totals, at the same moment. A quota or traffic reset, a restart and a rename do not change them. Traffic in free hours counts here, but not for the quota.
- Days follow the clock and time zone of the server. The background service writes once a minute, so up to a minute around midnight can count for the next day, and a crash of the engine or a power cut can lose the last minute.
- Days with `no data`: the background service or the server was off.
- Removing a user deletes the days of that user, on a replication slave within 5 minutes after the sync. The server total keeps them.
- Backups and `migrate export` include the days. Replication does not: each server counts its own traffic.

The Telegram bot has a history of its own, for hours instead of days: it
records a rolling history of 5-minute samples (see
[Traffic history](#traffic-history)) and reports **windowed** figures — 24h/7d/30d
totals, period-over-period change, peak and average rate, top talkers, and an
hourly sparkline — both in the periodic report and in the 📈 Traffic view. Its
windows are the last 24 hours and not a calendar day, and it does not get the
traffic that a command counts between two samples, so its numbers can be a
little lower. For exact days use `traffic daily`.

The periodic report is activity-aware: with no traffic in the window it
collapses to a one-line heartbeat rather than repeating a dashboard of zeroes.

---

### 🌍 Geo-Blocking

```bash
mtproxymax geoblock add ir    # Block Iran
mtproxymax geoblock add cn    # Block China
mtproxymax geoblock list      # See blocked countries
```

IP-level CIDR blocklists from [ipdeny.com](https://www.ipdeny.com/) enforced via iptables — traffic is dropped before reaching the proxy.

---

### ⚙️ Engine Management

```bash
mtproxymax engine status              # Current engine version
mtproxymax engine rebuild             # Force rebuild engine image
mtproxymax rebuild                    # Force rebuild from source
```

One `mtproxymax update` updates the script, the background service and bot, and the engine. The *Update notice* setting only tells you that there is something new; nothing is installed by itself. Pre-built multi-arch Docker images (amd64 + arm64) are pulled automatically. Source compilation is the automatic fallback.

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
mtproxymax port-check     # Test if the port answers, from this server itself (from outside: reach)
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

Loading a profile, restoring a snapshot or a backup, and importing a migration work the same way:

- A safety backup of the current state is made first. If that fails, nothing is changed; add `--force` to go on without one.
- Files that did not exist when the save was made are removed. Vouchers, admins and archived users are never deleted this way.
- Saves from older versions do not know which files were missing, so newer files stay as they are.
- `restore` also brings back the traffic counters of the backup. If a monthly quota reset is due this month and the backup is from before it, the reset runs again within 5 minutes. Traffic since a backup from v1.5 or older goes to the totals only, not to the days of `traffic daily`.
- Only known data files are taken from a backup or migration archive. The program itself and unknown files are left out, and an archive with links is refused.
- `migrate import` keeps the replication role of this server, and its own setting for `reach watch`: that check sends the address of the server to an outside service. The other commands take `reach watch` from the save only if you have already said yes to `reach` on this server. If it stays off, they name the command to turn it on.
- A backup from v1.4.2 does not hold the monthly reset days. After restoring one on another server, set them again: `mtproxymax secret quota-reset <label> <day>`.
- Afterwards the proxy restarts by itself, except after `mtproxymax restore`: run `mtproxymax restart` then.

---

### 🚨 Maintenance Mode & IP Banlist

**Maintenance mode** rejects new connections with TCP RST while keeping existing sessions alive. Perfect for graceful pre-restart announcements. It stays on, also after a restart, until you turn it off; `status`, `health`, `doctor`, `digest` and the menu show it:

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

The background service deletes backups after `BACKUP_RETENTION_DAYS` in settings.conf (30 by default, `0` keeps all). The 3 newest data backups always stay, whatever their age, and so do files that MTProxyMax did not name itself. On a server that ran v1.5 without the Telegram bot, ages count from the update: nothing is deleted in the first 30 days, and `mtproxymax backups` and `status` name the date.

**Off-site copies** — `mtproxymax backup-cloud telegram|rclone|s3 <target>` sends a backup once a day and after every backup you make. A failed daily upload is tried again every hour. The Telegram admin and the webhooks get one alert when the daily backups start to fail and one when they work again. `mtproxymax backup-cloud status` shows the last result and the reason, and `doctor` and the daily briefing warn as long as it fails.

**Server migration** — pack everything into a tarball and transfer:

```bash
# On old server
mtproxymax migrate export /tmp/mtproxymax-migrate.tar.gz   # Without a name: /opt/mtproxymax/exports/
scp /tmp/mtproxymax-migrate.tar.gz new-server:/tmp/

# On new server
mtproxymax migrate import /tmp/mtproxymax-migrate.tar.gz
# Backs up the current state first and stops if that fails (--force goes on), then restarts
```

Includes: settings, secrets, upstreams, instances, tags, archives, banlist, profiles. Replication role is preserved per-server. The tarball holds all user keys and tokens and is not encrypted, so delete the copies in `/tmp` afterwards.

---

### ⚙️ Engine Tuning

Expose advanced engine parameters without editing raw TOML — changes are merged into the generated `config.toml` on every reload:

```bash
mtproxymax tune list                       # Show whitelisted params + current overrides
mtproxymax tune set tg_connect 15          # Seconds to wait for Telegram
mtproxymax tune set log_level debug        # Verbose logging
mtproxymax tune set mask_relay_timeout_ms 120000   # 2-minute mask relay timeout
mtproxymax tune clear log_level            # Revert one to default
mtproxymax tune clear all                  # Revert all
```

Values are checked against the ranges that the engine accepts. Invalid values are rejected. Also available in **TUI: Settings > [n] Engine tuning**.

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

**`history`** shows an audit log with timestamps: users added, removed, enabled, disabled, renamed, extended or rotated, changed limits, notes and ad-tags, traffic resets, vouchers created, WEB users, domain changes, quota mode and upstream failover:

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

**`ping-dc`** benchmarks TCP handshake latency to global Telegram datacenters (DC1–DC5) and shows which ones open a connection but send no answer:

```bash
mtproxymax ping-dc
```

---

### 🐚 Bash Completion

Get tab-completion for all commands:

```bash
mtproxymax completion | sudo tee /etc/bash_completion.d/mtproxymax >/dev/null
source /etc/bash_completion.d/mtproxymax
# Now: mtproxymax <TAB> or mtproxymax secret <TAB> works
```

</details>

---

## 🤖 Telegram Bot (29 Commands)

Full proxy management from your phone. Setup takes 60 seconds:

```bash
mtproxymax telegram setup
```

The wizard shows a one-time code. Open the link it prints, or send `/start CODE` to the bot (in a group: `/start@your_bot CODE`). The code makes sure that nobody else becomes the administrator, and the wizard asks before it uses a group.

In an admin **group** only group administrators and people in `admins.conf` can control the proxy. Add others with `mtproxymax admin add <id> superadmin`. Every member can still read the links that the bot posts there.

The bot registers its commands with Telegram, so tapping the **`/` menu button** in
the chat lists everything you are allowed to run — no need to memorise them. The
menu is scoped to your role: everyone sees the public self-service commands, admins
see the Admin Control Plane, resellers see the public commands and `/mp_voucher`, and superadmins additionally see `/mp_remove`,
`/mp_restart`, `/mp_update`, `/mp_lockdown` and `/mp_reach`. The list is re-synced whenever the
bot service starts; to refresh it by hand use:

```bash
mtproxymax telegram sync-commands
```

<details>
<summary><b>📱 View All 29 Telegram Bot Commands &amp; Automatic Alerts</b></summary>

**Public self-service** — every user, including ones with no admin role:

| Command | Description |
|---------|-------------|
| `/start` | Self-service onboarding |
| `/my_status <label>` | Your data quota and expiry |
| `/redeem <code>` | Redeem a voucher |
| `/voucher <code>` | Alias for `/redeem` |
| `/support <message>` | Send a ticket to the admins |
| `/language [en\|fa\|ru]` | Choose English, Persian or Russian |

**Languages:** customers get the answers to these commands in the language of their Telegram app when it is English, Persian or Russian, otherwise in the default of the server (`mtproxymax language en|fa|ru`). With `/language` they choose another one; the choice is part of backups. Group chats use the language of the person who writes. Everything for administrators and resellers is in English, unless they choose a language themselves; then only these customer answers change.

**Admin Control Plane** (`admin` and above):
| Command | Description |
|---------|-------------|
| `/mp_status` | Proxy status, uptime, connections |
| `/mp_secrets` | List all users with active connections |
| `/mp_link [label]` | Get proxy details + QR code image, for all users or for one |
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
| `/mp_update` | Check for updates; a button installs them after a confirmation |
| `/mp_lockdown [on\|off]` | Toggle emergency panic lockdown defensive posture |
| `/mp_reach [countries]` | Can people in Iran and Russia, or in other countries, open the port? Asks check-host.net |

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
- 📢 System Broadcasts (`mtproxymax broadcast <msg>`) to the admin chat and everybody who uses the bot, with a count of delivered messages
- ⏰ Expiry alerts to the admin chat and webhooks, once each at 7 days, 3 days and 24 hours before the end and after it (not to the user)
- 🔴 Proxy down → instant notification + auto-restart attempt
- 🟢 Proxy started → sends connection details + QR codes
- 📊 Periodic traffic reports at your chosen interval

</details>

---

## 📊 Comparison

### MTProxyMax vs Other Solutions

| Feature | **MTProxyMax v1.5.1** | **mtg v2** (Go) | **Official MTProxy** (C) | **Bash Installers** |
|---------|:-:|:-:|:-:|:-:|
| **Engine** | telemt 3.x (Rust) | mtg (Go) | MTProxy (C) | Various |
| **Shared Quota Pools (`pool`)** | ✅ | ❌ | ❌ | ❌ |
| **Weekend/Holiday Data Passes (`calendar`)** | ✅ | ❌ | ❌ | ❌ |
| **Upstream Failover** | ✅ (after 3 failed checks) | ❌ | ❌ | ❌ |
| **Cover Domain Speed Test (`auto-sni`)** | ✅ | ❌ | ❌ | ❌ |
| **Emergency Evacuation (`evacuate`)** | ✅ (encrypted archive) | ❌ | ❌ | ❌ |
| **Multi-Channel JSON Webhooks** | ✅ (Discord/Slack/etc.) | ❌ | ❌ | ❌ |
| **Live Traffic View (`top`)** | ✅ | ❌ | ❌ | ❌ |
| **Network Fault Test (`chaos-test`)** | ✅ (Linux `tc netem`) | ❌ | ❌ | ❌ |
| **IP Reputation Check (`ip-score`)** | ✅ (Spamhaus) | ❌ | ❌ | ❌ |
| **Port Check from Other Countries (`reach`)** | ✅ (check-host.net) | ❌ | ❌ | ❌ |
| **FakeTLS V2** | ✅ | ✅ | ❌ (needs patches) | Varies |
| **Hardening Check (`dpi-inspect`)** | ✅ (Score /100) | ❌ | ❌ | ❌ |
| **Cover Domain Watchdog** | ✅ | ❌ | ❌ | ❌ |
| **Emergency Lockdown Switch** | ✅ | ❌ | ❌ | ❌ |
| **Kernel SYN Shield** | ✅ (>25 new connections/s per IP) | ❌ | ❌ | ❌ |
| **Per-IP Bandwidth Shaping (QoS)** | ✅ (kernel hashlimit) | ❌ | ❌ | ❌ |
| **Off-Peak Happy Hours** | ✅ | ❌ | ❌ | ❌ |
| **Multi-Port Pool Listeners** | ✅ (Kernel NAT) | ❌ | Multi-process | Varies |
| **Multi-Domain SNI Pools** | ✅ | ❌ | ❌ | ❌ |
| **TCP MSS Clamping** | ✅ | ❌ | ❌ | ❌ |
| **Small Packets Only for the First Answer (`client-mss tspu-fast`)** | ✅ (experimental) | ❌ | ❌ | ❌ |
| **Layer-4 LB Exporter (HAProxy/Nginx)** | ✅ | ❌ | ❌ | ❌ |
| **Cloudflare Dynamic DNS (DDNS)** | ✅ | ❌ | ❌ | ❌ |
| **Configuration Snapshots** | ✅ | ❌ | ❌ | ❌ |
| **Traffic Masking** | ✅ | ✅ | ❌ | ❌ |
| **Multi-User Secrets** | ✅ (unlimited) | ❌ (1 secret) | Multi-secret | Usually 1 |
| **Per-User Limits** | ✅ (conns, IPs, quota, expiry) | ❌ | ❌ | ❌ |
| **Per-User Traffic Stats** | ✅ (Prometheus) | ❌ | ❌ | ❌ |
| **Traffic per Day (`traffic daily`)** | ✅ (90 days) | ❌ | ❌ | ❌ |
| **Telegram Bot** | ✅ (29 commands) | ❌ | ❌ | ❌ |
| **Customer Reminders in Telegram (`remind`)** | ✅ (opt-in) | ❌ | ❌ | ❌ |
| **Customer Pages & Bot in EN / FA / RU** | ✅ | ❌ | ❌ | ❌ |
| **Admin Web UI (Charts, Users, Vouchers, Backups)** | ✅ | ❌ | ❌ | ❌ |
| **Interactive TUI** | ✅ | ❌ | ❌ | ❌ |
| **Proxy Chaining** | ✅ (SOCKS5/4, weighted) | ✅ (SOCKS5) | ❌ | ❌ |
| **Master-Slave Replication** | ✅ (rsync+SSH, systemd) | ❌ | ❌ | ❌ |
| **Geo-Blocking** | ✅ | IP allowlist/blocklist | ❌ | ❌ |
| **Ad-Tag Support** | ✅ | ❌ (removed in v2) | ✅ | Varies |
| **QR Code Generation** | ✅ | ❌ | ❌ | Some |
| **Auto-Recovery** | ✅ (with alerts) | ❌ | ❌ | ❌ |
| **One-Command Update** | ✅ (with update notice) | ❌ | ❌ | ❌ |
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
| **Background service** | Quotas, expiry, traffic counters, daily jobs and the Telegram bot (systemd or OpenRC). It runs on every install, also without a bot |
| **Replication sync service** | systemd timer pushing config to slave servers |
| **Prometheus endpoint** | `/metrics` on a local port (`mtproxymax metrics-port`; a random free one on new installations, 9090 on older ones) |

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

From an installed MTProxyMax instance, use **[w] WEB Proxy → Prepare a new WEB endpoint** or run the command below with your domain and addresses. This needs `tomli-w` (`python3-tomli-w` on Debian/Ubuntu, `py3-tomli-w` on Alpine).

~~~bash
sudo mtproxymax web prepare proxy.example.com PUBLIC_IP 127.0.0.1 127.0.0.1 http://127.0.0.1:18081 web-user --base-path /telegram/web
~~~

The default carrier is HTTPS and the default path is the domain root. Use `--carrier websocket` to request WebSocket explicitly, and `--port` to change the private Telemt listener port. The command writes a private candidate `config.toml`, `link.txt`, and reverse-proxy fragments. Applying the candidate requires an HTTPS frontend with a certificate for the public domain. Then run `sudo mtproxymax web apply <folder>`: it imports the endpoint and restarts the proxy once. If `mtproxymax status` says that the port for normal links is closed (an endpoint imported with v1.5), run `sudo mtproxymax web open-port`.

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

Rotation issues a new key for the same endpoint. Removal deletes the user's WEB profiles and access entry. When the last WEB user is removed, the WEB endpoint is turned off and normal links keep working; the next `web add` turns it on again. With several WEB domains, the last user of one domain cannot be removed while another domain is in use: disable the user, or add another one there first. If v1.5 was used to remove the last WEB user and the proxy does not start any more, `sudo mtproxymax start` of this version repairs the config. The Telegram bot exposes these controls, links and QR codes in **Users → WEB** in the superadmin's private chat. The `mtproxymax traffic` report includes imported WEB users.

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
mtproxymax secret purge-disabled        # Permanently purge disabled/expired (--force: without asking)
mtproxymax secret rename-prefix <o> <n> # Bulk rename matching prefix
mtproxymax secret note <label> [text]   # Attach notes/description (- deletes it)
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
mtproxymax template save <name> <conns> <ips> <quota> [days|date] [notes]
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
mtproxymax metrics-port [<number>|auto] # Show/set the local port of the engine's statistics (auto = random free one)
mtproxymax ip [get|auto|<address>]      # Get/set custom IP for proxy links
mtproxymax domain [get|clear|<host>]    # Get/set FakeTLS domain (clear = cloudflare.com)
mtproxymax mask-backend [host:port|default] # Set mask backend for non-proxy traffic (default = cover domain)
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
mtproxymax tune set <param> <value>     # Set a tunable (e.g. tg_connect, mask_relay_timeout_ms, log_level)
mtproxymax tune clear <param|all>       # Clear one or all tunings
```

Tunings are written into the generated `config.toml`. `mtproxymax tune list` shows all of them, including: `fake_cert_len`, `client_handshake`, `tg_connect`, `client_keepalive`, `client_ack`, `replay_check_len`, `replay_window_secs`, `ignore_time_skew`, `listen_backlog`, `max_connections`, `accept_permit_timeout_ms`, `prefer_ipv6`, `fast_mode`, `log_level`, `mask_relay_timeout_ms`, `mask_relay_idle_timeout_ms`.

</details>

<details>
<summary><b>Profiles</b></summary>

```bash
mtproxymax profile save <name>          # Snapshot current config
mtproxymax profile load <name> [--force] # Safety backup, restore, restart
mtproxymax profile list                 # List all saved profiles
mtproxymax profile delete <name>        # Delete a profile
```

</details>

<details>
<summary><b>Backup, Restore & Migration</b></summary>

```bash
# Regular (unencrypted) backups
mtproxymax backup                       # Create a timestamped backup
mtproxymax restore <file> [--force]     # Restore from a backup file (safety backup first)
mtproxymax backups                      # List available backups
mtproxymax backup autoclean [days]      # Delete backups older than N days

# Encrypted backups (AES-256 + PBKDF2)
mtproxymax backup --encrypt             # Create encrypted backup (password prompt)
mtproxymax backup restore-encrypted <file>  # Restore encrypted backup
# Or: mtproxymax restore --encrypted <file>

# Server migration (tarball-based — all settings, secrets, tags, bans, archives, profiles)
mtproxymax migrate export [file]        # Export all state to a tarball
mtproxymax migrate import <file> [--force] # Import a tarball (safety backup first)
```

The migrate workflow is perfect for server pivots: run `migrate export` on the old server, `scp` the tarball, run `migrate import` on the new server. The replication role of each server is kept. The portal and the Web UI are not started there by the import: it names the commands for those that you had enabled. The same goes for `reach watch`. With DDNS on, the new server points the DNS record to itself within about 5 minutes.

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
mtproxymax telegram disable             # Disable bot (quotas and expiry go on)
mtproxymax telegram remove              # Remove bot completely
```

</details>

<details>
<summary><b>Periodic Maintenance</b></summary>

```bash
mtproxymax sweep                        # Run all periodic tasks (the background service does it every 5 min)
mtproxymax auto-rotate [N|off]          # Auto-rotate secrets older than N days
# Monthly quota reset is per-secret: see `secret quota-reset` in User Secrets
```

The background service runs them every 5 minutes on every install, also without the Telegram bot: quotas, pools, expiry, monthly reset, auto-rotate, daily report, cloud backup, DDNS, failover, backup cleanup and, if you switched it on, `reach watch`. No cron job is needed.

</details>

<details>
<summary><b>Polish & Completion</b></summary>

```bash
mtproxymax completion                   # Emit bash tab-completion script
mtproxymax changelog                    # Show GitHub release notes since installed version

# Install bash completion (root):
mtproxymax completion | sudo tee /etc/bash_completion.d/mtproxymax >/dev/null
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
mtproxymax voucher create <count> <quota> <days> [conns] [ips] [tier] # Generate voucher codes
mtproxymax voucher list [active|all]        # List vouchers and redemption status
mtproxymax voucher revoke <code>            # Revoke an unused voucher code
mtproxymax voucher redeem <code> [label]    # Redeem voucher code locally
mtproxymax admin add <id> <superadmin|reseller> [label] # Add a Telegram admin (person or group)
mtproxymax admin checkrole <id>             # Show the role of an ID
mtproxymax admin remove <chat_id>           # Remove role-based Telegram admin
mtproxymax admin list                       # List configured Telegram admins
mtproxymax portal [enable|disable|port|generate|serve|stop|status] # Manage Self-Service Portal v2
mtproxymax language [en|fa|ru]              # Default language for customers (portal and bot)
mtproxymax remind [on|off|status]           # Bot reminders to customers about data and expiry (off by default)
mtproxymax webui [start|stop|status|token]  # Manage Token-Protected Admin Web UI
mtproxymax scanner-shield [enable|disable|update|status]  # Block known scanner networks
mtproxymax fleet [status|collect|nodes]     # State of the slave servers (nodes: one line each, for scripts)
mtproxymax backup-cloud [telegram|rclone|s3 <target>|push|status|off]  # Daily off-site backup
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
mtproxymax syn-shield [on|off|status]   # Drop more than 25 new connections/s per IP (burst 60)
mtproxymax shield [on|off|status]       # Smaller TCP packets (MSS 1360)
mtproxymax cover-shield [on|off|status|target <url>] # Forward probes to a real website
mtproxymax bbr [on|off|status]          # Toggle TCP BBR Congestion Control & ECN tuning
mtproxymax stealth [ultra|normal|status] # Engine replay window and cache size (restarts the proxy)
mtproxymax clamp-mss [on|off|status]    # Align TCP MSS to PMTU preventing packet drops
mtproxymax client-mss [status|off|tspu|tspu-fast] # Telemt client-side MSS (off=max speed, tspu=DPI evasion, tspu-fast=experimental)
mtproxymax domain-pool [<d1,d2,...>]    # Show or set the list of accepted cover domains
mtproxymax port-pool [add|remove|list]  # Listen on multi-port fallback pool via kernel NAT
mtproxymax lockdown [on|off|status]     # Engage emergency panic defense posture
```

**Forensics & Watchdogs:**
```bash
mtproxymax dpi-inspect                  # Check the Anti-DPI settings (/100 score)
mtproxymax cover-watchdog [test|auto]   # Test the cover domains; auto = switch if the first is dead
mtproxymax abuse-watch                  # List users with more than 50GB of traffic
```

**Bandwidth Shaping & Quotas:**
```bash
mtproxymax qos [set <mbps>|off|status]  # Speed limit per IP and direction, in Mbit/s
mtproxymax speed-limit [set <port|global> <down_kbps> [up_kbps]|remove <port|global>|list|clear]  # Speed limit per port
mtproxymax happy-hours [set <win>|off]  # Define off-peak unmetered traffic windows
mtproxymax notify-expiry                # Send a list of accounts that expire within 7 days
mtproxymax broadcast <message>          # Send system announcement via Telegram bot
```

**DevOps & Clustering Automation:**
```bash
mtproxymax export-lb [haproxy|nginx]    # Generate Layer-4 TCP load balancer config snippets
mtproxymax ddns [set|run|status|off]    # Manage Cloudflare Dynamic DNS public IP updater
mtproxymax diag-dump                    # Create full forensic diagnostic bundle (.tar.gz)
mtproxymax snapshot [create|restore|list] # Point-in-time configuration tarballs (restore makes a safety backup)
```

**Operations, Briefings & Onboarding Suite:**
```bash
mtproxymax backup send-tg [file]        # Push backup archive directly to Telegram bot chat
mtproxymax daily-report [on <HH:MM>|off|run]  # Daily summary by Telegram, in server time
mtproxymax ssh-shield [on|off|status]   # Enable fail2ban SSH brute-force intrusion shield
mtproxymax net-grade                    # Benchmark international routing & calculate A+/A/B/C grade
mtproxymax onboard [label]              # Interactive step-by-step user onboarding wizard
```

**Performance, Diagnostics & Self-Healing Suite:**
```bash
mtproxymax tcp-boost [on|off|status]    # Activate Linux Kernel TCP BBR & Fast Open booster
mtproxymax tcp-clean [on|off|status]    # Activate aggressive keep-alive dead mobile socket reaper
mtproxymax socket-boost [on|off]        # Apply ultra-low latency kernel socket queue expansion
mtproxymax tls-pad [auto|off|rotate]    # Certificate length while the cover site cannot be read
mtproxymax honeypot [on|off|status]     # Forward probes to the cover site (traffic masking)
mtproxymax leak-scan [number]           # Users connected from more than <number> IP addresses
mtproxymax cert-check [domain]          # Inspect cover domain SSL/TLS certificate health
mtproxymax clone-link [--with-passwords] # One line that installs a new server with these settings
mtproxymax bootstrap <base64>           # Take over the settings of a clone-link line
mtproxymax heal                         # Run emergency RAM & dead socket cleanup immediately
mtproxymax auto-heal [on|off|status]    # Enable background automated RAM/socket self-healer
mtproxymax tcp-fastpath [on|off]        # TCP window scaling, SACK & path MTU probing optimizer
mtproxymax ram-tune [auto|off]          # Auto-detect RAM & apply optimal TCP memory buffers
mtproxymax resources [status|clear|set] # Configure or reset container CPU/memory limits
mtproxymax port-hop [add|remove|list]   # Dynamic multi-port NAT range redirection
mtproxymax cpu-tune [on|off|status]     # Multi-core IRQ packet spreading (RPS/RFS)
mtproxymax eco-mode [on|off|status]     # Smaller socket buffers for micro-servers
mtproxymax decoy [status|off]           # Show what scanners get as an answer
mtproxymax geofence [allow|block|add|remove|status|off] <CC,CC>  # Only these countries, or all but these
mtproxymax chaos-test [drop|latency|restore|status]   # Packet loss or latency on loopback, for tests
mtproxymax ip-score [check|status]      # Ask the Spamhaus blocklist about this server
mtproxymax reach [ir|ru|tr|all|<CC>] [--port N] [--json] [--yes]  # Can other countries open the port? (check-host.net)
mtproxymax reach watch [on [hours]|off|status]        # Regular check with an alert when it changes (off by default)
mtproxymax pool [create|add|remove|delete|list]       # One traffic limit for several users
mtproxymax calendar [weekend-pass <on|off>|holiday-bonus <on|off>|status|off]  # Free weekend & holiday bonus
mtproxymax guest <label> <24h|7d|500mb|1gb>           # Link that ends after a time or an amount of traffic
mtproxymax top [loop|once]              # Live ranking of users by traffic
mtproxymax evacuate [ip] [user]         # Encrypted archive of everything, copied to a new server
mtproxymax webhook [add|remove|list|test] [url]       # JSON alerts for Discord/Slack/DingTalk
mtproxymax qr-sheet [output.html]       # Printable HTML page with all QR codes
mtproxymax export-report [html|csv]     # Report of users, traffic and quotas
mtproxymax export-client [label|all]    # Print the tg:// link of one or all users
mtproxymax dc-optimize [benchmark|apply|status]       # Latency to the Telegram datacenters
mtproxymax auto-sni [test|apply|status] # Measure cover domains; apply = use the fastest
mtproxymax failover [on|off|status]     # Switch to a working upstream after 3 failed checks
mtproxymax quota-mode [manager|engine|status]         # Who stops a user at the quota
mtproxymax ssl [issue <domain>|status|clear]          # Self-signed certificate (not Let's Encrypt)
```

</details>

<details>
<summary><b>Monitoring</b></summary>

```bash
mtproxymax traffic                      # Per-user traffic breakdown and server total
mtproxymax traffic daily [user] [--days N] [--json]  # Traffic per day, up to 90 days
mtproxymax traffic reset-all [-y]       # Reset both server-wide total and all user counters
mtproxymax traffic reset-users          # Reset all per-user traffic counters
mtproxymax traffic reset-global [-y]    # Reset server-wide total counter only
mtproxymax connections                  # Live active connections per user
mtproxymax metrics                      # Engine metrics dashboard
mtproxymax metrics live [seconds]       # Auto-refresh metrics (default: 5s)
mtproxymax logs                         # Stream live logs
mtproxymax health                       # Quick health check (exit code 1 = a problem)
mtproxymax doctor                       # Comprehensive diagnostics (exit code 1 = a problem)
mtproxymax upload-test                  # Audit proxy upload mechanisms, socket write buffers & DC egress
mtproxymax verify                       # End-to-end install check (exit code 0 = all passed)
mtproxymax port-check                   # Test if the port answers, from this server itself (from outside: reach)
mtproxymax speedtest                    # Outbound bandwidth/latency test from server
mtproxymax uptime                       # One-line status (scriptable)
mtproxymax <command> --help             # Help for one command; never runs it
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
mtproxymax update                       # Update script, background service, bot and engine (asks first)
mtproxymax update --yes                 # Install without asking
mtproxymax update --check               # Only report whether there is an update
```

</details>

---

## 💻 System Requirements

| Requirement | Details |
|-------------|---------|
| **OS** | Ubuntu, Debian, CentOS, RHEL, Fedora, Rocky, AlmaLinux, Oracle Linux, Raspbian, Alpine |
| **Docker** | Auto-installed if not present |
| **RAM** | 256MB minimum |
| **Access** | Root required (only `help`, `version` and `completion` work without) |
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
| `/opt/mtproxymax/failover.conf` | Upstream failover on/off |
| `/opt/mtproxymax/eco_mode.conf` | Lightweight memory conservation mode status |
| `/opt/mtproxymax/bot_languages.conf` | Languages of the bot's customers (chat ID, chosen, language of the app) |
| `/opt/mtproxymax/relay_stats/daily_traffic` | Traffic per day of the last 90 days (`daily_traffic_now`: today) |
| `/opt/mtproxymax/backups/` | Automatic backups (auto-cleaned via `BACKUP_RETENTION_DAYS`) |

</details>

---

## 📋 Changelog

Click a version to open its notes. Updating to v1.5.1? Open it and see *Read this first* before you run `mtproxymax update`.

<details>
<summary><b>v1.5.1-LTS</b> — Reach Check, Traffic per Day, Customer Languages, Security Hardening</summary>

New features, and many repairs after a full review of the script. The engine is Telemt 3.5.18 (`3.5.18-70e3ecc`). It contains security hardening, so please update: `mtproxymax update`, then `mtproxymax restart`. Existing links keep working.

- **Engine update of 28 December 2026: Telemt 3.5.18.** Already on v1.5.1? Run `mtproxymax update`: it downloads the new engine and restarts the proxy once, which drops connections for a few seconds. Links and settings stay the same. If the proxy does not start with the new engine, the old one comes back.
  - The imitated TLS records of the engine no longer contain a byte with a fixed value, which a censor could have looked for.
  - If the engine cannot read the TLS profile of the cover domain at start, it tries again soon instead of waiting for the next regular refresh.
  - Many repairs in the connection to Telegram through its middle servers, in user limits after a user is deleted, and in the memory limit inside containers. Full list: [Telemt 3.5.18](https://github.com/telemt/telemt/releases/tag/3.5.18).
  - The Admin Web UI shows the engine version that is really installed. It always said 3.5.17.
- **Fix of 28 December 2026: "Address already in use".** The engine needs a second port for its statistics, open only on the server itself. It was always 9090, which Cockpit and Prometheus also use. The engine then stopped, and did not say which port it meant. **Do you have this problem?** Run `mtproxymax update`, then `mtproxymax restart`.
  - New installations use a random free port (20000 to 29999). Existing servers keep theirs as long as it works, so a Prometheus that reads 9090 is not affected.
  - If another program has the port, a start, restart or update chooses a free one and saves it. If a program takes it later, for example after a reboot, the regular check repairs the proxy within about 5 minutes. The same goes for extra port instances; on a replication slave, change those on the master.
  - Setup names the program that has port 443 and suggests a free port: press Enter to take it, or enter your own.
  - New: `mtproxymax metrics-port [<number>|auto]`, also in the settings menu, shows or changes the port of the statistics. Messages about a port in use name the port and the program, also in `mtproxymax status`.

- **New features** (what contacts an outside service or writes to customers is off until you switch it on):
  - **`mtproxymax reach [ir|ru|tr|all|<country codes>]`** asks test servers of check-host.net in other countries whether they can open your proxy port, and compares with two more countries, so a closed firewall is not mistaken for a block. It sends the address and port of the proxy to check-host.net and asks before the first time (`--yes` for scripts). Also in the menu (Proxy Management → 6) and in the bot (`/mp_reach`, superadmin only).
  - **`mtproxymax reach watch on [hours]`** checks from Iran and Russia regularly. Telegram and webhooks get an alert when two checks in a row show that a country cannot connect any more, or can again. If geo-blocking on the server lets in no other country to compare with, the alert says that it can be a block or a closed port. `migrate import` never turns this check on for the new server; `restore`, `profile load` and `snapshot restore` do so only if you have already said yes to `reach` there.
  - **`mtproxymax client-mss tspu-fast`** (experimental) cuts only the first answer of the server into small packets and then uses normal ones. In our test it was about as fast as `off`, while `tspu` had a third of the speed. The first packet of the client is not cut, so it can fail where `tspu` works. `off` and `tspu` are unchanged.
  - **`mtproxymax traffic daily [user] [--days N] [--json]`** shows download and upload per day for the server and each user, with a bar chart, for up to 90 days. Also in the traffic menu. Recording starts with this update: traffic that was not counted before it goes to the totals only. Resets, restarts and renames do not change the days.
  - **Admin Web UI** with tabs: *Overview* (connections and speed of the last 15 minutes while the page is open, traffic of the last 30 days for the server or one user), *Vouchers* (list, filter, create up to 50 at once, copy, revoke) and *Backups* (list, create, download; restoring stays on the server). The user list, WEB status and audit log moved to their own tabs. The browser runs only the page's own script (Content-Security-Policy).
  - **Customers can use English, Persian and Russian.** The self-service portal and the bot's answers to customers (`/start`, `/my_status`, `/redeem`, `/support`) follow the language of the browser or the Telegram app. Customers can switch on the page or with the new `/language` command. `mtproxymax language en|fa|ru` sets the default for everybody else. Admin texts stay English.
  - **`mtproxymax remind on`** lets the bot write to customers who used `/redeem`: at 80% and 95% of their data, 3 days and 1 day before the end, and when their access ended. Each message is sent once, and turning it on sends nothing about the past.

- **Read this first — what behaves differently:**
  - **Make a backup first** (`mtproxymax backup`) and copy it to another computer. `update` cannot go back to v1.5. The new version reads backups of v1.5 and v1.4.
  - **Restart once.** The engine reads its new configuration only at start. The restart drops connections for a few seconds.
  - **Quotas, shared pools and expiry dates are now enforced every 5 minutes, also without the Telegram bot.** Users who are already over their limit are turned off at the first check after the update. Users whose monthly reset was due this month start at 0 before that check; if the reset day is still to come, they stay off until then.
  - **No Telegram bot on this server? The other regular work starts now, too.** In v1.5 and older only the bot did it. Old keys and backups are spared at first:
    - *Auto-rotate* (if set): the age of old keys counts from the update. With `auto-rotate 90`, no key from before the update is rotated for 90 days; then all of them are rotated together. `mtproxymax auto-rotate off` turns it off.
    - *Clean-up of old backups* (30 days unless you changed `BACKUP_RETENTION_DAYS`): nothing is deleted before that time has passed since the update.
    - *Auto-heal, `failover` and cloud backups* work from the first minutes, if they are on. The first cloud backup is sent within minutes. A replication slave sends a daily one only if you turn it on there: the setting that v1.5 copied from the master does not start it. With auto-heal or a webhook, a proxy that is down is started again, unless you stopped it.
    - The first command after the update says what applies to this server. `mtproxymax status` shows the dates until then.
  - **DDNS now runs by itself, with or without a bot.** If the record points to another address after the update, it stays so until you run `mtproxymax ddns run` once.
  - **A user you turned off stays off.** A monthly reset, extension, higher quota or voucher turns on only users who were stopped by a limit. Users whom v1.5 stopped and whose usage was already reset count as turned off by you; enable them once with `mtproxymax secret enable <label>`.
  - **Settings that the engine reads only at start now restart the proxy**, for example the domain pool, stealth, SNI policy, cover shield, lockdown, upstreams and `tune`. If the engine does not start with the new value, the old one comes back.
  - **`qos` means real Mbit/s per IP and direction.** Older versions let 8 times the number through. The update keeps the speed and corrects the number; run `qos set <n>` for the real lower limit.
  - **In an admin group, only group administrators and people in `admins.conf` control the bot.** Add others with `mtproxymax admin add <id> superadmin`.
  - **Webhooks get alerts only**, no bot replies or reports. They also get them (and auto-restart works) when no Telegram bot is set up.
  - **Replication slaves refuse changes** to users, upstreams, extra ports, and to vouchers, bans, tags and other lists that came from the master. Make them on the master. Update the master first; it brings its version to the slaves.
  - **A used voucher code never makes a second account**, also when its account was removed, purged or archived.
  - **A slave whose proxy is down is started by the next sync**, unless it was stopped with `mtproxymax stop`.
  - **Traffic masking off and cover shield on?** The engine does not accept the `dd` links of such a server. All links are now shown as `ee` links, which work: send your users the new ones (`mtproxymax secret link <label>`).
  - **Scripts:** `--help` never runs a command, and many commands that returned 0 after a failure now return 1. This includes `link`, `qr` and the exports when the address of the server is unknown, a mistyped option of `secret remove`, `secret rotate` and `backup`, a missing `on` or `off` for `calendar`, a batch in which any user failed, `replication test` when a slave fails or the name is unknown, `health` when neither normal nor WEB links can work, and `doctor` in maintenance mode, while the background service is stopped or while the daily cloud backup fails. `export-client` prints `tg://` links also without a format; `clash` and `singbox` are refused with exit code 1, because these programs do not support MTProto. `secret rotate <label>` refuses unknown options and then changes nothing. `secret quota-reset <label>` without a day shows the current day; it used to delete the reset. `uptime` can also print `starting` or `crash loop`. Download and upload were swapped in most views and are correct now; JSON fields are unchanged.
- **Security hardening:** Access to the engine's internal interface, bot roles and bot setup, webhook content, portal, encrypted `evacuate` archives, and `clone-link` (leaves passwords out unless you add `--with-passwords`). Values in settings and lists that come from an archive are checked more strictly. If the PROXY protocol is on, open the Settings menu and set the addresses of your load balancer as trusted.
- **Users, quotas & vouchers:**
  - Commands that run at the same time, a full disk or an invalid limit no longer lose users, settings, tags, pools, vouchers or traffic counters. A new user, setting or ban also survives a power cut right after the command.
  - A saved change that did not reach the engine, for example because the command was killed, is applied within 5 minutes. This includes changes made with `--no-restart`.
  - `secret add-batch`, `remove-batch` and `purge-disabled` save once for all users and are 3 to 4 times faster. `secret top` ranks by the stored traffic, so a restart does not empty it.
  - A voucher renewal adds the days to the days left and keeps unused quota and the larger device limits, as long as the account has not expired. `voucher revoke` works only on unused codes.
  - Happy hours, weekend pass and holidays now really do not count. The holiday bonus is free traffic on 1 Jan, 21 Mar, 31 Oct, 25 Dec and 31 Dec, not extra gigabytes. `happy-hours set` refuses a window with equal start and end.
  - Engine quota mode remembers usage after a restart. `pool remove <pool> <user>` removes one member. Templates take an expiry in days, and `import` reports invalid rows.
  - Traffic after a restart of the engine is counted in full, also when the restart happens between two readings.
  - The traffic total of the server no longer gets too high when users were idle for more than 24 hours, and an incomplete answer of the engine is not counted. Quotas of single users were not affected by idle users. A total that is already too high is not corrected; `mtproxymax traffic reset-global` starts it again.
  - Vouchers that were redeemed with v1.5 are marked as used. Codes that v1.5 applied to an existing account cannot be recognised; check `voucher list active` and revoke what was used.
  - Users with an unreadable expiry date are off, and `status` names them. A new expiry date that is already past gets a warning.
  - Quotas, traffic counting and auto-restart go on when the clock of the server is corrected, for example shortly after a boot.
  - A voucher that is cut off while it is used counts only once.
  - `secret add` refuses names that start with `-`; `secret import` still takes them from old servers. For such a user write `--` first: `secret remove -- <label>`.
- **Install, update & restore:**
  - Running the installer again keeps users and settings; deleting everything needs the typed word `delete`.
  - One `mtproxymax update` updates script, bot and engine, and refuses incomplete downloads. New: `update --check` and `update --yes`. Coming from v1.4.2, run `mtproxymax update` twice: the first run is still the old updater, which does not fetch the new engine. The auto-update setting never installed anything and is now called *Update notice*.
  - A start uses the engine that the server has, until `update` has fetched the pinned one. Only a server without any engine downloads or builds one at start.
  - If a restored or imported bind address does not exist on the server, the proxy listens on all addresses and says so.
  - `restore` removes extra ports that are not in the backup. In menus, Ctrl-D cancels, and Enter keeps the current value or takes the default that is shown.
  - Ctrl-C or a lost SSH connection no longer cuts a start, stop, restart, `instance add`, rename or voucher in half: it is finished, or nothing has changed yet. The same goes for the step of `migrate import`, `snapshot restore` and `profile load` that replaces the files and restarts the proxy. After a killed restart, the regular check starts the proxy and its extra ports again within 5 minutes.
  - Commands that start or stop the proxy at the same time wait for each other, up to one minute, instead of reporting a failure.
  - `restart` keeps the old engine running when the disk is too full for a new container. `start` on a running proxy restarts the engine when it does not serve the saved port, for example after a power cut.
  - `restore`, `migrate import`, `profile load` and `snapshot restore` make a safety backup first and stop if that fails (`--force` goes on). This also covers servers with a WEB endpoint. Files that did not exist at save time are removed, but never vouchers, admins or archived users. `migrate import` keeps the replication role of the server, and names the commands that start the portal and the Web UI when they were on; so does `restore`. `restore` with an encrypted backup (`.tar.gz.enc`) names the right command, `mtproxymax backup restore-encrypted <file>`.
  - `restore` and `migrate import` take over only known data files, and refuse archives with links.
  - Restoring a backup from before the update lets a monthly reset that is due this month run again, so these users are not turned off. Traffic since a backup from v1.5 or older goes to the totals only, not to one day.
  - Snapshots now also hold the monthly reset days and the shared pools. A profile or snapshot that turns auto-rotate on, on a server where it never ran, counts the age of old keys from that moment, as `restore` and `migrate import` do.
  - `backups` also lists encrypted files. After an update from the menu of an older version, the menu shows its prompts and the notice about new regular work.
  - The clean-up of old backups deletes only files that MTProxyMax named itself, and always keeps the 3 newest data backups. Temporary files that a power cut or a killed command left behind are removed after a day.
  - Uninstall also removes its firewall rules and kernel settings, also on a full disk, and first waits for other commands that still run. The installer accepts AlmaLinux, Oracle Linux and Raspbian.
- **Firewall, network & tuning:**
  - Extra port instances start again, and their traffic now counts towards quotas, pools and reports. Bans, geo-blocking, shields and speed limits come back after a reboot, follow port changes and cover all proxy ports. Removing the last country from a geo-blocking whitelist goes back to blacklist mode, so nobody is locked out. A ban that you lifted does not come back with rules saved by iptables-persistent. Thousands of bans load in seconds, and `unban` is fast with a long list. A ban list entry that means every address is not loaded any more, because it would lock you out as well.
  - `port-pool` and `port-hop` refuse SSH ports and ports in use. The other way round, extra ports, portal, Web UI and `web apply` refuse a port that the pool or a port-hop range sends to the proxy, `portal port` also while the portal is stopped. `ssh-shield off` keeps fail2ban if something else uses it. `speed-limit` works per port or for all proxy ports together, and leaves foreign traffic shaping alone.
  - `failover` switches to another upstream after 3 failed checks (about 10 to 15 minutes). `auto-sni apply` keeps your old domains valid. `lockdown off` and `cover-shield off` bring back the earlier settings. `cover-shield on` also turns traffic masking on if it was off; links that start with `dd` then stop working, and the command says so. So do `honeypot on` and the Settings menu.
  - With several cover domains (also after `auto-sni apply` or `domain-pool`), probes for every domain except the first went to the wrong site, which gives the proxy away. Each probe now goes to the domain that it asks for, after the restart. If you set one site for all, `verify`, `doctor` and `cover-shield status` check it for every cover domain.
  - `cover-shield on` without an address sends probes to your cover domain. v1.5 sent them to cloudflare.com, which gives a proxy with another cover domain away. The update does not change a shield that is already on: `cover-shield status`, `verify` and `doctor` warn, and `mtproxymax mask-backend default` repairs it.
  - Boosters survive a reboot, and `off` restores the previous kernel values. `tune` checks values against the engine's ranges; parameters that the engine never knew are gone, and `conntrack_control` is refused.
  - `heal` keeps stricter kernel values, and `auto-heal off` and uninstall put the earlier ones back. Values that v1.5 changed were not noted; they stay until a reboot.
  - Maintenance mode is visible in `status`, `status --json` (new field `maintenance`), `health`, `doctor`, `verify`, `digest`, the main menu and the bot. `info` and `sni-policy` show what is really in force, and `verify` checks every domain of a pool. When Docker is stopped, `start`, `health`, `doctor` and `verify` say so.
  - `port-check` says that it tests only from the server itself; `reach` tests from outside. `ping-dc` and `upload-test` no longer hang at a data centre that accepts the connection and stays silent, and `net-grade` no longer shows working ones as down. `export-lb` uses the public address of the server and is for a separate load balancer machine.
- **Telegram bot:** Setup with a one-time code. Expiry alerts once each at 7 days, 3 days, 24 hours and after the end. The daily report is really sent. `/mp_update` can install updates. Long replies arrive complete, and broadcasts report how many were delivered and whether they were cut off. `/redeem` takes only the code, and its answer says whether the code is still valid. A refused command shows the reason, for example on a slave. `/mp_link <label>` sends the link of one user. The periodic report no longer counts users who have expired already as expiring soon. `/my_status` shows the end date as `2027-01-30 23:59 UTC`.
- **WEB, portal, replication & backups:**
  - New `web apply <folder>` puts a prepared WEB endpoint into service and keeps the normal proxy port open. Importing an endpoint with v1.5 closed that port: `status` and links now say so, and `web open-port` opens it again.
  - Removing the last WEB user turns the WEB endpoint off, and normal links keep working; the next `web add` turns it on again. With v1.5 the proxy did not start any more after that: `mtproxymax start` repairs it. The engine checks each WEB change first, and WEB users can also be changed while the proxy is stopped.
  - Portal and Web UI are services that survive a reboot. `portal disable` deletes all user pages; `portal serve --bind <ip>` (setting `PORTAL_BIND`) chooses the address.
  - Slaves apply user changes without a restart and keep their own settings, WEB endpoints, admins and logs. `replication promote` locks out the old master. An SSH user other than root works if it has `sudo` without a password on the slave.
  - The portal page says when the server does not answer instead of "not found", and *Copy Link* also works on plain HTTP pages. `voucher revoke` is in the audit log.
  - DDNS (every 5 minutes) and cloud backups (once a day) now run by themselves, also without the bot. `ddns status` and `backup-cloud status` show the last result. Telegram and webhooks get one alert when the daily cloud backup starts to fail and one when it works again; `doctor` and the daily briefing warn meanwhile. `backup-cloud telegram` takes a chat number or an `@name`, `rclone` and `s3` take a remote from `rclone config`, for example `myremote:backups`.
  - Webhooks that a slave got from its master receive each expiry alert once, from the master. A slave with its own Telegram bot still sends them as well.
  - An extra port with the same number as the main port of a slave is left out there; the main proxy serves its users.
- **Commands that promised too much now say what they do:** `ssl` makes a self-signed certificate only. `geofence` controls the real geo-blocking. `decoy` has no website of its own, and `honeypot` is traffic masking. `shield` only makes packets smaller, and `tls-pad` sets the fallback certificate length. `leak-scan` counts IP addresses, and `scanner-shield` uses a built-in list.
- **Tests:** New suites for the new features, quotas, firewall, Telegram, replication, WEB and the install life cycle. CI also starts the pinned engine and makes a real FakeTLS handshake.

</details>

<details>
<summary><b>v1.5-LTS</b> — Telemt 3.5.17, Admin Web UI, Portal v2, Telemt WEB Proxy &amp; Full-Codebase Hardening</summary>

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

</details>

<details>
<summary><b>v1.4.2-LTS</b> — Telemt 3.5.9, Safe Self-Healing &amp; Alpine Matrix CI</summary>

- **Telemt Engine 3.5.9 / 3.5.8:** Multi-call firewall binary `argv[0]` support (`xtables-nft-multi`), transactional conntrack reconciler with rollback, fenced ME lifecycle, per-incarnation user admission authority, and the `direct_relay_buffer_budget_max_bytes` tunable.
- **Self-Healing & Portability ([#146](https://github.com/SamNet-dev/MTProxyMax/pull/146)–[#156](https://github.com/SamNet-dev/MTProxyMax/pull/156)):** Non-destructive retryable `run_heal` liveness probes (#152), BusyBox FD `flock` locking & 100% green Alpine Linux support (#146), atomic voucher state transitions & aliases (#155/#156), `SIGPIPE` pipeline hardening (#151), pure-bash civil calendar arithmetic (#148/#150), Prometheus `telemt_user_octets_*_total` scraper fix (#149), accurate init detection (#147), multi-distro CI matrix (#153), and native Telegram `setMyCommands` inline menus (#140–#143).

</details>

<details>
<summary><b>Older Releases (v1.0.0 – v1.4.1-LTS)</b></summary>

- **v1.4.1-LTS:** Telemt `3.5.7` (`4ca7418`), atomic `[p, p+1]` multi-instance port pair isolation (#135), masking backend priority & loop defense (#128), in-place hot-reload inode preservation (#134), Telegram reseller RBAC (#132), Alpine OpenRC service support (#130), LXC container RAM detection (#127), `upload-test` diagnostics (#126), and atomic restart confirmations (#125).
- **v1.4.0-LTS:** per-port `tc`/`htb` bandwidth shaping (`speed-limit`), multi-server fleet federation (`fleet`), self-signed certificates (`ssl`), cloud/Telegram backups (`backup-cloud`), dual-tier Telegram bot with scoped `setMyCommands`, and full strict-mode audit across 18.3k lines.
- **v1.3.1:** TCP BBR & ECN tuning (`bbr`), Anti-DPI shield (`shield`), and reverse-proxy cover shield (`cover-shield`).
- **v1.3.0:** Eco-mode (`eco-mode`), active probe decoy routing (`decoy`), shared quota pools (`pool`), calendar scheduling (`calendar`), 1-click evacuation (`evacuate`), multi-channel webhooks (`webhook`), and autonomous SNI hunter (`auto-sni`).
- **v1.2.0:** Batch commercial vouchers (`voucher`), RBAC (`admin`), static Status Portal (`portal`), Shodan/Censys scanner shield (`scanner-shield`), and HAProxy/NGINX exporter (`export-lb`).
- **v1.1.0:** Kernel SYN shield (`syn-shield`), stealth presets (`stealth`), TCP MSS clamping (`clamp-mss`), and multi-domain SNI pool (`domain-pool`).
- **v1.0.10:** Executive digest (`digest`), DC latency benchmark (`ping-dc`), Base64 subscriptions (`secret sub`), and JSON database export.
- **v1.0.0 – v1.0.9:** Initial launch with `telemt` Rust engine, interactive TUI & CLI, FakeTLS masking, master-slave `rsync+SSH` replication, tags, templates, soft-delete archives, and persistent traffic accounting.

</details>

---

## 🙏 Credits

Built on top of **telemt** — a high-performance MTProto proxy engine written in Rust/Tokio. All proxy protocol handling, FakeTLS, traffic masking, and per-user enforcement is powered by telemt.

---

## 💖 Donate

If you find MTProxyMax useful, consider supporting its development:

[**samnet.dev/donate**](https://www.samnet.dev/donate/)

---

## 📄 License

MIT License — see [LICENSE](LICENSE) for details.

The **telemt engine** (included as a Docker image) is licensed under the [Telemt Public License 3 (TPL-3)](https://github.com/telemt/telemt/blob/main/LICENSE) — a permissive license that allows use, redistribution, and modification with attribution.

Copyright (c) 2026 SamNet Technologies

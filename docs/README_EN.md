<div align="center">

<a href="BEGINNER_GUIDE.md"><img src="cta_guide.svg" alt="vps-singbox-runbook Banner" width="100%" /></a>

<br />

[![Release](https://img.shields.io/github/v/release/CatEacc/vps-singbox-runbook?style=flat-square&color=6366f1&label=Release)](https://github.com/CatEacc/vps-singbox-runbook/releases)
[![Stars](https://img.shields.io/github/stars/CatEacc/vps-singbox-runbook?style=flat-square&color=38bdf8&label=Stars)](https://github.com/CatEacc/vps-singbox-runbook/stargazers)
[![sing-box](https://img.shields.io/badge/sing--box-v1.14.11-6366f1?style=flat-square)](https://github.com/SagerNet/sing-box/releases)
[![Memory](https://img.shields.io/badge/Memory-~20MB%20Single%20Binary-10b981?style=flat-square)](#)
[![CI Check](https://img.shields.io/github/actions/workflow/status/CatEacc/vps-singbox-runbook/ci.yml?style=flat-square&label=CI)](https://github.com/CatEacc/vps-singbox-runbook/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b?style=flat-square)](../LICENSE)

<p>
  <a href="../README.md"><b>中文文档</b></a> ·
  <b>English</b> ·
  <a href="README_RU.md"><b>Русский</b></a> ·
  <a href="../skills/cateacc-singbox/SKILL.md"><b>AI Agent Skill</b></a> ·
  <a href="#quick-start"><b>Quick Start</b></a> ·
  <a href="#deployment-modes"><b>7 Modes</b></a> ·
  <a href="https://github.com/CatEacc/vps-xray-runbook/blob/main/SNI_STATUS.md"><b>Daily SNI Monitor</b></a> ·
  <a href="#faq"><b>FAQ</b></a> ·
  <a href="https://cateacc.github.io/"><b>Portal</b></a>
</p>

<p><strong>Single-binary sing-box setup with no panel or Docker (~20MB RAM, zero deprecation warnings).</strong></p>

<sub><b>Zero-deprecation sing-box v1.14.11 single-binary deployment script</b> — ~20MB resident memory, zero panel overhead, 7 interactive modes covering VLESS REALITY Vision, Hysteria2 (port hopping + optional Salamander obfuscation + <code>pinSHA256</code>), WebSocket + Cloudflare CDN, per-user <code>auth_user</code> residential relay routing, and Clash/Mihomo YAML export.</sub>

<br /><br />

<img src="demo_singbox.gif" alt="vps-singbox-runbook 256MB LXC one-line deployment demo" width="90%" />

</div>

---

## Quick Start

Run as `root` on Debian or Ubuntu:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

Before every restart, `singbox.sh` runs `sing-box check -c /etc/sing-box/config.json` and automatically rolls back to the previous `.bak` config if validation or startup fails.

### AI Agent Skill (Claude Code / Codex / Cursor / Antigravity)
Prefer letting an AI agent deploy and verify your VPS? Install the bundled [`skills/cateacc-singbox/SKILL.md`](skills/cateacc-singbox/SKILL.md) with one command:

```bash
npx skills add CatEacc/vps-singbox-runbook
```

---

## Deployment Modes

| Mode | Protocol / Function | Best For |
| :--- | :--- | :--- |
| **1** | **VLESS + TCP + REALITY (Vision)** | Primary low-latency daily driver with audited 9-region non-Cloudflare SNI probing |
| **2** | **Hysteria2 (QUIC)** | High-packet-loss or congested networks; supports UDP port hopping, optional Salamander obfuscation, and `pinSHA256` / SPKI pinning |
| **3** | **VLESS + WebSocket + TLS (CF CDN)** | Rescuing blocked IPs or mobile carrier routes via Cloudflare CDN with live preferred-IP testing |
| **4** | **Dual-Stack (REALITY + Hysteria2)** | Runs TCP REALITY and UDP Hysteria2 fallback together on a single VPS |
| **5** | **Export Links & Clash/Mihomo YAML** | Re-print all user share links (`vless://`, `hysteria2://`), QR codes, and Clash/Mihomo YAML configs |
| **6** | **Multi-User & Residential Relay** | Add 1-50 users on the same port and route selected `auth_user` entries through external SOCKS5/HTTP residential proxies without hijacking direct users |
| **7** | **Status / Update / Uninstall** | Inspect service health, upgrade `sing-box`, or cleanly remove the installation |

---

## Why sing-box v1.14.11 Zero-Deprecation?

- **Strict v1.14+ Schema**: Uses modern `route.rules` actions (`"action": "sniff"`, `"action": "reject"`), modern DNS server format, and `route.default_domain_resolver` — zero deprecation warnings under `sing-box v1.14.11`.
- **Ultra-Low Memory (~20MB)**: Single Go binary managed directly by `systemd` without web panels or Docker containers, ideal for 256MB-512MB NAT/VPS instances.
- **Dual-Layer Outbound TCP 25 Block**: Blocks outbound SMTP (`TCP 25`) at both host `nftables` (`smtp-guard.service`) and `sing-box` routing (`{"port": [25], "action": "reject"}`) while keeping `465`/`587`/`993` open.
- **Certificate Pinning (`pinSHA256`)**: Self-signed Hysteria2 nodes automatically compute and embed SHA-256 certificate fingerprints in exported links and Clash YAML to prevent MITM attacks.
- **CI-Verified Configs**: Every commit is checked by GitHub Actions CI running `shellcheck` and real `sing-box check` end-to-end regression tests.

---

## FAQ

### How does `vps-singbox-runbook` compare to `vps-xray-runbook`?
Choose `vps-singbox-runbook` if you want a minimal single-binary `sing-box v1.14.11` server (~20MB RAM) with native Hysteria2 port hopping and zero panel overhead. Choose [CatEacc/vps-xray-runbook](https://github.com/CatEacc/vps-xray-runbook) if you want a 3x-ui web panel (`setup.sh`), Alpine OpenRC support, or Xray-exclusive `VLESS Encryption` / `XHTTP` (`pure.sh`).

### Can I mix direct users and residential-proxy relay users on the same port?
Yes. When adding a direct user onto a port that already has a relayed user, `singbox.sh` automatically splits inbound-level relay rules into per-user `auth_user` rules so direct users are never hijacked into another user's relay outbound.

### Are client configs included?
Yes. Mode 5 exports ready-to-import `vless://` / `hysteria2://` URIs and Clash/Mihomo YAML, and the repo includes a validated [client.json](client.json) template for native `sing-box` clients.

---

## CatEacc Open-Source Suite

| Repository | Purpose |
| :--- | :--- |
| [CatEacc/vps-singbox-runbook](https://github.com/CatEacc/vps-singbox-runbook) | sing-box v1.14.11 zero-deprecation single-binary deployment (`singbox.sh`) |
| [CatEacc/vps-xray-runbook](https://github.com/CatEacc/vps-xray-runbook) | Xray-core & 3x-ui one-click deployment (`setup.sh` & `pure.sh`) |
| [CatEacc/vps-linux-tuning](https://github.com/CatEacc/vps-linux-tuning) | Linux kernel BBR + FQ tuning, anti-OOM buffers, and TCP 25 guard |
| [CatEacc/vps-clash-runbook](https://github.com/CatEacc/vps-clash-runbook) | Clash / Mihomo / FlClash / Shadowrocket / v2rayN client setup & AI anti-leak rules |
| [CatEacc/vps-ip-check](https://github.com/CatEacc/vps-ip-check) | Multi-database IP quality inspection, VPS leak audit, and Claude OTLP/Datadog telemetry check |

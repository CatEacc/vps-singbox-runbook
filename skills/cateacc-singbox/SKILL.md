---
name: cateacc-singbox
description: >-
  Automated zero-deprecation sing-box v1.14+ single-binary VPS deployment skill using CatEacc/vps-singbox-runbook.
  Use when the user asks an AI agent (Claude Code, Codex, Antigravity, Cursor) to deploy a low-memory (~20MB RAM) VLESS REALITY Vision, Hysteria 2 (port hopping + pinSHA256 + SPKI pinning), Cloudflare CDN WebSocket, or multi-user residential relay node on a Debian/Ubuntu VPS (including 256MB-512MB LXC/NAT instances).
---

# CatEacc sing-box v1.14+ Zero-Deprecation VPS Deployment Skill

Use this skill to deploy or inspect a minimal, zero-deprecation `sing-box v1.14+` node (~20MB resident memory, zero panel overhead) using `https://github.com/CatEacc/vps-singbox-runbook`.

## Safety & Prerequisites (Mandatory)

1. **Confirm target host before touching anything**:
   - Ask the user for: VPS IPv4/IPv6, SSH port (default `22`), SSH auth method (prefer SSH key), and desired protocol (default: `VLESS + TCP + REALITY + Vision` on port `443`).
   - Safe on KVM, ARM64 (e.g., Oracle Cloud), and 256MB-512MB LXC/NAT containers. Never run DD scripts on LXC/OpenVZ.
2. **Strict v1.14+ zero-deprecation guarantee**:
   - `singbox.sh` validates `/etc/sing-box/config.json` with `sing-box check -c` before every restart and automatically rolls back to the previous `.bak` config on error.
3. **Keep security defaults intact**:
   - Keep dual-layer outbound `TCP 25` blocking (`nftables` + `sing-box` route reject) enabled.
   - Let the script select the lowest-RTT domain from the 48-domain curated non-CF SNI pool (pure origin + enterprise CDN, zero Cloudflare/CloudFront) directly on the VPS.
   - For Mode 2 (Cloudflare CDN), you may pass `CF_ORIGIN_GUARD=y` to lock the backhaul port (e.g., `2053`) via `nftables` to Cloudflare official origin IP ranges only (anti-scan against Censys/Shodan).
4. **If the user asks to harden SSH (change port or disable password login)**:
   - Check `/etc/ssh/sshd_config.d/` (especially `50-cloud-init.conf`) for cloud-provider drop-ins that silently override `PasswordAuthentication` or `Port`.
   - On Ubuntu 22.10–23.10 with systemd socket activation, check `ssh.socket` in addition to `ssh.service`.
   - Always verify the final effective config with `sshd -T | grep -E '^(port|permitrootlogin|passwordauthentication)'` and test a new SSH connection **before** closing the current session.
   - Optional: offer `vps-linux-tuning/scripts/ssh-alert.sh` for non-blocking PAM Telegram SSH login alerts.

## Non-Interactive One-Line Commands (`singbox.sh`)

Run as `root` over SSH:

```bash
# 1. VLESS + TCP + REALITY + Vision (auto-picks lowest-RTT non-CF SNI)
AUTO_YES=1 MODE=1 PORT=443 bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)

# 2. Read-only export of all share links, QR codes, Clash/Mihomo YAML, Loon config, and Hy2 pinSHA256/SPKI
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh) 5

# 3. Export with custom domain replacement and generate /root/cateacc_sub.txt Base64 subscription
NODE_HOST=sub.example.com bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh) 5
```

## Interactive Mode & Add-on Tools

```bash
# Full interactive 7-mode menu (REALITY / CF CDN / Hysteria 2 / Dual-stack / Multi-user residential relay / Tuning)
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)

# Read-only SNI latency & 4-check probe
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh) sni

# Rescue blocked IP / NAT VPS via Cloudflare Argo Tunnel
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/scripts/argo-rescue.sh)

# Add zero-disconnect Cloudflare WARP WireProxy unlock (127.0.0.1:40000)
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/scripts/warp-unlock.sh)
```

## Post-Deployment Verification Checklist

Before finishing, verify on the VPS and report cleanly to the user:

1. **Schema check (must exit 0 with zero warnings)**: `sing-box check -c /etc/sing-box/config.json`.
2. **Service & memory check**: `systemctl is-active sing-box` and RSS memory usage (`ps -o rss= -C sing-box`).
3. **Outbound TCP 25 blocked**: confirm `nft list table inet smtp_guard` is active.
4. **Deliver clean handover**:
   - Exported `vless://` / `hysteria2://` share link(s), Clash/Mihomo YAML, and Loon config.
   - If Hysteria 2 was deployed: include both `pinSHA256` and SPKI `certificate_public_key_sha256` hash.
   - Point the user to the 30-second client quickstart (`https://cateacc.github.io/start.html`), the included `client.json` template (`https://github.com/CatEacc/vps-singbox-runbook/blob/main/docs/client.json`), and leak/IP audit tool (`https://github.com/CatEacc/vps-ip-check`).

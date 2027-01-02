#!/usr/bin/env bash
# ==============================================================================
# CatEacc Cloudflare WARP 免费解锁分流独立脚本（WireProxy SOCKS5 零失联方案）
# 仓库: https://github.com/CatEacc/vps-singbox-runbook
# 特性:
#   - 采用 wireproxy 在本机 127.0.0.1:40000 暴露 WARP SOCKS5 出口，绝不修改宿主机路由表，零 SSH 失联风险
#   - 适用于机房 IP 跳 Google 验证码、解锁 ChatGPT / Netflix、或纯 IPv6 小鸡补 IPv4 出口
#   - 一键输出 Xray / sing-box 分流配置片段，并支持 systemd 自启与无痕卸载
# 用法:
#   bash warp-unlock.sh              交互菜单
#   bash warp-unlock.sh enable       非交互一键开启 WARP SOCKS5 (127.0.0.1:40000)
#   bash warp-unlock.sh status       查看状态与实时出口验证 (warp=on)
#   bash warp-unlock.sh uninstall    一键卸载并清理
# ==============================================================================
set -euo pipefail

WARP_DIR="/etc/cateacc-warp"
WP_BIN="/usr/local/bin/wireproxy"
WGCF_BIN="/usr/local/bin/wgcf"
SERVICE_FILE="/etc/systemd/system/cateacc-warp.service"
SOCKS_PORT="${WARP_PORT:-40000}"
SCRIPT_TMPDIR=""
cleanup_tmp() {
    if [ -n "${SCRIPT_TMPDIR:-}" ]; then
        rm -rf "$SCRIPT_TMPDIR"
    fi
}
trap cleanup_tmp EXIT

if [[ ! "$SOCKS_PORT" =~ ^[0-9]+$ ]] || [ "$SOCKS_PORT" -lt 1 ] || [ "$SOCKS_PORT" -gt 65535 ]; then
    echo "[错误] WARP_PORT 端口非法: ${SOCKS_PORT}（仅支持 1-65535）" >&2
    exit 1
fi

if [ -t 1 ]; then
    R=$'\033[0m'; WHITE=$'\033[1;37m'; DIM=$'\033[2;37m'
    GREEN=$'\033[1;32m'; YELLOW=$'\033[1;33m'; CYAN=$'\033[1;36m'
    SKY=$'\033[0;96m'; RED=$'\033[1;31m'; ORANGE=$'\033[0;33m'
else
    R=""; WHITE=""; DIM=""; GREEN=""; YELLOW=""; CYAN=""; SKY=""; RED=""; ORANGE=""
fi

require_root() {
    if [ "${EUID:-$(id -u)}" -ne 0 ]; then
        printf "  ${RED}[错误]${R} 请使用 root 权限运行本脚本（如 sudo bash warp-unlock.sh）\n" >&2
        exit 1
    fi
}

require_systemd() {
    if ! command -v systemctl >/dev/null 2>&1 || [ ! -d /run/systemd/system ]; then
        printf "  ${YELLOW}[提示]${R} 未检测到运行中的 systemd（如 Alpine OpenRC 或纯容器），本附属脚本目前仅支持 systemd 系统（Debian / Ubuntu）。\n" >&2
        exit 1
    fi
}

require_python3() {
    if ! command -v python3 >/dev/null 2>&1; then
        printf "  ${RED}[错误]${R} 未检测到 python3，请先执行: apt-get update && apt-get install -y python3\n" >&2
        exit 1
    fi
}

has_ipv4_egress() {
    if [ "${HAS_IPV4_EGRESS:-}" = "0" ]; then return 1; fi
    if [ "${HAS_IPV4_EGRESS:-}" = "1" ]; then return 0; fi
    if command -v ip >/dev/null 2>&1; then
        ip -4 route show default 2>/dev/null | grep -q . && return 0
        ip -6 route show default 2>/dev/null | grep -q . && return 1
    fi
    return 0
}

detect_arch() {
    case "$(uname -m)" in
        x86_64|amd64)  echo "amd64" ;;
        aarch64|arm64) echo "arm64" ;;
        *) printf "  ${RED}[错误]${R} 暂不支持架构: %s\n" "$(uname -m)" >&2; exit 1 ;;
    esac
}

verify_sha256_file() {
    local file="$1" expected="$2" actual=""
    expected=$(printf '%s' "$expected" | tr '[:upper:]' '[:lower:]' | sed 's/^sha256://' | tr -d '[:space:]')
    if [[ ! "$expected" =~ ^[0-9a-f]{64}$ ]]; then
        printf "  ${RED}[错误]${R} 未获取到合法的官方 SHA256 校验值 (%s)，已拒绝安装。\n" "${expected:-empty}" >&2
        exit 1
    fi
    if command -v sha256sum >/dev/null 2>&1; then
        actual=$(sha256sum "$file" | awk '{print tolower($1)}')
    elif command -v python3 >/dev/null 2>&1; then
        actual=$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest().lower())' "$file")
    else
        printf "  ${RED}[错误]${R} 系统缺少 sha256sum 与 python3，无法校验二进制完整性，已中止安装。\n" >&2
        exit 1
    fi
    if [ "$actual" != "$expected" ]; then
        printf "  ${RED}[错误]${R} SHA256 校验失败！期望: %s，实际: %s\n" "$expected" "$actual" >&2
        exit 1
    fi
}

fetch_gh_asset_meta() {
    local repo="$1" prefix="$2" suffix="$3" json_out=""
    json_out=$(curl -fsSm 10 "https://api.github.com/repos/${repo}/releases/latest" 2>/dev/null || true)
    [ -n "$json_out" ] || return 1
    PFX_WANT="$prefix" SFX_WANT="$suffix" python3 -c '
import json, os, sys
data = json.load(sys.stdin)
pfx, sfx = os.environ["PFX_WANT"], os.environ["SFX_WANT"]
for a in data.get("assets", []):
    nm = a.get("name", "")
    if nm.startswith(pfx) and nm.endswith(sfx):
        url = a.get("browser_download_url", "")
        dig = (a.get("digest") or "").lower().replace("sha256:", "").strip()
        if url and len(dig) == 64:
            print(f"{nm}|{url}|{dig}")
            sys.exit(0)
sys.exit(1)
' <<< "$json_out" 2>/dev/null
}

install_bins() {
    local arch
    arch=$(detect_arch)
    install -d -m 700 "$WARP_DIR"
    if [ -x "$WP_BIN" ] && [ -x "$WGCF_BIN" ]; then
        return 0
    fi
    if ! has_ipv4_egress; then
        if ! curl -fsSm 6 https://github.com/robots.txt >/dev/null 2>&1; then
            printf "  ${YELLOW}[纯 IPv6 提示]${R} 检测到本机无默认 IPv4 路由且暂无法直连 GitHub (GitHub 官方无原生 IPv6 AAAA 记录)。\n" >&2
            printf "  请先执行以下一行命令配置公开 DNS64/NAT64 后再重跑本脚本：\n" >&2
            printf "  ${CYAN}cp -a /etc/resolv.conf /etc/resolv.conf.bak && printf 'nameserver 2a00:1098:2b::1\\nnameserver 2a01:4f8:c2c:123f::1\\n' > /etc/resolv.conf${R}\n" >&2
            exit 1
        fi
    fi

    [ -n "${SCRIPT_TMPDIR:-}" ] || SCRIPT_TMPDIR=$(mktemp -d /tmp/cateacc-warp.XXXXXX)

    if [ ! -x "$WP_BIN" ]; then
        printf "  ${SKY}-> 正在下载并校验官方 wireproxy (%s)...${R}\n" "$arch"
        local wp_asset="wireproxy_linux_${arch}.tar.gz" wp_meta wp_url wp_sha
        wp_meta=$(fetch_gh_asset_meta "whyvl/wireproxy" "wireproxy_linux_${arch}" ".tar.gz" || true)
        if [ -n "$wp_meta" ]; then
            IFS='|' read -r wp_asset wp_url wp_sha <<< "$wp_meta"
        else
            wp_url="https://github.com/whyvl/wireproxy/releases/download/v1.1.3/${wp_asset}"
            curl -fsSL --connect-timeout 10 --max-time 30 -o "${SCRIPT_TMPDIR}/wp_checksums.txt" "https://github.com/whyvl/wireproxy/releases/download/v1.1.3/checksums.txt"
            wp_sha=$(awk -v f="$wp_asset" '$2 == f || $2 == "*"f {print $1; exit}' "${SCRIPT_TMPDIR}/wp_checksums.txt")
        fi
        curl -fsSL --connect-timeout 15 --max-time 120 -o "${SCRIPT_TMPDIR}/wp.tar.gz" "$wp_url"
        verify_sha256_file "${SCRIPT_TMPDIR}/wp.tar.gz" "$wp_sha"
        tar -xzf "${SCRIPT_TMPDIR}/wp.tar.gz" -C "$SCRIPT_TMPDIR"
        install -m 755 "${SCRIPT_TMPDIR}/wireproxy" "${WP_BIN}.new" && mv -f "${WP_BIN}.new" "$WP_BIN"
    fi

    if [ ! -x "$WGCF_BIN" ]; then
        printf "  ${SKY}-> 正在下载并校验官方 wgcf (%s)...${R}\n" "$arch"
        local wgcf_meta wgcf_asset wgcf_url wgcf_sha
        wgcf_meta=$(fetch_gh_asset_meta "ViRb3/wgcf" "wgcf_" "_linux_${arch}" || true)
        if [ -n "$wgcf_meta" ]; then
            IFS='|' read -r wgcf_asset wgcf_url wgcf_sha <<< "$wgcf_meta"
        else
            wgcf_asset="wgcf_2.3.1_linux_${arch}"
            wgcf_url="https://github.com/ViRb3/wgcf/releases/download/v2.3.1/${wgcf_asset}"
            curl -fsSL --connect-timeout 10 --max-time 30 -o "${SCRIPT_TMPDIR}/wgcf_checksums.txt" "https://github.com/ViRb3/wgcf/releases/download/v2.3.1/checksums.txt"
            wgcf_sha=$(awk -v f="$wgcf_asset" '$2 == f || $2 == "*"f {print $1; exit}' "${SCRIPT_TMPDIR}/wgcf_checksums.txt")
        fi
        curl -fsSL --connect-timeout 15 --max-time 120 -o "${SCRIPT_TMPDIR}/${wgcf_asset}" "$wgcf_url"
        verify_sha256_file "${SCRIPT_TMPDIR}/${wgcf_asset}" "$wgcf_sha"
        install -m 755 "${SCRIPT_TMPDIR}/${wgcf_asset}" "${WGCF_BIN}.new" && mv -f "${WGCF_BIN}.new" "$WGCF_BIN"
    fi
}

profile_is_complete() {
    [ -s "${WARP_DIR}/wgcf-profile.conf" ] && \
    grep -qE '^[[:space:]]*PrivateKey[[:space:]]*=[[:space:]]*[^[:space:]]+' "${WARP_DIR}/wgcf-profile.conf" && \
    grep -qE '^[[:space:]]*PublicKey[[:space:]]*=[[:space:]]*[^[:space:]]+' "${WARP_DIR}/wgcf-profile.conf" && \
    grep -qE '^[[:space:]]*Endpoint[[:space:]]*=[[:space:]]*[^[:space:]]+' "${WARP_DIR}/wgcf-profile.conf"
}

enable_warp() {
    require_root
    require_systemd
    require_python3
    install_bins
    install -d -m 700 "$WARP_DIR"
    cd "$WARP_DIR"

    if ! profile_is_complete; then
        rm -f "${WARP_DIR}/wgcf-profile.conf"
        if [ -s "${WARP_DIR}/wgcf-account.toml" ]; then
            printf "  ${SKY}-> 检测到已有 wgcf-account.toml，尝试直接生成 WARP WireGuard 配置...${R}\n"
            if ! (umask 077; "$WGCF_BIN" generate >/dev/null 2>&1) || ! profile_is_complete; then
                printf "  ${YELLOW}-> 现有账号配置生成未成功，正在重新注册免费 WARP 账号...${R}\n"
                rm -f "${WARP_DIR}/wgcf-account.toml" "${WARP_DIR}/wgcf-profile.conf"
                (umask 077; "$WGCF_BIN" register --accept-tos >/dev/null && "$WGCF_BIN" generate >/dev/null)
            fi
        else
            printf "  ${SKY}-> 正在向 Cloudflare 免费注册 WARP WireGuard 账号...${R}\n"
            rm -f "${WARP_DIR}/wgcf-account.toml"
            (umask 077; "$WGCF_BIN" register --accept-tos >/dev/null && "$WGCF_BIN" generate >/dev/null)
        fi
        if ! profile_is_complete; then
            printf "  ${RED}[错误]${R} wgcf-profile.conf 生成失败或缺少核心密钥字段（可能触发 Cloudflare API 429 限流），请稍后重试。\n" >&2
            exit 1
        fi
    fi
    chmod 600 "${WARP_DIR}/wgcf-account.toml" "${WARP_DIR}/wgcf-profile.conf" 2>/dev/null || true

    local ipv6_only="0"
    has_ipv4_egress || ipv6_only="1"

    # 转换为 wireproxy 配置，仅监听 127.0.0.1:${SOCKS_PORT}，绝不触碰宿主机路由表
    WARP_DIR="$WARP_DIR" SOCKS_PORT="$SOCKS_PORT" IPV6_ONLY="$ipv6_only" python3 - << 'PY'
import os, re
from pathlib import Path

os.umask(0o077)
warp_dir = Path(os.environ["WARP_DIR"])
socks_port = os.environ["SOCKS_PORT"]
ipv6_only = os.environ.get("IPV6_ONLY", "0") == "1"

src = (warp_dir / "wgcf-profile.conf").read_text(encoding="utf-8")
m_priv = re.search(r"PrivateKey\s*=\s*(\S+)", src)
m_pub = re.search(r"PublicKey\s*=\s*(\S+)", src)
m_ep = re.search(r"Endpoint\s*=\s*(\S+)", src)
if not (m_priv and m_pub and m_ep):
    raise SystemExit("[错误] wgcf-profile.conf 缺少 PrivateKey / PublicKey / Endpoint 字段")
priv = m_priv.group(1)
pub = m_pub.group(1)
ep = m_ep.group(1)
addrs = [a.strip() for a in re.findall(r"Address\s*=\s*([^\n]+)", src)]

if ipv6_only:
    dns_val = "2606:4700:4700::1111, 1.1.1.1"
    if not ep.startswith("["):
        ep = "[2606:4700:d0::a29f:c001]:2408"
else:
    dns_val = "1.1.1.1"

lines = [
    "[Interface]",
    f"PrivateKey = {priv}",
]
for a in addrs:
    for item in a.split(","):
        item = item.strip()
        if item:
            lines.append(f"Address = {item}")
lines += [
    f"DNS = {dns_val}",
    "MTU = 1280",
    "",
    "[Peer]",
    f"PublicKey = {pub}",
    f"Endpoint = {ep}",
    "AllowedIPs = 0.0.0.0/0",
    "AllowedIPs = ::/0",
    "KeepAlive = 25",
    "",
    "[Socks5]",
    f"BindAddress = 127.0.0.1:{socks_port}",
]
out = warp_dir / "wireproxy.conf"
out.write_text("\n".join(lines) + "\n", encoding="utf-8")
out.chmod(0o600)
PY

    cat > "$SERVICE_FILE" << EOF
[Unit]
Description=CatEacc Cloudflare WARP WireProxy SOCKS5
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=${WP_BIN} -c ${WARP_DIR}/wireproxy.conf
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable cateacc-warp.service >/dev/null 2>&1 || true
    systemctl restart cateacc-warp.service
    sleep 2
    if ! systemctl is-active --quiet cateacc-warp.service; then
        printf "  ${RED}[错误]${R} cateacc-warp.service 启动失败，最近日志如下：\n" >&2
        journalctl -u cateacc-warp.service -n 15 --no-pager >&2 || true
        exit 1
    fi

    show_status
    echo ""
    printf "  ${CYAN}【Xray / 3x-ui 出站配置参考（按需分流 AI / 流媒体走 WARP）】${R}\n"
    cat << EOF
  {
    "tag": "warp-out",
    "protocol": "socks",
    "settings": { "address": "127.0.0.1", "port": ${SOCKS_PORT} }
  }
EOF
    printf "  ${CYAN}【sing-box 出站配置参考】${R}\n"
    cat << EOF
  { "type": "socks", "tag": "warp-out", "server": "127.0.0.1", "server_port": ${SOCKS_PORT} }
EOF
}

show_status() {
    local actual_port="$SOCKS_PORT"
    if [ -f "${WARP_DIR}/wireproxy.conf" ]; then
        local parsed_p
        parsed_p=$(awk -F: '/BindAddress/{gsub(/[^0-9]/, "", $NF); print $NF; exit}' "${WARP_DIR}/wireproxy.conf" 2>/dev/null || true)
        [ -n "$parsed_p" ] && actual_port="$parsed_p"
    fi
    echo ""
    printf "  ${CYAN}CatEacc${R} ${DIM}· Cloudflare WARP WireProxy SOCKS5 状态${R}\n"
    echo "=================================================================="
    if systemctl is-active --quiet cateacc-warp.service 2>/dev/null; then
        printf "  服务状态 : ${GREEN}运行中 (127.0.0.1:%s)${R}\n" "$actual_port"
        local trace warp_st warp_ip
        trace=$(curl -fsSm 8 -x "socks5h://127.0.0.1:${actual_port}" https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null || true)
        warp_st=$(printf '%s\n' "$trace" | awk -F= '$1=="warp"{print $2}')
        warp_ip=$(printf '%s\n' "$trace" | awk -F= '$1=="ip"{print $2}')
        if [ "$warp_st" = "on" ] || [ "$warp_st" = "plus" ]; then
            printf "  WARP 验证: ${GREEN}warp=%s${R}  |  出口 IP: ${WHITE}%s${R}\n" "$warp_st" "${warp_ip:-unknown}"
        else
            printf "  WARP 验证: ${YELLOW}暂未检测到 warp=on，请稍候几秒再查 status${R}\n"
        fi
    else
        printf "  服务状态 : ${YELLOW}未运行${R}\n"
    fi
    echo "=================================================================="
}

uninstall_warp() {
    require_root
    systemctl disable --now cateacc-warp.service 2>/dev/null || true
    if systemctl is-active --quiet cateacc-warp.service 2>/dev/null; then
        printf "  ${RED}[错误]${R} cateacc-warp.service 未能停止，已保留配置文件以便排查。\n" >&2
        exit 1
    fi
    rm -f "$SERVICE_FILE"
    rm -rf "$WARP_DIR"
    systemctl daemon-reload 2>/dev/null || true
    printf "  ${GREEN}[完成]${R} 已卸载 WARP WireProxy 服务并清理配置。\n"
}

main() {
    local cmd="${1:-}"
    case "$cmd" in
        enable|install|1) enable_warp; exit 0 ;;
        status|check|2)   show_status; exit 0 ;;
        uninstall|remove|3) uninstall_warp; exit 0 ;;
        -h|--help)
            echo "用法: bash warp-unlock.sh [enable | status | uninstall]  (可通过 WARP_PORT=40000 自定义本地端口)"
            exit 0 ;;
        "") ;;
        *) printf "  ${RED}[错误]${R} 未知参数: %s\n" "$cmd" >&2; exit 1 ;;
    esac

    echo ""
    printf "  ${CYAN}CatEacc${R} ${DIM}· Cloudflare WARP 免费解锁分流（WireProxy 零失联版）${R}\n"
    echo "=================================================================="
    printf "  ${GREEN}[1]${R} ${WHITE}一键开启 WARP SOCKS5 (127.0.0.1:%s)${R} ${DIM}· 解锁 AI/流媒体/纯 v6 补 v4${R}\n" "$SOCKS_PORT"
    printf "  ${GREEN}[2]${R} ${WHITE}查看 WARP 运行状态与出口验证${R} ${DIM}· 只读${R}\n"
    printf "  ${GREEN}[3]${R} ${WHITE}一键卸载并清理${R}\n"
    echo ""
    local pick=""
    read -rp "  请选择操作 [1-3] (回车默认 1): " pick || { echo "[错误] 未检测到交互输入 (EOF)，已退出。" >&2; exit 1; }
    case "${pick:-1}" in
        1) enable_warp ;;
        2) show_status ;;
        3) uninstall_warp ;;
        *) printf "  ${RED}[错误]${R} 无效选项: %s\n" "$pick"; exit 1 ;;
    esac
}

main "$@"

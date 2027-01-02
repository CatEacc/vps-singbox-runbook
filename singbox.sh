#!/bin/bash
# ==============================================================================
# CatEacc 生产级 sing-box (v1.14.13) 无面板极简一键部署与调优脚本
# 仓库: https://github.com/CatEacc/vps-singbox-runbook
# 适用系统: Debian 11/12/13, Ubuntu 20.04/22.04/24.04 (AMD64 / ARM64)
# 七大模式（单内核常驻仅 ~20MB 内存，零弃用语法）:
#   1) VLESS + REALITY + Vision（回车默认 443，内置一键家宽 SS-2022 落地 / 一键中转）
#   2) Cloudflare CDN 优选（VLESS + WS + TLS，回车默认 2053）
#   3) Hysteria 2 + 20000-50000 端口跳跃（默认 UDP 8443，单进程原生直通家宽）
#   4) 纯系统底层内核调优模式（不装任何代理内核）
#   5) 一键只读导出所有节点链接、二维码与 Hy2 公钥指纹
#   6) 本机家宽 / 商宽 / 机房 IP 与环境只读快检
#   7) REALITY 优选 SNI 测速与域名四重体检（纯只读，零改动筛域名）
# ==============================================================================

set -euo pipefail

emit_mihomo_base_yaml() {
    local fname="$1"
    shift
    local lines=("$@")
    [ "${#lines[@]}" -gt 0 ] || return 0
    command -v python3 >/dev/null 2>&1 || return 0
    local py_out _saved _b64 _status_tag
    py_out=$(printf '%s\n' "${lines[@]}" | python3 -c '
import sys, os, re, gzip, base64, pathlib
os.umask(0o077)
fname = sys.argv[1]
lines = [l.strip() for l in sys.stdin if l.strip()]
names = []
pat = re.compile("name:\\s*(\"(?:\\\\.|[^\"\\\\])*\")")
for l in lines:
    m = pat.search(l)
    if m: names.append(m.group(1))
proxies_block = "\n".join("  " + l for l in lines)
names_block = "\n".join(f"      - {n}" for n in names)
yaml_txt = f"""mixed-port: 7890
allow-lan: false
mode: rule
log-level: warning
ipv6: false
unified-delay: true
proxies:
{proxies_block}
proxy-groups:
  - name: "代理节点"
    type: select
    proxies:
{names_block}
      - DIRECT
rules:
  - MATCH,代理节点
"""
saved = "0"
out_p = pathlib.Path("/root") / fname
try:
    if os.path.islink(out_p):
        raise OSError("refusing to write through symlink")
    out_p.write_text(yaml_txt, encoding="utf-8")
    out_p.chmod(0o600)
    saved = "1"
except OSError as e:
    sys.stderr.write(f"  [提示] 写入 {out_p} 失败 ({e})，下方桌面一键命令仍可直接使用。\n")
b64 = base64.b64encode(gzip.compress(yaml_txt.encode("utf-8"), compresslevel=9)).decode("ascii")
print(f"{saved}\t{b64}")
' "$fname" || true)
    IFS=$'\t' read -r _saved _b64 <<< "$py_out"
    [ -n "$_b64" ] || return 0
    if [ "$_saved" = "1" ]; then
        _status_tag="（已存至 /root/${fname}）"
    else
        _status_tag="（仅输出桌面生成命令）"
    fi
    printf "\n  ${GREEN}【Mihomo / FlClash / Bettbox 完整基础可导入配置%s】：${R}\n" "$_status_tag"
    printf "  ${DIM}提示: 复制下方一行到本机终端回车，桌面 1 秒生成完整 .yaml 后选「文件」导入：${R}\n"
    printf "  ${YELLOW}[Windows PowerShell]${R}\n  ${WHITE}\$b=[Convert]::FromBase64String('%s');\$gz=New-Object IO.Compression.GzipStream((New-Object IO.MemoryStream(,\$b)),[IO.Compression.CompressionMode]::Decompress);\$d=[Environment]::GetFolderPath('Desktop');\$f=Join-Path \$d '%s';[IO.File]::WriteAllText(\$f,(New-Object IO.StreamReader(\$gz,[Text.Encoding]::UTF8)).ReadToEnd(),(New-Object Text.UTF8Encoding(\$false)));Write-Host \"Saved: \$f\"${R}\n" "$_b64" "$fname"
    printf "  ${YELLOW}[macOS / Linux]${R}\n  ${WHITE}printf '%%s' '%s' | base64 -d | gunzip > ~/Desktop/%s && echo \"Saved: ~/Desktop/%s\"${R}\n" "$_b64" "$fname" "$fname"
}
export PYTHONUTF8=1
export PYTHONIOENCODING=utf-8
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"
_EARLY_MODE="${1:-${MODE:-}}"
_IS_RO_SNI=0
if [ "$_EARLY_MODE" = "sni" ] || [ "$_EARLY_MODE" = "7" ]; then
    _IS_RO_SNI=1
fi
SCRIPT_TMPDIR=""
SB_RESULT_FILE=""
if [ "$_IS_RO_SNI" != "1" ]; then
    SCRIPT_TMPDIR=$(mktemp -d /tmp/sb-runbook.XXXXXX)
    SB_RESULT_FILE="${SCRIPT_TMPDIR}/sb_result.txt"
fi
cleanup_on_exit() {
    if [ -n "${SCRIPT_TMPDIR:-}" ]; then
        rm -rf "$SCRIPT_TMPDIR"
    fi
}
trap cleanup_on_exit EXIT

SB_VERSION="1.14.13"
SB_SHA256_AMD64="330664c1c5e10594ca2800a92365459afff3edaf1fae23d8231704f9c136bdb6"
SB_SHA256_ARM64="7575d2f2cbf7b94a69d3d2d14e7c999eb1f26ead5b8fed0679e3170a0fe70b6b"

if [ "$_IS_RO_SNI" != "1" ] && [ "$(id -u)" != "0" ]; then
    echo "[错误] 必须以 root 用户运行此脚本！请先执行 sudo -i"
    exit 1
fi

if [ "$_IS_RO_SNI" != "1" ] && ! command -v apt-get >/dev/null 2>&1; then
    echo "[提示] 检测到当前系统不是 Debian / Ubuntu（未找到 apt-get），本脚本目前仅支持 Debian / Ubuntu (systemd)。"
    if [ -f /etc/alpine-release ] || command -v apk >/dev/null 2>&1; then
        echo "  -> 检测到 Alpine Linux，请改用原生支持 Alpine (OpenRC) 的 Xray 纯内核版 pure.sh："
        echo "     bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-xray-runbook/main/pure.sh)"
    fi
    exit 1
fi

if [ "$_IS_RO_SNI" != "1" ] && [ -n "$_EARLY_MODE" ] && [ "$_EARLY_MODE" != "5" ] && [ "$_EARLY_MODE" != "links" ] && [ "$_EARLY_MODE" != "6" ]; then
    if [ ! -d /run/systemd/system ] || ! command -v systemctl >/dev/null 2>&1; then
        echo "[错误] 未检测到运行中的 systemd（如无 systemd 的 Docker/LXC 容器），singbox.sh 部署模式依赖 systemd 守护服务！" >&2
        exit 1
    fi
fi

if [ "$_IS_RO_SNI" = "1" ]; then
    SERVER_IP="${SERVER_IP:-YOUR_SERVER_IP}"
elif [ -z "${SERVER_IP:-}" ]; then
    SERVER_IP=$(curl -4fsSm 4 https://api.ipify.org 2>/dev/null || curl -4fsSm 4 https://ipv4.icanhazip.com 2>/dev/null || curl -6fsSm 4 https://api64.ipify.org 2>/dev/null || echo "YOUR_SERVER_IP")
fi
SERVER_IP=$(printf "%s" "$SERVER_IP" | tr -d '[:space:]')
[[ "$SERVER_IP" =~ ^[0-9a-fA-F.:]+$ ]] || SERVER_IP="YOUR_SERVER_IP"
OS_INFO=$(. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-Linux}" || uname -s)
KERNEL_INFO=$(uname -r | cut -d'-' -f1)
ARCH_INFO=$(uname -m)
MEM_SHOW=$(LC_ALL=C free -m 2>/dev/null | awk '/^Mem:/ {print $2}')
MEM_SHOW="${MEM_SHOW:-0}"
BBR_STAT=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo "unknown")
MPTCP_STAT=$(sysctl -n net.mptcp.enabled 2>/dev/null || echo "0")

ESC="$(printf '\033')"
R="${ESC}[0m"
B="${ESC}[1m"
SKY="${ESC}[38;5;117m"
CYAN="${ESC}[38;5;51m"
GREEN="${ESC}[38;5;46m"
YELLOW="${ESC}[38;5;220m"
ORANGE="${ESC}[38;5;208m"
PINK="${ESC}[38;5;205m"
RED="${ESC}[38;5;196m"
WHITE="${ESC}[1;97m"
DIM="${ESC}[38;5;245m"

if [ "$_IS_RO_SNI" = "1" ]; then
    SCRIPT_VER="v1.3.5"
else
    SCRIPT_VER=$(curl -fsSm 2 https://api.github.com/repos/CatEacc/vps-singbox-runbook/releases/latest 2>/dev/null | grep -oE '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | cut -d'"' -f4 || true)
    SCRIPT_VER="${SCRIPT_VER:-v1.3.5}"
fi

print_cateacc_logo() {
    awk -v stops="103,232,249;56,189,248;59,130,246;244,63,94;251,146,60;253,224,71" -v esc="$ESC" -v rs="$R" -v bd="$B" '
    BEGIN {
        n = split(stops, arr, ";")
        for (i = 1; i <= n; i++) {
            split(arr[i], rgb, ",")
            sr[i] = rgb[1]; sg[i] = rgb[2]; sb[i] = rgb[3]
        }
    }
    {
        line = $0
        len = length(line)
        printf "  %s", bd
        for (j = 1; j <= len; j++) {
            ch = substr(line, j, 1)
            if (ch == " ") { printf " "; continue }
            t = (j - 1) / 41.0
            if (t > 1) t = 1
            pos = t * (n - 1) + 1
            idx = int(pos)
            if (idx >= n) idx = n - 1
            f = pos - idx
            r = int(sr[idx] + (sr[idx+1] - sr[idx]) * f + 0.5)
            g = int(sg[idx] + (sg[idx+1] - sg[idx]) * f + 0.5)
            b = int(sb[idx] + (sb[idx+1] - sb[idx]) * f + 0.5)
            printf "%s[38;2;%d;%d;%dm%s", esc, r, g, b, ch
        }
        printf "%s\n", rs
    }
    ' <<'BANNER'
   ______      __  ______               
  / ____/___ _/ /_/ ____/___ ___________
 / /   / __ `/ __/ __/ / __ `/ ___/ ___/
/ /___/ /_/ / /_/ /___/ /_/ / /__/ /__  
\____/\__,_/\__/_____/\__,_/\___/\___/  
BANNER
}

svc_badge() {
    if systemctl is-active --quiet "$1" 2>/dev/null; then
        printf "${GREEN}● 运行中${R}"
    elif systemctl list-unit-files "${1}.service" 2>/dev/null | grep -q "^${1}\.service"; then
        printf "${YELLOW}● 已停止${R}"
    else
        printf "${DIM}○ 未安装${R}"
    fi
}

check_exit_input() {
    local v
    v=$(printf "%s" "${1:-}" | tr -d '\r\n[:space:]' | tr '[:upper:]' '[:lower:]')
    case "$v" in
        0|q|quit|exit)
            printf "  ${DIM}已退出脚本。${R}\n"
            exit 0
            ;;
    esac
}

validate_port() {
    local p="$1" def="$2"
    if [[ "$p" =~ ^[0-9]+$ ]] && [ "$((10#$p))" -ge 1 ] && [ "$((10#$p))" -le 65535 ]; then
        echo "$((10#$p))"
    else
        printf "  ${ORANGE}-> [提示] 端口 '%s' 非法，已自动使用默认端口 %s${R}\n" "$p" "$def" >&2
        echo "$def"
    fi
}

validate_client_count() {
    local n="${1:-1}"
    if [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le 50 ]; then
        echo "$n"
    else
        echo "1"
    fi
}

get_ssh_ports() {
    local ports=""
    if command -v sshd >/dev/null 2>&1; then
        ports=$(sshd -T 2>/dev/null | awk '$1=="port"{print $2}')
    fi
    if [ -z "$ports" ] && [ -f /etc/ssh/sshd_config ]; then
        ports=$(awk '/^[[:space:]]*Port[[:space:]]+[0-9]+/{print $2}' /etc/ssh/sshd_config 2>/dev/null)
    fi
    [ -z "$ports" ] && ports="22"
    printf "%s\n" "$ports" | sort -u
}

clean_domain() {
    printf "%s" "$1" | tr -d '\r\n"' | tr -d "'" | sed -E 's#^https?://##; s#/.*$##; s#:[0-9]+$##' | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]'
}

strip_brackets() {
    local v
    v=$(printf "%s" "${1:-}" | tr -d '[:space:]')
    v="${v#[}"
    v="${v%]}"
    printf "%s" "$v"
}

has_ipv4_egress() {
    if [ "${HAS_IPV4_EGRESS:-}" = "0" ]; then return 1; fi
    if [ "${HAS_IPV4_EGRESS:-}" = "1" ]; then return 0; fi
    if [[ "${SERVER_IP:-}" == *:* ]]; then
        if command -v ip >/dev/null 2>&1 && ip -4 route show default 2>/dev/null | grep -q .; then
            return 0
        fi
        return 1
    fi
    if command -v ip >/dev/null 2>&1; then
        ip -4 route show default 2>/dev/null | grep -q . && return 0
        ip -6 route show default 2>/dev/null | grep -q . && return 1
    fi
    return 0
}

domain_resolves_to_ip() {
    local dom="$1" target_ip="$2"
    if command -v python3 >/dev/null 2>&1; then
        DOM_CHK="$dom" IP_CHK="$target_ip" python3 -c '
import os, socket, ipaddress, sys
dom = os.environ["DOM_CHK"]
try:
    want = ipaddress.ip_address(os.environ["IP_CHK"].strip("[]"))
    infos = socket.getaddrinfo(dom, None)
except Exception:
    sys.exit(1)
for info in infos:
    raw = info[4][0].split("%", 1)[0]
    try:
        if ipaddress.ip_address(raw) == want:
            sys.exit(0)
    except ValueError:
        pass
sys.exit(1)
' 2>/dev/null
        return $?
    fi
    { getent ahostsv4 "$dom" 2>/dev/null; getent ahostsv6 "$dom" 2>/dev/null; getent hosts "$dom" 2>/dev/null; } | awk '{print $1}' | grep -Fxq "$target_ip"
}

safe_sed_i() {
    local expr="$1" f="$2" dir tmp
    [ -f "$f" ] || return 0
    dir=$(dirname "$f")
    tmp=$(mktemp "${dir}/.sed.XXXXXX" 2>/dev/null) || return 1
    if ! sed "$expr" "$f" > "$tmp" 2>/dev/null; then
        rm -f "$tmp"
        return 1
    fi
    chmod --reference="$f" "$tmp" 2>/dev/null || true
    if ! mv -f "$tmp" "$f" 2>/dev/null; then
        rm -f "$tmp"
        return 1
    fi
}

MODE="${1:-${MODE:-}}"
SNI_QUERY_ARG="${2:-}"
AUTO_YES="${AUTO_YES:-0}"
if [ -z "$MODE" ]; then
    clear 2>/dev/null || true
    printf '\n'
    print_cateacc_logo
    printf '\n'
    printf "  ${CYAN}猫e/acc (CatEacc)${R} ${DIM}· sing-box v${SB_VERSION} 无面板极简一键部署脚本 ${YELLOW}${SCRIPT_VER}${R}\n"
    printf "  ${ESC}[38;2;251;146;60m──────────────────────────────────────────────────────────────────${R}\n"
    printf "  ${SKY}OS:${R}       ${GREEN}${OS_INFO} (${ARCH_INFO})${R}\n"
    printf "  ${SKY}Kernel:${R}   ${GREEN}${KERNEL_INFO}${R}  ${DIM}|${R}  ${SKY}BBR:${R} ${GREEN}${BBR_STAT}${R}  ${DIM}|${R}  ${SKY}MPTCP:${R} ${GREEN}${MPTCP_STAT}${R}\n"
    printf "  ${SKY}Memory:${R}   ${GREEN}${MEM_SHOW} MB${R}  ${DIM}|${R}  ${SKY}IP:${R} ${CYAN}${SERVER_IP}${R}\n"
    printf "  ${SKY}Service:${R}  sing-box $(svc_badge sing-box)  ${DIM}|${R}  ${PINK}v${SB_VERSION} 零弃用语法${R}\n"
    printf "  ${SKY}GitHub:${R}   ${CYAN}https://github.com/CatEacc/vps-singbox-runbook${R}\n"
    printf "  ${SKY}Channel:${R}  ${CYAN}https://t.me/CatCryptoMaster${R}\n"
    printf "  ${ESC}[38;2;251;146;60m──────────────────────────────────────────────────────────────────${R}\n\n"
    printf "  ${WHITE}请选择部署方案：${R}\n"
    printf "  ${GREEN}[1]${R} ${WHITE}直连节点 / 家宽落地部署${R} ${CYAN}★ 推荐 · VLESS REALITY Vision / SS-2022 中转${R}\n"
    printf "      ${DIM}全客户端通吃，9 大地区纯本土 X25519 SNI 自动测速 + 选后实时四重复检${R}\n"
    printf "  ${GREEN}[2]${R} ${WHITE}Cloudflare CDN 优选${R} ${YELLOW}· VLESS + WS + TLS${R}\n"
    printf "      ${DIM}隐藏源站真实 IP、晚高峰兜底，回车默认 2053 可自选回源端口${R}\n"
    printf "  ${GREEN}[3]${R} ${WHITE}Hysteria 2 + 端口跳跃${R} ${PINK}· UDP 20000-50000 · 可选火蜥蜴混淆 / 直通家宽${R}\n"
    printf "      ${DIM}无需 SOCKS5 桥接省百兆内存，默认 UDP 8443 错开 TCP 443${R}\n"
    printf "  ${GREEN}[4]${R} ${WHITE}纯系统底层内核调优模式${R} ${ORANGE}· 零代理内核${R}\n"
    printf "      ${DIM}仅部署 BBR / 按内存分档缓冲 / 1GB Swap / MPTCP 防护 / 默认封 TCP 25 / Fail2ban${R}\n"
    printf "  ${GREEN}[5]${R} ${WHITE}一键导出所有节点链接 & Hy2 公钥指纹${R} ${CYAN}· 只读${R}\n"
    printf "  ${GREEN}[6]${R} ${WHITE}本机家宽 / 商宽 / 机房 IP 与环境快检${R} ${SKY}· 只读 · 不测流媒体${R}\n"
    printf "  ${GREEN}[7]${R} ${WHITE}REALITY 优选 SNI 测速与域名四重体检${R} ${CYAN}· 只读 · 零改动筛域名${R}\n\n"
    read -rp "$(printf "${YELLOW}  请输入方案编号 [1-7] (回车默认 1，输入 0/q/exit 退出): ${R}")" MODE || MODE="1"
    check_exit_input "$MODE"
    MODE="${MODE:-1}"
fi

LISTEN_PORT="${LISTEN_PORT:-}"
SUBMODE="${SUBMODE:-}"
REALITY_SNI="${REALITY_SNI:-addons.mozilla.org}"
REALITY_SELF_STEAL="0"
CF_DOMAIN="${CF_DOMAIN:-cf.example.com}"
CF_OPT_HOST="${CF_OPT_HOST:-www.visa.com.hk}"
CF_ORIGIN_GUARD="${CF_ORIGIN_GUARD:-n}"

has_caddy_service_unit() {
    [ -f /lib/systemd/system/caddy.service ] || [ -f /usr/lib/systemd/system/caddy.service ] || [ -f /etc/systemd/system/caddy.service ] || [ -x /etc/init.d/caddy ]
}

setup_reality_self_steal_caddy() {
    local domain="$1"
    local backend_port=8443
    local site_dir="/var/www/reality-site"
    local caddyfile="/etc/caddy/Caddyfile"
    printf "\n  ${CYAN}-> 正在部署 REALITY 偷自己本机伪装站 (Caddy -> 127.0.0.1:%s)...${R}\n" "$backend_port"
    if ! command -v caddy >/dev/null 2>&1 || ! has_caddy_service_unit; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get -o DPkg::Lock::Timeout=60 update -qq >/dev/null 2>&1 || true
        apt-get -o DPkg::Lock::Timeout=60 install -y -qq debian-keyring debian-archive-keyring apt-transport-https curl gnupg >/dev/null 2>&1 || true
        curl -1sLf --connect-timeout 10 --max-time 30 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
        curl -1sLf --connect-timeout 10 --max-time 30 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | tee /etc/apt/sources.list.d/caddy-stable.list >/dev/null
        apt-get -o DPkg::Lock::Timeout=60 update -qq >/dev/null 2>&1 || true
        apt-get -o DPkg::Lock::Timeout=60 install -y -qq caddy >/dev/null
    fi
    mkdir -p "$site_dir" /etc/caddy
    cat > "${site_dir}/index.html" << EOF
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${domain}</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: #0f172a; color: #e2e8f0; display: flex; align-items: center; justify-content: center; min-height: 100vh; margin: 0; }
    .card { max-width: 520px; padding: 32px; border: 1px solid #334155; border-radius: 12px; background: #1e293b; }
    h1 { margin: 0 0 12px; font-size: 22px; color: #f8fafc; }
    p { margin: 0; line-height: 1.6; color: #94a3b8; font-size: 14px; }
  </style>
</head>
<body>
  <div class="card">
    <h1>${domain}</h1>
    <p>Personal infrastructure notes and status endpoint. All public services are operational.</p>
  </div>
</body>
</html>
EOF
    local caddy_bak=""
    if [ -f "$caddyfile" ]; then
        caddy_bak="${caddyfile}.bak.$(date +%Y%m%d%H%M%S)"
        cp -a "$caddyfile" "$caddy_bak"
        printf "  ${ORANGE}-> [保护] 检测到已有 %s，已自动备份至 %s${R}\n" "$caddyfile" "$caddy_bak"
    fi
    cat > "$caddyfile" << EOF
{
    https_port ${backend_port}
    admin off
    servers {
        protocols h1 h2
    }
}

${domain}:${backend_port} {
    root * ${site_dir}
    file_server
}
EOF
    caddy fmt --overwrite "$caddyfile" >/dev/null 2>&1 || true
    systemctl enable caddy >/dev/null 2>&1 || true
    local ok=0
    if systemctl restart caddy; then
        for _ in $(seq 1 15); do
            if curl -fsSI --max-time 4 --resolve "${domain}:${backend_port}:127.0.0.1" "https://${domain}:${backend_port}" 2>/dev/null | grep -qiE '^HTTP/(2|1\.1) 200'; then
                ok=1
                break
            fi
            sleep 3
        done
    fi
    if [ "$ok" -ne 1 ]; then
        printf "  ${RED}[错误] Caddy 自动签发 %s 的 TLS 1.3 证书失败！请检查 80 端口是否放行及域名是否关闭 CF 小黄云。${R}\n" "$domain"
        journalctl -u caddy -n 20 --no-pager 2>/dev/null || true
        if [ -n "$caddy_bak" ] && [ -f "$caddy_bak" ]; then
            cp -a "$caddy_bak" "$caddyfile" 2>/dev/null || true
            systemctl restart caddy 2>/dev/null || true
            printf "  ${ORANGE}-> [恢复] 已还原原有 %s 配置。${R}\n" "$caddyfile"
        fi
        exit 1
    fi
    if command -v nft >/dev/null 2>&1; then
        mkdir -p /etc/nftables.d
        cat > /etc/nftables.d/reality-self-guard.nft << EOF
table inet reality_self_guard {
    chain input {
        type filter hook input priority 0; policy accept;
        iifname != "lo" tcp dport ${backend_port} drop
    }
}
EOF
        nft delete table inet reality_self_guard >/dev/null 2>&1 || true
        if nft -f /etc/nftables.d/reality-self-guard.nft >/dev/null 2>&1; then
            cat > /etc/systemd/system/reality-self-guard.service << 'EOF'
[Unit]
Description=REALITY Self-Steal Backend Port Guard
After=network.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/sbin/nft -f /etc/nftables.d/reality-self-guard.nft
ExecStop=/usr/sbin/nft delete table inet reality_self_guard

[Install]
WantedBy=multi-user.target
EOF
            systemctl daemon-reload >/dev/null 2>&1 || true
            systemctl enable reality-self-guard.service >/dev/null 2>&1 || true
        fi
    fi
    printf "  ${GREEN}[OK] Caddy 本机伪装站与 TLS 1.3 证书就绪 (https://%s -> 127.0.0.1:%s，已封锁外网直连 %s)${R}\n" "$domain" "$backend_port" "$backend_port"
}
HY2_BRUTAL="${HY2_BRUTAL:-n}"
HY2_OBFS="${HY2_OBFS:-n}"
ENABLE_RELAY="${ENABLE_RELAY:-n}"
RES_IP="${RES_IP:-}"
RES_PORT="${RES_PORT:-}"
RES_SS_PASS="${RES_SS_PASS:-}"
RES_WHITELIST_IP="${RES_WHITELIST_IP:-${WHITELIST_IP:-}}"

verify_reality_sni() {
    local target_sni="$1"
    if ! command -v python3 >/dev/null 2>&1; then
        return 0
    fi
    printf "  ${SKY}-> 正在对 ${WHITE}%s${SKY} 执行实时四重复检 (TLS 1.3+H2 / 非 CF / 无国内 CDN / 中国大陆可达)...${R}\n" "$target_sni"
    local chk_out
    chk_out=$(SNI_TEST="$target_sni" python3 - << 'CHKPY'
import os, ssl, socket, time, json, http.client, urllib.request
h = os.environ["SNI_TEST"].strip()
ctx = ssl.create_default_context()
ctx.set_alpn_protocols(["h2", "http/1.1"])
t0 = time.monotonic()
try:
    with socket.create_connection((h, 443), timeout=3.0) as sock:
        with ctx.wrap_socket(sock, server_hostname=h) as ss:
            rtt = (time.monotonic() - t0) * 1000
            ver, alpn = ss.version(), ss.selected_alpn_protocol()
    http_code = 0
    location = ""
    cdn = "Direct"
    try:
        conn = http.client.HTTPSConnection(h, timeout=3.0)
        conn.request("HEAD", "/", headers={"User-Agent": "Mozilla/5.0"})
        resp = conn.getresponse()
        http_code = resp.status
        hdrs = {k.lower(): v for k, v in resp.getheaders()}
        location = hdrs.get("location", "")
        conn.close()
        srv = hdrs.get("server", "").lower()
        via = hdrs.get("via", "").lower()
        served = hdrs.get("x-served-by", "").lower()
        if "cf-ray" in hdrs or "cf-cache-status" in hdrs or "cloudflare" in srv:
            cdn = "CF"
        elif "x-akamai-transformed" in hdrs or "akamai-grn" in hdrs or "akamai" in srv:
            cdn = "Akamai"
        elif "x-fastly-request-id" in hdrs or "fastly-restarts" in hdrs or "fastly" in srv or "cache-" in served:
            cdn = "Fastly"
        elif "x-amz-cf-id" in hdrs or "x-amz-cf-pop" in hdrs or "cloudfront" in via or "cloudfront" in srv:
            cdn = "CloudFront"
        elif any(k in hdrs for k in ("x-iinfo", "x-sucuri-id", "x-azure-ref", "x-vercel-id", "x-nf-request-id", "x-pantheon-styx-hostname")):
            cdn = "EntCDN"
        if cdn == "Direct":
            try:
                dreq = urllib.request.Request(f"https://dns.google/resolve?name={h}&type=A", headers={"User-Agent": "CatEacc-SNI-Check/2.0"})
                doh = json.loads(urllib.request.urlopen(dreq, timeout=2.5).read().decode("utf-8", errors="ignore"))
                cnames = " ".join(a.get("data", "").lower() for a in doh.get("Answer", []) if a.get("type") == 5)
                if "cloudflare" in cnames:
                    cdn = "CF"
                elif any(k in cnames for k in ("akamai", "edgekey", "edgesuite", "akamaiedge", "akadns")):
                    cdn = "Akamai"
                elif "fastly" in cnames:
                    cdn = "Fastly"
                elif "cloudfront" in cnames:
                    cdn = "CloudFront"
                elif any(k in cnames for k in ("incapdns", "imperva", "edgecast", "azureedge", "azurefd", "pantheonsite", "stackpath", "cdn77", "bunnycdn", "sucuri", "adobeaemcloud")):
                    cdn = "EntCDN"
            except Exception:
                pass
    except Exception:
        pass
    cn_note = "国内探针暂跳过"
    cn_warn = ""
    try:
        payload = json.dumps({
            "type": "http", "target": h, "locations": [{"country": "CN"}], "limit": 2,
            "measurementOptions": {"protocol": "HTTPS", "port": 443, "request": {"method": "HEAD", "path": "/"}}
        }).encode()
        req = urllib.request.Request("https://api.globalping.io/v1/measurements", data=payload,
            headers={"Content-Type": "application/json", "User-Agent": "CatEacc-SNI-Check/1.0"})
        mid = json.loads(urllib.request.urlopen(req, timeout=5).read().decode()).get("id")
        if mid:
            finished = None
            for _ in range(12):
                time.sleep(1.0)
                r = json.loads(urllib.request.urlopen(f"https://api.globalping.io/v1/measurements/{mid}", timeout=5).read().decode())
                if r.get("status") == "finished":
                    finished = r.get("results", [])
                    break
            if finished is None:
                cn_warn = "中国大陆探针超时未响应，疑似已被 GFW 阻断或国内无法访问！"
            elif finished:
                ok_cnt, cn_cdn_ip = 0, ""
                for item in finished:
                    rr = item.get("result", {})
                    if rr.get("status") == "finished" and rr.get("statusCode"):
                        ok_cnt += 1
                    rip = rr.get("resolvedAddress", "")
                    if rip and not cn_cdn_ip:
                        try:
                            cc = urllib.request.urlopen(f"https://ipinfo.io/{rip}/country", timeout=2.5).read().decode().strip()
                            if cc == "CN":
                                cn_cdn_ip = rip
                        except Exception:
                            pass
                if cn_cdn_ip:
                    cn_warn = f"中国大陆解析到境内 IP ({cn_cdn_ip})，存在国内 CDN，严禁用于 REALITY！"
                elif ok_cnt == 0:
                    cn_warn = f"中国大陆探针 0/{len(finished)} 可达，疑似已被 GFW 阻断或 SNI 封锁！"
                else:
                    cn_note = f"国内直连可达 {ok_cnt}/{len(finished)} | 无境内 CDN"
    except Exception:
        pass
    warns = []
    if ver != "TLSv1.3":
        warns.append(f"TLS={ver}(非TLSv1.3)")
    if alpn != "h2":
        warns.append(f"ALPN={alpn}(非h2)")
    if cdn in ("CF", "CloudFront"):
        warns.append(f"背后套了 {cdn} 免费公共 CDN，不建议用于 REALITY")
    if cn_warn:
        warns.append(cn_warn)
    cdn_desc = "纯源站(Direct)" if cdn == "Direct" else f"付费企业CDN({cdn})"
    if warns:
        print(f"WARN|{'; '.join(warns)} ({ver}+{alpn}, {rtt:.1f} ms)")
    else:
        print(f"OK|{ver} + {alpn} | {cdn_desc} | {cn_note} ({rtt:.1f} ms)")
except Exception as e:
    print(f"WARN|{e}")
CHKPY
) || true
    if [[ "$chk_out" == OK\|* ]]; then
        printf "  ${GREEN}-> [实时复检通过]${R} ${WHITE}%s${R}: ${GREEN}%s${R}\n" "$target_sni" "${chk_out#OK|}"
        return 0
    else
        printf "  ${RED}-> [实时复检警告]${R} ${WHITE}%s${R}: ${ORANGE}%s${R}\n" "$target_sni" "${chk_out#WARN|}"
        return 1
    fi
}

SNI_ARR=()
run_sni_speedtest_table() {
    SNI_ARR=()
    command -v python3 >/dev/null 2>&1 || return 1
    local vps_cc sni_list idx tag f1 f2 f3
    vps_cc=$( (curl -fsSm 2 https://ipinfo.io/country 2>/dev/null || curl -fsSm 2 https://ifconfig.co/country-iso 2>/dev/null || true) | tr -dc 'A-Za-z' | tr '[:lower:]' '[:upper:]' | head -c 2 )
    echo ""
    printf "  ${YELLOW}[说明]${R} ${DIM}REALITY 选站铁律：纯海外、TLSv1.3+H2、非 CF、无国内 CDN、国内直连可达，同地区低延迟更自然。${R}\n"
    printf "  ${SKY}-> 正在并发测速当前地区 (${CYAN}${vps_cc:-GLOBAL}${SKY}) 本土站 + 全球通用兜底池...${R}\n"
    sni_list=$(VPS_CC="$vps_cc" python3 - << 'SNIPY'
import os, ssl, socket, time
from concurrent.futures import ThreadPoolExecutor

GLOBAL_POOL = [
    ("www.kernel.org",     "Linux 内核官网"),
    ("addons.mozilla.org", "Firefox 扩展商店"),
    ("www.python.org",     "Python 官网"),
    ("www.openssl.org",    "OpenSSL 加密库官网"),
    ("www.debian.org",     "Debian Linux 官网"),
]
REGIONAL = {
    "US": ("美国", [
        ("www.ebay.com",    "eBay 国际电商"),
        ("www.airbnb.com",  "Airbnb 爱彼迎"),
        ("www.ups.com",     "UPS 国际物流"),
        ("www.amd.com",     "AMD 芯片官网"),
        ("www.harvard.edu", "哈佛大学官网"),
    ]),
    "CA": ("加拿大", [
        ("www.utoronto.ca",   "多伦多大学官网"),
        ("www.aircanada.com", "加拿大航空官网"),
        ("www.uwo.ca",        "加拿大韦仕敦大学"),
        ("www.ebay.com",      "eBay 国际电商"),
        ("www.harvard.edu",   "哈佛大学官网"),
    ]),
    "JP": ("日本", [
        ("www.sony.jp",        "索尼日本官网"),
        ("www.nintendo.co.jp", "任天堂日本官网"),
        ("www.uniqlo.com",     "优衣库官网"),
        ("www.asics.com",      "亚瑟士官网"),
        ("www.rakuten.co.jp",  "日本乐天官网"),
    ]),
    "HK": ("香港", [
        ("www.mandarinoriental.com", "香港文华东方酒店"),
        ("www.k11musea.com",         "香港 K11 MUSEA"),
        ("www.pacificplace.com.hk",  "香港太古广场"),
        ("www.cathaypacific.com",    "国泰航空官网"),
        ("www.cityu.edu.hk",         "香港城市大学"),
    ]),
    "SG": ("新加坡", [
        ("www.singaporeair.com",   "新加坡航空官网"),
        ("www.marinabaysands.com", "新加坡滨海湾金沙"),
        ("www.visitsingapore.com", "新加坡旅游局"),
        ("www.capitaland.com",     "凯德集团官网"),
        ("www.nus.edu.sg",         "新加坡国立大学"),
    ]),
    "TW": ("台湾", [
        ("www.msi.com",      "微星国际官网"),
        ("www.gigabyte.com", "技嘉国际官网"),
        ("www.evaair.com",   "台湾长荣航空"),
        ("www.acer.com",     "宏碁国际官网"),
        ("www.benq.com",     "明基国际官网"),
    ]),
    "KR": ("韩国", [
        ("www.naver.com",     "韩国 Naver 门户"),
        ("www.samsung.com",   "三星国际官网"),
        ("www.koreanair.com", "大韩航空官网"),
        ("www.coupang.com",   "韩国 Coupang 电商"),
        ("www.lg.com",        "LG 国际官网"),
    ]),
    "EU": ("欧洲", [
        ("www.bosch.com",         "德国博世官网"),
        ("www.adidas.com",        "德国阿迪达斯官网"),
        ("www.bmw.com",           "宝马国际官网"),
        ("www.mercedes-benz.com", "梅赛德斯奔驰官网"),
        ("www.sap.com",           "德国 SAP 官网"),
    ]),
    "GB": ("英国", [
        ("www.virginatlantic.com",  "英国维珍航空"),
        ("www.marksandspencer.com", "英国玛莎百货"),
        ("www.unilever.com",        "英国联合利华"),
        ("www.arm.com",             "英国 ARM 官网"),
        ("www.cam.ac.uk",           "剑桥大学官网"),
    ]),
}
cc = os.environ.get("VPS_CC", "")
if cc in ("US", "CA", "JP", "HK", "SG", "TW", "KR", "GB"):
    rk = cc
elif cc in ("DE", "NL", "FR", "CH", "AT", "SE", "FI", "PL", "IT", "ES", "LU", "IE", "NO", "DK", "BE", "CZ"):
    rk = "EU"
else:
    rk = ""

r_name, r_pool = REGIONAL.get(rk, ("", []))
all_items = [("REG", h, d) for h, d in r_pool] + [("GLB", h, d) for h, d in GLOBAL_POOL]

def probe(item):
    grp, host, desc = item
    ctx = ssl.create_default_context()
    ctx.set_alpn_protocols(["h2", "http/1.1"])
    t0 = time.monotonic()
    try:
        with socket.create_connection((host, 443), timeout=2.5) as sock:
            with ctx.wrap_socket(sock, server_hostname=host) as ss:
                if ss.version() == "TLSv1.3" and ss.selected_alpn_protocol() == "h2":
                    return (grp, (time.monotonic() - t0) * 1000, host, desc)
    except Exception:
        pass
    return None

with ThreadPoolExecutor(max_workers=12) as ex:
    res = [r for r in ex.map(probe, all_items) if r]

reg_res = sorted([r for r in res if r[0] == "REG"], key=lambda x: x[1])
glb_res = sorted([r for r in res if r[0] == "GLB"], key=lambda x: x[1])
if r_name and reg_res:
    print(f"HDR|当前地区推荐 ({r_name}) · 按实测延迟排序")
    for _, rtt, host, desc in reg_res[:5]:
        print(f"ITEM|{host}|{rtt:.1f}|{desc}")
if glb_res:
    print("HDR|全球通用兜底池 · 跨区通用 · 按实测延迟排序")
    for _, rtt, host, desc in glb_res[:5]:
        print(f"ITEM|{host}|{rtt:.1f}|{desc}")
SNIPY
) || true
    [ -n "$sni_list" ] || return 1
    idx=1
    while IFS='|' read -r tag f1 f2 f3; do
        [ -z "$tag" ] && continue
        if [ "$tag" = "HDR" ]; then
            echo ""
            printf "  ${SKY}【%s】${R}\n" "$f1"
        elif [ "$tag" = "ITEM" ]; then
            SNI_ARR+=("$f1")
            printf "    ${GREEN}%2d)${R} ${WHITE}%-23s${R} ${DIM}(${YELLOW}%6s ms${DIM} | ${CYAN}%s${DIM})${R}\n" "$idx" "$f1" "$f2" "$f3"
            idx=$((idx + 1))
        fi
    done <<< "$sni_list"
    [ "${#SNI_ARR[@]}" -gt 0 ]
}

readonly_sni_menu() {
    local arg_dom="${1:-}" pick="" check_dom=""
    echo ""
    command -v python3 >/dev/null 2>&1 || { echo "  [提示] 当前系统缺少 python3，请先执行 apt-get update && apt-get install -y python3"; exit 1; }
    echo "=================================================================="
    echo "  REALITY 优选 SNI 测速与域名四重体检（纯只读，不修改本机任何配置）"
    echo "=================================================================="
    if [ -n "$arg_dom" ]; then
        check_dom=$(clean_domain "$arg_dom")
        if [[ ! "$check_dom" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
            echo "  [错误] 域名格式非法: ${check_dom}"
            exit 1
        fi
        if verify_reality_sni "$check_dom"; then
            printf "  ${GREEN}-> [可直接填入]${R} SNI: ${WHITE}%s${R}  |  Dest: ${WHITE}%s:443${R}\n" "$check_dom" "$check_dom"
        else
            printf "  ${ORANGE}-> [不建议选用]${R} %s 存在风险项，建议改用无警告的本土非 CF 域名\n" "$check_dom"
        fi
        echo "=================================================================="
        exit 0
    fi

    if run_sni_speedtest_table; then
        if [ ! -t 0 ]; then
            echo ""
            verify_reality_sni "${SNI_ARR[0]}" || true
            printf "  ${GREEN}-> [推荐参数]${R} SNI: ${WHITE}%s${R}  |  Dest: ${WHITE}%s:443${R} ${DIM}(纯只读未改配置)${R}\n" "${SNI_ARR[0]}" "${SNI_ARR[0]}"
            echo "=================================================================="
            exit 0
        fi
        echo ""
        read -rp "$(printf "  ${YELLOW}-> 输入编号 [1-${#SNI_ARR[@]}] 或自定义域名做四重体检 (回车默认测第 1 名，q 退出): ${R}")" pick || pick="q"
        if [[ "${pick:-}" =~ ^[Qq0]$ ]]; then
            echo "=================================================================="
            exit 0
        fi
        if [ -z "${pick:-}" ]; then
            check_dom="${SNI_ARR[0]}"
            if verify_reality_sni "$check_dom"; then
                printf "  ${GREEN}-> [推荐参数]${R} SNI: ${WHITE}%s${R}  |  Dest: ${WHITE}%s:443${R} ${DIM}(纯只读未改配置)${R}\n" "$check_dom" "$check_dom"
            else
                printf "  ${ORANGE}-> [提示]${R} %s 存在告警，建议从上方列表另选其它候选站\n" "$check_dom"
            fi
            echo "=================================================================="
            exit 0
        fi
        while [ -n "${pick:-}" ] && [[ ! "$pick" =~ ^[Qq0]$ ]]; do
            if [[ "$pick" =~ ^[0-9]+$ ]] && [ "$pick" -ge 1 ] && [ "$pick" -le "${#SNI_ARR[@]}" ]; then
                check_dom="${SNI_ARR[$((pick - 1))]}"
            else
                check_dom=$(clean_domain "$pick")
            fi
            if [[ "$check_dom" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
                if verify_reality_sni "$check_dom"; then
                    printf "  ${GREEN}-> [可直接填入]${R} SNI: ${WHITE}%s${R}  |  Dest: ${WHITE}%s:443${R}\n" "$check_dom" "$check_dom"
                else
                    printf "  ${ORANGE}-> [不建议选用]${R} %s 存在上述风险项，请换其它本土非 CF 域名\n" "$check_dom"
                fi
            else
                printf "  ${ORANGE}-> [提示] 域名或编号格式无效: %s${R}\n" "$pick"
            fi
            echo ""
            read -rp "$(printf "  ${YELLOW}-> 继续输入其他编号或自定义域名体检 (直接回车退出): ${R}")" pick || break
        done
    else
        printf "  ${ORANGE}-> [提示] 候选池测速未命中可用站点，可直接输入自定义域名体检：${R}\n"
        if [ -t 0 ]; then
            read -rp "$(printf "  ${YELLOW}-> 请输入要体检的域名 (直接回车退出): ${R}")" pick || pick=""
            if [ -n "${pick:-}" ]; then
                check_dom=$(clean_domain "$pick")
                if [[ "$check_dom" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
                    verify_reality_sni "$check_dom" || true
                else
                    printf "  ${ORANGE}-> [提示] 域名格式无效: %s${R}\n" "$pick"
                fi
            fi
        fi
    fi
    echo "=================================================================="
    exit 0
}

NODE_PREFIX=""
CLIENT_COUNT="1"
CLIENT_REMARKS=""
RES_PROTO="ss"
RES_USER=""

prompt_multi_clients() {
    local def_prefix="$1"
    printf "\n  ${CYAN}─── 节点命名与同端口批量添加客户（直接回车默认单用户） ───${R}\n"
    read -rp "$(printf "  ${YELLOW}请输入节点前缀名（如 att-vless-reality，回车默认 %s）: ${R}" "$def_prefix")" NODE_PREFIX
    NODE_PREFIX=$(printf "%s" "${NODE_PREFIX:-$def_prefix}" | tr -d '\r\n' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')
    [ -z "$NODE_PREFIX" ] && NODE_PREFIX="$def_prefix"

    read -rp "$(printf "  ${YELLOW}本次在该端口添加几个客户？[1-50] (回车默认 1): ${R}")" CLIENT_COUNT
    check_exit_input "$CLIENT_COUNT"
    CLIENT_COUNT=$(printf "%s" "${CLIENT_COUNT:-1}" | tr -d '\r\n[:space:]')
    CLIENT_COUNT="${CLIENT_COUNT:-1}"
    if [[ ! "$CLIENT_COUNT" =~ ^[0-9]+$ ]] || [ "${CLIENT_COUNT:-1}" -lt 1 ] || [ "${CLIENT_COUNT:-1}" -gt 50 ]; then
        CLIENT_COUNT="1"
    fi

    if [ "$CLIENT_COUNT" -eq 1 ]; then
        read -rp "$(printf "  ${YELLOW}请输入客户备注名（如 自用，留空回车自动生成随机 8 位英文名）: ${R}")" CLIENT_REMARKS
    else
        read -rp "$(printf "  ${YELLOW}请输入 %s 个客户备注名（英文逗号分隔，如 自用,朋友A；留空或不足自动补随机英文）: ${R}" "$CLIENT_COUNT")" CLIENT_REMARKS
    fi
    CLIENT_REMARKS=$(printf "%s" "${CLIENT_REMARKS:-}" | tr -d '\r\n')
}

prompt_relay_target() {
    RES_PROTO="ss"
    RES_USER=""
    printf "\n  ${CYAN}─── 后端家宽 / 住宅代理中转对接方式 ───${R}\n"
    printf "  ${GREEN}[1]${R} ${WHITE}粘贴自建家宽 ss:// 分享链接${R} ${DIM}(自动解析 IP/端口/密钥，也支持直接输入 IP 手填)${R}\n"
    printf "  ${GREEN}[2]${R} ${WHITE}全自动远程部署家宽机并对接${R} ${PINK}★ 终极懒人版 · 填 SSH 账密自动装好并拉回凭据${R}\n"
    printf "  ${GREEN}[3]${R} ${WHITE}绑定第三方静态住宅代理（SOCKS5 / HTTP）${R} ${CYAN}· 填 IP:端口:账号:密码 · 支持同端口按客户独立分流${R}\n"
    read -rp "$(printf "  ${YELLOW}请选择对接方式 [1-3] (回车默认 1): ${R}")" RELAY_MODE
    RELAY_MODE="${RELAY_MODE:-1}"

    if [ "$RELAY_MODE" = "3" ]; then
        printf "  ${GREEN}[1]${R} SOCKS5  ${GREEN}[2]${R} HTTP\n"
        read -rp "$(printf "  ${SKY}-> 请选择住宅代理协议 [1-2] (回车默认 1 SOCKS5): ${R}")" PROXY_TYPE_PICK
        [ "${PROXY_TYPE_PICK:-1}" = "2" ] && RES_PROTO="http" || RES_PROTO="socks"
        read -rp "$(printf "  ${SKY}-> 请输入住宅代理 IP 或域名: ${R}")" RES_IP
        RES_IP=$(strip_brackets "$RES_IP")
        read -rp "$(printf "  ${SKY}-> 请输入住宅代理端口: ${R}")" RES_PORT
        RES_PORT=$(validate_port "${RES_PORT:-1080}" 1080)
        read -rp "$(printf "  ${SKY}-> 请输入住宅代理用户名（无认证直接回车）: ${R}")" RES_USER
        RES_USER=$(printf "%s" "$RES_USER" | tr -d '\r\n')
        if [ -n "$RES_USER" ]; then
            read -rp "$(printf "  ${SKY}-> 请输入住宅代理密码: ${R}")" RES_SS_PASS
            RES_SS_PASS=$(printf "%s" "$RES_SS_PASS" | tr -d '\r\n')
        else
            RES_SS_PASS=""
        fi
        printf "  ${GREEN}-> [已配置]${R} 第三方住宅出站: ${CYAN}%s://%s:%s${R}\n" "$RES_PROTO" "$RES_IP" "$RES_PORT"
        return 0
    fi

    if [ "$RELAY_MODE" = "2" ]; then
        read -rp "$(printf "  ${SKY}-> 后端家宽机 SSH IP: ${R}")" RES_SSH_IP
        RES_SSH_IP=$(strip_brackets "$RES_SSH_IP")
        read -rp "$(printf "  ${SKY}-> 后端家宽机 SSH 端口 (回车默认 22): ${R}")" RES_SSH_PORT
        RES_SSH_PORT=$(validate_port "${RES_SSH_PORT:-22}" 22)
        read -rsp "$(printf "  ${SKY}-> 后端家宽机 root 密码 (输入不回显，仅内存生效不落盘): ${R}")" RES_SSH_PASS
        echo ""
        local safe_src_ip=""
        if [[ "$SERVER_IP" =~ ^[0-9a-fA-F.:]+$ ]]; then
            safe_src_ip="$SERVER_IP"
        fi
        if [[ "$RES_SSH_IP" =~ ^[a-zA-Z0-9.:-]+$ ]] && [ -n "$RES_SSH_PASS" ]; then
            if ! command -v sshpass >/dev/null 2>&1; then
                printf "  ${DIM}-> 正在安装 sshpass 以进行自动化对接...${R}\n"
                export DEBIAN_FRONTEND=noninteractive
                apt-get -o DPkg::Lock::Timeout=60 update -qq && apt-get -o DPkg::Lock::Timeout=60 install -y -qq sshpass >/dev/null 2>&1 || true
            fi
            printf "  ${CYAN}-> 正在连接家宽机 %s:%s 自动部署 SS-2022 落地并添加本机白名单 (%s)...${R}\n" "$RES_SSH_IP" "$RES_SSH_PORT" "${safe_src_ip:-无}"
            local remote_out=""
            if command -v sshpass >/dev/null 2>&1; then
                remote_out=$(SSHPASS="$RES_SSH_PASS" sshpass -e ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 -p "$RES_SSH_PORT" "root@${RES_SSH_IP}" \
                    "tmp_s=\$(mktemp /tmp/res_sb.XXXXXX.sh) && trap 'rm -f \"\$tmp_s\"' EXIT && curl -fsSL --connect-timeout 15 --max-time 60 https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh -o \"\$tmp_s\" && AUTO_YES=1 SUBMODE=2 RES_WHITELIST_IP='${safe_src_ip}' bash \"\$tmp_s\" 1" 2>&1 || true)
            fi
            unset RES_SSH_PASS SSHPASS
            RES_IP=$(printf "%s\n" "$remote_out" | grep -oE 'SS_IP=[^[:space:]]+' | tail -n 1 | cut -d'=' -f2- || true)
            RES_PORT=$(printf "%s\n" "$remote_out" | grep -oE 'SS_PORT=[0-9]+' | tail -n 1 | cut -d'=' -f2- || true)
            RES_SS_PASS=$(printf "%s\n" "$remote_out" | grep -oE 'SS_PASS=[^[:space:]]+' | tail -n 1 | cut -d'=' -f2- || true)
            if [ -z "$RES_IP" ] || [ "$RES_IP" = "YOUR_SERVER_IP" ] || [ "$RES_IP" = "未知" ]; then
                RES_IP="$RES_SSH_IP"
            fi
            if [ -n "$RES_IP" ] && [ -n "$RES_PORT" ] && [ -n "$RES_SS_PASS" ]; then
                printf "  ${GREEN}-> [自动对接成功]${R} 家宽落地已就绪: ${CYAN}%s:%s${R} (已自动白名单放行本机 IP)\n" "$RES_IP" "$RES_PORT"
                return 0
            else
                printf "  ${ORANGE}-> [提示] 远程自动部署未能获取凭据（请检查密码/网络），自动切换为方式 1 手动粘贴：${R}\n"
            fi
        else
            unset RES_SSH_PASS SSHPASS
            printf "  ${ORANGE}-> [提示] IP 格式非法或密码为空，自动切换为方式 1：${R}\n"
        fi
    fi

    read -rp "$(printf "  ${YELLOW}-> 请粘贴家宽 ss:// 链接，或直接输入家宽机 IP: ${R}")" SS_OR_IP
    if [[ "$SS_OR_IP" == ss://* ]] && command -v python3 >/dev/null 2>&1; then
        local parsed
        parsed=$(SS_URI="$SS_OR_IP" python3 - << 'SSPY'
import os, base64, urllib.parse
u = os.environ.get("SS_URI", "").strip()
body = u[5:].split("#", 1)[0].split("?", 1)[0].rstrip("/")
def b64dec(s):
    s = urllib.parse.unquote(s).strip()
    pad = "=" * (-len(s) % 4)
    for fn in (base64.urlsafe_b64decode, base64.b64decode):
        try:
            return fn(s + pad).decode("utf-8")
        except Exception:
            pass
    return s
if "@" not in body:
    body = b64dec(body)
if "@" in body:
    cred, hp = body.rsplit("@", 1)
    cred_dec = urllib.parse.unquote(cred)
    if ":" not in cred_dec:
        cred_dec = b64dec(cred_dec)
    pwd = cred_dec.split(":", 1)[1] if ":" in cred_dec else cred_dec
    if ":" in hp:
        host, port = hp.rsplit(":", 1)
        port = port.strip()
        if port.isdigit() and 1 <= int(port) <= 65535:
            print(f"{host.strip('[]')}|{port}|{pwd.strip()}")
SSPY
) || true
        if [ -n "$parsed" ]; then
            IFS='|' read -r RES_IP RES_PORT RES_SS_PASS <<< "$parsed"
            printf "  ${GREEN}-> [解析成功]${R} 目标家宽: ${CYAN}%s:%s${R} ${DIM}(密钥已自动提取)${R}\n" "$RES_IP" "$RES_PORT"
            return 0
        else
            printf "  ${ORANGE}-> [提示] ss:// 链接解析失败，请改为分步输入：${R}\n"
            read -rp "$(printf "  ${SKY}-> 请输入后端家宽机 IP: ${R}")" RES_IP
            RES_IP=$(strip_brackets "$RES_IP")
        fi
    else
        RES_IP=$(strip_brackets "$SS_OR_IP")
    fi
    read -rp "$(printf "  ${SKY}-> 请输入后端家宽机 SS-2022 端口: ${R}")" RES_PORT
    RES_PORT=$(validate_port "${RES_PORT:-30001}" 30001)
    read -rp "$(printf "  ${SKY}-> 请输入后端家宽机 SS-2022 密钥 (Base64): ${R}")" RES_SS_PASS
    RES_SS_PASS=$(printf "%s" "$RES_SS_PASS" | tr -d '[:space:]')
}

case "$MODE" in
    1)
        if [ "$AUTO_YES" = "1" ]; then
            SUBMODE="${SUBMODE:-1}"
            if [ "$SUBMODE" = "2" ]; then
                DEF_PORT=$((50001 + RANDOM % 10000))
                LISTEN_PORT=$(validate_port "${PORT:-$DEF_PORT}" "$DEF_PORT")
                RES_WHITELIST_IP="${WHITELIST_IP:-${RES_WHITELIST_IP:-}}"
            else
                LISTEN_PORT=$(validate_port "${PORT:-443}" 443)
                if [ -n "${SNI:-}" ]; then
                    REALITY_SNI=$(clean_domain "$SNI")
                    if [[ ! "$REALITY_SNI" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
                        printf "  ${ORANGE}-> [提示] SNI 域名格式非法 (%s)，自动回退 addons.mozilla.org${R}\n" "$REALITY_SNI"
                        REALITY_SNI="addons.mozilla.org"
                    fi
                elif run_sni_speedtest_table && [ "${#SNI_ARR[@]}" -gt 0 ]; then
                    REALITY_SNI="${SNI_ARR[0]}"
                else
                    REALITY_SNI="addons.mozilla.org"
                fi
                NODE_PREFIX="${PREFIX:-SB-VLESS-REALITY}"
                CLIENT_COUNT=$(validate_client_count "${CLIENTS:-1}")
                CLIENT_REMARKS="${REMARKS:-}"
                ENABLE_RELAY="n"
            fi
            printf "  ${GREEN}[无交互模式]${R} MODE=1 SUBMODE=%s PORT=%s SNI=%s CLIENTS=%s\n" "$SUBMODE" "$LISTEN_PORT" "$REALITY_SNI" "$CLIENT_COUNT"
        else
        echo ""
        printf "  ${CYAN}─── 方案 1 子模式选择 ───${R}\n"
        printf "  ${GREEN}[1]${R} ${WHITE}VLESS + REALITY + Vision${R} ${CYAN}（前置/直连节点，支持一键中转家宽）${R}\n"
        printf "  ${GREEN}[2]${R} ${WHITE}设为【海外住宅家宽落地机】${R} ${PINK}（随机高位端口 SS-2022，供优化机一键中转）${R}\n"
        read -rp "$(printf "  ${YELLOW}请选择子模式 [1-2] (回车默认 1): ${R}")" SUBMODE
        SUBMODE="${SUBMODE:-1}"

        if [ "$SUBMODE" = "2" ]; then
            DEF_PORT=$((50001 + RANDOM % 10000))
            read -rp "$(printf "  ${YELLOW}请输入家宽落地 SS-2022 监听端口 (回车默认随机高位端口 ${CYAN}${DEF_PORT}${YELLOW}): ${R}")" LISTEN_PORT
            check_exit_input "$LISTEN_PORT"
            LISTEN_PORT=$(validate_port "${LISTEN_PORT:-$DEF_PORT}" "$DEF_PORT")
            read -rp "$(printf "  ${YELLOW}请输入允许连入的前置优化机 IP（留空不设白名单，多个用逗号分隔）: ${R}")" RES_WHITELIST_IP
        else
            read -rp "$(printf "  ${YELLOW}请输入 REALITY 监听端口 (回车默认 443，也可手动输入如 8443): ${R}")" LISTEN_PORT
            check_exit_input "$LISTEN_PORT"
            LISTEN_PORT=$(validate_port "${LISTEN_PORT:-443}" 443)
            printf "\n  ${CYAN}─── 请选择 REALITY 回落目标域名 (SNI) ───${R}\n"
            printf "  ${GREEN}[1]${R} ${WHITE}按机房地区自动测速优选${R} ${ORANGE}★ 推荐：本土 5 站 + 全球兜底池 + 选后自动实时复检${R}\n"
            printf "  ${GREEN}[2]${R} ${WHITE}addons.mozilla.org${R}     ${DIM}（免测默认：Firefox 扩展商店 · 纯海外无国内 CDN）${R}\n"
            printf "  ${GREEN}[3]${R} ${WHITE}www.python.org${R}         ${DIM}（免测默认：Python 官网 · 非 CF 国内直连可达）${R}\n"
            printf "  ${GREEN}[4]${R} ${WHITE}手动输入自定义域名${R}     ${DIM}（自动四重体检 TLS 1.3+H2 / 非 CF / 国内 CDN / 是否被墙）${R}\n"
            printf "  ${GREEN}[5]${R} ${WHITE}偷自己域名（Caddy 自动建站）${R} ${CYAN}★ 零 ASN 差异：需自有域名灰云解析本机 + 80 端口空闲${R}\n"
            read -rp "$(printf "  ${YELLOW}请输入选项 [1-5] (回车默认 1): ${R}")" SNI_OPT
            case "${SNI_OPT:-1}" in
                1)
                    if run_sni_speedtest_table; then
                        echo ""
                        read -rp "$(printf "  ${YELLOW}-> 请选择编号 [1-${#SNI_ARR[@]}] (回车默认 1): ${R}")" PICK_IDX
                        PICK_IDX="${PICK_IDX:-1}"
                        if [[ "$PICK_IDX" =~ ^[0-9]+$ ]] && [ "$PICK_IDX" -ge 1 ] && [ "$PICK_IDX" -le "${#SNI_ARR[@]}" ]; then
                            REALITY_SNI="${SNI_ARR[$((PICK_IDX - 1))]}"
                        else
                            REALITY_SNI="${SNI_ARR[0]}"
                        fi
                        printf "  ${ORANGE}-> 已选定目标 SNI: ${WHITE}%s${R}\n" "$REALITY_SNI"
                        verify_reality_sni "$REALITY_SNI" || true
                    else
                        printf "  ${ORANGE}-> [提示] 测速未命中或尚未安装 python3，自动回退 addons.mozilla.org${R}\n"
                        REALITY_SNI="addons.mozilla.org"
                    fi
                    ;;
                2) REALITY_SNI="addons.mozilla.org" ;;
                3) REALITY_SNI="www.python.org" ;;
                4)
                    read -rp "$(printf "  ${YELLOW}-> 请输入自定义目标域名: ${R}")" SNI_CUSTOM
                    REALITY_SNI=$(clean_domain "${SNI_CUSTOM:-addons.mozilla.org}")
                    if [[ ! "$REALITY_SNI" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
                        printf "  ${ORANGE}-> [提示] 域名格式异常，自动回退 addons.mozilla.org${R}\n"
                        REALITY_SNI="addons.mozilla.org"
                    fi
                    verify_reality_sni "$REALITY_SNI" || true
                    ;;
                5)
                    read -rp "$(printf "  ${YELLOW}-> 请输入已灰云解析到本机的自有域名 (如 self.example.com): ${R}")" SNI_SELF
                    REALITY_SNI=$(clean_domain "${SNI_SELF:-}")
                    if [[ ! "$REALITY_SNI" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]]; then
                        printf "  ${RED}[错误] 域名格式非法: %s${R}\n" "$REALITY_SNI"
                        exit 1
                    fi
                    if ! domain_resolves_to_ip "$REALITY_SNI" "$SERVER_IP"; then
                        printf "  ${ORANGE}-> [警告] %s 当前解析 IP 与本机 (%s) 不一致（请确认已关闭 CF 小黄云）！${R}\n" "$REALITY_SNI" "$SERVER_IP"
                        read -rp "$(printf "  ${YELLOW}是否仍要继续？[y/N]: ${R}")" _FORCE_SELF || _FORCE_SELF="n"
                        [[ "${_FORCE_SELF:-n}" =~ ^[Yy]$ ]] || exit 1
                    fi
                    REALITY_SELF_STEAL="1"
                    printf "  ${GREEN}-> 已启用 REALITY 偷自己模式: %s (Caddy 自动签证书回落 127.0.0.1:8443)${R}\n" "$REALITY_SNI"
                    ;;
                *) REALITY_SNI="addons.mozilla.org" ;;
            esac
            prompt_multi_clients "SB-VLESS-REALITY"
            read -rp "$(printf "  ${YELLOW}是否给这批新客户绑定后端家宽 / 住宅代理落地？[y/N]: ${R}")" ENABLE_RELAY
            ENABLE_RELAY="${ENABLE_RELAY:-n}"
            if [[ "$ENABLE_RELAY" =~ ^[Yy]$ ]]; then
                prompt_relay_target
            fi
        fi
        fi
        ;;
    2)
        if [ "$AUTO_YES" = "1" ]; then
            LISTEN_PORT=$(validate_port "${PORT:-2053}" 2053)
            CF_DOMAIN=$(clean_domain "${CF_DOMAIN:-cf.example.com}")
            if [[ ! "$CF_DOMAIN" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
                echo "[错误] Cloudflare 域名格式非法: ${CF_DOMAIN}" >&2
                exit 1
            fi
            CF_OPT_HOST="${CF_OPT_HOST:-www.visa.com.hk}"
            CF_ORIGIN_GUARD="${CF_ORIGIN_GUARD:-n}"
            NODE_PREFIX="${PREFIX:-SB-CF-WS}"
            CLIENT_COUNT=$(validate_client_count "${CLIENTS:-1}")
            CLIENT_REMARKS="${REMARKS:-}"
            ENABLE_RELAY="${ENABLE_RELAY:-n}"
        else
        read -rp "$(printf "  ${YELLOW}请输入 Cloudflare 回源端口 (回车默认 2053，支持 443/2053/2083/2087/2096/8443): ${R}")" LISTEN_PORT
        check_exit_input "$LISTEN_PORT"
        LISTEN_PORT=$(validate_port "${LISTEN_PORT:-2053}" 2053)
        case "$LISTEN_PORT" in
            443|2053|2083|2087|2096|8443) ;;
            *) printf "  ${ORANGE}-> [警告] 端口 %s 不在 Cloudflare 免费版 HTTPS 端口列表 (443/2053/2083/2087/2096/8443) 中，开启小黄云将无法回源！${R}\n" "$LISTEN_PORT" ;;
        esac
        read -rp "$(printf "  ${YELLOW}请输入 Cloudflare CDN 域名 (如 cf.example.com): ${R}")" CF_IN
        CF_DOMAIN=$(clean_domain "${CF_IN:-cf.example.com}")
        if [[ ! "$CF_DOMAIN" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
            echo "[错误] Cloudflare 域名格式非法: ${CF_DOMAIN}"
            exit 1
        fi
        printf "\n  ${CYAN}─── 请选择主 Cloudflare 优选入口（部署后将自动附带 3 个不同 IP 段链接供本地测速切换） ───${R}\n"
        printf "  ${GREEN}[1]${R} ${WHITE}www.visa.com.hk${R}        ${CYAN}★ 推荐 · 104.18.* 企业级段（三网通用）${R}\n"
        printf "  ${GREEN}[2]${R} ${WHITE}www.udacity.com${R}        ${DIM}（172.64.* 独立企业段 · 跨段防 QOS）${R}\n"
        printf "  ${GREEN}[3]${R} ${WHITE}time.is${R}                ${DIM}（162.159.* 独立 CF 段 · 移动/联通友好）${R}\n"
        printf "  ${GREEN}[4]${R} ${WHITE}www.shopify.com${R}        ${DIM}（104.16.* / 23.227.* 独立商业段）${R}\n"
        printf "  ${GREEN}[5]${R} ${WHITE}www.visa.co.jp${R}         ${DIM}（104.18.10.* 日韩企业段）${R}\n"
        printf "  ${GREEN}[6]${R} ${WHITE}手动输入自定义优选域名 / 优选 IP${R} ${DIM}（支持填 CloudflareST 自测优选 IP）${R}\n"
        read -rp "$(printf "  ${YELLOW}请选择优选入口 [1-6] (回车默认 1): ${R}")" CF_OPT_PICK || CF_OPT_PICK="1"
        case "${CF_OPT_PICK:-1}" in
            1) CF_OPT_HOST="www.visa.com.hk" ;;
            2) CF_OPT_HOST="www.udacity.com" ;;
            3) CF_OPT_HOST="time.is" ;;
            4) CF_OPT_HOST="www.shopify.com" ;;
            5) CF_OPT_HOST="www.visa.co.jp" ;;
            6)
                read -rp "$(printf "  ${YELLOW}-> 请输入自定义 CF 优选域名或 IP: ${R}")" CF_OPT_IN || CF_OPT_IN=""
                CF_OPT_IN=$(printf "%s" "$CF_OPT_IN" | sed -E 's#^https?://##; s#/.*$##' | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
                _cf_raw="${CF_OPT_IN#[}"
                _cf_raw="${_cf_raw%]}"
                if [ -n "$_cf_raw" ] && [[ "$_cf_raw" =~ ^[a-z0-9.:-]+$ ]]; then
                    if [[ "$_cf_raw" == *:* ]]; then
                        CF_OPT_HOST="[${_cf_raw}]"
                    else
                        CF_OPT_HOST="$_cf_raw"
                    fi
                else
                    printf "  ${ORANGE}-> [提示] 输入格式无效，已回退默认优选入口 www.visa.com.hk${R}\n"
                    CF_OPT_HOST="www.visa.com.hk"
                fi
                ;;
            *) CF_OPT_HOST="www.visa.com.hk" ;;
        esac
        printf "  ${GREEN}-> 已选定 CF 优选入口:${R} ${WHITE}%s${R} ${DIM}(Host/SNI 保持 %s 不变)${R}\n" "$CF_OPT_HOST" "$CF_DOMAIN"
        read -rp "$(printf "  ${YELLOW}是否给回源端口 %s 开启 Cloudflare 官方 IP 白名单防扫 (nftables 拒绝非 CF 直连扫描)？[y/N]: ${R}")" CF_ORIGIN_GUARD
        CF_ORIGIN_GUARD="${CF_ORIGIN_GUARD:-n}"
        prompt_multi_clients "SB-CF-WS"
        read -rp "$(printf "  ${YELLOW}是否给这批新客户绑定后端家宽 / 住宅代理落地？[y/N]: ${R}")" ENABLE_RELAY
        ENABLE_RELAY="${ENABLE_RELAY:-n}"
        if [[ "$ENABLE_RELAY" =~ ^[Yy]$ ]]; then
            prompt_relay_target
        fi
        fi
        ;;
    3)
        if [ "$AUTO_YES" = "1" ]; then
            LISTEN_PORT=$(validate_port "${PORT:-8443}" 8443)
            HY2_SNI=$(clean_domain "${SNI:-addons.mozilla.org}")
            if [[ ! "$HY2_SNI" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
                printf "  ${ORANGE}-> [提示] HY2_SNI 域名格式非法 (%s)，自动回退 addons.mozilla.org${R}\n" "$HY2_SNI"
                HY2_SNI="addons.mozilla.org"
            fi
            HY2_BRUTAL="${HY2_BRUTAL:-n}"
            HY2_OBFS="${HY2_OBFS:-n}"
            NODE_PREFIX="${PREFIX:-SB-Hy2}"
            CLIENT_COUNT=$(validate_client_count "${CLIENTS:-1}")
            CLIENT_REMARKS="${REMARKS:-}"
            ENABLE_RELAY="n"
            printf "  ${GREEN}[无交互模式]${R} MODE=3 PORT=%s SNI=%s BRUTAL=%s OBFS=%s\n" "$LISTEN_PORT" "$HY2_SNI" "$HY2_BRUTAL" "$HY2_OBFS"
        else
        read -rp "$(printf "  ${YELLOW}请输入 Hysteria 2 本地 UDP 监听端口 (回车默认 8443 错开 TCP 443，也可填 443): ${R}")" LISTEN_PORT
        check_exit_input "$LISTEN_PORT"
        LISTEN_PORT=$(validate_port "${LISTEN_PORT:-8443}" 8443)
        HY2_SNI_DEFAULT=$(python3 -c "import json,os; p='/etc/sing-box/config.json'; d=json.load(open(p)) if os.path.exists(p) else {}; print(next(((i.get('tls',{}).get('server_name') or ('' if i.get('tls',{}).get('reality',{}).get('handshake',{}).get('server') in ('127.0.0.1','::1','localhost') else i.get('tls',{}).get('reality',{}).get('handshake',{}).get('server')) or '') for i in d.get('inbounds',[]) if i.get('type')=='vless' and i.get('tls',{}).get('reality',{}).get('enabled')), ''))" 2>/dev/null || true)
        if [ -n "$HY2_SNI_DEFAULT" ]; then
            printf "  ${CYAN}提示：建议 Hysteria 2 伪装域名与本机 VLESS REALITY 保持一致（避免烂大街的 www.bing.com，同 IP 对外站点更统一）。${R}\n"
            read -rp "$(printf "  ${YELLOW}请输入 Hysteria 2 伪装域名 / SNI (回车自动沿用本机 VLESS SNI: %s，也可自定义): ${R}" "$HY2_SNI_DEFAULT")" HY2_SNI_IN
            HY2_SNI=$(clean_domain "${HY2_SNI_IN:-$HY2_SNI_DEFAULT}")
        else
            printf "  ${CYAN}提示：建议选用正规大站作为 Hysteria 2 伪装域名（避免烂大街的 www.bing.com；若后续再搭 VLESS 建议保持同一 SNI）。${R}\n"
            read -rp "$(printf "  ${YELLOW}请输入 Hysteria 2 伪装域名 / SNI (回车默认 addons.mozilla.org，也可自定义): ${R}")" HY2_SNI_IN
            HY2_SNI=$(clean_domain "${HY2_SNI_IN:-addons.mozilla.org}")
        fi
        if [[ ! "$HY2_SNI" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
            printf "  ${ORANGE}-> [提示] 域名格式异常，自动回退 %s${R}\n" "${HY2_SNI_DEFAULT:-addons.mozilla.org}"
            HY2_SNI="${HY2_SNI_DEFAULT:-addons.mozilla.org}"
        fi
        printf "  ${GREEN}-> 已选定 Hysteria 2 伪装 SNI:${R} ${WHITE}%s${R}\n" "$HY2_SNI"
        read -rp "$(printf "  ${YELLOW}是否为廉价高丢包线路开启 Brutal？(CN2/9929 精品线强烈选 n) [y/N]: ${R}")" HY2_BRUTAL
        HY2_BRUTAL="${HY2_BRUTAL:-n}"
        printf "  ${CYAN}提示：标准 HTTP/3 (QUIC) + 端口跳跃已足够隐蔽；仅当确认当地运营商专门封禁 QUIC 握手时再开启火蜥蜴混淆（开启后变为随机乱码 UDP，部分宽带可能反而触发 UDP QoS 限速）。${R}\n"
        read -rp "$(printf "  ${YELLOW}是否开启火蜥蜴混淆 (obfs: salamander)？(常规线路建议直接回车选 n) [y/N]: ${R}")" HY2_OBFS
        HY2_OBFS="${HY2_OBFS:-n}"
        prompt_multi_clients "SB-Hy2"
        read -rp "$(printf "  ${YELLOW}是否给这批新客户绑定后端家宽 / 住宅代理落地？[y/N]: ${R}")" ENABLE_RELAY
        ENABLE_RELAY="${ENABLE_RELAY:-n}"
        if [[ "$ENABLE_RELAY" =~ ^[Yy]$ ]]; then
            prompt_relay_target
        fi
        fi
        ;;
    4)
        ;;
    5|links)
        echo ""
        command -v python3 >/dev/null 2>&1 || { echo "  [提示] 当前系统缺少 python3，请先执行 apt-get update && apt-get install -y python3"; exit 1; }
        if [ -z "${SERVER_IPV6:-}" ]; then
            SERVER_IPV6=$(curl -6fsSm 3 https://api6.ipify.org 2>/dev/null || curl -6fsSm 3 https://ipv6.icanhazip.com 2>/dev/null || true)
        fi
        SERVER_IPV6=$(printf "%s" "$SERVER_IPV6" | tr -d '[:space:]')
        if [[ ! "$SERVER_IPV6" =~ ^[0-9a-fA-F:]+$ ]] || [[ "$SERVER_IPV6" != *:* ]]; then
            SERVER_IPV6=""
        fi
        EXPORT_V6="${EXPORT_V6:-n}"
        if [ -n "$SERVER_IPV6" ] && [[ "$SERVER_IP" != *:* ]]; then
            if [ -t 0 ] && [ "${AUTO_YES:-0}" != "1" ]; then
                printf "  ${CYAN}检测到本机为 IPv4 + IPv6 双栈环境${R} (IPv4: ${SERVER_IP} | IPv6: ${SERVER_IPV6})\n"
                printf "  ${YELLOW}[风险提示]${R} 多数机房 IPv6 段较脏且易绕路；使用 Claude / OpenAI 等 AI 时，\n"
                printf "             若客户端未做好分流或未关本地 v6，极易暴露真实/机房 v6 触发风控封号。\n"
                printf "             （本脚本服务端出站已锁死 IPv4，v6 仅建议作为 v4 被墙或校园网时的备用入口）\n"
                printf "  ${GREEN}[1]${R} 仅导出 IPv4 节点（推荐默认 · 最稳防 AI 暴露）\n"
                printf "  ${YELLOW}[2]${R} 双栈同端口导出（同时输出 IPv4 + IPv6 备用入口链接与 Clash YAML）\n"
                read -rp "$(printf "  ${YELLOW}请选择导出方式 [1-2] (回车默认 1): ${R}")" _exp_v6_choice || _exp_v6_choice="1"
                [ "${_exp_v6_choice:-1}" = "2" ] && EXPORT_V6="y"
                echo ""
            fi
        fi
        NODE_HOST="${NODE_HOST:-}" SERVER_IP="$SERVER_IP" SERVER_IPV6="$SERVER_IPV6" EXPORT_V6="$EXPORT_V6" python3 - << 'SBEXPPY'
import json, os, base64, subprocess, urllib.parse, shutil
os.umask(0o077)

def print_qr(url):
    if shutil.which('qrencode') and url:
        try:
            subprocess.run(['qrencode', '-t', 'ANSIUTF8', '-m', '1', url], check=False)
        except Exception:
            pass

raw_ip = os.environ.get('SERVER_IP', 'YOUR_SERVER_IP')
node_host = os.environ.get('NODE_HOST', '').strip()
server_ip = node_host if node_host else raw_ip
server_ipv6 = os.environ.get('SERVER_IPV6', '').strip()
export_v6 = (os.environ.get('EXPORT_V6', 'n').lower() in ('y', '1', 'yes', 'true') and bool(server_ipv6) and ':' not in server_ip)
cfg_path = '/etc/sing-box/config.json'
sub_links = []

def x25519_pub(priv_b64):
    pad = '=' * (-len(priv_b64) % 4)
    raw = base64.urlsafe_b64decode(priv_b64 + pad)
    der = bytes.fromhex('302e020100300506032b656e04220420') + raw
    pub_der = subprocess.check_output(['openssl', 'pkey', '-inform', 'DER', '-pubout', '-outform', 'DER'], input=der)
    return base64.urlsafe_b64encode(pub_der[-32:]).decode().rstrip('=')

print("==================================================================")
print("  【sing-box 节点分享链接一键导出】")
print("==================================================================")
if not os.path.exists(cfg_path):
    print("  (未检测到 /etc/sing-box/config.json)")
else:
    cfg = json.load(open(cfg_path, encoding='utf-8'))
    uri_ip = f"[{server_ip}]" if ":" in server_ip and not server_ip.startswith("[") else server_ip
    found = 0
    for inb in cfg.get('inbounds', []):
        t = inb.get('type')
        port = inb.get('listen_port')
        tag = inb.get('tag', f'{t}-{port}')
        if t == 'vless':
            users_list = inb.get('users') or [{}]
            tls = inb.get('tls', {})
            if tls.get('reality', {}).get('enabled'):
                sni = tls.get('server_name', 'addons.mozilla.org')
                _sids = tls['reality'].get('short_id')
                sid = _sids if isinstance(_sids, str) else ((_sids or [''])[0])
                try:
                    pbk = x25519_pub(tls['reality']['private_key'])
                except Exception:
                    pbk = 'DERIVE_FAILED'
                for usr in users_list:
                    u = usr.get('uuid', '')
                    if not u:
                        continue
                    cl_label = usr.get('name') or tag
                    link = f"vless://{u}@{uri_ip}:{port}?type=tcp&security=reality&pbk={pbk}&fp=chrome&sni={sni}&sid={sid}&flow=xtls-rprx-vision#{urllib.parse.quote(cl_label)}"
                    sub_links.append(link)
                    print(f"  [{cl_label}] {link}")
                    print(f'    [Clash/Mihomo] - {{name: {json.dumps(cl_label, ensure_ascii=False)}, type: vless, server: "{server_ip}", port: {port}, uuid: "{u}", udp: true, tls: true, flow: xtls-rprx-vision, servername: "{sni}", reality-opts: {{public-key: "{pbk}", short-id: "{sid}", support-x25519mlkem768: true}}, client-fingerprint: chrome}}')
                    loon_nm = cl_label.replace('=', '-').replace(',', '-')
                    print(f'    [Loon] {loon_nm} = VLESS, {server_ip}, {port}, "{u}", transport=tcp, flow=xtls-rprx-vision, public-key="{pbk}", short-id={sid}, over-tls=true, sni={sni}, tls-profile=chrome147, udp=true')
                    if len(users_list) <= 3:
                        print_qr(link)
                    if export_v6:
                        link_v6 = link.replace(f"@{uri_ip}:{port}?", f"@[{server_ipv6}]:{port}?", 1) + "-v6%E5%A4%87%E7%94%A8%E5%85%A5%E5%8F%A3"
                        print(f"  [{cl_label}-v6备用入口] {link_v6}")
                        print(f'    [Clash/Mihomo] - {{name: {json.dumps(cl_label + "-v6备用入口", ensure_ascii=False)}, type: vless, server: "{server_ipv6}", port: {port}, uuid: "{u}", udp: true, tls: true, flow: xtls-rprx-vision, servername: "{sni}", reality-opts: {{public-key: "{pbk}", short-id: "{sid}", support-x25519mlkem768: true}}, client-fingerprint: chrome}}')
                        print(f'    [Loon] {loon_nm}-v6备用入口 = VLESS, {server_ipv6}, {port}, "{u}", transport=tcp, flow=xtls-rprx-vision, public-key="{pbk}", short-id={sid}, over-tls=true, sni={sni}, tls-profile=chrome147, udp=true')
                    found += 1
            elif tls.get('enabled'):
                host = tls.get('server_name', server_ip)
                raw_path = inb.get('transport', {}).get('path', '/vless-ws')
                path = urllib.parse.quote(raw_path, safe='')
                for usr in users_list:
                    u = usr.get('uuid', '')
                    if not u:
                        continue
                    cl_label = usr.get('name') or tag
                    link = f"vless://{u}@{host}:{port}?type=ws&security=tls&path={path}&host={host}&sni={host}&alpn=http%2F1.1&fp=chrome#{urllib.parse.quote(cl_label)}"
                    sub_links.append(link)
                    print(f"  [{cl_label}] {link}")
                    print(f'    [Clash/Mihomo] - {{name: {json.dumps(cl_label, ensure_ascii=False)}, type: vless, server: {json.dumps(host, ensure_ascii=False)}, port: {port}, uuid: "{u}", udp: true, tls: true, servername: {json.dumps(host, ensure_ascii=False)}, network: ws, ws-opts: {{path: {json.dumps(raw_path, ensure_ascii=False)}, headers: {{Host: {json.dumps(host, ensure_ascii=False)}}}}}, client-fingerprint: chrome}}')
                    if len(users_list) <= 3:
                        print_qr(link)
                    if port in (443, 2053, 2083, 2087, 2096, 8443) and host and host != server_ip:
                        opt_link = link.replace(f"@{host}:{port}?", f"@www.visa.com.hk:{port}?", 1) + "-CF%E4%BC%98%E9%80%89"
                        print(f"  [{cl_label}-CF优选] {opt_link}")
                    found += 1
        elif t == 'hysteria2':
            users_list = inb.get('users') or [{}]
            masq = inb.get('masquerade', '')
            sni_from_masq = masq.split('://', 1)[1].split('/', 1)[0].strip() if isinstance(masq, str) and '://' in masq else ''
            sni_hy = inb.get('tls', {}).get('server_name') or sni_from_masq or 'addons.mozilla.org'
            cert = inb.get('tls', {}).get('certificate_path', '/etc/sing-box/server.crt')
            fp = spki = ''
            if os.path.exists(cert):
                try:
                    fp = subprocess.check_output(['openssl', 'x509', '-in', cert, '-noout', '-sha256', '-fingerprint'], text=True).split('=', 1)[1].strip()
                    p1 = subprocess.check_output(['openssl', 'x509', '-in', cert, '-pubkey', '-noout'])
                    p2 = subprocess.check_output(['openssl', 'pkey', '-pubin', '-outform', 'der'], input=p1)
                    import hashlib
                    spki = base64.b64encode(hashlib.sha256(p2).digest()).decode()
                except Exception:
                    pass
            # 自签证书需 insecure=1 / skip-cert-verify: true 跳过 CA 链校验，同时保留 pinSHA256 / fingerprint 严格锁定指纹
            obfs_obj = inb.get('obfs') or {}
            obfs_pwd = obfs_obj.get('password', '') if obfs_obj.get('type') == 'salamander' else ''
            obfs_q = f"&obfs=salamander&obfs-password={urllib.parse.quote(obfs_pwd, safe='')}" if obfs_pwd else ''
            obfs_clash = f', obfs: salamander, obfs-password: {json.dumps(obfs_pwd, ensure_ascii=False)}' if obfs_pwd else ''
            fp_part = f', fingerprint: "{fp}"' if fp else ''
            for usr in users_list:
                raw_pwd = usr.get('password', '')
                if not raw_pwd:
                    continue
                cl_label = usr.get('name') or tag
                pwd = urllib.parse.quote(raw_pwd, safe='')
                hy_url = f"hysteria2://{pwd}@{uri_ip}:{port}?insecure=1&sni={sni_hy}&pinSHA256={fp}&mport=20000-50000{obfs_q}#{urllib.parse.quote(cl_label)}"
                sub_links.append(hy_url)
                print(f"  [{cl_label}] {hy_url}")
                print(f'    [Clash/Mihomo] - {{name: {json.dumps(cl_label, ensure_ascii=False)}, type: hysteria2, server: "{server_ip}", port: {port}, password: {json.dumps(raw_pwd, ensure_ascii=False)}, ports: "20000-50000", sni: "{sni_hy}"{fp_part}{obfs_clash}, skip-cert-verify: true}}')
                if len(users_list) <= 3:
                    print_qr(hy_url)
                if export_v6:
                    hy_url_v6 = hy_url.replace(f"@{uri_ip}:{port}?", f"@[{server_ipv6}]:{port}?", 1) + "-v6%E5%A4%87%E7%94%A8%E5%85%A5%E5%8F%A3"
                    print(f"  [{cl_label}-v6备用入口] {hy_url_v6}")
                    print(f'    [Clash/Mihomo] - {{name: {json.dumps(cl_label + "-v6备用入口", ensure_ascii=False)}, type: hysteria2, server: "{server_ipv6}", port: {port}, password: {json.dumps(raw_pwd, ensure_ascii=False)}, ports: "20000-50000", sni: "{sni_hy}"{fp_part}{obfs_clash}, skip-cert-verify: true}}')
                found += 1
            if spki:
                print(f"    (client.json certificate_public_key_sha256: {spki})")
        elif t == 'shadowsocks':
            method = inb.get('method', '')
            pwd = inb.get('password', '')
            cred = base64.urlsafe_b64encode(f"{method}:{pwd}".encode()).decode().rstrip('=')
            print(f"  [{tag}] ss://{cred}@{uri_ip}:{port}#{urllib.parse.quote(tag)}")
            print(f'    [Clash/Mihomo] - {{name: {json.dumps(tag, ensure_ascii=False)}, type: ss, server: "{server_ip}", port: {port}, cipher: "{method}", password: {json.dumps(pwd, ensure_ascii=False)}, udp: true}}')
            print(f"    (家宽中转参数: IP={server_ip} | PORT={port} | PASS={pwd})")
            found += 1
    if not found:
        print("  (当前未检测到入站节点)")
    elif sub_links:
        sub_path = "/root/cateacc_sub.txt"
        try:
            b64_sub = base64.b64encode("\n".join(sub_links).encode("utf-8")).decode("ascii")
            with open(sub_path, "w", encoding="utf-8") as sf:
                sf.write(b64_sub + "\n")
            os.chmod(sub_path, 0o600)
            print(f"\n  [本地聚合订阅已生成] {sub_path} (Base64 共 {len(sub_links)} 条；可反代托管，或传 NODE_HOST=你的域名 替换节点 IP)")
        except Exception:
            pass
print("==================================================================")
SBEXPPY
        exit 0
        ;;
    6)
        echo ""
        command -v python3 >/dev/null 2>&1 || { echo "  [提示] 当前系统缺少 python3，请先执行 apt-get update && apt-get install -y python3"; exit 1; }
        echo "=================================================================="
        echo "  本机家宽 / 商宽 / 机房 IP 与环境快检（纯只读，不碰流媒体）"
        echo "=================================================================="
        SERVER_IP="$SERVER_IP" python3 - << 'ISPPY'
import os, re, json, socket, subprocess, urllib.request

ip = os.environ.get("SERVER_IP", "").strip()
if not ip or ip in ("未知", "YOUR_SERVER_IP"):
    for u in ("https://api.ipify.org", "https://ifconfig.me/ip"):
        try:
            ip = urllib.request.urlopen(u, timeout=4).read().decode().strip()
            if ip:
                break
        except Exception:
            pass

print(f"  公网 IPv4:   {ip or '获取失败'}")

ptr = "NONE"
if ip:
    try:
        ptr = socket.gethostbyaddr(ip)[0]
    except Exception:
        ptr = "NONE"

ptr_low = ptr.lower()
ptr_is_biz = any(k in ptr_low for k in (".biz.", "business", ".corp.", "-static-", "static."))
ptr_is_res = any(k in ptr_low for k in (".res.", "home", "dyn", "dhcp", "pool", "lightspeed", "fios", "cpe.", "cpe-", "hsd1", "cable"))
if ptr == "NONE":
    ptr_tag = "无反解（需结合下方双类型判断）"
elif ptr_is_biz:
    ptr_tag = "预警：疑似商宽前缀（含 .biz / business / static）"
elif ptr_is_res:
    ptr_tag = "住宅宽带特征"
else:
    ptr_tag = "常规反解"
print(f"  rDNS / PTR:  {ptr}  [{ptr_tag}]")

asn_str = org_str = isp_str = loc = ""
is_dc = is_proxy = is_mobile = None
try:
    req = urllib.request.Request(
        f"http://ip-api.com/json/{ip}?fields=status,countryCode,regionName,city,isp,org,as,hosting,proxy,mobile",
        headers={"User-Agent": "CatEacc-ISP-Check/1.0"},
    )
    d = json.loads(urllib.request.urlopen(req, timeout=6).read().decode())
    if d.get("status") == "success":
        asn_str = d.get("as") or ""
        isp_str = d.get("isp") or ""
        org_str = d.get("org") or ""
        loc = f"{d.get('countryCode', '')} / {d.get('regionName', '')} / {d.get('city', '')}".strip(" /")
        is_dc = bool(d.get("hosting"))
        is_proxy = bool(d.get("proxy"))
        is_mobile = bool(d.get("mobile"))
except Exception:
    pass
if not asn_str and ip:
    try:
        d = json.loads(urllib.request.urlopen(f"https://ipinfo.io/{ip}/json", timeout=5).read().decode())
        asn_str = d.get("org", "")
        loc = loc or f"{d.get('country', '')} / {d.get('region', '')} / {d.get('city', '')}".strip(" /")
    except Exception:
        pass

print(f"  归属地区:    {loc or '未知'}")
print(f"  ASN / 组织:  {asn_str or org_str or '未知'}")
if isp_str or org_str:
    print(f"  ISP / Org:   ISP={isp_str or '-'} | Org={org_str or '-'}")
if is_dc is not None:
    print(f"  属性标记:    hosting(机房)={is_dc} | proxy(代理)={is_proxy} | mobile(蜂窝)={is_mobile}")

rdap_net = rdap_range = rdap_org = rdap_cc = rdap_type = rdap_reg = rdap_upd = rdap_rir = ""
if ip:
    try:
        req = urllib.request.Request(f"https://rdap.org/ip/{ip}", headers={"User-Agent": "CatEacc-ISP-Check/1.0", "Accept": "application/rdap+json"})
        rd = json.loads(urllib.request.urlopen(req, timeout=6).read().decode())
        rdap_net = rd.get("name") or ""
        rdap_cc = rd.get("country") or ""
        rdap_type = rd.get("type") or ""
        rdap_rir = rd.get("port43") or ""
        s_ip, e_ip = rd.get("startAddress") or "", rd.get("endAddress") or ""
        if s_ip and e_ip:
            rdap_range = f"{s_ip} - {e_ip}"
        for ev in (rd.get("events") or []):
            act = (ev.get("eventAction") or "").lower()
            dt = str(ev.get("eventDate") or "")[:10]
            if act == "registration" and dt and not rdap_reg:
                rdap_reg = dt
            elif act == "last changed" and dt and not rdap_upd:
                rdap_upd = dt
        for ent in (rd.get("entities") or []):
            vcard = ent.get("vcardArray")
            if isinstance(vcard, list) and len(vcard) > 1:
                for item in vcard[1]:
                    if isinstance(item, list) and len(item) >= 4 and item[0] == "fn":
                        rdap_org = str(item[3])
                        break
            if rdap_org:
                break
    except Exception:
        pass
    if rdap_rir and (not rdap_type or not rdap_org or not rdap_reg):
        try:
            with socket.create_connection((rdap_rir, 43), timeout=3.5) as ws:
                q_str = (f"n + {ip}\r\n" if "arin" in rdap_rir.lower() else f"{ip}\r\n").encode()
                ws.sendall(q_str)
                chunks = []
                while True:
                    b = ws.recv(4096)
                    if not b:
                        break
                    chunks.append(b)
                    if sum(len(x) for x in chunks) > 32768:
                        break
                wtxt = b"".join(chunks).decode("utf-8", errors="ignore")
                for wln in wtxt.splitlines():
                    if ":" not in wln or wln.startswith(("#", "%")):
                        continue
                    wk, wv = [x.strip() for x in wln.split(":", 1)]
                    wkl = wk.lower()
                    if not rdap_org and wkl in ("orgname", "org-name", "descr", "owner"):
                        rdap_org = wv
                    elif not rdap_type and wkl in ("nettype", "status"):
                        rdap_type = wv
                    elif not rdap_cc and wkl == "country":
                        rdap_cc = wv
                    elif not rdap_reg and wkl in ("regdate", "created"):
                        rdap_reg = wv[:10]
                    elif not rdap_upd and wkl in ("updated", "last-modified"):
                        rdap_upd = wv[:10]
        except Exception:
            pass
print(f"  RDAP 归属:   NetName={rdap_net or '查询超时'} | 组织={rdap_org or '-'} | 段={rdap_range or '-'}")
print(f"  WHOIS 详情:  国家={rdap_cc or '-'} | 类型={rdap_type or '-'} | 注册={rdap_reg or '-'} | 更新={rdap_upd or '-'} | 注册局={rdap_rir or '-'}")

virt = "unknown"
try:
    virt = subprocess.check_output(["systemd-detect-virt"], text=True, stderr=subprocess.DEVNULL).strip() or "none"
except Exception:
    pass
hv_balloon = False
try:
    hv_balloon = "hv_balloon" in open("/proc/modules", encoding="utf-8", errors="ignore").read()
except Exception:
    pass
virt_note = f"{virt}"
if virt == "microsoft":
    virt_note += " (Hyper-V 母鸡，hv_balloon=" + ("已加载/建议屏蔽" if hv_balloon else "未加载") + ")"
print(f"  虚拟化环境:  {virt_note}")

smtp_stat = "已封禁/不可达（安全）"
try:
    with socket.create_connection(("gmail-smtp-in.l.google.com", 25), timeout=2.5):
        smtp_stat = "可连出（未封禁，建议跑本脚本封禁出站 TCP 25）"
except Exception:
    pass
print(f"  出站 TCP 25: {smtp_stat}")

print("------------------------------------------------------------------")
comb_org = f"{asn_str} {isp_str} {org_str} {rdap_net} {rdap_org}".lower()
is_gfiber = "google fiber" in comb_org or "as16591" in comb_org
dc_sub_kw = ("cogent", "psinet", "hosting", "datacenter", "data center", "digitalocean", "amazon", "google cloud", "google llc", "oracle", "hetzner", "vultr", "linode", "akamai", "choopa", "colocrossing", "multacom", "zenlayer", "dmit")
dc_word_kw = {"cloud", "server", "vps", "aws", "ovh", "gcp"}
org_words = set(re.findall(r"[a-z0-9]+", comb_org))
looks_dc_org = (not is_gfiber) and (any(k in comb_org for k in dc_sub_kw) or bool(org_words & dc_word_kw))
asn_tokens = {w for w in re.findall(r"[a-z0-9]+", asn_str.lower()) if len(w) >= 4 and not re.match(r"^as\d+$", w)}
rdap_low = f"{rdap_net} {rdap_org}".lower()
is_broadcast_mismatch = bool(asn_tokens and rdap_org and not any(t in rdap_low for t in asn_tokens))

if is_dc is True or looks_dc_org:
    verdict = "[机房商业 VPS / 骨干网段] 建议作为前置迎宾/中转机（443 REALITY / CF CDN / Hy2 端口跳跃）"
elif is_dc is False and ptr_is_biz:
    verdict = "[运营商商宽段] 注意：非机房段但 PTR 含商宽特征（.biz / business / static），买住宅家宽建议换段"
elif is_dc is False and not is_proxy and ptr_is_res and not is_broadcast_mismatch:
    verdict = "[原生住宅家宽] 建议作为后端纯净落地机（选方案 1 -> 子模式 2 高位 SS-2022 + 白名单）"
elif is_broadcast_mismatch:
    verdict = "[疑似广播 IP / 非原生池] 注意：广播 ASN 与 RDAP 原始注册商不一致且无住宅 PTR，请复核 IPinfo 双字段"
elif is_dc is False and not is_proxy:
    verdict = "[疑似住宅/ISP 段] 无明显机房标记，建议再用 IPinfo 复核 asn.type 与 company.type 是否同为 isp"
else:
    verdict = "[混合/未知类型] 请结合上方 PTR 与 RDAP 归属综合判断"
print(f"  综合建议:    {verdict}")
print("==================================================================")
ISPPY
        exit 0
        ;;
    7|sni)
        readonly_sni_menu "$SNI_QUERY_ARG"
        ;;
    *)
        echo "[错误] 无效编号: ${MODE}，仅支持 1 / 2 / 3 / 4 / 5 / 6 / 7"
        exit 1
        ;;
esac

if [ ! -d /run/systemd/system ] || ! command -v systemctl >/dev/null 2>&1; then
    echo "[错误] 未检测到运行中的 systemd（如无 systemd 的 Docker/LXC 容器），singbox.sh 部署模式依赖 systemd 守护服务！" >&2
    exit 1
fi

# ------------------------------------------------------------------------------
# 阶段一：系统底层优化、Swap 气囊、默认封禁出站 TCP 25、日志收敛、Fail2ban 与高并发内核栈
# ------------------------------------------------------------------------------
echo "[1/4] 优先建立 1GB Swap 气囊（保障 256M 小内存机升级不 OOM）并安装基础依赖..."
DISK_AVAIL_MB=$(df -Pm / 2>/dev/null | awk 'NR==2 {print $4}' || echo 0)
if [ ! -f /swapfile ]; then
    if [ "${DISK_AVAIL_MB:-0}" -lt 1500 ]; then
        echo "  [提示] 根目录剩余磁盘空间仅 ${DISK_AVAIL_MB:-0}MB (< 1500MB)，已自动跳过 1GB Swap 创建以防撑爆极小盘。"
    elif fallocate -l 1G /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count=1024 status=none; then
        chmod 600 /swapfile
        mkswap /swapfile >/dev/null 2>&1 || true
        if ! swapon /swapfile 2>/dev/null; then
            rm -f /swapfile
            dd if=/dev/zero of=/swapfile bs=1M count=1024 status=none 2>/dev/null || true
            chmod 600 /swapfile
            mkswap /swapfile >/dev/null 2>&1 || true
            swapon /swapfile 2>/dev/null || rm -f /swapfile
        fi
    fi
fi
if swapon --show=NAME --noheadings 2>/dev/null | grep -qx "/swapfile"; then
    grep -qE '^[[:space:]]*/swapfile[[:space:]]' /etc/fstab || echo "/swapfile none swap sw,nofail 0 0" >> /etc/fstab
fi

export DEBIAN_FRONTEND=noninteractive
if [ ! -f /etc/sing-box/config.json ]; then
    apt-get -o DPkg::Lock::Timeout=60 update -y && apt-get -o DPkg::Lock::Timeout=60 -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" upgrade -y
else
    apt-get -o DPkg::Lock::Timeout=60 update -y >/dev/null 2>&1 || true
fi
apt-get -o DPkg::Lock::Timeout=60 install -y curl wget tar chrony iptables nftables iptables-persistent fail2ban python3 python3-systemd openssl qrencode || \
  apt-get -o DPkg::Lock::Timeout=60 install -y curl wget tar chrony iptables nftables iptables-persistent fail2ban python3 openssl

echo "[2/4] 配置原子钟对时、默认封禁出站 TCP 25、Journald 50M 收敛与高并发内核栈..."
systemctl enable --now chrony 2>/dev/null || true
chronyc makestep >/dev/null 2>&1 || true
timedatectl set-timezone Asia/Shanghai 2>/dev/null || true

SMTP_GUARD_OK=0
if command -v nft >/dev/null 2>&1; then
    mkdir -p /etc/nftables.d
    cat << 'EOF' > /etc/nftables.d/smtp-guard.nft
table inet smtp_guard
delete table inet smtp_guard
table inet smtp_guard {
    chain output {
        type filter hook output priority filter; policy accept;
        tcp dport 25 reject with tcp reset
    }
}
EOF
    if nft -f /etc/nftables.d/smtp-guard.nft 2>/dev/null; then
        SMTP_GUARD_OK=1
        cat << 'EOF' > /etc/systemd/system/smtp-guard.service
[Unit]
Description=Block Outbound TCP 25 (SMTP Anti-Spam)
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/sbin/nft -f /etc/nftables.d/smtp-guard.nft
ExecStop=/usr/sbin/nft delete table inet smtp_guard

[Install]
WantedBy=multi-user.target
EOF
        systemctl daemon-reload && systemctl enable --now smtp-guard.service >/dev/null 2>&1 || true
    else
        echo "  [警告] nftables 加载 smtp-guard 失败，尝试回退 iptables 封禁出站 TCP 25..." >&2
    fi

    # CVE-2026-157840 (ConfusedTCP): 零重启独立 nftables 表拦截伪造 127.0.0.6 的外部 ICMPv4 报文
    CONFUSED_TCP_GUARD_OK=0
    _ctcp_need=$(awk -v v="$(uname -r 2>/dev/null || echo 0.0)" 'BEGIN{split(v,a,"[^0-9]+"); maj=a[1]+0; min=a[2]+0; print (maj<7 || (maj==7 && min<4)) ? 1 : 0}')
    if [ "$(cat /proc/sys/net/ipv6/conf/all/disable_ipv6 2>/dev/null || echo 0)" = "1" ] || [ "${_ctcp_need:-1}" = "0" ]; then
        CONFUSED_TCP_GUARD_OK=2
    else
        NFT_BIN=$(command -v nft)
        cat << 'EOF' > /etc/nftables.d/confused-tcp-guard.nft
table ip confused_tcp_guard
delete table ip confused_tcp_guard
table ip confused_tcp_guard {
    chain input {
        type filter hook input priority -10; policy accept;
        iifname != "lo" icmp type destination-unreachable @th,160,32 0x7f000006 counter drop
    }
}
EOF
        if "$NFT_BIN" -f /etc/nftables.d/confused-tcp-guard.nft 2>/dev/null; then
            CONFUSED_TCP_GUARD_OK=1
            cat << EOF > /etc/systemd/system/confused-tcp-guard.service
[Unit]
Description=CVE-2026-157840 ConfusedTCP nftables Guard
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=${NFT_BIN} -f /etc/nftables.d/confused-tcp-guard.nft
ExecStop=${NFT_BIN} delete table ip confused_tcp_guard

[Install]
WantedBy=multi-user.target
EOF
            systemctl daemon-reload && systemctl enable --now confused-tcp-guard.service >/dev/null 2>&1 || true
        fi
    fi
fi
if [ "$SMTP_GUARD_OK" = "0" ] && command -v iptables >/dev/null 2>&1; then
    if (iptables -C OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset 2>/dev/null || iptables -A OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset 2>/dev/null); then
        SMTP_GUARD_OK=2
    fi
    ip6tables -C OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset 2>/dev/null || ip6tables -A OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset 2>/dev/null || true
    if [ "$SMTP_GUARD_OK" = "2" ]; then
        if command -v netfilter-persistent >/dev/null 2>&1 && netfilter-persistent save >/dev/null 2>&1; then
            :
        else
            IPT_BIN=$(command -v iptables)
            IP6T_BIN=$(command -v ip6tables || true)
            cat << EOF > /etc/systemd/system/smtp-guard-iptables.service
[Unit]
Description=Block Outbound TCP 25 via iptables (SMTP Anti-Spam Fallback)
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c '${IPT_BIN} -C OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset 2>/dev/null || ${IPT_BIN} -A OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset; [ -n "${IP6T_BIN}" ] && (${IP6T_BIN} -C OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset 2>/dev/null || ${IP6T_BIN} -A OUTPUT -p tcp --dport 25 -j REJECT --reject-with tcp-reset 2>/dev/null || true) || true'

[Install]
WantedBy=multi-user.target
EOF
            systemctl daemon-reload && systemctl enable --now smtp-guard-iptables.service >/dev/null 2>&1 || true
        fi
    fi
fi

if [ "$MODE" = "2" ] && [[ "${CF_ORIGIN_GUARD:-n}" =~ ^[Yy]$ ]]; then
    if ! command -v nft >/dev/null 2>&1; then
        echo "  [错误] 已启用 Cloudflare 回源白名单但系统未安装 nftables，已中止以防无白名单暴露回源端口！" >&2
        exit 1
    fi
    if get_ssh_ports | grep -qx "$LISTEN_PORT"; then
        echo "  [错误] Cloudflare 回源端口 ${LISTEN_PORT} 与当前 SSH 管理端口冲突，已中止加载白名单以防 SSH 失联！请更换回源端口。" >&2
        exit 1
    fi
    _cf_v4=$(curl -fsSm 8 https://www.cloudflare.com/ips-v4 2>/dev/null | grep -E '^[0-9./]+$' || true)
    _cf_v6=$(curl -fsSm 8 https://www.cloudflare.com/ips-v6 2>/dev/null | grep -E '^[0-9a-fA-F:/]+$' || true)
    _cf_v4_cnt=$(printf '%s\n' "$_cf_v4" | grep -c '/' || true)
    if [ "${_cf_v4_cnt:-0}" -ge 10 ]; then
        _cf_v4_csv=$(printf '%s\n' "$_cf_v4" | paste -sd ',' -)
        _cf_v6_csv=$(printf '%s\n' "$_cf_v6" | paste -sd ',' -)
        mkdir -p /etc/nftables.d
        CF_TBL="cf_origin_guard_${LISTEN_PORT}"
        CF_NFT="/etc/nftables.d/cf-origin-guard-${LISTEN_PORT}.nft"
        CF_SVC="cf-origin-guard-${LISTEN_PORT}.service"
        {
            echo "table inet ${CF_TBL}"
            echo "delete table inet ${CF_TBL}"
            echo "table inet ${CF_TBL} {"
            echo "    chain input {"
            echo "        type filter hook input priority filter; policy accept;"
            echo "        tcp dport ${LISTEN_PORT} iifname \"lo\" accept"
            echo "        tcp dport ${LISTEN_PORT} ip saddr { ${_cf_v4_csv} } accept"
            if [ -n "$_cf_v6_csv" ]; then
                echo "        tcp dport ${LISTEN_PORT} ip6 saddr { ${_cf_v6_csv} } accept"
            fi
            echo "        tcp dport ${LISTEN_PORT} drop"
            echo "    }"
            echo "}"
        } > "$CF_NFT"
        if nft -f "$CF_NFT" 2>/dev/null; then
            cat << EOF > "/etc/systemd/system/${CF_SVC}"
[Unit]
Description=Allow Only Cloudflare Origin IPs on CF Backhaul Port ${LISTEN_PORT}
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/sbin/nft -f ${CF_NFT}
ExecStop=/usr/sbin/nft delete table inet ${CF_TBL}

[Install]
WantedBy=multi-user.target
EOF
            systemctl daemon-reload && systemctl enable --now "${CF_SVC}" >/dev/null 2>&1 || true
            printf "  ${GREEN}-> [防扫已生效]${R} 回源端口 ${WHITE}%s${R} 已通过 nftables 独立表锁定仅放行 Cloudflare 官方 IP 段 (%s)。\n" "$LISTEN_PORT" "$CF_SVC"
        else
            printf "  ${RED}-> [错误] nftables 加载 cf-origin-guard 失败，已中止以防无白名单暴露回源端口！${R}\n" >&2
            exit 1
        fi
    else
        printf "  ${RED}-> [错误] 拉取 Cloudflare 官方 IP 段失败，已中止以防误封或无白名单暴露！${R}\n" >&2
        exit 1
    fi
elif [ "$MODE" = "2" ]; then
    systemctl disable --now "cf-origin-guard-${LISTEN_PORT}.service" >/dev/null 2>&1 || true
    nft delete table inet "cf_origin_guard_${LISTEN_PORT}" >/dev/null 2>&1 || true
    rm -f "/etc/nftables.d/cf-origin-guard-${LISTEN_PORT}.nft" "/etc/systemd/system/cf-origin-guard-${LISTEN_PORT}.service"
    systemctl daemon-reload >/dev/null 2>&1 || true
fi

mkdir -p /etc/systemd/journald.conf.d
cat << 'EOF' > /etc/systemd/journald.conf.d/99-vps-limit.conf
[Journal]
SystemMaxUse=50M
SystemMaxFileSize=10M
RuntimeMaxUse=20M
MaxRetentionSec=7day
ForwardToSyslog=no
EOF
systemctl restart systemd-journald 2>/dev/null || true
journalctl --rotate 2>/dev/null || true
journalctl --vacuum-size=40M >/dev/null 2>&1 || true
systemctl disable --now apt-daily.timer apt-daily-upgrade.timer unattended-upgrades.service 2>/dev/null || true

if [ -f /etc/gai.conf ]; then
    safe_sed_i '/^precedence ::ffff:0:0\/96\s\+100/d' /etc/gai.conf
    echo "precedence ::ffff:0:0/96  100" >> /etc/gai.conf 2>/dev/null || true
fi

mkdir -p /run/sshd
SSH_PORTS=$( (sshd -T 2>/dev/null || true) | awk '$1=="port"{print $2}' | paste -sd, - )
SSH_PORTS="${SSH_PORTS:-22}"
F2B_IGNOREIP="127.0.0.1/8 ::1"
ADMIN_SSH_IP=$(printf "%s" "${SSH_CLIENT:-${SSH_CONNECTION:-}}" | awk '{print $1}')
if printf "%s" "$ADMIN_SSH_IP" | grep -Eq '^[0-9a-fA-F:.]+$'; then
    F2B_IGNOREIP="${F2B_IGNOREIP} ${ADMIN_SSH_IP}"
fi
mkdir -p /etc/fail2ban/jail.d
cat << EOF > /etc/fail2ban/jail.d/99-vps-ssh.local
[sshd]
enabled = true
ignoreip = $F2B_IGNOREIP
bantime = 3600
bantime.increment = true
bantime.factor = 2
bantime.maxtime = 2592000
findtime = 600
maxretry = 5
backend = systemd
port = $SSH_PORTS
mode = normal
EOF
systemctl enable --now fail2ban 2>/dev/null || true
systemctl restart fail2ban 2>/dev/null || true
[ -n "$ADMIN_SSH_IP" ] && fail2ban-client set sshd unbanip "$ADMIN_SSH_IP" >/dev/null 2>&1 || true

mkdir -p /etc/modules-load.d
printf "tcp_bbr\nnf_conntrack\n" > /etc/modules-load.d/99-proxy.conf
modprobe tcp_bbr 2>/dev/null || true
modprobe nf_conntrack 2>/dev/null || true

MEM_MB=$(LC_ALL=C free -m 2>/dev/null | awk '/^Mem:/ {print $2}')
if [ "${MEM_MB:-1000}" -le 700 ]; then
    RMEM_MAX=16777216; TCP_MAX=8388608; DEF_BUF=262144; CONN_MAX=65536
elif [ "${MEM_MB:-1000}" -lt 1500 ]; then
    RMEM_MAX=33554432; TCP_MAX=16777216; DEF_BUF=524288; CONN_MAX=65536
else
    RMEM_MAX=67108864; TCP_MAX=33554432; DEF_BUF=1048576; CONN_MAX=131072
fi

mkdir -p /etc/sysctl.d /etc/security/limits.d
cat << EOF > /etc/sysctl.d/99-zzz-proxy-tuning.conf
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
-net.mptcp.enabled = 0
net.core.somaxconn = 32768
net.core.netdev_max_backlog = 16384
net.ipv4.tcp_max_syn_backlog = 16384
net.ipv4.ip_local_port_range = 10000 65535
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 15
net.ipv4.tcp_keepalive_time = 300
net.ipv4.tcp_keepalive_intvl = 30
net.ipv4.tcp_keepalive_probes = 3
net.ipv4.tcp_max_tw_buckets = 262144
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_no_metrics_save = 1
net.ipv4.tcp_ecn = 0
net.core.rmem_max = $RMEM_MAX
net.core.wmem_max = $RMEM_MAX
net.core.rmem_default = $DEF_BUF
net.core.wmem_default = $DEF_BUF
net.ipv4.udp_rmem_min = 16384
net.ipv4.udp_wmem_min = 16384
net.ipv4.tcp_rmem = 4096 87380 $TCP_MAX
net.ipv4.tcp_wmem = 4096 65536 $TCP_MAX
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_notsent_lowat = 16384
net.ipv4.tcp_adv_win_scale = 1
-net.netfilter.nf_conntrack_max = $CONN_MAX
-net.netfilter.nf_conntrack_udp_timeout = 30
-net.netfilter.nf_conntrack_udp_timeout_stream = 60
net.ipv4.ip_forward = 1
fs.file-max = 2097152
vm.swappiness = 10
EOF
grep -vE '^\s*#|^\s*$' /etc/sysctl.d/99-zzz-proxy-tuning.conf | sed 's/^-//' | while IFS='=' read -r k v; do
    sysctl -w "$(echo "$k" | xargs)=$(echo "$v" | xargs)" >/dev/null 2>&1 || true
done

cat << 'EOF' > /etc/security/limits.d/99-nofile.conf
* soft nofile 1048576
* hard nofile 1048576
root soft nofile 1048576
root hard nofile 1048576
EOF

if [ "$MODE" = "4" ]; then
    echo "=================================================================="
    echo "  【方案 4】纯系统底层内核调优完成！BBR=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo N/A) MPTCP=$(sysctl -n net.mptcp.enabled 2>/dev/null || echo 0)"
    if [ "${SMTP_GUARD_OK:-0}" = "1" ]; then
        echo "  出站 TCP 25: 已通过 smtp-guard.service (nftables) 默认封禁"
    elif [ "${SMTP_GUARD_OK:-0}" = "2" ]; then
        echo "  出站 TCP 25: 已通过 iptables 封禁并配置开机持久化"
    else
        echo "  出站 TCP 25: [警告] 防火墙加载失败，未能封禁出站 TCP 25（请检查内核模块或权限）"
    fi
    if [ "${CONFUSED_TCP_GUARD_OK:-0}" = "1" ]; then
        echo "  ConfusedTCP: 已通过 confused-tcp-guard.service (nftables) 启用零重启防护 (CVE-2026-157840)"
    elif [ "${CONFUSED_TCP_GUARD_OK:-0}" = "2" ]; then
        echo "  ConfusedTCP: 本机已禁用 IPv6 或内核 >= 7.4，不受 CVE-2026-157840 影响"
    fi
    echo "=================================================================="
    exit 0
fi

# ------------------------------------------------------------------------------
# 阶段二：下载官方 sing-box v1.14.13 并生成零弃用警告的 /etc/sing-box/config.json
# ------------------------------------------------------------------------------
echo "[3/4] 下载官方 sing-box v${SB_VERSION}..."
case "$ARCH_INFO" in
    x86_64|amd64)   SB_ARCH="amd64"; SB_EXPECTED_SHA="$SB_SHA256_AMD64" ;;
    aarch64|arm64)  SB_ARCH="arm64"; SB_EXPECTED_SHA="$SB_SHA256_ARM64" ;;
    *)              echo "[错误] 暂不支持架构: ${ARCH_INFO}"; exit 1 ;;
esac

install -d -m 700 /etc/sing-box
if [ -x /usr/local/bin/sing-box ] && /usr/local/bin/sing-box version 2>/dev/null | grep -Fq "sing-box version ${SB_VERSION}"; then
    echo "  -> 检测到 sing-box v${SB_VERSION} 已就位，跳过重复下载。"
else
    SB_DL_DIR="${SCRIPT_TMPDIR}/sb-dl"
    mkdir -p "$SB_DL_DIR"
    curl -fsSL --connect-timeout 15 --max-time 180 --retry 2 --retry-delay 2 -o "${SB_DL_DIR}/sb.tar.gz" "https://github.com/SagerNet/sing-box/releases/download/v${SB_VERSION}/sing-box-${SB_VERSION}-linux-${SB_ARCH}.tar.gz"
    if command -v sha256sum >/dev/null 2>&1; then
        SB_ACTUAL_SHA=$(sha256sum "${SB_DL_DIR}/sb.tar.gz" | awk '{print $1}')
    elif command -v python3 >/dev/null 2>&1; then
        SB_ACTUAL_SHA=$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "${SB_DL_DIR}/sb.tar.gz")
    else
        echo "[错误] 缺少 sha256sum 与 python3，无法校验 sing-box 二进制完整性，已中止安装。" >&2
        exit 1
    fi
    if [ "$SB_ACTUAL_SHA" != "$SB_EXPECTED_SHA" ]; then
        echo "[错误] sing-box 安装包 SHA256 校验失败 (期望: ${SB_EXPECTED_SHA}, 实际: ${SB_ACTUAL_SHA})" >&2
        exit 1
    fi
    tar -xzf "${SB_DL_DIR}/sb.tar.gz" -C "$SB_DL_DIR"
    install -m 755 "${SB_DL_DIR}/sing-box-${SB_VERSION}-linux-${SB_ARCH}/sing-box" /usr/local/bin/sing-box.new && mv -f /usr/local/bin/sing-box.new /usr/local/bin/sing-box
    rm -rf "$SB_DL_DIR"
fi

# 复用检测：若目标端口已存在同类型入站且证书已就位，绝不重签覆盖（防止踢断已锁指纹的老客户）
REUSING_PORT_CERT=0
if [ -f /etc/sing-box/config.json ]; then
    REUSING_PORT_CERT=$(MODE="$MODE" LISTEN_PORT="$LISTEN_PORT" python3 -c "import os,json; c=json.load(open('/etc/sing-box/config.json')); p=int(os.environ['LISTEN_PORT']); m=os.environ['MODE']; print(1 if any(i.get('listen_port')==p and ((m=='2' and i.get('type')=='vless' and i.get('tls',{}).get('enabled') and not i.get('tls',{}).get('reality',{}).get('enabled')) or (m=='3' and i.get('type')=='hysteria2')) for i in c.get('inbounds',[])) else 0)" 2>/dev/null || echo 0)
fi

if [ "$MODE" = "2" ]; then
    NEED_SB_CF="0"
    if [ ! -f /etc/sing-box/cf.crt ] || [ ! -f /etc/sing-box/cf.key ]; then
        NEED_SB_CF="1"
    elif [ "$REUSING_PORT_CERT" != "1" ] && \
         ! openssl x509 -in /etc/sing-box/cf.crt -noout -subject 2>/dev/null | grep -Fq "CN = ${CF_DOMAIN}" && \
         ! openssl x509 -in /etc/sing-box/cf.crt -noout -subject 2>/dev/null | grep -Fq "CN=${CF_DOMAIN}"; then
        NEED_SB_CF="1"
    fi
    if [ "$NEED_SB_CF" = "1" ]; then
        (
            umask 077
            openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -days 3650 -nodes \
              -keyout /etc/sing-box/cf.key -out /etc/sing-box/cf.crt \
              -subj "/CN=${CF_DOMAIN}" -addext "subjectAltName=DNS:${CF_DOMAIN}" 2>/dev/null
        )
    fi
    chmod 644 /etc/sing-box/cf.crt && chmod 600 /etc/sing-box/cf.key
fi

if [ "$MODE" = "3" ]; then
    HY2_SNI="${HY2_SNI:-addons.mozilla.org}"
    HY2_CERT="/etc/sing-box/hy2-${LISTEN_PORT}.crt"
    HY2_KEY="/etc/sing-box/hy2-${LISTEN_PORT}.key"
    if [ "$REUSING_PORT_CERT" != "1" ]; then
        CUR_HY2_CN=$(openssl x509 -in "$HY2_CERT" -noout -subject 2>/dev/null | sed -n 's/.*CN[[:space:]]*=[[:space:]]*\([^,/]*\).*/\1/p' || true)
        if [ ! -f "$HY2_CERT" ] || [ ! -f "$HY2_KEY" ] || [ "$CUR_HY2_CN" != "$HY2_SNI" ]; then
            (
                umask 077
                openssl ecparam -genkey -name secp384r1 -out "$HY2_KEY"
                openssl req -new -x509 -days 3650 -key "$HY2_KEY" -out "$HY2_CERT" \
                  -subj "/CN=${HY2_SNI}" -addext "subjectAltName=DNS:${HY2_SNI}" 2>/dev/null
            )
        fi
        chmod 644 "$HY2_CERT" && chmod 600 "$HY2_KEY"
    fi
fi

if [ "$MODE" = "1" ] && [ "$REALITY_SELF_STEAL" = "1" ]; then
    setup_reality_self_steal_caddy "$REALITY_SNI"
fi

# 先检查路由归属，再执行原有 SS 白名单配置，避免拒绝中转时改动访问控制。
configure_ss_whitelist() {
if [ "$MODE" = "1" ] && [ "$SUBMODE" = "2" ] && [ -n "$RES_WHITELIST_IP" ]; then
    if get_ssh_ports | grep -qx "$LISTEN_PORT"; then
        echo "  [错误] 家宽监听端口 ${LISTEN_PORT} 与当前 SSH 管理端口冲突，已中止加载白名单以防 SSH 失联！请更换端口。" >&2
        exit 1
    fi
    if ! command -v nft >/dev/null 2>&1; then
        echo "  [错误] 已填写家宽白名单但系统未安装 nftables，已中止以防无白名单暴露端口！" >&2
        exit 1
    fi
    mkdir -p /etc/nftables.d
    if LISTEN_PORT="$LISTEN_PORT" RES_WHITELIST_IP="$RES_WHITELIST_IP" python3 - << 'NFTPY'
import os, re, ipaddress
port = int(os.environ["LISTEN_PORT"])
raw = os.environ.get("RES_WHITELIST_IP", "")
tokens = [t.strip() for t in re.split(r"[,，\s]+", raw) if t.strip()]
v4_nets = [ipaddress.ip_network("127.0.0.0/8")]
v6_nets = [ipaddress.ip_network("::1/128")]
user_cnt = 0
for t in tokens:
    net = ipaddress.ip_network(t, strict=False)
    user_cnt += 1
    if net.version == 4:
        v4_nets.append(net)
    else:
        v6_nets.append(net)
if user_cnt == 0:
    raise SystemExit(1)
v4 = [str(n) for n in ipaddress.collapse_addresses(v4_nets)]
v6 = [str(n) for n in ipaddress.collapse_addresses(v6_nets)]
lines = [
    f"table inet sb_res_guard_{port}",
    f"delete table inet sb_res_guard_{port}",
    f"table inet sb_res_guard_{port} {{",
    f"    set trusted_relays_v4 {{ type ipv4_addr; flags interval; elements = {{ {', '.join(v4)} }}; }}",
    f"    set trusted_relays_v6 {{ type ipv6_addr; flags interval; elements = {{ {', '.join(v6)} }}; }}",
    "    chain input {",
    "        type filter hook input priority filter; policy accept;",
    '        iifname "lo" accept',
    "        ct state established,related accept",
    f"        tcp dport {port} ip saddr @trusted_relays_v4 accept",
    f"        udp dport {port} ip saddr @trusted_relays_v4 accept",
    f"        tcp dport {port} ip6 saddr @trusted_relays_v6 accept",
    f"        udp dport {port} ip6 saddr @trusted_relays_v6 accept",
    f"        tcp dport {port} drop",
    f"        udp dport {port} drop",
    "    }",
    "}",
]
open(f"/etc/nftables.d/sb-res-guard-{port}.nft", "w", encoding="utf-8").write("\n".join(lines) + "\n")
NFTPY
    then
        SB_RES_TBL="sb_res_guard_${LISTEN_PORT}"
        SB_RES_NFT="/etc/nftables.d/sb-res-guard-${LISTEN_PORT}.nft"
        SB_RES_SVC="sb-res-guard-${LISTEN_PORT}.service"
        if nft -f "$SB_RES_NFT"; then
            cat << EOF > "/etc/systemd/system/${SB_RES_SVC}"
[Unit]
Description=sing-box Residential Landing Port ${LISTEN_PORT} Whitelist
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/sbin/nft -f ${SB_RES_NFT}
ExecStop=/usr/sbin/nft delete table inet ${SB_RES_TBL}

[Install]
WantedBy=multi-user.target
EOF
            systemctl daemon-reload && systemctl enable --now "${SB_RES_SVC}" >/dev/null 2>&1 || true
            echo "  [OK] 家宽端口 ${LISTEN_PORT} 独立白名单已生效并配置开机自启 (${SB_RES_SVC})"
        else
            echo "  [错误] nftables 家宽白名单加载失败！已中止以免无白名单暴露端口，请检查内核 nftables 支持。" >&2
            exit 1
        fi
    else
        echo "  [错误] 白名单 IP (${RES_WHITELIST_IP}) 含非法地址，已中止部署以防无白名单暴露端口！" >&2
        exit 1
    fi
elif [ "$MODE" = "1" ] && [ "$SUBMODE" = "2" ]; then
    systemctl disable --now "sb-res-guard-${LISTEN_PORT}.service" >/dev/null 2>&1 || true
    nft delete table inet "sb_res_guard_${LISTEN_PORT}" >/dev/null 2>&1 || true
    rm -f "/etc/nftables.d/sb-res-guard-${LISTEN_PORT}.nft" "/etc/systemd/system/sb-res-guard-${LISTEN_PORT}.service"
    systemctl daemon-reload >/dev/null 2>&1 || true
fi
}

# 方案 3 前置冲突检查：UDP 20000:50000 跳跃范围全局唯一，防止多个不同端口的 Hy2 入站争抢同一 NAT 范围
if [ "$MODE" = "3" ]; then
    for _old_hop in /etc/systemd/system/sb-hy2-hopping-*.service; do
        [ -f "$_old_hop" ] || continue
        _old_name=$(basename "$_old_hop")
        if [ "$_old_name" != "sb-hy2-hopping-${LISTEN_PORT}.service" ]; then
            echo "  [错误] 本机已有其他端口的 Hysteria 2 占用 UDP 20000:50000 跳跃范围 (${_old_name})，同一范围只能归属一个 Hy2 入站！请复用原端口追加客户，或先停用并删除旧跳跃服务。" >&2
            exit 1
        fi
    done
fi

echo "[4/4] 生成 sing-box v${SB_VERSION} 零弃用配置并启动服务..."
HAS_V4_EGRESS="1"
has_ipv4_egress || HAS_V4_EGRESS="0"
install -m 600 /dev/null "$SB_RESULT_FILE"
generate_sb_config() {
HAS_IPV4_EGRESS="$HAS_V4_EGRESS" SB_ROUTE_PREFLIGHT="$1" MODE="$MODE" SUBMODE="$SUBMODE" LISTEN_PORT="$LISTEN_PORT" REALITY_SNI="$REALITY_SNI" REALITY_SELF_STEAL="$REALITY_SELF_STEAL" HY2_SNI="${HY2_SNI:-addons.mozilla.org}" \
CF_DOMAIN="$CF_DOMAIN" HY2_BRUTAL="$HY2_BRUTAL" HY2_OBFS="${HY2_OBFS:-n}" SERVER_IP="$SERVER_IP" \
ENABLE_RELAY="$ENABLE_RELAY" RES_PROTO="${RES_PROTO:-ss}" RES_IP="$RES_IP" RES_PORT="$RES_PORT" RES_USER="${RES_USER:-}" RES_SS_PASS="$RES_SS_PASS" \
NODE_PREFIX="${NODE_PREFIX:-}" CLIENT_COUNT="${CLIENT_COUNT:-1}" CLIENT_REMARKS="${CLIENT_REMARKS:-}" \
python3 - << 'PYEOF' > "$SB_RESULT_FILE"
import json, os, sys, uuid, secrets, subprocess, base64, hashlib, urllib.parse, re
os.umask(0o077)

mode = os.environ['MODE']
submode = os.environ['SUBMODE']
port = int(os.environ['LISTEN_PORT'])
sni = os.environ['REALITY_SNI']
hy2_sni = (os.environ.get('HY2_SNI') or 'addons.mozilla.org').strip()
cf_domain = os.environ['CF_DOMAIN']
hy2_brutal = os.environ['HY2_BRUTAL'].lower() == 'y'
hy2_obfs = (os.environ.get('HY2_OBFS') or 'n').lower() == 'y'
server_ip = os.environ['SERVER_IP']
enable_relay = os.environ['ENABLE_RELAY'].lower() == 'y'
res_proto = (os.environ.get('RES_PROTO') or 'ss').strip().lower()
res_ip = os.environ['RES_IP'].strip().strip('[]')
res_port = os.environ['RES_PORT'].strip()
res_user = os.environ.get('RES_USER', '').strip()
res_ss_pass = os.environ['RES_SS_PASS'].strip()
node_prefix = os.environ.get('NODE_PREFIX', '').strip()
try:
    client_count = max(1, min(50, int(os.environ.get('CLIENT_COUNT', '1') or '1')))
except Exception:
    client_count = 1
client_remarks_raw = os.environ.get('CLIENT_REMARKS', '').strip()

cfg_path = '/etc/sing-box/config.json'
meta_path = '/etc/sing-box/.meta.json'
if os.path.exists(cfg_path):
    try:
        cfg = json.load(open(cfg_path, encoding='utf-8'))
    except Exception as e:
        print(f"[ERROR] 现有配置 {cfg_path} 解析失败，已中止以防覆盖丢失原有节点: {e}", file=sys.stderr)
        sys.exit(1)
else:
    cfg = {}
meta = json.load(open(meta_path, encoding='utf-8')) if os.path.exists(meta_path) else {}

def detect_ipv6_only(srv_ip):
    env_v = os.environ.get('HAS_IPV4_EGRESS', '').strip()
    if env_v in ('0', '1'):
        return env_v == '0'
    if ':' in srv_ip:
        return True
    try:
        r4 = subprocess.check_output(['ip', '-4', 'route', 'show', 'default'], text=True, stderr=subprocess.DEVNULL).strip()
        if r4:
            return False
        r6 = subprocess.check_output(['ip', '-6', 'route', 'show', 'default'], text=True, stderr=subprocess.DEVNULL).strip()
        if r6:
            return True
    except Exception:
        pass
    return False

ipv6_only = detect_ipv6_only(server_ip)
dns_strategy = 'prefer_ipv6' if ipv6_only else 'ipv4_only'
dns_server_addr = '2606:4700:4700::1111' if ipv6_only else '1.1.1.1'

cfg['log'] = {"level": "warn", "timestamp": True}
cfg['http_clients'] = [{"tag": "direct-http"}]
cfg['dns'] = {
    "servers": [
        {"type": "https", "tag": "dns-remote", "server": dns_server_addr}
    ],
    "strategy": dns_strategy
}

if mode == '1' and submode == '2':
    proto_key, inb_tag = 'ss', f"in-ss-{port}"
elif mode == '1':
    proto_key, inb_tag = 'vless', f"in-vless-{port}"
elif mode == '2':
    proto_key, inb_tag = 'vless', f"in-cf-{port}"
else:
    proto_key, inb_tag = 'hy2', f"in-hy2-{port}"

def is_same_socket(existing, target_port, target_proto):
    if existing.get('listen_port') != target_port:
        return False
    etype = existing.get('type', '')
    if (etype == 'hysteria2' and target_proto == 'vless') or (etype == 'vless' and target_proto == 'hy2'):
        return False
    return True

def rand_suf(n=8):
    return ''.join(secrets.choice('abcdefghijklmnopqrstuvwxyz') for _ in range(n))

def make_names(prefix, existing_names):
    parts = [p.strip() for p in re.split(r'[,，]+', client_remarks_raw) if p.strip()] if client_remarks_raw else []
    out = []
    used = set(existing_names)
    for i in range(client_count):
        suf = parts[i] if i < len(parts) else rand_suf(8)
        nm = f"{prefix}-{suf}" if prefix else suf
        while nm in used:
            nm = f"{nm}-{rand_suf(4)}"
        used.add(nm)
        out.append(nm)
    return out

existing_same = [i for i in cfg.get('inbounds', []) if i.get('tag') == inb_tag or is_same_socket(i, port, proto_key)]
reused_inb = None
if existing_same and not (mode == '1' and submode == '2'):
    cand = existing_same[0]
    if mode == '1' and cand.get('type') == 'vless' and cand.get('tls', {}).get('reality', {}).get('enabled'):
        reused_inb = cand
    elif mode == '2' and cand.get('type') == 'vless' and cand.get('transport', {}).get('type') == 'ws':
        reused_inb = cand
    elif mode == '3' and cand.get('type') == 'hysteria2':
        reused_inb = cand

if existing_same and reused_inb is None:
    if mode == '1' and submode == '2':
        if existing_same[0].get('type') != 'shadowsocks':
            print(f"[ERROR] 端口 {port} 已被非 SS-2022 入站 ({existing_same[0].get('type')}) 占用，已中止以防误删老客户！请更换端口。", file=sys.stderr)
            sys.exit(1)
    else:
        print(f"[ERROR] 端口 {port} 已被不兼容的现有入站占用，已中止以防误删老客户！请更换端口或先手动清理原配置。", file=sys.stderr)
        sys.exit(1)

if reused_inb is None:
    inbounds = [i for i in cfg.get('inbounds', []) if i.get('tag') != inb_tag and not is_same_socket(i, port, proto_key)]
else:
    inb_tag = reused_inb['tag']
    inbounds = list(cfg.get('inbounds', []))

# SS 重建仍使用原入站标签。先确定最终标签，再判断规则和出站的归属。
existing_ss = existing_same[0] if proto_key == 'ss' and existing_same else None
if existing_ss and existing_ss.get('tag'):
    inb_tag = existing_ss['tag']

relay_valid = enable_relay and res_ip and res_port and (res_proto in ('socks', 'http') or res_ss_pass)
relay_per_user = False
if relay_valid and reused_inb is not None:
    relay_tag = f"out-res-u-{port}-{secrets.token_hex(2)}"
    relay_per_user = True
else:
    relay_tag = f"out-res-{inb_tag}"

def is_route(rule):
    # sing-box 的路由动作可以省略 action。
    return rule.get('action', 'route') == 'route' and bool(rule.get('outbound'))

def as_list(value):
    return value if isinstance(value, list) else ([] if value is None else [value])

def is_port_rule(rule):
    return (is_route(rule) and bool(rule.get('inbound'))
            and rule.get('type', 'default') == 'default' and not rule.get('invert')
            and set(rule) <= {'type', 'invert', 'inbound', 'action', 'outbound'})

old_rules = cfg.get('route', {}).get('rules', [])
old_outbounds = cfg.get('outbounds', [])
# 只接管有本脚本记录、且路由与出站均未被用户修改的 SS 模板。
# 老配置缺少归属记录时保留原件。摘要不保存第二份明文凭据。
def relay_stamp(rule, outbound):
    data = json.dumps([rule, outbound], sort_keys=True, separators=(',', ':'))
    return hashlib.sha256(data.encode('utf-8')).hexdigest()

own_tag = 'out-res-' + inb_tag
previous = next((ob for ob in old_outbounds if ob.get('tag') == own_tag), None)
template = {'inbound': [inb_tag], 'action': 'route', 'outbound': own_tag}
replace_own = bool(existing_ss and previous and old_rules.count(template) == 1
                   and meta.get(inb_tag, {}).get('ss_relay_stamp') == relay_stamp(template, previous))
requested_ob = None
if relay_valid:
    requested_ob = {"tag": relay_tag, "server": res_ip, "server_port": int(res_port)}
    if res_proto in ("socks", "http"):
        requested_ob["type"] = res_proto
        if res_proto == "socks":
            requested_ob["version"] = "5"
        if res_user:
            requested_ob.update(username=res_user, password=res_ss_pass)
    else:
        requested_ob.update(type="shadowsocks", method="2022-blake3-aes-256-gcm", password=res_ss_pass)

if relay_valid and not relay_per_user:
    unchanged = (existing_ss and previous == requested_ob and old_rules.count(template) == 1)
    if previous and not (replace_own or unchanged):
        raise SystemExit('[错误] 目标出站标签已被现有配置占用，未覆盖手工出站。')
    if existing_ss and any(is_port_rule(r) and inb_tag in as_list(r['inbound'])
                           and not ((replace_own or unchanged) and r == template) for r in old_rules):
        raise SystemExit('[错误] SS 入站已有手工整端口路由，不能同时指定新中转。原配置未改动。')
    if unchanged and not replace_own:
        # 旧版本同值模板直接复用，不把没有记录的对象标为受管。
        requested_ob = None

stale_out_tags = {'direct'}
if replace_own:
    if any(r != template and r.get('outbound') == own_tag for r in old_rules):
        raise SystemExit('[错误] 旧 SS 出站还被其他规则引用，已保留原配置。')
    stale_out_tags.add(own_tag)
    meta[inb_tag].pop('ss_relay_stamp', None)
if os.environ.get('SB_ROUTE_PREFLIGHT') == '1':
    sys.exit(0)

outbounds = [o for o in old_outbounds if o.get('tag') not in stale_out_tags]
outbounds.insert(0, {"type": "direct", "tag": "direct"})

if requested_ob is not None:
    outbounds.append(requested_ob)
else:
    relay_tag = None

new_user_names = []
share_items = []
uri_ip = f"[{server_ip}]" if ":" in server_ip and not server_ip.startswith("[") else server_ip

if mode == '1' and submode == '2':
    ss_pass = existing_ss.get('password', '') if existing_ss else ''
    if not ss_pass:
        ss_pass = base64.b64encode(os.urandom(32)).decode()
    inbounds.append({
        "type": "shadowsocks",
        "tag": inb_tag,
        "listen": "::",
        "listen_port": port,
        "method": "2022-blake3-aes-256-gcm",
        "password": ss_pass
    })
    print("RESULT_TYPE=RESIDENTIAL_SS")
    print(f"SS_IP={server_ip}")
    print(f"SS_PORT={port}")
    print(f"SS_PASS={ss_pass}")

elif mode == '1':
    pre = node_prefix or "SB-VLESS-REALITY"
    pre_existing_users = []
    if reused_inb is not None:
        pre_existing_users = [u.get('name', '') for u in reused_inb.get('users', []) if u.get('name')]
        ex_names = set(pre_existing_users)
        new_user_names = make_names(pre, ex_names)
        new_users = [{"name": nm, "uuid": str(uuid.uuid4()), "flow": "xtls-rprx-vision"} for nm in new_user_names]
        reused_inb.setdefault('users', []).extend(new_users)
        rs = reused_inb.get('tls', {}).get('reality', {})
        sni = reused_inb.get('tls', {}).get('server_name', sni)
        _sids = rs.get('short_id')
        sid = _sids if isinstance(_sids, str) else ((_sids or [''])[0])
        pub = meta.get(inb_tag, {}).get('pbk', '')
        if not pub and rs.get('private_key'):
            try:
                _pk = rs['private_key']
                _raw = base64.urlsafe_b64decode(_pk + '=' * (-len(_pk) % 4))
                _der = bytes.fromhex('302e020100300506032b656e04220420') + _raw
                _pder = subprocess.check_output(['openssl', 'pkey', '-inform', 'DER', '-pubout', '-outform', 'DER'], input=_der)
                pub = base64.urlsafe_b64encode(_pder[-32:]).decode().rstrip('=')
            except Exception:
                pub = ''
        if not pub:
            raise SystemExit(f"[错误] 复用 REALITY 入站 {inb_tag} 时无法从 .meta.json 或 private_key 推导公钥 pbk！")
        meta[inb_tag] = {"pbk": pub}
        print("REUSED_EXISTING=1")
    else:
        kp = subprocess.check_output(['/usr/local/bin/sing-box', 'generate', 'reality-keypair'], text=True)
        priv = pub = ''
        for line in kp.splitlines():
            if 'PrivateKey' in line: priv = line.split(':', 1)[1].strip()
            elif 'PublicKey' in line: pub = line.split(':', 1)[1].strip()
        sid = secrets.token_hex(4)
        new_user_names = make_names(pre, set())
        new_users = [{"name": nm, "uuid": str(uuid.uuid4()), "flow": "xtls-rprx-vision"} for nm in new_user_names]
        inbounds.append({
            "type": "vless",
            "tag": inb_tag,
            "listen": "::",
            "listen_port": port,
            "users": new_users,
            "tls": {
                "enabled": True,
                "server_name": sni,
                "reality": {
                    "enabled": True,
                    "handshake": {"server": "127.0.0.1", "server_port": 8443} if os.environ.get("REALITY_SELF_STEAL", "0") == "1" else {"server": sni, "server_port": 443},
                    "private_key": priv,
                    "short_id": [sid]
                }
            }
        })
        meta[inb_tag] = {"pbk": pub}
    print("RESULT_TYPE=LINK")
    for uo in new_users:
        nm_c = uo['name'].replace('\t', ' ').replace('\r', '').replace('\n', '')
        lnk = f"vless://{uo['uuid']}@{uri_ip}:{port}?type=tcp&security=reality&pbk={pub}&fp=chrome&sni={sni}&sid={sid}&flow=xtls-rprx-vision#{urllib.parse.quote(nm_c)}"
        share_items.append((nm_c, lnk))
        print(f'CLASH_YAML_ITEM={nm_c}\t- {{name: {json.dumps(nm_c, ensure_ascii=False)}, type: vless, server: "{server_ip}", port: {port}, uuid: "{uo["uuid"]}", udp: true, tls: true, flow: xtls-rprx-vision, servername: "{sni}", reality-opts: {{public-key: "{pub}", short-id: "{sid}", support-x25519mlkem768: true}}, client-fingerprint: chrome}}')
        loon_nm = nm_c.replace('=', '-').replace(',', '-')
        print(f'LOON_ITEM={nm_c}\t{loon_nm} = VLESS, {server_ip}, {port}, "{uo["uuid"]}", transport=tcp, flow=xtls-rprx-vision, public-key="{pub}", short-id={sid}, over-tls=true, sni={sni}, tls-profile=chrome147, udp=true')

elif mode == '2':
    pre = node_prefix or "SB-CF-WS"
    pre_existing_users = []
    ws_path = "/vless-ws"
    if reused_inb is not None:
        pre_existing_users = [u.get('name', '') for u in reused_inb.get('users', []) if u.get('name')]
        ex_names = set(pre_existing_users)
        new_user_names = make_names(pre, ex_names)
        new_users = [{"name": nm, "uuid": str(uuid.uuid4())} for nm in new_user_names]
        reused_inb.setdefault('users', []).extend(new_users)
        cf_domain = reused_inb.get('tls', {}).get('server_name', cf_domain)
        ws_path = reused_inb.get('transport', {}).get('path') or "/vless-ws"
        print("REUSED_EXISTING=1")
    else:
        new_user_names = make_names(pre, set())
        new_users = [{"name": nm, "uuid": str(uuid.uuid4())} for nm in new_user_names]
        inbounds.append({
            "type": "vless",
            "tag": inb_tag,
            "listen": "::",
            "listen_port": port,
            "users": new_users,
            "tls": {
                "enabled": True,
                "server_name": cf_domain,
                "alpn": ["http/1.1"],
                "certificate_path": "/etc/sing-box/cf.crt",
                "key_path": "/etc/sing-box/cf.key"
            },
            "transport": {
                "type": "ws",
                "path": ws_path,
                "headers": {"Host": cf_domain}
            }
        })
    print("RESULT_TYPE=LINK")
    ws_path_q = urllib.parse.quote(ws_path, safe="")
    for uo in new_users:
        nm_c = uo['name'].replace('\t', ' ').replace('\r', '').replace('\n', '')
        lnk = f"vless://{uo['uuid']}@{cf_domain}:{port}?type=ws&security=tls&path={ws_path_q}&host={cf_domain}&sni={cf_domain}&alpn=http%2F1.1&fp=chrome#{urllib.parse.quote(nm_c)}"
        share_items.append((nm_c, lnk))
        print(f'CLASH_YAML_ITEM={nm_c}\t- {{name: {json.dumps(nm_c, ensure_ascii=False)}, type: vless, server: "{cf_domain}", port: {port}, uuid: "{uo["uuid"]}", udp: true, tls: true, servername: "{cf_domain}", network: ws, ws-opts: {{path: {json.dumps(ws_path)}, headers: {{Host: "{cf_domain}"}}}}, client-fingerprint: chrome}}')

elif mode == '3':
    pre = node_prefix or "SB-Hy2"
    pre_existing_users = []
    hy2_cert_path = (reused_inb.get('tls', {}).get('certificate_path') if reused_inb is not None else None) or f"/etc/sing-box/hy2-{port}.crt"
    hy2_key_path = (reused_inb.get('tls', {}).get('key_path') if reused_inb is not None else None) or f"/etc/sing-box/hy2-{port}.key"
    if not os.path.exists(hy2_cert_path) and os.path.exists('/etc/sing-box/server.crt'):
        hy2_cert_path = '/etc/sing-box/server.crt'
        hy2_key_path = '/etc/sing-box/server.key'
    fp = subprocess.check_output(['openssl', 'x509', '-in', hy2_cert_path, '-noout', '-sha256', '-fingerprint'], text=True).split('=', 1)[1].strip()
    pub_pem = subprocess.check_output(['openssl', 'x509', '-in', hy2_cert_path, '-pubkey', '-noout'])
    pub_der = subprocess.check_output(['openssl', 'pkey', '-pubin', '-outform', 'der'], input=pub_pem)
    spki = base64.b64encode(hashlib.sha256(pub_der).digest()).decode()
    if reused_inb is not None:
        pre_existing_users = [u.get('name', '') for u in reused_inb.get('users', []) if u.get('name')]
        ex_names = set(pre_existing_users)
        new_user_names = make_names(pre, ex_names)
        new_users = [{"name": nm, "password": ''.join(secrets.choice('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789') for _ in range(16))} for nm in new_user_names]
        reused_inb.setdefault('users', []).extend(new_users)
        hy2_sni = reused_inb.get('tls', {}).get('server_name') or hy2_sni
        _ex_obfs = reused_inb.get('obfs') or {}
        hy2_obfs_pass = _ex_obfs.get('password', '') if _ex_obfs.get('type') == 'salamander' else ''
        print("REUSED_EXISTING=1")
    else:
        new_user_names = make_names(pre, set())
        new_users = [{"name": nm, "password": ''.join(secrets.choice('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789') for _ in range(16))} for nm in new_user_names]
        hy2_obfs_pass = ''
        hy2_inb = {
            "type": "hysteria2",
            "tag": inb_tag,
            "listen": "::",
            "listen_port": port,
            "users": new_users,
            "ignore_client_bandwidth": (not hy2_brutal),
            "tls": {
                "enabled": True,
                "server_name": hy2_sni,
                "certificate_path": hy2_cert_path,
                "key_path": hy2_key_path
            },
            "masquerade": f"https://{hy2_sni}/"
        }
        if hy2_obfs:
            hy2_obfs_pass = ''.join(secrets.choice('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789') for _ in range(24))
            hy2_inb["obfs"] = {"type": "salamander", "password": hy2_obfs_pass}
        if hy2_brutal:
            hy2_inb["up_mbps"] = 500
            hy2_inb["down_mbps"] = 100
        inbounds.append(hy2_inb)
    print("RESULT_TYPE=LINK")
    # 自签证书需 insecure=1 / skip-cert-verify: true 跳过 CA 链校验，同时保留 pinSHA256 / fingerprint 严格锁定指纹
    fp_part = f', fingerprint: "{fp}"' if fp else ''
    obfs_q = f"&obfs=salamander&obfs-password={urllib.parse.quote(hy2_obfs_pass, safe='')}" if hy2_obfs_pass else ''
    obfs_clash = f', obfs: salamander, obfs-password: {json.dumps(hy2_obfs_pass, ensure_ascii=False)}' if hy2_obfs_pass else ''
    for uo in new_users:
        nm_c = uo['name'].replace('\t', ' ').replace('\r', '').replace('\n', '')
        lnk = f"hysteria2://{uo['password']}@{uri_ip}:{port}?insecure=1&sni={hy2_sni}&pinSHA256={fp}&mport=20000-50000{obfs_q}#{urllib.parse.quote(nm_c)}"
        share_items.append((nm_c, lnk))
        print(f'CLASH_YAML_ITEM={nm_c}\t- {{name: {json.dumps(nm_c, ensure_ascii=False)}, type: hysteria2, server: "{server_ip}", port: {port}, password: "{uo["password"]}", ports: "20000-50000", sni: "{hy2_sni}"{fp_part}{obfs_clash}, skip-cert-verify: true}}')
    print(f"SPKI_SHA256={spki}")

for _nm, _lnk in share_items:
    print(f"SHARE_LINK_ITEM={_nm}\t{_lnk}")
if len(share_items) == 1:
    print(f"SHARE_LINK={share_items[0][1]}")

relay_rules = []
reused_direct_split = False
active_inb_tags = {i.get('tag') for i in inbounds if i.get('tag')}
active_out_tags = {o.get('tag') for o in outbounds if o.get('tag')}

# 只把覆盖全部网络的默认路由视为兜底。未知匹配条件保留原优先级。
_ALL_NETS = {'tcp', 'udp'}
def covered_networks(rule):
    if rule.get('invert'):
        return set()
    keys = set(rule) - {'type', 'action', 'outbound', 'invert'}
    if rule.get('type') == 'logical':
        parts = rule.get('rules', [])
        if not parts or keys - {'mode', 'rules'}:
            return set()
        groups = [covered_networks(item) for item in parts]
        if rule.get('mode') == 'or':
            return set.union(*groups)
        if rule.get('mode') == 'and':
            return set.intersection(*groups)
        return set()
    if rule.get('type', 'default') != 'default' or keys - {'network', 'ip_cidr'}:
        return set()
    cidrs = as_list(rule.get('ip_cidr'))
    if cidrs and not {'0.0.0.0/0', '::/0'}.issubset(cidrs):
        return set()
    return set(as_list(rule.get('network'))) or _ALL_NETS

def insertion_index(sequence):
    # 全局兜底也可能写成两条分别匹配 TCP 与 UDP 的规则。
    partial = {}
    for idx, rule in enumerate(sequence):
        if not is_route(rule):
            continue
        networks = covered_networks(rule)
        if networks == _ALL_NETS:
            return idx
        for net in networks & _ALL_NETS:
            partial.setdefault(net, idx)
        if _ALL_NETS.issubset(partial):
            return min(partial.values())
    return len(sequence)

managed_rules = (
    {"action": "sniff"},
    {"protocol": "bittorrent", "action": "reject"},
    {"port": [25], "action": "reject"},
    {"ip_is_private": True, "action": "reject"},
    {"rule_set": "geoip-cn", "action": "reject"},
    {"domain_suffix": ["dl.google.com", "gvt1.com", "gvt2.com"], "action": "route", "outbound": "direct"},
    {"action": "resolve", "strategy": "ipv4_only"},
    {"action": "resolve", "strategy": "prefer_ipv6"},
)
preserved_rules = []
for r in old_rules:
    if r in managed_rules or (replace_own and r == template):
        continue
    if not (is_route(r) and r['outbound'] in active_out_tags
            and str(r['outbound']).startswith('out-res-')):
        preserved_rules.append(r)
        continue

    # 整端口模板之外的规则（含隐式 route）保留所有字段及顺序。
    original = as_list(r.get('inbound'))
    kept = [tag for tag in original if tag in active_inb_tags]
    if original and not kept:
        continue
    if kept != original:
        r = dict(r, inbound=kept)
    if is_port_rule(r):
        if reused_inb is not None and not relay_tag and inb_tag in kept:
            # 原整端口中转下沉给旧客户，其他入口维持原相对顺序。
            others = [tag for tag in kept if tag != inb_tag]
            if others:
                preserved_rules.append(dict(r, inbound=others))
                relay_rules.append(preserved_rules[-1])
            if pre_existing_users:
                preserved_rules.append(dict(r, inbound=[inb_tag], auth_user=pre_existing_users))
                relay_rules.append(preserved_rules[-1])
            reused_direct_split = True
            continue
        relay_rules.append(r)
    elif r.get('auth_user'):
        relay_rules.append(r)
    preserved_rules.append(r)
if relay_tag:
    if relay_per_user and new_user_names:
        _new_r = {"inbound": [inb_tag], "auth_user": new_user_names, "action": "route", "outbound": relay_tag}
        preserved_rules.insert(0, _new_r)
        relay_rules.insert(0, _new_r)
    else:
        _new_r = {"inbound": [inb_tag], "action": "route", "outbound": relay_tag}
        _ins_idx = insertion_index(preserved_rules)
        if proto_key == 'ss':
            meta.setdefault(inb_tag, {})['ss_relay_stamp'] = relay_stamp(_new_r, requested_ob)
        preserved_rules.insert(_ins_idx, _new_r)
        relay_rules.append(_new_r)

relayed_inb_set = {t for rr in relay_rules if not rr.get('auth_user') for t in as_list(rr.get('inbound'))}
has_direct_inb = bool(active_inb_tags - relayed_inb_set) or reused_direct_split

rules = [
    {"action": "sniff"},
    {"protocol": "bittorrent", "action": "reject"},
    {"port": [25], "action": "reject"},
    {"action": "resolve", "strategy": dns_strategy},
    {"ip_is_private": True, "action": "reject"},
]
# 纯直连场景仅放行 Google Play 下载域防 geoip-cn 误杀；存在中转时交由中转出口，且始终在自定义/中转规则前完成 resolve + 私网/回国 IP 强拦截防 SSRF
if not relay_rules:
    rules.append({"domain_suffix": ["dl.google.com", "gvt1.com", "gvt2.com"], "action": "route", "outbound": "direct"})
rules.append({"rule_set": "geoip-cn", "action": "reject"})
# 按原相对顺序保留中转规则与用户手工自定义规则，避免重跑改变规则优先级
rules.extend(preserved_rules)
if has_direct_inb and relay_rules:
    rules.append({"domain_suffix": ["dl.google.com", "gvt1.com", "gvt2.com"], "action": "route", "outbound": "direct"})

old_rule_sets = [rs for rs in cfg.get('route', {}).get('rule_set', []) if rs.get('tag') != 'geoip-cn']
rule_sets = [{
    "type": "remote",
    "tag": "geoip-cn",
    "format": "binary",
    "url": "https://raw.githubusercontent.com/SagerNet/sing-geoip/rule-set/geoip-cn.srs",
    "http_client": "direct-http"
}] + old_rule_sets

cfg['inbounds'] = inbounds
cfg['outbounds'] = outbounds
cfg.setdefault('experimental', {}).setdefault('cache_file', {
    "enabled": True,
    "path": "/etc/sing-box/cache.db"
})
cfg['route'] = {
    "rules": rules,
    "rule_set": rule_sets,
    "final": "direct",
    "default_domain_resolver": "dns-remote"
}

tmp_cfg = cfg_path + '.new'
with open(tmp_cfg, 'w', encoding='utf-8') as f:
    json.dump(cfg, f, indent=2)
os.chmod(tmp_cfg, 0o600)
import sys, glob, time, shutil, re
subprocess.check_call(['/usr/local/bin/sing-box', 'check', '-c', tmp_cfg], stdout=sys.stderr)
bak_path = ""
if os.path.exists(cfg_path):
    bak_path = f"{cfg_path}.bak.{int(time.time())}"
    if os.path.exists(bak_path):
        bak_path = f"{bak_path}.{os.getpid()}"
    shutil.copy2(cfg_path, bak_path)
    os.chmod(bak_path, 0o600)
os.replace(tmp_cfg, cfg_path)
if bak_path:
    print(f"BACKUP_PATH={bak_path}")
    baks = sorted(
        [p for p in glob.glob(f"{cfg_path}.bak.*") if re.search(r"\.bak\.[0-9]+(\.[0-9]+)?$", p) and p != bak_path],
        reverse=True,
    )
    for old_bak in baks[4:]:
        try:
            os.remove(old_bak)
        except OSError:
            pass
tmp_meta = meta_path + '.new'
with open(tmp_meta, 'w', encoding='utf-8') as mf:
    json.dump(meta, mf, indent=2, ensure_ascii=False)
os.chmod(tmp_meta, 0o600)
os.replace(tmp_meta, meta_path)
PYEOF
}
if [ "$MODE" = "1" ] && [ "$SUBMODE" = "2" ]; then
    generate_sb_config 1
    configure_ss_whitelist
fi
generate_sb_config 0
chmod 700 /etc/sing-box && chmod 600 /etc/sing-box/config.json

# 方案 3 端口跳跃（清理旧版单实例服务，按端口唯一归属 20000:50000 范围）
if [ "$MODE" = "3" ]; then
    if systemctl is-active --quiet hy2-port-hopping.service 2>/dev/null; then
        echo "[错误] 检测到本机已启用 hy2-port-hopping.service 占用 UDP 20000-50000 区间，请先停用冲突服务后再部署。" >&2
        exit 1
    fi
    HY2_HOP_SVC="sb-hy2-hopping-${LISTEN_PORT}.service"
    _other_sb_hop=$(systemctl list-units --type=service --state=active --no-legend 'sb-hy2-hopping-*.service' 2>/dev/null | awk '{print $1}' | grep -Fxv "$HY2_HOP_SVC" | head -n 1 || true)
    if [ -n "$_other_sb_hop" ]; then
        echo "[错误] 检测到本机已启用 ${_other_sb_hop} 占用 UDP 20000-50000 区间，请先停用后再在端口 ${LISTEN_PORT} 启用跳跃。" >&2
        exit 1
    fi
    if [ -f /etc/systemd/system/sb-hy2-hopping.service ]; then
        systemctl disable --now sb-hy2-hopping.service 2>/dev/null || true
        rm -f /etc/systemd/system/sb-hy2-hopping.service
    fi
    systemctl stop "$HY2_HOP_SVC" 2>/dev/null || true
    cat << EOF > "/etc/systemd/system/${HY2_HOP_SVC}"
[Unit]
Description=sing-box Hysteria 2 Port Hopping for Port ${LISTEN_PORT} (IPv4/IPv6 Idempotent)
After=network.target

[Service]
Type=oneshot
ExecStart=/bin/sh -ec 'iptables -t nat -C PREROUTING -p udp -m addrtype --dst-type LOCAL --dport 20000:50000 -j REDIRECT --to-ports ${LISTEN_PORT} 2>/dev/null || iptables -t nat -A PREROUTING -p udp -m addrtype --dst-type LOCAL --dport 20000:50000 -j REDIRECT --to-ports ${LISTEN_PORT}; if command -v ip6tables >/dev/null 2>&1; then ip6tables -t nat -C PREROUTING -p udp -m addrtype --dst-type LOCAL --dport 20000:50000 -j REDIRECT --to-ports ${LISTEN_PORT} 2>/dev/null || ip6tables -t nat -A PREROUTING -p udp -m addrtype --dst-type LOCAL --dport 20000:50000 -j REDIRECT --to-ports ${LISTEN_PORT} 2>/dev/null || true; fi'
ExecStop=/bin/sh -c 'iptables -t nat -D PREROUTING -p udp -m addrtype --dst-type LOCAL --dport 20000:50000 -j REDIRECT --to-ports ${LISTEN_PORT} 2>/dev/null || true; ip6tables -t nat -D PREROUTING -p udp -m addrtype --dst-type LOCAL --dport 20000:50000 -j REDIRECT --to-ports ${LISTEN_PORT} 2>/dev/null || true'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload && systemctl enable --now "$HY2_HOP_SVC"
fi

# 严格校验配置并启动 systemd 守护
/usr/local/bin/sing-box check -c /etc/sing-box/config.json
cat << 'EOF' > /etc/systemd/system/sing-box.service
[Unit]
Description=sing-box service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/bin/sing-box run -c /etc/sing-box/config.json
Restart=always
RestartSec=3s
LimitNOFILE=1048576
OOMScoreAdjust=-500

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload && systemctl enable sing-box && (systemctl restart sing-box || true)
sleep 1
if ! systemctl is-active --quiet sing-box; then
    echo "[错误] sing-box 重启后未能保持运行，正在输出日志并自动回滚旧配置..." >&2
    journalctl -u sing-box -n 20 --no-pager >&2 || true
    THIS_BAK=$(grep '^BACKUP_PATH=' "$SB_RESULT_FILE" 2>/dev/null | head -n 1 | cut -d= -f2- || true)
    if [ -n "$THIS_BAK" ] && [ -f "$THIS_BAK" ]; then
        cp -f "$THIS_BAK" /etc/sing-box/config.json
        systemctl restart sing-box 2>/dev/null || true
    else
        echo "[提示] 本次为首次部署或未找到本轮备份副本，跳过自动回滚。" >&2
    fi
    exit 1
fi

echo ""
printf "  ${GREEN}──────────────────────────────────────────────────────────${R}\n"
printf "  ${WHITE}部署完成！服务状态验收：${R}\n"
printf "  - sing-box : $(svc_badge sing-box)  (${PINK}v${SB_VERSION}${R})\n"
printf "  - 配置文件 : ${CYAN}/etc/sing-box/config.json${R}\n"
if [ -f "$SB_RESULT_FILE" ]; then
    if grep -q "RESULT_TYPE=RESIDENTIAL_SS" "$SB_RESULT_FILE"; then
        printf "  ${YELLOW}【家宽落地 SS-2022 中转凭据】（请复制到前置优化机脚本中）：${R}\n"
        grep -E "^SS_(IP|PORT|PASS)=" "$SB_RESULT_FILE" | sed 's/^/  /'
    elif grep -q "RESULT_TYPE=LINK" "$SB_RESULT_FILE"; then
        SB_CNT=$(grep -c "^SHARE_LINK_ITEM=" "$SB_RESULT_FILE" 2>/dev/null || echo 0)
        if [ "$SB_CNT" -le 1 ]; then
            printf "  ${GREEN}【客户端导入链接】${R}${DIM}（请先关掉客户端顶部总开关再测速！）：${R}\n"
            SB_URL=$(grep "^SHARE_LINK=" "$SB_RESULT_FILE" | cut -d'=' -f2- || true)
            [ -z "$SB_URL" ] && SB_URL=$(grep "^SHARE_LINK_ITEM=" "$SB_RESULT_FILE" | head -n 1 | cut -f2- || true)
            printf "  ${WHITE}%s${R}\n" "${SB_URL}"
            if command -v qrencode >/dev/null 2>&1 && [ -n "$SB_URL" ]; then
                printf "  ${CYAN}【手机扫码导入（Shadowrocket / v2rayNG / Stash）】：${R}\n"
                qrencode -t ANSIUTF8 -m 1 "$SB_URL" || true
            fi
            if [ "$MODE" = "1" ] && [ "$REALITY_SELF_STEAL" = "1" ]; then
                printf "\n  ${CYAN}【REALITY 偷自己伪装站验收地址】：${R} ${WHITE}https://%s${R}\n" "${REALITY_SNI}"
            fi
            if [ "$MODE" = "2" ] && [ -n "$SB_URL" ]; then
                CF_OPT_URL="$(printf '%s' "$SB_URL" | sed -E "s|@[^:]+:|@${CF_OPT_HOST}:|")-CF%E4%BC%98%E9%80%89"
                printf "\n  ${YELLOW}【CF 优选加速链接 · 主选入口: %s（直接扫这个更快更稳）】：${R}\n" "${CF_OPT_HOST}"
                printf "  ${GREEN}%s${R}\n" "${CF_OPT_URL}"
                if command -v qrencode >/dev/null 2>&1; then
                    qrencode -t ANSIUTF8 -m 1 "$CF_OPT_URL" || true
                fi
                printf "  ${CYAN}【跨 IP 段备用优选链接（各地运营商限速不同，全部导入客户端一键测延迟切换）】：${R}\n"
                _alt_idx=0
                for _alt_host in www.visa.com.hk www.udacity.com time.is www.shopify.com; do
                    [ "$_alt_host" = "$CF_OPT_HOST" ] && continue
                    _alt_idx=$((_alt_idx + 1))
                    _alt_url="$(printf '%s' "$SB_URL" | sed -E "s|@[^:]+:|@${_alt_host}:|")-CF%E5%A4%87%E7%94%A8${_alt_idx}"
                    printf "  ${GREEN}[备用%d · %s]${R} %s\n" "$_alt_idx" "$_alt_host" "$_alt_url"
                    [ "$_alt_idx" -ge 2 ] && break
                done
            fi
        else
            printf "  ${GREEN}【本次批量生成 %s 个客户链接】${R}${DIM}（已自动追加至端口 %s，不覆盖原客户）：${R}\n" "${SB_CNT}" "${LISTEN_PORT}"
            IDX_S=0
            while IFS=$'\t' read -r _sn _su; do
                _sn="${_sn#SHARE_LINK_ITEM=}"
                [ -z "$_su" ] && continue
                IDX_S=$((IDX_S + 1))
                printf "  ${CYAN}[%d] %s${R}\n  ${WHITE}%s${R}\n" "$IDX_S" "$_sn" "$_su"
                if [ "$MODE" = "2" ]; then
                    _sopt="$(printf '%s' "$_su" | sed -E "s|@[^:]+:|@${CF_OPT_HOST}:|")-CF%E4%BC%98%E9%80%89"
                    printf "  ${GREEN}[%d-CF优选] %s${R}\n" "$IDX_S" "$_sopt"
                fi
            done < <(grep "^SHARE_LINK_ITEM=" "$SB_RESULT_FILE")
        fi
        if grep -q "^SPKI_SHA256=" "$SB_RESULT_FILE"; then
            printf "  ${YELLOW}【sing-box client.json 证书锁定 (certificate_public_key_sha256)】：${R}\n"
            grep "^SPKI_SHA256=" "$SB_RESULT_FILE" | cut -d'=' -f2- | sed 's/^/  /'
        fi
    fi
    if grep -q "^CLASH_YAML_ITEM=" "$SB_RESULT_FILE"; then
        printf "\n  ${CYAN}【Clash / Mihomo 节点配置（单行片段，可贴入已有配置 proxies）】：${R}\n"
        _mihomo_lines=()
        while IFS=$'\t' read -r _scm _scy; do
            [ -z "$_scy" ] && continue
            printf "  ${WHITE}%s${R}\n" "$_scy"
            _mihomo_lines+=("$_scy")
        done < <(grep "^CLASH_YAML_ITEM=" "$SB_RESULT_FILE")
        emit_mihomo_base_yaml "mihomo-config.yaml" "${_mihomo_lines[@]}"
    fi
    if grep -q "^LOON_ITEM=" "$SB_RESULT_FILE"; then
        printf "\n  ${CYAN}【Loon 原生节点配置（直接贴入 [Proxy]）】：${R}\n"
        while IFS=$'\t' read -r _slm _sly; do
            [ -z "$_sly" ] && continue
            printf "  ${WHITE}%s${R}\n" "$_sly"
        done < <(grep "^LOON_ITEM=" "$SB_RESULT_FILE")
    fi
    rm -f "$SB_RESULT_FILE"
fi
if [ "$MODE" = "2" ]; then
    printf "  ${GREEN}──────────────────────────────────────────────────────────${R}\n"
    printf "  ${YELLOW}【Cloudflare 后台 4 步检查清单（小白照着点）】：${R}\n"
    printf "  1. DNS 添加 A 记录: ${WHITE}${CF_DOMAIN}${R} -> ${WHITE}${SERVER_IP}${R}（务必开启小黄云 Proxied）\n"
    printf "  2. SSL/TLS 设为: ${WHITE}Full${R}（自签证书勿选 Flexible 或 Full Strict，防 525/526）\n"
    printf "  3. Network 开启 ${WHITE}WebSockets${R}，云安全组放行 ${WHITE}TCP ${LISTEN_PORT}${R}\n"
    printf "  4. 客户端优选提速: 仅改「地址」为优选 IP/域名，Host/SNI 保持 ${WHITE}${CF_DOMAIN}${R} 不变\n"
fi
printf "  ${GREEN}──────────────────────────────────────────────────────────${R}\n"
printf "  ${CYAN}本脚本由 猫e/acc (CatEacc) 维护提供${R}\n"
printf "  ${SKY}GitHub:${R}  ${CYAN}https://github.com/CatEacc/vps-singbox-runbook${R}\n"
printf "  ${SKY}Channel:${R} ${CYAN}https://t.me/CatCryptoMaster${R}\n"
printf "  ${GREEN}──────────────────────────────────────────────────────────${R}\n"

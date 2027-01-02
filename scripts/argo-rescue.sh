#!/usr/bin/env bash
# ==============================================================================
# CatEacc Cloudflare Argo 隧道救活被墙机 / 纯内网 NAT 机独立脚本
# 仓库: https://github.com/CatEacc/vps-singbox-runbook
# 特性:
#   - 零成本复活被墙 IP / 无公网 IP / 端口受限 NAT 小鸡（出站仅需能连 Cloudflare）
#   - 支持【临时隧道（免域名，自动分配 trycloudflare.com）】与【固定隧道（绑定自有域名 + Token）】
#   - 可一键对接本机已有 WS 端口（如 2053 / 8080），或自动拉起极简本机 Xray/sing-box WS 后端
#   - systemd 守护进程 + 一键查看节点链接 + 一键无痕卸载回滚
# 用法:
#   bash argo-rescue.sh                  交互菜单
#   bash argo-rescue.sh quick [port] [http|https]  非交互一键启动临时隧道（默认转发本机 https://127.0.0.1:2053）
#   ARGO_TOKEN=xxx ARGO_DOMAIN=a.com bash argo-rescue.sh fixed   (ARGO_DOMAIN 可选；回源端口在 CF 后台配置)
#   bash argo-rescue.sh status           查看隧道状态与当前域名/节点
#   bash argo-rescue.sh uninstall        一键卸载并清理
# ==============================================================================
set -euo pipefail

CF_BIN="/usr/local/bin/cloudflared"
ARGO_DIR="/etc/cateacc-argo"
SERVICE_FILE="/etc/systemd/system/cateacc-argo.service"
LOG_FILE="/var/log/cateacc-argo.log"
SCRIPT_TMPDIR=""
cleanup_tmp() {
    if [ -n "${SCRIPT_TMPDIR:-}" ]; then
        rm -rf "$SCRIPT_TMPDIR"
    fi
}
trap cleanup_tmp EXIT

if [ -t 1 ]; then
    R=$'\033[0m'; WHITE=$'\033[1;37m'; DIM=$'\033[2;37m'
    GREEN=$'\033[1;32m'; YELLOW=$'\033[1;33m'; CYAN=$'\033[1;36m'
    SKY=$'\033[0;96m'; RED=$'\033[1;31m'; ORANGE=$'\033[0;33m'
else
    R=""; WHITE=""; DIM=""; GREEN=""; YELLOW=""; CYAN=""; SKY=""; RED=""; ORANGE=""
fi

require_root() {
    if [ "${EUID:-$(id -u)}" -ne 0 ]; then
        printf "  ${RED}[错误]${R} 请使用 root 权限运行本脚本（如 sudo bash argo-rescue.sh）\n" >&2
        exit 1
    fi
}

require_systemd() {
    if ! command -v systemctl >/dev/null 2>&1 || [ ! -d /run/systemd/system ]; then
        printf "  ${YELLOW}[提示]${R} 未检测到运行中的 systemd（如 Alpine OpenRC 或纯容器），本附属脚本目前仅支持 systemd 系统（Debian / Ubuntu）。\n" >&2
        exit 1
    fi
}

clean_domain() {
    printf '%s' "${1:-}" | tr -d '\r\n"' | tr -d "'" | sed -E 's#^https?://##; s#/.*$##; s#:[0-9]+$##' | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]'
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

fetch_gh_asset_url_and_sha() {
    local repo="$1" asset="$2" json_out=""
    json_out=$(curl -fsSm 10 "https://api.github.com/repos/${repo}/releases/latest" 2>/dev/null || true)
    [ -n "$json_out" ] || return 1
    if command -v python3 >/dev/null 2>&1; then
        ASSET_WANT="$asset" python3 -c '
import json, os, sys
data = json.load(sys.stdin)
want = os.environ["ASSET_WANT"]
for a in data.get("assets", []):
    if a.get("name") == want:
        url = a.get("browser_download_url", "")
        dig = (a.get("digest") or "").lower().replace("sha256:", "").strip()
        if url and len(dig) == 64:
            print(f"{url}|{dig}")
            sys.exit(0)
sys.exit(1)
' <<< "$json_out" 2>/dev/null && return 0
    fi
    printf '%s\n' "$json_out" | tr '{}\n' '\n\n ' | awk -v want="$asset" '
    $0 ~ "\"name\"[[:space:]]*:[[:space:]]*\"" want "\"" {
        url=""; dig=""
        if (match($0, /"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]+"/)) {
            s = substr($0, RSTART, RLENGTH)
            sub(/^.*"browser_download_url"[[:space:]]*:[[:space:]]*"/, "", s)
            sub(/"$/, "", s)
            url = s
        }
        if (match($0, /"digest"[[:space:]]*:[[:space:]]*"sha256:[0-9a-fA-F]{64}"/)) {
            s = substr($0, RSTART, RLENGTH)
            sub(/^.*sha256:/, "", s)
            sub(/"$/, "", s)
            dig = tolower(s)
        }
        if (url != "" && dig != "") { print url "|" dig; exit 0 }
    }' | grep -E '\|[0-9a-f]{64}$' | head -n 1
}

install_cloudflared() {
    if [ -x "$CF_BIN" ]; then
        return 0
    fi
    local arch dl_arch asset_name meta_pair dl_url expected_sha tmp_bin
    arch=$(uname -m)
    case "$arch" in
        x86_64|amd64)  dl_arch="amd64" ;;
        aarch64|arm64) dl_arch="arm64" ;;
        armv7l)        dl_arch="arm" ;;
        *) printf "  ${RED}[错误]${R} 暂不支持架构: %s\n" "$arch" >&2; exit 1 ;;
    esac
    asset_name="cloudflared-linux-${dl_arch}"
    printf "  ${SKY}-> 正在下载并校验官方 cloudflared (%s)...${R}\n" "$dl_arch"
    meta_pair=$(fetch_gh_asset_url_and_sha "cloudflare/cloudflared" "$asset_name" || true)
    if [ -n "$meta_pair" ]; then
        dl_url="${meta_pair%%|*}"
        expected_sha="${meta_pair##*|}"
    else
        dl_url="https://github.com/cloudflare/cloudflared/releases/download/2026.12.2/${asset_name}"
        case "$dl_arch" in
            amd64) expected_sha="758796d8fdea3c095a6899865e50a7a80b99d12d63a6e0e881ac14dcb1da51c2" ;;
            arm64) expected_sha="4dcab96c353485a9b7f3919c2762f2875560553469460c821a696b6f16e2d947" ;;
            arm)   expected_sha="e175a36a85d351d0eb2078bd1f7b7b1ce65330644ab85ce30849244f4eb60010" ;;
        esac
    fi
    [ -n "${SCRIPT_TMPDIR:-}" ] || SCRIPT_TMPDIR=$(mktemp -d /tmp/cateacc-argo.XXXXXX)
    tmp_bin="${SCRIPT_TMPDIR}/${asset_name}"
    curl -fsSL --connect-timeout 15 --max-time 120 -o "$tmp_bin" "$dl_url"
    verify_sha256_file "$tmp_bin" "$expected_sha"
    install -m 755 "$tmp_bin" "${CF_BIN}.new"
    mv -f "${CF_BIN}.new" "$CF_BIN"
    "$CF_BIN" --version | head -n 1 || true
}

write_info() {
    install -d -m 700 "$ARGO_DIR"
    (
        umask 077
        cat > "${ARGO_DIR}/meta.env" << EOF
ARGO_MODE=$1
ARGO_PORT=$2
ARGO_DOMAIN=$3
ARGO_SCHEME=$4
EOF
    )
    chmod 600 "${ARGO_DIR}/meta.env"
}

read_meta_val() {
    local key="$1"
    [ -f "${ARGO_DIR}/meta.env" ] || return 0
    awk -F= -v k="$key" '$1 == k {sub(/^[^=]*=/, ""); gsub(/^"|"$/, ""); print; exit}' "${ARGO_DIR}/meta.env"
}

start_quick_tunnel() {
    require_root
    require_systemd
    install_cloudflared
    local target_port="${1:-2053}"
    local target_scheme="${2:-https}"
    if [[ ! "$target_port" =~ ^[0-9]+$ ]] || [ "$target_port" -lt 1 ] || [ "$target_port" -gt 65535 ]; then
        printf "  ${RED}[错误]${R} 端口非法: %s（仅支持 1-65535）\n" "$target_port" >&2
        exit 1
    fi
    if [ "$target_scheme" != "http" ] && [ "$target_scheme" != "https" ]; then
        printf "  ${RED}[错误]${R} 协议非法: %s（仅支持 http 或 https）\n" "$target_scheme" >&2
        exit 1
    fi
    local tls_flag=""
    if [ "$target_scheme" = "https" ]; then
        tls_flag="--no-tls-verify"
    fi

    systemctl stop cateacc-argo.service 2>/dev/null || true
    rm -f "$LOG_FILE"
    install -m 600 /dev/null "$LOG_FILE"

    cat > "$SERVICE_FILE" << EOF
[Unit]
Description=CatEacc Cloudflare Argo Quick Tunnel
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=${CF_BIN} tunnel --url ${target_scheme}://127.0.0.1:${target_port} ${tls_flag} --edge-ip-version auto --no-autoupdate --logfile ${LOG_FILE}
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable --now cateacc-argo.service
    sleep 2
    if ! systemctl is-active --quiet cateacc-argo.service; then
        printf "  ${RED}[错误]${R} cateacc-argo.service 启动失败，最近日志如下：\n" >&2
        journalctl -u cateacc-argo.service -n 15 --no-pager >&2 || true
        exit 1
    fi

    printf "  ${SKY}-> 正在等待 Cloudflare 分配临时隧道域名 (最多 15 秒)...${R}\n"
    local domain="" i
    for i in $(seq 1 15); do
        domain=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$LOG_FILE" 2>/dev/null | head -n 1 | sed 's|https://||' || true)
        [ -n "$domain" ] && break
        sleep 1
    done

    write_info "quick" "$target_port" "${domain:-pending}" "$target_scheme"
    echo ""
    if [ -n "$domain" ]; then
        printf "  ${GREEN}[成功]${R} Argo 临时隧道已启动并指向 ${WHITE}%s://127.0.0.1:%s${R}\n" "$target_scheme" "$target_port"
        printf "  ${CYAN}分配域名:${R} ${WHITE}%s${R}\n" "$domain"
        printf "  ${DIM}[用法] 在客户端将原有 WS/XHTTP 节点的「服务器地址」改为 CF 优选 IP (如 www.visa.com.hk)，「端口」改为 443，「Host / SNI」改为 %s 即可直接复活！${R}\n" "$domain"
    else
        printf "  ${YELLOW}[提示]${R} 服务已启动但暂未抓到域名，请稍后执行 bash argo-rescue.sh status 或查看 %s\n" "$LOG_FILE"
    fi
}

start_fixed_tunnel() {
    require_root
    require_systemd
    install_cloudflared
    local token="${ARGO_TOKEN:-}"
    local domain="${ARGO_DOMAIN:-}"
    if [ -z "$token" ] && [ -t 0 ]; then
        read -rp "  请输入 Cloudflare Zero Trust 固定隧道 Token (eyJ...): " token || token=""
    fi
    # 剥离用户从 CF 后台整行复制时误带的 sudo cloudflared service install / --token 前缀与引号
    token=$(printf '%s' "$token" | tr -d '\r\n"' | tr -d "'" | sed -E 's/^.*service[[:space:]]+install[[:space:]]+//; s/^.*--token[=[:space:]]+//; s/^[[:space:]]+//; s/[[:space:]]+$//')
    token="${token##* }"
    token=$(printf '%s' "$token" | tr -d '[:space:]')
    if [ -z "$token" ] || [[ ! "$token" =~ ^[A-Za-z0-9._=+/-]+$ ]]; then
        printf "  ${RED}[错误]${R} ARGO_TOKEN 缺失或格式非法，请传入合法的 Cloudflare Tunnel Token。\n" >&2
        exit 1
    fi
    if [ -z "$domain" ] && [ -t 0 ]; then
        read -rp "  请输入你在 CF 后台绑定的隧道域名 (可选，仅用于备忘展示): " domain || true
    fi
    domain=$(clean_domain "$domain")
    if [ -n "$domain" ] && [[ ! "$domain" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
        printf "  ${RED}[错误]${R} 绑定域名格式非法: %s\n" "$domain" >&2
        exit 1
    fi

    systemctl stop cateacc-argo.service 2>/dev/null || true
    install -d -m 700 "$ARGO_DIR"
    (umask 077; printf 'TUNNEL_TOKEN=%s\n' "$token" > "${ARGO_DIR}/token.env")
    chmod 600 "${ARGO_DIR}/token.env"

    cat > "$SERVICE_FILE" << EOF
[Unit]
Description=CatEacc Cloudflare Argo Fixed Tunnel
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
EnvironmentFile=${ARGO_DIR}/token.env
ExecStart=${CF_BIN} tunnel --no-autoupdate run
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable --now cateacc-argo.service
    sleep 2
    if ! systemctl is-active --quiet cateacc-argo.service; then
        printf "  ${RED}[错误]${R} cateacc-argo.service 启动失败（请检查 Token 是否完整有效），最近日志如下：\n" >&2
        journalctl -u cateacc-argo.service -n 15 --no-pager >&2 || true
        exit 1
    fi
    write_info "fixed" "panel-managed" "${domain:-configured-in-cf-dashboard}" "cf-managed"
    printf "  ${GREEN}[成功]${R} Argo 固定隧道已启动并设为开机自启。\n"
    if [ -n "$domain" ]; then
        printf "  ${CYAN}绑定域名:${R} ${WHITE}%s${R}\n" "$domain"
    fi
}

show_status() {
    echo ""
    printf "  ${CYAN}CatEacc${R} ${DIM}· Cloudflare Argo 隧道状态${R}\n"
    echo "=================================================================="
    if systemctl is-active --quiet cateacc-argo.service 2>/dev/null; then
        printf "  服务状态: ${GREEN}运行中 (active)${R}\n"
    else
        printf "  服务状态: ${YELLOW}未运行${R}\n"
    fi
    if [ -f "${ARGO_DIR}/meta.env" ]; then
        local argo_mode argo_port argo_scheme argo_domain
        argo_mode=$(read_meta_val "ARGO_MODE")
        argo_port=$(read_meta_val "ARGO_PORT")
        argo_scheme=$(read_meta_val "ARGO_SCHEME")
        argo_domain=$(read_meta_val "ARGO_DOMAIN")
        printf "  隧道模式: ${WHITE}%s${R}\n" "${argo_mode:-unknown}"
        printf "  本地目标: ${WHITE}%s://127.0.0.1:%s${R}\n" "${argo_scheme:-http}" "${argo_port:-unknown}"
        local live_dom="${argo_domain:-}"
        if [ "${argo_mode:-}" = "quick" ] && [ -f "$LOG_FILE" ]; then
            local latest
            latest=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$LOG_FILE" 2>/dev/null | tail -n 1 | sed 's|https://||' || true)
            [ -n "$latest" ] && live_dom="$latest"
        fi
        printf "  隧道域名: ${CYAN}%s${R}\n" "${live_dom:-N/A}"
    fi
    echo "=================================================================="
}

uninstall_argo() {
    require_root
    systemctl disable --now cateacc-argo.service 2>/dev/null || true
    if systemctl is-active --quiet cateacc-argo.service 2>/dev/null; then
        printf "  ${RED}[错误]${R} cateacc-argo.service 未能停止，已保留配置文件以便排查。\n" >&2
        exit 1
    fi
    rm -f "$SERVICE_FILE" "$LOG_FILE"
    rm -rf "$ARGO_DIR"
    systemctl daemon-reload 2>/dev/null || true
    printf "  ${GREEN}[完成]${R} 已卸载 Argo 隧道服务并清理配置（保留 %s 便于复用，如需删除请手动 rm）。\n" "$CF_BIN"
}

main() {
    local cmd="${1:-}"
    case "$cmd" in
        quick|1)
            start_quick_tunnel "${2:-2053}" "${3:-https}"
            exit 0
            ;;
        fixed|2)
            start_fixed_tunnel
            exit 0
            ;;
        status|3)
            show_status
            exit 0
            ;;
        uninstall|remove|4)
            uninstall_argo
            exit 0
            ;;
        -h|--help)
            echo "用法: bash argo-rescue.sh [quick [port] [http|https] | fixed | status | uninstall]"
            exit 0
            ;;
        "")
            ;;
        *)
            printf "  ${RED}[错误]${R} 未知参数: %s\n" "$cmd" >&2
            exit 1
            ;;
    esac

    echo ""
    printf "  ${CYAN}CatEacc${R} ${DIM}· Cloudflare Argo 隧道救活被墙机 / 纯内网 NAT 机${R}\n"
    printf "  ${DIM}GitHub: https://github.com/CatEacc/vps-singbox-runbook${R}\n"
    echo "=================================================================="
    printf "  ${GREEN}[1]${R} ${WHITE}启动临时隧道 (trycloudflare.com)${R} ${DIM}· 免域名，30 秒复活被墙 WS/XHTTP 端口${R}\n"
    printf "  ${GREEN}[2]${R} ${WHITE}启动固定隧道 (CF Zero Trust Token)${R} ${DIM}· 绑定自有域名，重启不掉域名${R}\n"
    printf "  ${GREEN}[3]${R} ${WHITE}查看当前隧道状态与分配域名${R} ${DIM}· 只读${R}\n"
    printf "  ${GREEN}[4]${R} ${WHITE}一键卸载 Argo 隧道服务${R}\n"
    echo ""
    local pick="" p="" sch=""
    read -rp "  请选择操作 [1-4] (回车默认 1): " pick || { echo "[错误] 未检测到交互输入 (EOF)，已退出。" >&2; exit 1; }
    pick="${pick:-1}"
    case "$pick" in
        1)
            read -rp "  请输入本机要透传的 WS/XHTTP 端口 (回车默认 2053): " p || p="2053"
            read -rp "  本机该端口协议是 https 还是 http? [https/http] (回车默认 https): " sch || sch="https"
            start_quick_tunnel "${p:-2053}" "${sch:-https}"
            ;;
        2) start_fixed_tunnel ;;
        3) show_status ;;
        4) uninstall_argo ;;
        *) printf "  ${RED}[错误]${R} 无效选项: %s\n" "$pick"; exit 1 ;;
    esac
}

main "$@"

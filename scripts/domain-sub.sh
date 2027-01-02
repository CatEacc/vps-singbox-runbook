#!/usr/bin/env bash
# ==============================================================================
# CatEacc 自有域名 ACME 正规 HTTPS 聚合订阅托管脚本（Caddy 自动签发与续期）
# 仓库: https://github.com/CatEacc/vps-singbox-runbook
# 特性:
#   - 配合 pure.sh [4] / singbox.sh [5] 生成的 /root/cateacc_sub.txt 自动提供 HTTPS 订阅链接
#   - 使用官方 Caddy 自动申请并续期 Let's Encrypt 正规证书，随机 24 位安全路径防扫描
#   - 默认监听 8448（可自定义端口），避开 443 REALITY 与 8443 自偷/Hy2 端口；支持一键无痕卸载
# 用法:
#   bash domain-sub.sh                  交互配置
#   SUB_DOMAIN=sub.example.com SUB_PORT=8448 bash domain-sub.sh enable
#   bash domain-sub.sh status           查看当前订阅链接与证书状态
#   bash domain-sub.sh uninstall        一键卸载订阅托管服务
# ==============================================================================
set -euo pipefail

SUB_DIR="/etc/cateacc-sub"
SUB_WEBROOT="/var/lib/cateacc-sub"
SUB_SRC="${SUB_SRC:-/root/cateacc_sub.txt}"
CADDY_BIN="/usr/local/bin/caddy"
SERVICE_FILE="/etc/systemd/system/cateacc-sub.service"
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
        printf "  ${RED}[错误]${R} 请使用 root 权限运行本脚本（如 sudo bash domain-sub.sh）\n" >&2
        exit 1
    fi
}

require_systemd() {
    if ! command -v systemctl >/dev/null 2>&1 || [ ! -d /run/systemd/system ]; then
        printf "  ${YELLOW}[提示]${R} 未检测到运行中的 systemd（如 Alpine OpenRC 或纯容器），本附属脚本目前仅支持 systemd 系统（Debian / Ubuntu）。\n" >&2
        exit 1
    fi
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

install_caddy() {
    if [ -x "$CADDY_BIN" ]; then
        return 0
    fi
    if command -v caddy >/dev/null 2>&1; then
        CADDY_BIN=$(command -v caddy)
        return 0
    fi
    local arch c_tag c_ver c_tar expected_sha="" api_json=""
    case "$(uname -m)" in
        x86_64|amd64)  arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        *) printf "  ${RED}[错误]${R} 暂不支持架构: %s\n" "$(uname -m)" >&2; exit 1 ;;
    esac
    printf "  ${SKY}-> 正在下载并校验官方 Caddy (%s)...${R}\n" "$arch"
    api_json=$(curl -fsSm 10 https://api.github.com/repos/caddyserver/caddy/releases/latest 2>/dev/null || true)
    c_tag=$(printf '%s\n' "$api_json" | grep -oE '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | cut -d'"' -f4 || true)
    c_tag="${c_tag:-v2.11.9}"
    c_ver="${c_tag#v}"
    c_tar="caddy_${c_ver}_linux_${arch}.tar.gz"
    [ -n "${SCRIPT_TMPDIR:-}" ] || SCRIPT_TMPDIR=$(mktemp -d /tmp/cateacc-caddy.XXXXXX)
    curl -fsSL --connect-timeout 15 --max-time 120 -o "${SCRIPT_TMPDIR}/${c_tar}" "https://github.com/caddyserver/caddy/releases/download/${c_tag}/${c_tar}"
    curl -fsSL --connect-timeout 10 --max-time 30 -o "${SCRIPT_TMPDIR}/checksums.txt" "https://github.com/caddyserver/caddy/releases/download/${c_tag}/caddy_${c_ver}_checksums.txt"
    expected_sha=$(awk -v f="$c_tar" '$2 == f || $2 == "*"f {print $1; exit}' "${SCRIPT_TMPDIR}/checksums.txt")
    verify_sha256_file "${SCRIPT_TMPDIR}/${c_tar}" "$expected_sha"
    tar -xzf "${SCRIPT_TMPDIR}/${c_tar}" -C "$SCRIPT_TMPDIR"
    install -m 755 "${SCRIPT_TMPDIR}/caddy" "${CADDY_BIN}.new" && mv -f "${CADDY_BIN}.new" "$CADDY_BIN"
}

read_meta_val() {
    local key="$1"
    [ -f "${SUB_DIR}/meta.env" ] || return 0
    awk -F= -v k="$key" '$1 == k {sub(/^[^=]*=/, ""); gsub(/^"|"$/, ""); print; exit}' "${SUB_DIR}/meta.env"
}

enable_sub() {
    require_root
    require_systemd
    if [ ! -s "$SUB_SRC" ]; then
        printf "  ${YELLOW}[提示]${R} 未检测到订阅源文件 %s。\n" "$SUB_SRC"
        printf "         请先运行一次节点导出（pure.sh 选 [4] 或 singbox.sh 选 [5]，可传 NODE_HOST=你的域名）自动生成该文件。\n"
        exit 1
    fi

    local dom="${SUB_DOMAIN:-}"
    local port="${SUB_PORT:-8448}"
    if [ -z "$dom" ] && [ -t 0 ]; then
        read -rp "  请输入已灰云 A/AAAA 解析到本机 IP 的订阅域名 (如 sub.example.com): " dom || dom=""
        read -rp "  请输入 HTTPS 订阅监听端口 (回车默认 8448，避开 443/8443): " port || port="8448"
    fi
    dom=$(printf '%s' "$dom" | tr -d '\r\n"' | tr -d "'" | sed -E 's#^https?://##; s#/.*$##; s#:[0-9]+$##' | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')
    port="${port:-8448}"
    if [[ ! "$port" =~ ^[0-9]+$ ]] || [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
        printf "  ${RED}[错误]${R} 端口格式非法: %s（仅支持 1-65535）\n" "$port" >&2
        exit 1
    fi
    if [[ ! "$dom" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; then
        printf "  ${RED}[错误]${R} 域名格式非法: %s\n" "$dom" >&2
        exit 1
    fi
    if command -v ss >/dev/null 2>&1 && ss -tulnp 2>/dev/null | grep -E ":${port}[[:space:]]" | grep -vq "caddy"; then
        printf "  ${RED}[错误]${R} 端口 %s 已被其他进程占用，请改用其他端口（例如 SUB_PORT=2087）。\n" "$port" >&2
        exit 1
    fi

    install_caddy
    install -d -m 700 "$SUB_DIR" "$SUB_WEBROOT"

    local token=""
    if [ -f "${SUB_DIR}/meta.env" ]; then
        token=$(read_meta_val "SUB_TOKEN")
    fi
    if [ -z "$token" ]; then
        token=$(openssl rand -hex 12 2>/dev/null || head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')
    fi

    install -m 600 "$SUB_SRC" "${SUB_WEBROOT}/${token}"

    (
        umask 077
        cat > "${SUB_DIR}/Caddyfile" << EOF
{
    admin off
    https_port ${port}
}

https://${dom}:${port} {
    handle /${token} {
        header Content-Type "text/plain; charset=utf-8"
        header Cache-Control "no-store"
        root * ${SUB_WEBROOT}
        file_server
    }
    handle {
        respond 404
    }
}
EOF
        cat > "${SUB_DIR}/meta.env" << EOF
SUB_DOMAIN="${dom}"
SUB_PORT="${port}"
SUB_TOKEN="${token}"
EOF
    )
    chmod 600 "${SUB_DIR}/Caddyfile" "${SUB_DIR}/meta.env"

    cat > "$SERVICE_FILE" << EOF
[Unit]
Description=CatEacc HTTPS Domain Subscription Server (Caddy)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=${CADDY_BIN} run --config ${SUB_DIR}/Caddyfile --adapter caddyfile
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable cateacc-sub.service >/dev/null 2>&1 || true
    systemctl restart cateacc-sub.service
    sleep 2
    if ! systemctl is-active --quiet cateacc-sub.service; then
        printf "  ${RED}[错误]${R} cateacc-sub.service 启动失败，最近日志如下：\n" >&2
        journalctl -u cateacc-sub.service -n 15 --no-pager >&2 || true
        exit 1
    fi

    show_status
    printf "  ${DIM}[提示] 以后增删节点后，重新导出生成 %s 再执行一次 bash domain-sub.sh sync 即可秒同步订阅内容。${R}\n" "$SUB_SRC"
}

sync_sub() {
    require_root
    if [ ! -f "${SUB_DIR}/meta.env" ] || [ ! -s "$SUB_SRC" ]; then
        printf "  ${RED}[错误]${R} 请先完成初始化并确认 %s 存在。\n" "$SUB_SRC" >&2
        exit 1
    fi
    local sub_token
    sub_token=$(read_meta_val "SUB_TOKEN")
    if [ -z "$sub_token" ]; then
        printf "  ${RED}[错误]${R} 无法从 %s/meta.env 读取 SUB_TOKEN。\n" "$SUB_DIR" >&2
        exit 1
    fi
    install -d -m 700 "$SUB_WEBROOT"
    install -m 600 "$SUB_SRC" "${SUB_WEBROOT}/${sub_token}"
    printf "  ${GREEN}[完成]${R} 已将最新 %s 同步至 HTTPS 订阅路径。\n" "$SUB_SRC"
}

show_status() {
    echo ""
    printf "  ${CYAN}CatEacc${R} ${DIM}· 自有域名 HTTPS 聚合订阅状态${R}\n"
    echo "=================================================================="
    if systemctl is-active --quiet cateacc-sub.service 2>/dev/null; then
        printf "  服务状态 : ${GREEN}运行中 (active)${R}\n"
    else
        printf "  服务状态 : ${YELLOW}未运行${R}\n"
    fi
    if [ -f "${SUB_DIR}/meta.env" ]; then
        local sub_dom sub_port sub_token
        sub_dom=$(read_meta_val "SUB_DOMAIN")
        sub_port=$(read_meta_val "SUB_PORT")
        sub_token=$(read_meta_val "SUB_TOKEN")
        printf "  订阅地址 : ${CYAN}https://%s:%s/%s${R}\n" "${sub_dom:-}" "${sub_port:-8448}" "${sub_token:-}"
        printf "  安全提示 : ${DIM}随机 24 位路径 + 其余路径全返 404；首次签发 ACME 证书需保证 TCP 80 空闲且域名灰云解析到本机。${R}\n"
    fi
    echo "=================================================================="
}

uninstall_sub() {
    require_root
    systemctl disable --now cateacc-sub.service 2>/dev/null || true
    if systemctl is-active --quiet cateacc-sub.service 2>/dev/null; then
        printf "  ${RED}[错误]${R} cateacc-sub.service 未能停止，已保留配置文件以便排查。\n" >&2
        exit 1
    fi
    rm -f "$SERVICE_FILE"
    rm -rf "$SUB_DIR" "$SUB_WEBROOT"
    systemctl daemon-reload 2>/dev/null || true
    printf "  ${GREEN}[完成]${R} 已卸载自有域名 HTTPS 订阅服务并清理配置。\n"
}

main() {
    local cmd="${1:-}"
    case "$cmd" in
        enable|install|1) enable_sub; exit 0 ;;
        sync|2)           sync_sub; exit 0 ;;
        status|check|3)   show_status; exit 0 ;;
        uninstall|remove|4) uninstall_sub; exit 0 ;;
        -h|--help)
            echo "用法: bash domain-sub.sh [enable | sync | status | uninstall]"
            exit 0 ;;
        "") ;;
        *) printf "  ${RED}[错误]${R} 未知参数: %s\n" "$cmd" >&2; exit 1 ;;
    esac

    echo ""
    printf "  ${CYAN}CatEacc${R} ${DIM}· 自有域名 ACME 正规 HTTPS 聚合订阅托管（Caddy）${R}\n"
    echo "=================================================================="
    printf "  ${GREEN}[1]${R} ${WHITE}开启自有域名 HTTPS 订阅托管${R} ${DIM}· 自动申请续期证书 + 24 位随机路径${R}\n"
    printf "  ${GREEN}[2]${R} ${WHITE}同步最新 %s 到订阅链接${R}\n" "$SUB_SRC"
    printf "  ${GREEN}[3]${R} ${WHITE}查看当前订阅链接与状态${R} ${DIM}· 只读${R}\n"
    printf "  ${GREEN}[4]${R} ${WHITE}一键卸载并清理${R}\n"
    echo ""
    local pick=""
    read -rp "  请选择操作 [1-4] (回车默认 1): " pick || { echo "[错误] 未检测到交互输入 (EOF)，已退出。" >&2; exit 1; }
    case "${pick:-1}" in
        1) enable_sub ;;
        2) sync_sub ;;
        3) show_status ;;
        4) uninstall_sub ;;
        *) printf "  ${RED}[错误]${R} 无效选项: %s\n" "$pick"; exit 1 ;;
    esac
}

main "$@"

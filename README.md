<div align="center">

<img src="singbox_banner.svg" alt="CatEacc vps-singbox-runbook Banner" width="100%" />

<br />

[![Release](https://img.shields.io/github/v/release/CatEacc/vps-singbox-runbook?style=flat-square&color=6366f1&label=Release)](https://github.com/CatEacc/vps-singbox-runbook/releases)
[![Stars](https://img.shields.io/github/stars/CatEacc/vps-singbox-runbook?style=flat-square&color=38bdf8&label=Stars)](https://github.com/CatEacc/vps-singbox-runbook/stargazers)
[![sing-box](https://img.shields.io/badge/sing--box-v1.14.8-6366f1?style=flat-square)](https://github.com/SagerNet/sing-box/releases)
[![Memory](https://img.shields.io/badge/Memory-~20MB%20Single%20Binary-10b981?style=flat-square)](#)
[![CI Check](https://github.com/CatEacc/vps-singbox-runbook/actions/workflows/ci.yml/badge.svg)](https://github.com/CatEacc/vps-singbox-runbook/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b?style=flat-square)](LICENSE)
[![Telegram](https://img.shields.io/badge/Telegram-%E7%8C%ABe%2Facc-26A5E4?style=flat-square&logo=telegram&logoColor=white)](https://t.me/CatCryptoMaster)

<p>
  <a href="README_EN.md"><b>English</b></a> ·
  <a href="README_RU.md"><b>Русский</b></a> ·
  <a href="skills/cateacc-singbox/SKILL.md"><b>AI Agent Skill</b></a> ·
  <a href="#小白一键执行七大模式交互菜单单进程极低内存"><b>一键脚本</b></a> ·
  <a href="BEGINNER_GUIDE.md"><b>纯小白 5 分钟图文教程（含 NAT 实拍）</b></a> ·
  <a href="https://github.com/CatEacc/vps-xray-runbook/blob/main/SNI_STATUS.md"><b>每日 SNI 存活看板</b></a> ·
  <a href="#一为什么单独做-sing-box-v1147-零弃用版"><b>v1.14 零弃用语法</b></a> ·
  <a href="#二客户端开箱即用模板clientjson"><b>客户端模板</b></a> ·
  <a href="https://github.com/CatEacc/vps-xray-runbook">Xray 面板/纯内核版</a> ·
  <a href="https://github.com/CatEacc/vps-clash-runbook">Clash 客户端</a> ·
  <a href="https://github.com/CatEacc/vps-linux-tuning">Linux 内核调优</a> ·
  <a href="https://github.com/CatEacc/vps-ip-check">IP 体检与防泄漏规则</a>
</p>

<sub><b>sing-box v1.14.8 零弃用语法无面板单内核全栈脚本</b> — 常驻仅 ~20MB 内存，原生支持同端口 1-50 多客户、第三方 SOCKS5/HTTP 住宅代理按 <code>auth_user</code> 分流、9 大地区非 CF SNI 四重体检、CF 实测优选、Hy2 端口跳跃 + 可选 Salamander 混淆（<code>pinSHA256</code> + SPKI 防 MITM）与 Clash/Mihomo YAML 一键导出</sub>

</div>

<p align="center">
  <a href="BEGINNER_GUIDE.md">
    <img src="cta_guide.svg" alt="5 分钟图文保姆教程 · 开始学习 · BEGINNER_GUIDE.md" width="100%" />
  </a>
</p>

> - **零弃用零警告承诺**：所有服务端与客户端 JSON 均通过官方 `sing-box v1.14.8 check -c` CI 强校验，无面板、无 Docker 冗余开销，启动即稳（注：Xray 专属的 `VLESS Encryption` 请使用兄弟项目 [`vps-xray-runbook`](https://github.com/CatEacc/vps-xray-runbook) 的 `pure.sh`）。
> - **纯开源可审计**：100% 明文脚本，内置 24-bit 真彩交互菜单（支持 `0/q/exit` 随时优雅退出）、主机 `nftables` + 代理路由双层封禁出站 `TCP 25`、按内存分档防 OOM 缓冲与 LXC/Docker 容器容错。

---

## 小白一键执行（七大模式交互菜单，单进程极低内存）

新机以 `root` 执行下方命令，按提示选 `1`～`7`（与 `vps-xray-runbook` 部署方案完全对齐，**无面板常驻仅 ~20MB 内存**，启动前自动执行 `sing-box check` 强校验）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

![CatEacc vps-singbox-runbook 终端菜单](https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox_menu.png)

<details>
<summary><b>进阶快捷：一行无交互极速部署 / 自定义域名与聚合订阅 / 被墙机 Argo 救活</b></summary>

```bash
# 1. 无交互一行极速部署 REALITY（自动测速选本地区最低延迟非 CF SNI）
AUTO_YES=1 MODE=1 PORT=443 bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)

# 2. 导出时用自有域名替换节点 IP，并自动生成 /root/cateacc_sub.txt Base64 聚合订阅文件
NODE_HOST=sub.example.com bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh) 5

# 3. 被墙机 / 纯内网 NAT 机 Cloudflare Argo 隧道零成本救活（免域名临时隧道 / 固定隧道 Token）
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/argo-rescue.sh)

# 4. Cloudflare WARP 免费解锁分流（WireProxy 本机 127.0.0.1:40000 SOCKS5，零失联解锁 AI/流媒体）
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/warp-unlock.sh)

# 5. 自有域名 ACME 正规 HTTPS 聚合订阅托管（Caddy 自动申请续期证书 + 24 位随机防扫路径）
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/domain-sub.sh)
```

</details>

<details>
<summary><b>不会连 SSH？让 AI Agent（Claude Code / Codex / Antigravity）一句话自动帮你配好</b></summary>

本仓库内置标准 AI Skill [`skills/cateacc-singbox/SKILL.md`](skills/cateacc-singbox/SKILL.md)。如果你电脑里装了 Claude Code、Codex 或 Antigravity，直接把下面这段话发给它即可全自动完成部署与验收：

```text
请读取 https://github.com/CatEacc/vps-singbox-runbook 中的 skills/cateacc-singbox/SKILL.md，
帮我在我的 VPS 上部署 sing-box v1.14.8 节点（先向我确认 IP、SSH 端口、认证方式和协议，部署完成后运行 sing-box check 验收并输出订阅链接和 Clash YAML）。
```

</details>

<details>
<summary><b>系统不是 Debian / Ubuntu，或想重装干净系统？（第三方开源一键 DD 指引，仅限 KVM）</b></summary>

若当前 VPS 为 CentOS / AlmaLinux / Rocky 或脏系统，可使用开源社区维护的 [`bin456789/reinstall`](https://github.com/bin456789/reinstall) 一键重装为干净的 **Debian 12**（最推荐）或 **Ubuntu 24.04**：

> **重要提醒**：
> 1. **仅限 KVM / 独立服务器**，LXC / OpenVZ 容器切勿运行 DD 脚本（请直接在商家面板重装系统）。
> 2. **会清空整块硬盘所有数据**，操作前请确认无重要文件。
> 3. 执行 `reboot` 后等待约 5–10 分钟，用 `root` 与你设置的新密码重新登录 SSH，再运行本仓库脚本。

```bash
# 1. 下载重装脚本
curl -O https://raw.githubusercontent.com/bin456789/reinstall/main/reinstall.sh || wget -O reinstall.sh $_

# 2. 重装成 Debian 12（最推荐，把 你的新密码 换成强密码）
bash reinstall.sh debian 12 --password '你的新密码' && reboot

# 或重装成 Ubuntu 24.04
bash reinstall.sh ubuntu 24.04 --password '你的新密码' && reboot
```

</details>

<details>
<summary><b>还没有海外 VPS？自用实测稳定线路参考（搬瓦工 / DMIT，含 AFF 赞助）</b></summary>

如果还没买海外服务器，下面两家是作者长期自用、晚高峰实测稳定的主力机房（绝不推灵车）：

| 商家 | 核心特点 | 适用场景 | 官网直达 |
| :--- | :--- | :--- | :--- |
| **BandwagonHost（搬瓦工）** | 洛杉矶 CN2 GIA 长期稳定，自带 KiwiVM 面板 30 秒重装 Debian 12 | 个人与团队主力节点、中转入口 | [前往搬瓦工](https://bandwagonhost.com/aff.php?aff=86554) |
| **DMIT** | 美西 / 亚太三网顶级直连优化，晚高峰低丢包、抗抖动极强 | 追求极致延迟与晚高峰体验 | [前往 DMIT](https://www.dmit.io/aff.php?aff=27495) |

> **透明说明**：以上链接含推广返佣（AFF），购买价格与直接访问官网完全一致，返佣用于覆盖本开源项目维护与多地区测试机开销；如介意可自行搜索官网购买。

</details>

* **方案 1：`VLESS + REALITY + Vision`**（回车默认 `443` 可自选端口，支持**同端口批量多客户 1-50、自定义命名、已有端口安全追加**；内置 **9 大地区 100% 纯本土 X25519 SNI 自动测速 + 实时四重复检**；支持自建 `SS-2022` 家宽落地及**第三方 SOCKS5 / HTTP 静态住宅代理按 `auth_user` 精准分流**）
* **方案 2：`Cloudflare CDN 优选`**（`VLESS + WS + TLS`，默认 `2053`，内置 6 选 1 实测优选入口并自动输出免改加速链接与二维码）
* **方案 3：`Hysteria 2 + 20000-50000 端口跳跃`**（默认 `UDP 8443`，**单进程原生直通后端家宽**，可选开启火蜥蜴混淆 `obfs: salamander`，伪装域名自动沿用本机 VLESS REALITY SNI 且支持自定义，自签证书默认输出 `insecure=1` + `pinSHA256` 与 SPKI 公钥锁定防 MITM）
* **方案 4：`纯系统底层内核调优模式`**（BBR + FQ、按内存分档网络缓冲区、1GB Swap、禁 MPTCP、默认封出站 TCP 25、Fail2ban、Journald 50M 收敛）
* **只读实用工具**：支持 `[5]` 只读导出全部节点链接、**Clash / Mihomo 单行 YAML** 与 Hy2 公钥指纹、`[6]` **本机家宽 / 商宽 / 机房 IP 与环境快检**、`[7]` **REALITY 优选 SNI 测速与域名四重体检**（亦支持 `bash singbox.sh sni` 直达）

---

## 避坑对照：为什么不建议照搬网上「野生教程 / 模板」？

网上不少拼凑教程把示例配置套壳就当“极简生产方案”，新手照抄往往当天就被蹭流量、爆内存甚至封机。以下是 8 个最常见的致命硬伤与本仓库的生产级做法对照：

| 常见野生教程踩坑点 | 实际后果 | 本仓库生产级做法 |
| :--- | :--- | :--- |
| **1. 公开配置写死 UUID 与 REALITY 私钥** | 照抄启动即成全网开放代理，持私钥者可伪造服务端中间人攻击，蹭流量/滥用直接封机 | 每次部署现场随机生成独立 UUID、shortId 与 X25519 密钥对，绝不复用固定凭证 |
| **2. 512M/1G 小内存硬塞 Docker 跑单进程代理** | Docker 引擎本身仍靠 `systemd` 守护，白吃上百 MB 内存，小鸡高并发极易 OOM 强杀 | 原生单二进制 `systemd` 直跑，常驻仅 **~20MB 内存**，附带崩溃无限自愈与防 OOM 保护 |
| **3. 镜像或脚本写死 `x86_64` 架构** | 在甲骨文（Oracle Cloud）等 ARM64 机器上直接报 `exec format error` 崩溃 | 自动探测 `uname -m`，原生兼容 `amd64` 与 `arm64` 双架构 |
| **4. REALITY SNI 乱偷 `www.icloud.com` 等大厂站** | 国内存在云上贵州/境内 CDN 或路由异常，或误偷 Cloudflare 站点沦为免费反代肉鸡 | 内置 **9 大地区纯本土 X25519 SNI 自动测速 + 选中后四重复检**（`TLS 1.3 + H2` / 非 CF / 无国内 CDN / 大陆可达） |
| **5. 声称「CN2 GIA 等好线路不用开 BBR」** | 跨洋高 BDP 链路上默认 Cubic 遇轻微抖动即腰斩窗口，单流速度远跑不满 | 强制 `fq + bbr` + 关闭空闲慢启动 + 按物理内存三档自适应读写缓冲区 |
| **6. 出站裸奔无路由与 SMTP 防护** | 可被探测内网 `169.254.169.254` 元数据、挂 BT 吃 DMCA 封号、发垃圾邮件拖黑 IP | 路由层默认 `reject` 私网、BT、回国流量与 `TCP 25`，并配主机级 `nftables` 出站 `TCP 25` 封禁 |
| **7. 生产环境常开 `debug` 日志且不轮转** | 极易写爆小硬盘，且留存明文访问记录 | 锁定精简告警日志并强制 `journald 50M` 上限收敛 |
| **8. 客户端规则只写一条 `MATCH,PROXY`** | 国内流量全绕海外，白烧高价流量且易撞服务端防回国规则导致断网 | 附带零泄露 `Fake-IP` 国内外分流与家宽 `detour` 链式出口模板 [`client.json`](client.json) |

---

## 一、为什么单独做 `sing-box v1.14.8` 零弃用版？

`sing-box` 在 **`v1.11` → `v1.14`** 期间进行了大幅架构重构，网上大量旧教程在 `v1.14.8` 上会直接报错或刷屏弃用警告。本仓库所有服务端与客户端 JSON 均已通过官方 **`sing-box v1.14.8 check -c`** 零报错、零警告验收：

| 核心变更点 | 已废弃旧写法（会报错/警告） | 本仓库 `v1.14.8` 规范写法 |
| :--- | :--- | :--- |
| **路由动作** | `"outbound": "block"` / 入站 `"sniff": true` | 显式 **`"action": "sniff"`** / **`"hijack-dns"`** / **`"reject"`** / **`"route"`** |
| **DNS 配置** | `address: "https://..."`（`v1.14` 已彻底移除） | 新版 typed 对象：`{"type": "https", "server": "1.1.1.1"}` / `{"type": "fakeip"}` |
| **规则集下载** | `download_detour`（`v1.14` 起废弃） | 显式定义 `http_clients` 并在 `rule_set` 中引用 `"http_client"` |
| **地理规则** | 旧版 `geoip.dat` / `geosite.dat` | 统一采用官方二进制 **`.srs`** 规则集（`format: "binary"`） |
| **链式中转** | Clash 的 `dialer-proxy` | 服务端与客户端统一使用 **`"detour"`** |

---

## 二、客户端开箱即用模板（[`client.json`](client.json)）

本仓库附带一份已通过 `sing-box v1.14.8 check -c` 校验的完整客户端配置 [`client.json`](client.json)（适配 Apple SFI/SFM、Android SFA、Windows/Linux）：

- **零泄露 `Fake-IP` DNS**：国内域名走 `dns-direct`（阿里 DoH），海外走 `dns-fakeip` + `dns-remote`（CF DoH），`strategy: "ipv4_only"` 杜绝脏 IPv6 污染住宅画像；
- **`detour` 链式中转家宽**：`Residential-ISP-Landing`（SS-2022）通过 `"detour": "🚀 前置优化机"` 经由前置优化机连入，AI（OpenAI / Claude / Gemini）与流媒体（Netflix / TikTok）精准走纯净家宽出口；
- **安全回环监听**：本地混合代理仅监听 `127.0.0.1:7890`，绝不向公网暴露端口。
- **多客户端原生导出**：脚本部署完成后自动输出通用 `vless://` / `hysteria2://` 链接与二维码，同时附带 **Clash / Mihomo 单行配置** 与 **iOS Loon 原生节点配置**（内置 `tls-profile=chrome147` 现代后量子指纹 `X25519MLKEM768`，贴入 `[Proxy]` 即用）。

---

## 三、方案 2：Cloudflare CDN 优选小白配置教学（`VLESS + WS + TLS`）

若你选择了脚本中的 **方案 2（Cloudflare CDN 优选，默认 `2053` 端口）**，跑完脚本后按下面 5 步在 Cloudflare 后台点完即可连通：

1. **添加 DNS 解析并开启小黄云（Proxied）**：
   * 进入 Cloudflare 后台 → **DNS → Records → Add record**：
   * Type 选 **`A`**，Name 填子域（如 `cf`，对应 `cf.example.com`），IPv4 address 填你的 **VPS 真实 IP**，**Proxy status 必须打开橙色云朵（Proxied）**。
2. **设置 SSL/TLS 加密模式（最容易踩坑）**：
   * 进入 **SSL/TLS → Overview**，若当前为新版默认的「自动 SSL/TLS」，点击 **「配置 (Configure) → 自定义 SSL/TLS」** 后将加密模式设为 **`Full`（完全）**。
   * ⚠️ 脚本默认签发自签证书，**切勿选 `Flexible`**（会连不上），也**不要选 `Full (Strict)`**（会报 `526`），除非你自行替换了 `acme.sh` 或 Cloudflare Origin 正规证书。
3. **打开 WebSockets 与检查端口**：
   * 进入 **Network（网络）**，确认 **WebSockets** 为开启状态（本方案采用 `VLESS + WS + TLS`）。
   * Cloudflare 免费版支持代理的 HTTPS 端口：`443`、`2053`（默认）、`2083`、`2087`、`2096`、`8443`；请确认云厂商安全组已放行对应 TCP 端口。
4. **客户端导入与替换优选 IP / 优选域名**：
   * 直接导入脚本输出的 `vless://` 链接即可使用默认 CF 线路；
   * 如需优选提速：**仅把节点里的「地址 (Address / server)」改成优选 IP 或优选域名**，**`Host` 和 `SNI` 必须保持为你的 CF 域名不变**。
5. **常见报错速查**：
   * **`521`**：云厂商安全组未放行 TCP `2053`（或自选端口），或 `sing-box` 未运行；
   * **`522`**：DNS `A` 记录 IP 填错或源站端口不匹配；
   * **`525` / `526`**：Cloudflare SSL/TLS 模式选错，改为 **`Full`** 即可；
   * **导入后连不上**：检查是否误把 `Host` / `SNI` 改成了优选 IP（必须保持为你的域名）。

---

## 四、常用运维命令

```bash
# 校验配置语法（零报错无输出即通过）
sing-box check -c /etc/sing-box/config.json

# 查看服务状态与实时日志
systemctl status sing-box
journalctl -u sing-box -n 50 --no-pager

# 重启生效
systemctl restart sing-box
```

---

> **免责声明**：本项目及脚本仅供 Linux 服务器性能调优、网络协议研究与合规技术学习使用，请遵守当地法律法规。


---

## Star History

<a href="https://www.star-history.com/#CatEacc/vps-singbox-runbook&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=CatEacc/vps-singbox-runbook&type=Date&theme=dark" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=CatEacc/vps-singbox-runbook&type=Date" />
   <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=CatEacc/vps-singbox-runbook&type=Date" width="100%" />
 </picture>
</a>

<div align="center">

<a href="BEGINNER_GUIDE.md"><img src="cta_guide.svg" alt="vps-singbox-runbook · 5 分钟保姆教程 · 开始学习" width="100%" /></a>

<br />

[![Release](https://img.shields.io/github/v/release/CatEacc/vps-singbox-runbook?style=flat-square&color=6366f1&label=Release)](https://github.com/CatEacc/vps-singbox-runbook/releases)
[![Stars](https://img.shields.io/github/stars/CatEacc/vps-singbox-runbook?style=flat-square&color=38bdf8&label=Stars)](https://github.com/CatEacc/vps-singbox-runbook/stargazers)
[![sing-box](https://img.shields.io/badge/sing--box-v1.14.10-6366f1?style=flat-square)](https://github.com/SagerNet/sing-box/releases)
[![Memory](https://img.shields.io/badge/Memory-~20MB%20Single%20Binary-10b981?style=flat-square)](#)
[![CI Check](https://img.shields.io/github/actions/workflow/status/CatEacc/vps-singbox-runbook/ci.yml?style=flat-square&label=CI)](https://github.com/CatEacc/vps-singbox-runbook/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b?style=flat-square)](LICENSE)
[![Telegram](https://img.shields.io/badge/Telegram-%E7%8C%ABe%2Facc-26A5E4?style=flat-square&logo=telegram&logoColor=white)](https://t.me/CatCryptoMaster)
[![原生家宽咨询](https://img.shields.io/badge/%E5%8E%9F%E7%94%9F%E5%AE%B6%E5%AE%BD%E5%92%A8%E8%AF%A2-%40yuanshenSHBot-10b981?style=flat-square&logo=telegram&logoColor=white)](https://t.me/yuanshenSHBot)

<p>
  <b>中文</b> ·
  <a href="README_EN.md"><b>English</b></a> ·
  <a href="README_RU.md"><b>Русский</b></a> ·
  <a href="skills/cateacc-singbox/SKILL.md"><b>AI Agent Skill</b></a> ·
  <a href="BEGINNER_GUIDE.md"><b>5 分钟图文教程（含 NAT 实拍）</b></a> ·
  <a href="https://github.com/CatEacc/vps-xray-runbook/blob/main/SNI_STATUS.md"><b>48 站非 CF 优选 SNI 看板</b></a> ·
  <a href="client.json"><b>client.json</b></a> ·
  <a href="https://cateacc.github.io/"><b>总门户</b></a>
</p>

</div>

<p align="center">
  <strong>无面板 · 无 Docker · 零弃用警告 · 常驻仅 ~20MB</strong>
</p>

**专治 256M–512M 小内存机、LXC/NAT 容器和旧教程满屏弃用警告**——不装面板、不装 Docker，单二进制直跑 **`sing-box v1.14.10`**，常驻内存压到 **~20MB**，启动前自动强校验零警告。支持一行命令装完，也支持丢给 **Claude Code / Codex / Antigravity** 自动代配。

<p align="center">
  <img src="demo_singbox.gif" alt="vps-singbox-runbook 256MB LXC 小鸡一行部署实录" width="90%" />
</p>

---

## 配好之后你有什么

- **极致轻量的独享节点（~20MB 内存）**：单二进制 `systemd` 直跑，兼容 `amd64` / `arm64`（甲骨文 ARM）与 LXC/NAT 小鸡，再也不用担心面板或 Docker 把小内存机器撑爆 OOM。
- **真正零弃用、零警告的 v1.14.10 配置**：服务端和附带的客户端 [`client.json`](client.json) 均通过官方 `sing-box v1.14.10 check -c` CI 强校验，且重启前自动校验、失败自动回滚 `.bak`。
- **防封、防拖黑全默认拉满**：内置 **48 站非 CF 优选 SNI 池**现场并发测速，并支持 **`[5] REALITY 偷自己域名`**（Caddy 自动建站 + Let's Encrypt TLS 1.3 回落 `127.0.0.1:8443` + `nftables` 隔离 8443）；方案 2 内置 **4 个独立 CF IP 段优选**并一次输出 3 条跨段备用链接供本地测速切换；默认双层封出站 `TCP 25`、Fail2Ban 自动加白管理员 SSH IP 防自锁、自签 Hy2 自动算好 `pinSHA256` 与 SPKI 公钥锁定防 MITM。
- **多端导出开箱即用**：自动吐出通用 `vless://` / `hysteria2://` 链接、二维码、Clash/Mihomo 单行 YAML 与 iOS Loon 原生配置（内置 `tls-profile=chrome147` 后量子指纹）；支持同端口 1–50 多客户按 `auth_user` 精准分流第三方住宅代理。

---

## 三步用起来

### 第 1 步：准备一台海外服务器（已有 VPS / 小鸡直接看第 2 步）

Debian 12（最推荐）或 Ubuntu 24.04 均可（支持 KVM、ARM64 及 LXC/NAT）。如果还没买主力服务器，下面两家是我长期自用、晚高峰实测稳定的机房（绝不推灵车）：

<table>
  <thead>
    <tr>
      <th align="center" width="180">推荐机房 / Sponsors</th>
      <th align="left">线路定位与长期实测</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center" valign="middle">
        <a href="https://bandwagonhost.com/aff.php?aff=86554"><strong>BandwagonHost</strong></a><br />
        <sub>搬瓦工</sub>
      </td>
      <td valign="middle">
        洛杉矶 CN2 GIA / CMIN2 长期稳定主力，自带 KiwiVM 控制面板，后台 30 秒一键重装 Debian 12，省心耐用。
      </td>
    </tr>
    <tr>
      <td align="center" valign="middle">
        <a href="https://www.dmit.io/aff.php?aff=27495"><strong>DMIT</strong></a><br />
        <sub>美西 / 亚太优化</sub>
      </td>
      <td valign="middle">
        美西 LAX.Pro / 亚太三网顶级直连优化，晚高峰低丢包、抗抖动极强，追求极致延迟体验首选。
      </td>
    </tr>
    <tr>
      <td align="center" valign="middle">
        <a href="https://t.me/yuanshenSHBot"><strong>LooriHost 原生家宽</strong></a><br />
        <sub>作者自营 · 开箱即用</sub>
      </td>
      <td valign="middle">
        美国 <strong>ATT / Verizon</strong> 与台湾 <strong>HiNet</strong> 纯正双 ISP 住宅落地 + <strong>DMIT CN2 GIA</strong> 双线中转，专治 Claude / ChatGPT / TikTok 风控；懒得自建折腾可直接交付（合租 / 独享按需定制，私信客服 <a href="https://t.me/yuanshenSHBot"><code>@yuanshenSHBot</code></a> 看实测与报价，同步欢迎进 <a href="https://t.me/CatCryptoMaster">TG 频道</a> / <a href="https://t.me/loorigroup">交流群</a>）。
      </td>
    </tr>
  </tbody>
</table>

> 透明说明：以上链接含推广返佣（AFF），购买价格与直接搜官网完全一致，收益用于覆盖本项目维护与多地区实测服务器开销；介意可自行搜索官网购买。｜ [成为赞助商 / 商务合作 (SPONSORSHIP.md)](SPONSORSHIP.md)

---

### 第 2 步：一键部署（按需求选形态）

| 你现在的需求 | 推荐形态 | 一句话说明 |
| :--- | :--- | :--- |
| 日常主力低延迟、256M 小鸡极简常驻 | **方式 A / B（模式 1 REALITY）** | 零弃用语法、常驻 ~20 MB、自动挑 48 站最优非 CF SNI |
| IP 被墙或晚高峰直连丢包卡顿 | **方式 A（模式 2 CF CDN）** | Cloudflare CDN 实测优选 + 可选源站白名单防扫描 |
| 高丢包烂线、UDP 抢带宽 | **方式 A（模式 3 Hy2）** | `20000-50000` 端口跳跃 + 火蜥蜴混淆 + `pinSHA256` |
| 懒得敲命令，手里有 AI 编程工具 | **方式 C：AI Agent Skill** | 装进 Claude Code / Codex / Cursor / Antigravity 自动配 |

#### 方式 A：交互菜单版（推荐，含 7 大模式）

以 `root` 登录服务器后粘贴运行，按提示选择 `1`～`7`（支持 `VLESS REALITY Vision` / `CF CDN 优选` / `Hy2 20000-50000 端口跳跃 + 火蜥蜴混淆` / `纯内核调优` / `只读导出与 SNI 体检`）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

#### 方式 B：一行无交互极速部署 REALITY

零按键全自动测速选本地区最低延迟非 CF 优选 SNI 并输出节点链接：

```bash
AUTO_YES=1 MODE=1 PORT=443 bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

#### 方式 C：不会连 SSH？让 AI Agent 一句话帮你全自动配好

本仓库内置标准 AI Skill [`skills/cateacc-singbox/SKILL.md`](skills/cateacc-singbox/SKILL.md)，支持 **Claude Code / Codex / Cursor / Antigravity** 等主流智能体一键安装：

```bash
npx skills add CatEacc/vps-singbox-runbook
```

也可以直接把下面这段模板发给你的 AI 智能体自动完成部署与验收（密码别直接发在聊天里）：

```text
请读取 https://github.com/CatEacc/vps-singbox-runbook 中的 skills/cateacc-singbox/SKILL.md，
严格按里面的规范帮我部署 sing-box v1.14.10（保持 TCP 25 双层封禁，部署完运行 sing-box check 验收并输出节点链接与 Clash/Loon 配置）：

- 服务器 IP：
- SSH 端口：22（如果不是 22 请改这里）
- 登录方式：SSH 密钥路径 / 或让我交互式输入初始密码（不要在聊天里明文留密码）
- 期望协议：VLESS REALITY Vision（或改为 Hysteria 2 端口跳跃 / CF CDN）
```

<details>
<summary><b>经常配服务器？装成全局 Skill + 以后一句话让 AI 复查服务器健康</b></summary>

```bash
# 一次安装到本机 Claude Code / Codex 全局 Skill
git clone --depth 1 https://github.com/CatEacc/vps-singbox-runbook.git /tmp/cateacc-singbox
mkdir -p ~/.claude/skills ~/.codex/skills
cp -R /tmp/cateacc-singbox/skills/cateacc-singbox ~/.claude/skills/
cp -R /tmp/cateacc-singbox/skills/cateacc-singbox ~/.codex/skills/
```

以后想让 AI 帮自己复查小鸡健康状态，直接发这句：

```text
请用 cateacc-singbox skill 只读检查我的服务器（IP: 你的IP）：运行 sing-box check、查看常驻内存 RSS、出站 TCP 25 封禁状态，先汇总结果告诉我，不要自动改配置。
```

</details>

<details>
<summary><b>进阶快捷：自定义域名聚合订阅 / 被墙机 Argo 救活 / WARP 解锁 / 常用运维命令</b></summary>

```bash
# 1. 导出时用自有域名替换节点 IP，并生成 /root/cateacc_sub.txt Base64 聚合订阅
NODE_HOST=sub.example.com bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh) 5

# 2. 被墙机 / 纯内网 NAT 机 Cloudflare Argo 隧道零成本救活
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/argo-rescue.sh)

# 3. Cloudflare WARP 免费解锁分流（WireProxy 本机 127.0.0.1:40000，零失联解锁 AI/流媒体）
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/warp-unlock.sh)

# 4. 自有域名 ACME 正规 HTTPS 聚合订阅托管（Caddy 自动续期 + 24 位防扫路径）
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/domain-sub.sh)

# 5. 纯只读 REALITY SNI 并发测速与四重体检（不改动本机配置）
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh) sni

# 6. 校验配置语法与查看运行日志
sing-box check -c /etc/sing-box/config.json && systemctl status sing-box --no-pager
```

</details>

---

### 第 3 步：导入客户端并测到 100 分再用

1. **浏览器 10 秒防泄漏自检（推荐）**：连上节点后立刻打开 [**CatEacc 100 分网络防泄漏在线自检 (`cateacc.github.io/check.html`)**](https://cateacc.github.io/check.html)，纯本地实测出口 IP 归属、WebRTC 是否泄露真实 IP、时区/语言一致性与海外连通性，支持一键复制报告或生成 AI 修复提示词。
2. **原生客户端 / Clash / Loon 开箱即用**：原生 sing-box 客户端直接用仓库内置的零泄露模板 [**`client.json`**](client.json)；Clash / Shadowrocket / Loon 粘贴脚本输出配置，搭配 [**`CatEacc/vps-clash-runbook`**](https://github.com/CatEacc/vps-clash-runbook) 防漏规则或运行 `domain-sub.sh` 一键托管正规 HTTPS 订阅。
3. **图文教程与服务器深度体检**：第一次部署或用 NAT 机端口映射看 [**`BEGINNER_GUIDE.md`**](BEGINNER_GUIDE.md)；服务器侧出口与防漏深度审计见 [**`CatEacc/vps-ip-check`**](https://github.com/CatEacc/vps-ip-check)。

---

## 为什么单独做 `sing-box v1.14.10` 零弃用版？

`sing-box` 在 **`v1.11` -> `v1.14`** 期间大幅重构了语法，网上老模板直接跑会满屏报错或弃用警告。本仓库全套配置已严格对齐 `v1.14.10` 新规范：

| 核心变更点 | 已废弃旧写法（会报错/警告） | 本仓库 `v1.14.10` 规范写法 |
| :--- | :--- | :--- |
| **路由动作** | `"outbound": "block"` / 入站 `"sniff": true` | 显式 **`"action": "sniff"`** / **`"hijack-dns"`** / **`"reject"`** / **`"route"`** |
| **DNS 配置** | `address: "https://..."`（`v1.14` 已彻底移除） | 新版 typed 对象：`{"type": "https", "server": "1.1.1.1"}` / `{"type": "fakeip"}` |
| **规则集下载** | `download_detour`（`v1.14` 起废弃） | 显式定义 `http_clients` 并在 `rule_set` 中引用 `"http_client"` |
| **地理规则** | 旧版 `geoip.dat` / `geosite.dat` | 统一采用官方二进制 **`.srs`** 规则集（`format: "binary"`） |
| **链式中转** | Clash 的 `dialer-proxy` | 服务端与客户端统一使用 **`"detour"`**，并支持按 `auth_user` 精准分流 |

<details>
<summary><b>方案 2（Cloudflare CDN 优选 `VLESS + WS + TLS`）后台 5 步配置速查</b></summary>

1. **DNS 记录**：添加 `A` 记录指向 VPS 真实 IP，**开启橙色云朵（Proxied）**；
2. **SSL/TLS 模式**：在 Cloudflare 后台 **SSL/TLS -> Overview** 设为 **`Full`（完全）**（脚本签发自签证书，切勿选 `Flexible` 或 `Full Strict`）；
3. **WebSockets 与端口**：确认 **Network -> WebSockets** 开启；默认端口 `2053`（CF 支持的 HTTPS 回源端口还有 `443/2083/2087/2096/8443`）；
4. **多段优选提速**：脚本已将优选入口错开到 4 个独立 CF IP 段（`104.18.*` / `172.64.*` / `162.159.*` / `104.16.*`），部署完自动吐出 **主选 + 2 条跨段备用链接**，全部导入客户端本地一键测真连接延迟即可（`Host` 和 `SNI` 保持你的 CF 域名不变）；
5. **常见报错**：`521` 查安全组端口/服务状态，`525/526` 把 SSL 改为 `Full`。

</details>

---

## CatEacc 开源全家桶

| 仓库 | 定位 | 适用场景 |
| :--- | :--- | :--- |
| **[vps-singbox-runbook](https://github.com/CatEacc/vps-singbox-runbook)** | sing-box v1.14.10 零弃用无面板脚本（本仓库） | 256M–512M 极低配小鸡、LXC/NAT、原生 Hy2 直通家宽 |
| **[vps-xray-runbook](https://github.com/CatEacc/vps-xray-runbook)** | Xray-core v26 & 3x-ui 全栈一键脚本 | 3x-ui 可视化面板、Alpine OpenRC、后量子 VLESS Encryption |
| **[vps-clash-runbook](https://github.com/CatEacc/vps-clash-runbook)** | Clash / Mihomo / Shadowrocket 防泄露分流模板 | 全平台客户端零泄露 Fake-IP DNS 与家宽链式出口 |
| **[vps-ip-check](https://github.com/CatEacc/vps-ip-check)** | 多库出口纯净度体检与防漏审计 | 验真家宽/商宽/机房属性、中转漏流与 AI 遥测审计 |
| **[vps-linux-tuning](https://github.com/CatEacc/vps-linux-tuning)** | 纯 Linux 底层内核调优与独立 SNI 测速工具 | 仅做 BBR + FQ + 防 OOM 调优，或单跑 `sni-check.sh` 测速 |

---

> **免责声明**：本项目及脚本仅供 Linux 服务器性能调优、网络协议研究与合规技术学习使用，请遵守当地法律法规。

## Star History

<a href="https://www.star-history.com/#CatEacc/vps-singbox-runbook&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=CatEacc/vps-singbox-runbook&type=Date&theme=dark" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=CatEacc/vps-singbox-runbook&type=Date" />
   <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=CatEacc/vps-singbox-runbook&type=Date" width="100%" />
 </picture>
</a>

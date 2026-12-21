# 零基础纯小白 5 分钟 VPS 搭节点图文保姆教程（sing-box 无面板极简版 · 含 IPv4 NAT 端口映射）

> **适合人群**：刚买完 VPS（尤其是 **256MB/512MB 小内存机、LXC 容器或 IPv4 NAT 共享小鸡**）、完全不懂 Linux / 网络协议的新手，想用最省内存（实测仅占 ~29.8MB）的方式 5 分钟搭好稳定节点。  
> **配套脚本**：[`CatEacc/vps-singbox-runbook`](https://github.com/CatEacc/vps-singbox-runbook)（单二进制无面板、`sing-box v1.14.4` 零弃用语法、自动集成 BBR + fq 加速、按内存分档防 OOM 缓冲、主机 `nftables` + 代理路由双层封禁出站 `TCP 25`、9 大地区非 CF SNI 自动测速，**不需要再去网上找任何其他 BBR 脚本叠加**）。  
> **需要网页后台面板？** 本仓库主打无面板极致省内存（天生不装 3x-ui）；如果你想要 3x-ui 可视化网页管理后台，请直接看 [`CatEacc/vps-xray-runbook/BEGINNER_GUIDE.md`](https://github.com/CatEacc/vps-xray-runbook/blob/main/BEGINNER_GUIDE.md)。

---

## 开始前：独立 IP 机 vs IPv4 NAT 机，先把这 3 项抄下来

买完一台海外 VPS（系统推荐 **Debian 12** 或 **Ubuntu 22.04/24.04**）后，去商家后台或开通邮件里找到下面信息：

| 信息 | 独立 IP 机示例 | IPv4 NAT 机示例 | 说明 |
| :--- | :--- | :--- | :--- |
| **VPS 公网 IP** | `1.2.3.4` | `1.2.3.4` | 服务器的公网地址 |
| **SSH 端口** | `22` | `10022` | 独立 IP 默认 `22`；NAT 机看面板「端口映射」里指向内网 `22` 的那个公网端口 |
| **root 密码** | `Abc123456!` | `Abc123456!` | 服务器的管理员密码 |
| **节点端口映射（仅 NAT）** | 不需要 | `公网 30080 -> 内网 80` | NAT 机跑脚本填内网端口，客户端填公网端口 |

![IPv4 NAT 端口映射对应关系图解](docs/images/nat_01_panel.png)

---

## 第 0 步：在自己电脑连上 VPS（SSH 登录）

> **零基础强烈推荐（最不容易输错密码）**：直接下载图形化 SSH 工具 **Termius**（[termius.com](https://termius.com/)）或 **FinalShell**，点「新建主机 / SSH 连接」，把 **IP、SSH 端口、用户名 `root`、密码** 填进输入框后点连接即可（能直接明文粘贴密码，完全不会踩黑框盲打的坑）。

**不想装软件（Windows / Mac 自带终端）**：
- **Windows**：按 `Win + X` -> 点 **「终端」** 或 **「Windows PowerShell」**（Mac 直接打开自带的 **「终端」**）。
- 输入下面这行命令并回车（把 IP 和端口换成你自己的）：

```bash
# 独立 IP 机（默认 22 端口）
ssh root@你的公网IP

# IPv4 NAT 机（把 10022 换成商家面板给的公网 SSH 端口）
ssh -p 10022 root@你的公网IP
```

> **新手最常卡住的 3 个瞬间**：
> 1. 第一次连接会问 `Are you sure you want to continue connecting (yes/no)?`，完整输入 **`yes`** 回车。
> 2. 提示输入 `password:` 时，**屏幕完全不会显示 `*` 号，光标也不会动——这不是键盘坏了！** 从邮件或面板复制密码（注意别多复制空格），在黑框里**只点一次鼠标右键**粘贴后直接按回车（千万别以为没粘进去连点两次右键，连错多次会触发防爆破封掉你本地 IP）。看到 `root@xxx:~#` 就成功了。
> 3. 如果报 **`Connection timed out`**（超时连不上）：
>    - 先把电脑断开 Wi-Fi，改连 **手机 4G/5G 热点** 换个公网 IP 再试（排查是不是刚才密码输错触发了防爆破，或本地宽带连机房抽风）；
>    - 去 [ping.pe](https://ping.pe) 测一下 `你的IP:SSH端口`，如果**海外全绿、国内全红**说明 IP 被墙了，本地开一下代理再连；
>    - **终极兜底**：直接登录主机商控制面板，点 **「VNC / HTML5 Console」** 网页控制台直连服务器，那个不走 SSH 端口肯定能进。

---

## 第 1 步：粘贴 1 行一键命令，按 4 下键全自动建好节点

连上 VPS 看到 `root@xxx:~#` 后，复制下面整行命令粘贴进去，按回车：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

> **重要选型提醒（先看自己的 VPS 线路再选方案）**：
> - **有中国大陆回国优化线路的机子**（如 CN2 GIA / 9929 / CMIN2 / 精品日新）：直接选模式 **`[1]` VLESS + REALITY + Vision**，直连延迟最低、跑满带宽、全客户端通吃。
> - **普通廉价机房（如没有回国优化的美西/欧洲普通线路）**：晚高峰直连 REALITY 容易丢包卡顿，**这是机房本身回国线路问题，不是脚本或协议问题**——这类机器建议直接选模式 **`[2]` Cloudflare CDN 优选** 或模式 **`[3]` Hysteria 2**。

![sing-box v1.2.1 一键脚本在 256MB LXC 实机输出](docs/images/sb_01_menu.png)

1. 主菜单输入 **`1`** 回车（选 `VLESS + REALITY + Vision`，**无需买域名**；若无回国优化或 IP 已墙推荐选 `2`）。
2. 子模式输入 **`1`** 回车（直连/前置节点）。
3. **监听端口**：
   - **独立 IP 机**：直接按**回车**（默认 `443`）。
   - **IPv4 NAT 机**：输入你在商家面板里映射好的**内网端口**（例如上面图里的 **`80`**）。
4. **选择伪装域名（SNI）**：直接按**回车**（默认 `1`，脚本会自动从 9 大地区非 CF 池并发测速 + 选后四重复检，挑出本机最稳最快的域名）。
5. 后面的「节点前缀」「客户数量」「是否绑定后端家宽落地」**全部直接按回车走默认**即可。

等待约 20~30 秒，脚本会自动装好 BBR 内核调优、主机 `nftables` 封禁 TCP 25 与 `sing-box v1.14.4` 服务。

---

## 第 2 步：验收内存占用 + 下载正版客户端导入起飞

部署完成后，终端会打印服务状态、节点链接、Clash YAML 与 `client.json`（实测在 **256MB 内存 LXC 小鸡上仅占 ~29.8 MB 内存**）：

![sing-box 部署完成实机验收输出](docs/images/sb_02_done.png)

> **图中链接为演示假参数（无法连接），请复制你自己终端里打印出来的 `vless://...` 链接。**
> - **独立 IP 机**：直接复制终端输出的 `vless://...` 链接导入客户端即可起飞。
> - **IPv4 NAT 机（最关键 1 步）**：导入客户端后，把链接里的内网端口（如 `:80`）改成商家面板对应的**公网映射端口**（如 `:30080`），保存后连接即可！

### 2.1 下载正版客户端并导入节点（切勿百度搜索防木马）

> **嫌长文麻烦？** 可直接打开自动识别设备的 [30 秒极速上手指南](https://cateacc.github.io/start.html)（含四端红框指引、一键复制防漏规则与 iOS/Android 避坑）。

- **Windows / macOS（推荐 v2rayN）**：
  1. 下载：[v2rayN 官方 Releases](https://github.com/2dust/v2rayN/releases) -> 展开底部 **Assets**，Windows 选 **`v2rayN-windows-64.zip`**（自带运行环境，完整解压后双击 `v2rayN.exe`），Mac M 系列芯片选 **`v2rayN-macos-arm64.dmg`**。
  2. 导入：复制终端里的 `vless://...` 链接 -> 点一下 v2rayN 窗口按 **`Ctrl + V`** -> 选中新节点按**回车**设为活动服务器。
  3. 开启上网：最下面一栏把 **「系统代理」** 改为 **「自动配置系统代理」**（如果桌面软件/命令行也要走代理，再打开底部 **「启用 Tun」**）。

  ![v2rayN 官方下载版本红框指引](docs/images/guide_dl_v2rayn.png)

- **Android 安卓（推荐 v2rayNG）**：
  1. 下载：[v2rayNG 官方 Releases](https://github.com/2dust/v2rayNG/releases) -> 展开 **Assets**，绝大多数安卓手机选 **`v2rayNG_x.x.x_arm64-v8a.apk`**（老机型装不上再选 `universal.apk`）。
  2. 导入并开启：复制链接 -> 点右上角 **`+`** -> 选「从剪贴板导入」-> 点一下新节点选中 -> **点右下角「V」按钮启动**。

  ![v2rayNG 官方下载版本红框指引](docs/images/guide_dl_v2rayng.png)

- **iPhone / iPad（推荐 Shadowrocket 小火箭）**：
  1. App Store 登录**外区 Apple ID** 下载正版 **Shadowrocket**（务必更新到最新版）。
  2. 复制链接后打开小火箭自动提示添加 -> 选中节点 -> 打开顶部连接开关 -> 确认「全局路由」为 **「配置」**。

- **Mihomo / FlClash / Mihomo Party**：
  - 直接复制脚本输出的单行 Clash/Mihomo YAML 节点即可导入；完整防漏分流配置模板见 [`CatEacc/vps-clash-runbook`](https://github.com/CatEacc/vps-clash-runbook)。

### 2.2（强烈推荐）一键导入 AI & 跨境防漏分流规则

免手敲规则，自动屏蔽 QUIC/STUN 防漏真 IP、锁死 Claude / ChatGPT / Gemini / X / Meta / TikTok 走代理、国内流量直连不浪费：

- **v2rayN（Windows / Mac 电脑）**：进 `设置 -> 路由设置 -> 添加 -> 从订阅 Url 中导入规则`（域名解析策略选 `IPIfNonMatch`），直接粘贴下方链接：
  ```text
  https://raw.githubusercontent.com/CatEacc/vps-ip-check/main/rules/v2rayn_ai_antileak.json
  ```
- **v2rayNG（Android 安卓）**：安卓版没有“从 URL 导入规则”按钮，请用手机浏览器打开上方链接 -> **全选复制**全部 JSON -> 打开 v2rayNG -> 左上角 `≡` -> `路由设置` -> 右上角 `⋮` -> 点 **「从剪贴板导入规则」**（域名解析策略选 `IPIfNonMatch`）。
- **Shadowrocket（小火箭）**：进底部 `配置 -> 右上角 +` 粘贴下方链接下载 -> 点一下选中「使用配置」-> 返回首页确保「全局路由」选 **「配置」**：
  ```text
  https://raw.githubusercontent.com/CatEacc/vps-ip-check/main/rules/shadowrocket_ai_antileak.conf
  ```

---

## 第 3 步（选读）：IP 被墙 / 晚高峰卡顿 -> 模式 `[2]` CF 优选 & 模式 `[3]` Hysteria 2

### 3.1 Cloudflare CDN 优选救砖（模式 `[2]` VLESS + WS + TLS）

如果你的 VPS IP 不幸被墙，或直连晚高峰丢包严重，花 10 块钱买一个托管在 Cloudflare 的域名，3 步就能救活：
1. **Cloudflare DNS**：添加 `A` 记录（如 `node`）指向你的 VPS IP，**必须点亮小黄云（Proxied）**。
2. **Cloudflare SSL/TLS -> 概述**：加密模式选 **`Full`（完全）**（千万别选 `Flexible` 或 `Full (Strict)`）。
3. **VPS 跑 `singbox.sh` 选模式 `[2]`**：输入域名 `node.你的域名.com` -> 回源端口回车默认 **`2053`**（CF 免费版 HTTPS 仅支持 `443/2053/2083/2087/2096/8443`）-> 优选入口回车选 **`www.visa.com.hk`**，脚本会直接输出已填好优选入口的最终链接。

> **Cloudflare 铁律**：以后更换其他优选 IP/域名时，**只能改客户端里的「服务器地址（Address）」**，下面的 **SNI 和 Host 必须保持你自己的域名不动**，否则会出现“有延迟但打不开任何网页”。

### 3.2 Hysteria 2 + 端口跳跃 + 可选 Salamander 混淆（模式 `[3]`）

普通廉价线路想靠 UDP 暴力抗丢包跑满带宽：
1. 重新运行 `singbox.sh` 选模式 **`[3]`**（默认监听 `UDP 8443`，与 `TCP 443` 互不冲突；NAT 机需先在商家面板加一条 UDP 端口映射）。
2. 独立 IP 机会自动配置 `nftables` UDP `20000-50000 -> 8443` 端口跳跃（防运营商 UDP 单端口限速断流）。
3. 遇到「是否开启 Salamander（火蜥蜴）混淆」提示时：**默认回车选 `n`（关闭）** 兼容性最好、CPU 占用最低；仅在本地宽带对标准 QUIC 限速严重时输入 `y` 开启，脚本会自动生成高强度混淆密码并拼进 `hysteria2://` 链接和 Clash YAML 中。

---

## 第 4 步：日常维护（忘记链接 / 测 SNI / 看内存）

无需记任何 Linux 命令，随时 SSH 连上 VPS 重跑 `singbox.sh`：
- 选 **`[5] 一键导出所有节点链接 & Hy2 公钥指纹`**（只读、零改动）：随时找回所有 `vless://`、`hysteria2://` 与 Clash YAML。
- 选 **`[6] 本机家宽 / 商宽 / 机房 IP 与环境快检`**（只读）：一键查看 ASN、PTR、类型与基础连通性。
- 选 **`[7] REALITY 优选 SNI 测速与域名四重体检`**（只读）：零改动实测当前机房最快的非 CF 伪装域名。

---

## 第 5 步：小白高频报错 1 分钟对照表

| 遇到的问题 | 最可能原因 | 10 秒解决办法 |
| :--- | :--- | :--- |
| **SSH 连不上，报 `Connection timed out` 或 `Connection closed`** | NAT 机忘加 `-p 公网端口` / 密码输错太多次触发 `fail2ban` 封了自己 IP / IP 被墙 | 核对 NAT 公网 SSH 端口；关掉电脑梯子或切**手机 4G/5G 热点**试连，连上（或进后台 VNC）后跑 `fail2ban-client unban --all` 解封 |
| **NAT 机搭完节点，客户端一直超时连不上** | 导入链接后忘了把内网端口改成公网映射端口 | 在客户端编辑节点，把端口从脚本里的内网端口（如 `80`）改成商家面板里的公网端口（如 `30080`） |
| **直连 VLESS REALITY 晚高峰很卡、丢包严重** | 廉价普通机房没有回国优化线路，属线路问题而非脚本问题 | 改用模式 **`[2]` Cloudflare CDN 优选** 或模式 **`[3]` Hysteria 2** |
| **节点测速有延迟（Ping 通），但所有网页都打不开** | 小火箭版本太老 / 全局路由选错 / CF 端口或 SSL 模式不对 / 换优选时误改了 SNI | 升级客户端到最新版；小火箭全局路由选「配置」；CF 确认 SSL 为 `Full` 且 SNI/Host 仍为自己域名 |
| **Clash / Mihomo 导入 REALITY 节点超时** | 旧版 Mihomo 内核不支持新版后量子握手或配置格式旧 | 升级 Mihomo 内核到最新版，直接复制脚本模式 `[5]` 导出的单行 YAML 节点 |
| **手机流量（4G/5G）能用，家里移动宽带打不开网页** | 移动宽带 IPv6 丢包或 DNS 污染 | 先切客户端「全局模式」验证，并在代理软件设置里**关闭 IPv6** |
| **忘了节点链接怎么找回？** | 关掉终端忘复制了 | SSH 连上 VPS 重跑 `singbox.sh` 选模式 **`[5]`**（只读，零改动）一键重新打印 |
| **跑完这个脚本还需要再装其他 BBR 脚本吗？** | 不需要！ | 脚本已内置原厂 BBR + fq 与按内存分档防 OOM 调优（LXC 容器自动兼容），**切勿叠跑第三方魔改内核/BBR 脚本** |

---

如果这份教程帮到了你，欢迎给项目点个 Star：[`CatEacc/vps-singbox-runbook`](https://github.com/CatEacc/vps-singbox-runbook)。

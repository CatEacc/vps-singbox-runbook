# vps-singbox-runbook

[![Release](https://img.shields.io/github/v/release/CatEacc/vps-singbox-runbook?style=flat-square&label=Release&color=18181b)](https://github.com/CatEacc/vps-singbox-runbook/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/CatEacc/vps-singbox-runbook/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/CatEacc/vps-singbox-runbook/actions)
[![License](https://img.shields.io/github/license/CatEacc/vps-singbox-runbook?style=flat-square&color=555)](LICENSE)
[![Portal](https://img.shields.io/badge/Portal-cateacc.github.io-18181b?style=flat-square)](https://cateacc.github.io/)
[![Telegram](https://img.shields.io/badge/Telegram-Channel-26A5E4?style=flat-square&logo=telegram&logoColor=white)](https://t.me/CatCryptoMaster)
[![English](https://img.shields.io/badge/Docs-EN-2563eb?style=flat-square)](docs/README_EN.md)
[![Russian](https://img.shields.io/badge/Docs-RU-2563eb?style=flat-square)](docs/README_RU.md)

256M 小鸡也能稳跑的 **sing-box v1.14+** 一键搭建脚本，无面板单文件仅占 **~20MB 内存**，买完海外 VPS 粘进终端跑完就能直接拿到独享节点。

> **环境要求**：支持 Debian / Ubuntu / Alpine Linux，需 `root` 权限，支持 `amd64` / `arm64` 架构。

![sing-box 交互菜单实拍](docs/singbox_menu.png)

# 纯新手 3 步直接上网（不用懂技术）

### 第 1 步：复制下面一条命令，粘进 SSH 终端回车

懒人全自动版（粘进去自动选最快伪装域名、配好默认 REALITY 节点，连回车都不用按）：

```bash
AUTO_YES=1 MODE=1 PORT=443 bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

交互菜单版（想自己选 Hysteria 2 / CF 优选 / 多用户分流等 7 大模式，用这条）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

如果你用 `Claude Code` / `Codex` / `Antigravity`，也可以直接让 AI 帮你配：

```bash
npx skills add CatEacc/vps-singbox-runbook
```

> 还没买 VPS？自建机房推荐（含 AFF 官网同价）：[搬瓦工 BandwagonHost（优惠码 `BWHCGLUKKB` 立减 6.77%）](https://bandwagonhost.com/aff.php?aff=86554) · [DMIT 美西 / 亚太三网优化](https://www.dmit.io/aff.php?aff=27495)
>
> 实在看不懂？联系 [@yuanshenSHBot](https://t.me/yuanshenSHBot) 购买优化线路/家宽，或支付 5U（35 人民币）提供技术支持。

### 第 2 步：选菜单版的话，全程一路按回车就行

- 菜单弹出后，**看不懂的选项一律直接按回车用默认值**，脚本会自动给你的机器测速挑选最稳的非 CF 伪装域名并完成防封配置。
- 普通直连自用，遇到“绑定后端家宽/住宅代理”等进阶提问时直接回车跳过，不要乱输 `y`。

### 第 3 步：屏幕弹出 `vless://` 链接和二维码 = 已经搭好了

- **弹出二维码不是报错！** 这代表你的 VPS 节点已经安装成功并正在运行。
- 复制整条 `vless://...` 链接（或直接用手机扫码），打开 [**30 秒四端极速上手页（自动识别 Win / Mac / iPhone / Android）**](https://cateacc.github.io/start.html)，照着红框下载正版客户端（`v2rayN` / `FlClash` / `Shadowrocket`）粘贴进去就能上网。
- **重要避坑**：**不要去百度或第三方下载站搜客户端**（容易下到缺运行库报错或夹带私货的套壳魔改包），客户端一律从上面指南里的 GitHub 官方链接下载。

# 核心特点

- **轻量零弃用**：遵循 `sing-box v1.14+` 新版配置规范，不装面板和数据库，常驻内存约 20MB，256M / 512M / LXC / NAT 小鸡都能稳跑。
- **三大主力协议一键配齐**：默认 `VLESS-REALITY Vision`、支持 `Hysteria 2`（`20000-50000` 端口跳跃 + 可选火蜥蜴混淆 + `pinSHA256` 指纹锁）与 `CF CDN` 四段企业 IP 优选。
- **内置 48 站非 CF 优选 SNI**：9 大地区自动测速 + 四重验真，支持随时只读重测换域名，不偷烂域名与国内 CDN。
- **默认安全与防 OOM**：双层封禁出站 `TCP 25` 并拦截 BT，按物理内存分档配置 `BBR + fq`，100% 明文 Shell + Python 可审计。
- **救砖与多用户分流**：支持同端口 1-50 多用户住宅代理分流、`Argo` 救活、`WARP` 免费解锁与自有域名 Caddy HTTPS 订阅。
- **全端输出与 AI 代配**：一键导出通用链接 / 二维码 / Clash YAML / Loon 配置，支持 `Claude Code` / `Codex` AI Agent Skill 一句话部署。

# 文档与运维手册

- **256M 小鸡纯小白图文教程**：[GitHub Wiki 逐屏保姆教程（含 NAT 端口映射）](https://github.com/CatEacc/vps-singbox-runbook/wiki)
- **手动运维与避坑手册**：[sing-box v1.14+ 生产运维手册](docs/MANUAL_RUNBOOK.md)（零弃用铁律 / 256M 调优 / 双层封 25 / 客户端排障）
- **30 秒四端极速上手页**：[自动识别 Win / Mac / iPhone / Android 照红框点](https://cateacc.github.io/start.html)
- **在线工具与门户**：[100 分网络防泄漏在线自检](https://cateacc.github.io/check.html) · [开源总门户](https://cateacc.github.io/)
- **姊妹仓库（Xray + 3x-ui 面板版）**：[vps-xray-runbook（Xray-core + 3x-ui 双路线一键脚本）](https://github.com/CatEacc/vps-xray-runbook)
- **多语言文档**：[English](docs/README_EN.md) · [Русский](docs/README_RU.md)
- **原生双 ISP 家宽**：美国 ATT / Verizon / 台湾 HiNet 合租或独享按需定制，私信看实测与报价 https://t.me/yuanshenSHBot

# 帮助

```text
常用模式与独立子脚本:

  MODE=1                        VLESS REALITY Vision (自动测速 48 站非 CF SNI)
  MODE=2                        Cloudflare CDN 优选模式
  MODE=3                        Hysteria 2 (20000-50000 端口跳跃 + 火蜥蜴混淆)
  scripts/argo-rescue.sh        被墙机 / NAT 机 Cloudflare Argo 救活
  scripts/warp-unlock.sh        Cloudflare WARP 免费解锁 (127.0.0.1:40000)
  scripts/domain-sub.sh         自有域名 ACME HTTPS 聚合订阅托管

AI Agent Skill:
  npx skills add CatEacc/vps-singbox-runbook
```

# 社区与许可

- **问题反馈**：[提交 GitHub Issue](https://github.com/CatEacc/vps-singbox-runbook/issues)
- **Telegram**：[公告频道](https://t.me/CatCryptoMaster) · [交流群组](https://t.me/loorigroup)
- **开源协议**：本项目基于 [MIT License](LICENSE) 开源。

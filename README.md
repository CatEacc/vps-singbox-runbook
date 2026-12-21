# 介绍

256M 小鸡专用 **sing-box v1.14+** 极简一键部署与管理脚本，无面板单二进制仅占 **~20MB 内存**，全程零弃用语法。

![sing-box 交互菜单实拍](docs/singbox_menu.png)

# 安装

交互菜单版（推荐，含 7 大模式）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

一行无交互极速部署 REALITY：

```bash
AUTO_YES=1 MODE=1 PORT=443 bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

AI Agent 一句话代配（支持 `Claude Code` / `Codex` / `Antigravity`）：

```bash
npx skills add CatEacc/vps-singbox-runbook
```

# 核心特点

- **极致轻量零弃用**：严守 `sing-box v1.14+` 新版配置规范，不装面板与数据库，常驻内存 ~20MB，256M / 512M / LXC / NAT 小鸡稳跑。
- **三大主力协议一键配齐**：默认 `VLESS-REALITY Vision`、支持 `Hysteria 2`（`20000-50000` 端口跳跃 + 可选火蜥蜴混淆 + `pinSHA256` 指纹锁）与 `CF CDN` 四段企业 IP 优选。
- **内置 48 站非 CF 优选 SNI**：9 大地区自动测速 + 四重验真，支持随时只读重测换域名，不偷烂域名与国内 CDN。
- **生产级安全与防 OOM**：默认双层封禁出站 `TCP 25`、拦截 BT、按物理内存分档 `BBR + fq` 调优，100% 明文 Shell + Python 可审计。
- **救砖与多用户分流**：支持同端口 1-50 多用户住宅代理分流、`Argo` 救活、`WARP` 免费解锁与自有域名 Caddy HTTPS 订阅。
- **全端输出与 AI 代配**：一键导出通用链接 / 二维码 / Clash YAML / Loon 配置，支持 `Claude Code` / `Codex` AI Agent Skill 一句话部署。

# 文档与运维手册

- **256M 小鸡纯小白图文教程**：[GitHub Wiki 逐屏保姆教程（含 NAT 端口映射）](https://github.com/CatEacc/vps-singbox-runbook/wiki)
- **手动运维与避坑手册**：[sing-box v1.14+ 生产运维手册](docs/MANUAL_RUNBOOK.md)（零弃用铁律 / 256M 调优 / 双层封 25 / 客户端排障）
- **30 秒四端极速上手页**：[自动识别 Win / Mac / iPhone / Android 照红框点](https://cateacc.github.io/start.html)
- **在线工具与门户**：[100 分网络防泄漏在线自检](https://cateacc.github.io/check.html) · [开源总门户](https://cateacc.github.io/)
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

自建机房参考 (含 AFF 官网同价):
  BandwagonHost (搬瓦工): https://bandwagonhost.com/aff.php?aff=86554
  DMIT (美西/亚太优化):   https://www.dmit.io/aff.php?aff=27495

反馈问题: https://github.com/CatEacc/vps-singbox-runbook/issues
频道 / 群: https://t.me/CatCryptoMaster · https://t.me/loorigroup
```

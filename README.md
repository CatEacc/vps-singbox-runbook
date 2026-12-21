# 介绍

最好用的 sing-box 一键安装脚本 & 管理脚本，支持 REALITY、Hysteria2 端口跳跃，仅占 20MB 内存

# 特点

- 快速安装 (15 秒完成)
- 无敌好用
- 零学习成本
- 简化所有流程
- 零弃用语法 (sing-box v1.14+)
- 无面板单二进制仅占 20MB 内存
- 256M / 512M / LXC / NAT 小鸡友好
- 自动化 TLS (Caddy 自有域名订阅)
- 屏蔽 BT
- 默认双层封禁出站 TCP 25
- 纯明文 Shell + Python 可审计
- 支持所有主流防封协议
- 一键添加 VLESS-REALITY Vision (默认)
- 一键添加 Hysteria 2 (20000-50000 端口跳跃 + 火蜥蜴混淆)
- 一键添加 CF CDN 四段企业 IP 优选
- 一键添加同端口 1-50 多用户住宅代理分流
- 一键自动生成 pinSHA256 证书指纹锁定
- 一键启用 BBR + fq 与小内存防 OOM
- 一键更改伪装域名 (内置 48 站非 CF 优选 SNI)
- 一键被墙机 Argo 救活 / WARP 免费解锁
- 一键生成自有域名 HTTPS 订阅
- 一键输出通用链接 / 二维码 / Clash YAML / Loon 配置
- 支持 Claude Code / Codex 一键自动部署
- 还有更多...

# 设计理念

设计理念为：**极致轻量、零弃用报错、小鸡不炸内存**

sing-box 版本迭代快，很多老脚本一更新就语法报错跑不起来。

本脚本全程紧跟新版零弃用配置规范，不装面板和数据库，常驻内存压到 ~20MB，一台 256M 小鸡也能稳跑 REALITY、Hy2 端口跳跃与多用户住宅代理分流。

# 文档

门户与在线防漏自检：https://cateacc.github.io/

256M NAT 图文教程：[GitHub Wiki 256M 小鸡保姆教程](https://github.com/CatEacc/vps-singbox-runbook/wiki) · [docs/BEGINNER_GUIDE.md](docs/BEGINNER_GUIDE.md) · [手动运维手册](docs/MANUAL_RUNBOOK.md) · [English](docs/README_EN.md) · [Русский](docs/README_RU.md)

原生双 ISP 家宽（美国 ATT / Verizon / 台湾 HiNet，合租/独享按需定制，私信看实测与报价）：https://t.me/yuanshenSHBot

# 安装

交互菜单版（推荐，含 7 大模式）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

一行无交互极速部署 REALITY：

```bash
AUTO_YES=1 MODE=1 PORT=443 bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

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

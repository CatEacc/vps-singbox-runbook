# 介绍

超轻量的 sing-box 一键安装与管理脚本（~20MB）；支持 REALITY、Hysteria2 端口跳跃、CF 优选、多用户住宅分流与 LXC 小鸡

# 特点

- 15 秒快速安装
- 零弃用语法 (sing-box v1.14)
- 无面板单二进制仅占 20MB
- 256M / 512M / LXC / NAT 小鸡友好
- 内置 48 站非 CF 优选 SNI
- 支持 VLESS-REALITY Vision
- 支持 Hysteria 2 端口跳跃 + 火蜥蜴混淆
- 支持 CF CDN 四段企业 IP 优选
- 支持同端口 1-50 多用户分流住宅代理
- 自动生成 pinSHA256 指纹锁定
- 自动启用 BBR + fq 与小内存防 OOM
- 双层默认封禁出站 TCP 25
- 支持被墙机 Argo 救活
- 支持 WARP 免费解锁
- 支持自有域名 HTTPS 订阅
- 输出通用链接 / 二维码 / Clash YAML / Loon 配置
- 支持 Claude Code / Codex 一键自动部署

# 设计理念

设计理念为：**极致轻量、零弃用报错、小鸡不炸内存**

sing-box 版本迭代快，很多老脚本一更新就语法报错跑不起来。

本脚本全程紧跟新版零弃用配置规范，不装面板和数据库，常驻内存压到 ~20MB，一台 256M 小鸡也能稳跑 REALITY、Hy2 端口跳跃与多用户住宅代理分流。

# 文档

门户与在线防漏自检：https://cateacc.github.io/

256M NAT 图文教程：[BEGINNER_GUIDE.md](BEGINNER_GUIDE.md) · [English](README_EN.md) · [Русский](README_RU.md)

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
  argo-rescue.sh                被墙机 / NAT 机 Cloudflare Argo 救活
  warp-unlock.sh                Cloudflare WARP 免费解锁 (127.0.0.1:40000)
  domain-sub.sh                 自有域名 ACME HTTPS 聚合订阅托管

AI Agent Skill:
  npx skills add CatEacc/vps-singbox-runbook

自建机房参考 (含 AFF 官网同价):
  BandwagonHost (搬瓦工): https://bandwagonhost.com/aff.php?aff=86554
  DMIT (美西/亚太优化):   https://www.dmit.io/aff.php?aff=27495

反馈问题: https://github.com/CatEacc/vps-singbox-runbook/issues
频道 / 群: https://t.me/CatCryptoMaster · https://t.me/loorigroup
```

# sing-box v1.14+ 手动运维与避坑手册（256M 小鸡 / NAT / 多协议共存）

> 本文档为 [`CatEacc/vps-singbox-runbook`](https://github.com/CatEacc/vps-singbox-runbook) 的脱敏实战运维手册，适合希望理解底层配置、排查异常或在 256M/512M 低配 LXC/NAT 容器中手工维护 sing-box 的用户。
> 新手一键部署请直接运行 `singbox.sh` 或阅读 [docs/BEGINNER_GUIDE.md](BEGINNER_GUIDE.md)。

---

## 一、sing-box v1.14+ 零弃用语法铁律

sing-box 大版本迭代快，直接照搬 1.8 ~ 1.10 旧教程的 JSON 往往会在 v1.14+ 直接启动失败或刷屏 deprecation 警告：

1. **嗅探与协议拦截迁移至 `route.rules` action**：
   - 不再在 `inbound` 中写 `sniff: true`，改为在 `route.rules` 顶部使用 `{"action": "sniff"}`；
   - 拦截 BT / TCP 25 / 私网回国统一使用 `{"action": "reject"}`，不再引用旧版 `block` 出站。
2. **禁止在 `http_clients` 中写 `"detour": "direct"`**：
   - `sing-box check -c` 静态校验会放行该写法，但实际运行时直接崩溃并报错 `detour to an empty direct outbound makes no sense`；直连场景直接省略 `detour` 字段即可。
3. **规则集优先使用 `.srs` 二进制格式**：
   - 低配 256M/512M VPS 避免加载完整体积的文本/旧版 GeoDB，使用官方 `.srs` 规则集可将常驻内存稳定控制在 **~20 MB** 左右。
4. **改配置前先跑校验**：
   ```bash
   sing-box check -c /etc/sing-box/config.json && systemctl restart sing-box
   ```

---

## 二、256M / 512M 小鸡与 LXC / NAT 容器调优避坑

1. **按内存分档设置 TCP 缓冲，严防 OOM**：
   - `<= 700MB` 小鸡切勿照搬大内存 64MB/128MB 缓冲模板，脚本按内存分档自动将 `rmem_max` / `wmem_max` 控制在 `16MB`（极低配 256M/512M 如需更保守可手工调至 `4MB ~ 8MB`），开启 `BBR + fq` 拥塞控制，并关闭 `net.mptcp.enabled = 0`。
2. **极小硬盘（2G/3G）防写满**：
   - 根分区剩余空间 `< 1500MB` 时跳过创建 1GB `/swapfile`，避免直接把磁盘打满导致 `apt` / `curl` 失败；同时将 `systemd-journald` 日志上限锁死在 `50M ~ 100M`。
3. **LXC / 容器只读文件处理**：
   - 容器中 `/etc/resolv.conf`、`/etc/gai.conf` 等常见为 bind-mount，直接 `sed -i` 会报 `Device or resource busy`；修改时应先写入临时文件再 `cat tmp > target` 覆盖内容。
4. **IPv4 NAT 共享机导入必改端口**：
   - 脚本按容器内网端口（如 `80` / `443` / `8443`）生成分享链接；导入客户端后必须把链接中的端口改为商家 NAT 面板映射的**公网外部端口**。

---

## 三、双层封禁出站 TCP 25（防发信滥用停机）

无论中转机还是落地机，默认应从主机防火墙与代理路由两层拦截明文出站 `TCP 25`（保留 `465` / `587` / `993` 正常加密邮件）：

1. **主机层（独立 `nftables` 表，不清空其他表，并配 systemd 开机持久化）**：
   ```bash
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
   cat << 'EOF' > /etc/systemd/system/smtp-guard.service
   [Unit]
   Description=Block Outbound Plaintext SMTP (TCP 25)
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
   systemctl daemon-reload && systemctl enable --now smtp-guard.service
   ```
2. **sing-box 路由层**：
   在 `route.rules` 中置于出站规则之前：
   ```json
   { "port": [25], "action": "reject" }
   ```

---

## 四、REALITY SNI 选站红线与 Hysteria 2 端口跳跃

1. **REALITY SNI 选站红线**：
   - 严禁选国内有 CDN 节点的域名（如 `dl.google.com`、`www.microsoft.com`、`www.apple.com`）；
   - 严禁选套 Cloudflare CDN 的域名（会被全网扫成免费 CF 反代节点）；
   - 优先选与 VPS 同地区、满足 `TLSv1.3 + ALPN h2 + X25519 + 非 CF + 非 301/302 跳转` 的目标站，可随时运行 `singbox.sh` 选菜单 `[7]` 纯只读测速筛域名。
2. **Hysteria 2 自签证书与端口跳跃三要素**：
   - 客户端链接必须同时带 `insecure=1` + `pinSHA256=<指纹>`（防中间人同时兼容自签证书）+ `mport=20000-50000`（防止单 UDP 端口跑大流量触发运营商 UDP QoS 假死）；
   - **火蜥蜴混淆（`obfs: salamander`）**：默认保持关闭（标准 HTTP/3 QUIC 兼容性最好、CPU 最低），仅在明确遭遇 QUIC 特征阻断的网络环境下按需开启；
   - **同机多协议共存**：TCP 443 跑 REALITY、UDP 8443 跑 Hysteria 2 + `20000-50000 -> 8443` 端口跳跃，避免同机 TCP/UDP 443 返回不同证书。

---

## 五、客户端防漏与高频排障

| 现象 / 场景 | 常见根因 | 解决方式 |
| :--- | :--- | :--- |
| **Mihomo / FlClash 连 REALITY 超时** | 新版后量子 SNI 需显式开启 ML-KEM-768 | 在节点 `reality-opts:` 下添加 `support-x25519mlkem768: true` |
| **iOS 小火箭测速通但打不开网页** | 版本过老不兼容新版握手，或全局路由选错 | App Store 升至最新版；中转测速方法选 `Connect`，全局路由选「配置」 |
| **v2rayN 导入自定义防漏规则国内变慢** | 规则末尾误加 `port: 0-65535` 截胡了 `IPIfNonMatch` 第二轮 `geoip:cn` | 移除末尾 `0-65535`，依靠默认首出站 `proxy` 兜底；私网直连含 `100.64.0.0/10` 并置于 QUIC 拦截之前 |
| **Mac 版 v2rayN 切规则报 `geoip.dat` 缺失** | Mac 初装默认未拉取 Geo 文件 | 先切「V4-全局」连通 -> 顶部「帮助 -> 检查更新」拉取 `GeoFiles` -> 切回防漏规则并重启服务 |
| **手机端自检提示 WebRTC / DNS 泄露** | STUN 探测、Safari iCloud 专用代理或安卓私人 DNS 绕过代理 | iOS 小火箭 `设置 -> UDP` 开 **禁用 STUN**，Safari 关 `iCloud 专用代理`；安卓关系统 **私人 DNS**，节点无 IPv6 时关客户端 IPv6 路由 |
| **双栈 VPS 访问 AI 触发风控** | 廉价机房 IPv6 段风控高或默认优先走 IPv6 出口 | 服务端出站设为 IPv4 优先，客户端日常默认仅用 IPv4 入口 |

---

## 六、常用只读验收命令与配套工具

```bash
# 5 秒健康检查：服务状态、内存占用与端口监听
systemctl is-active sing-box && ps -o pid,rss,cmd -C sing-box && ss -tulpn | grep sing-box
```

- 四端 30 秒极速上手页：https://cateacc.github.io/start.html
- 100 分网页防漏在线自检：https://cateacc.github.io/check.html
- 家宽多库验真与四端防漏规则：[`CatEacc/vps-ip-check`](https://github.com/CatEacc/vps-ip-check)
- AI 多号隔离与 Docker 物理断网锁：[`CatEacc/ZeroLeak`](https://github.com/CatEacc/ZeroLeak)

---

> **免责声明**：本项目及文档仅供 Linux 服务器性能调优、网络协议研究与合规技术学习使用，请遵守当地法律法规。

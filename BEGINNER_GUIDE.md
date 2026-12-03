# 零基础纯小白 5 分钟 VPS 搭节点图文保姆教程（sing-box 无面板极简版 · 含 IPv4 NAT 端口映射实拍）

> **适合人群**：刚买完 256MB/512MB 小内存 VPS、LXC 容器或 **3 元/月 IPv4 NAT 共享小鸡**，想用最省内存（仅占 ~30MB）的方式 5 分钟搭好稳定节点的新手。  
> **配套脚本**：[`CatEacc/vps-singbox-runbook`](https://github.com/CatEacc/vps-singbox-runbook)（单二进制无面板、`sing-box v1.14.4` 零弃用语法、自动集成 BBR + 防 OOM 缓冲 + 双层封禁 TCP 25 + 9 大地区非 CF SNI 测速）。

---

## 开始前：独立 IP 机 vs IPv4 NAT 机，先把这 3 项抄下来

买完 VPS 后，去商家控制面板抄下登录信息：

- **常规独立 IPv4 VPS**：公网 IP、SSH 端口（一般为 `22`）、`root` 密码。
- **IPv4 NAT 共享小鸡（如 256MB LXC 冰岛/香港/新加坡 NAT）**：额外多看一眼面板里的 **「端口映射」**（下图以 Debian 12 LXC 256MB NAT 机真机面板脱敏实拍为例）：

![IPv4 NAT 面板 SSH 端口与节点端口映射实拍指引](docs/images/nat_01_panel.png)

> **NAT 机器最核心的一句话（看懂这句就不踩坑）**：
> - 商家面板里 **`公网 12856 -> 内网 22`**：代表你用电脑 SSH 连这台机时，端口要填 **`12856`**（不是 22）。
> - 商家面板里 **`公网 35543 -> 内网 80`**：代表你在 VPS 上跑脚本时，监听端口填内网 **`80`**；导出的链接填进手机/电脑客户端时，把端口改成公网 **`35543`**！

---

## 第 0 步：在自己电脑 SSH 连上 VPS

- **推荐图形化工具**：下载 **Termius**（[termius.com](https://termius.com/)）或 **FinalShell**，填好公网 IP、SSH 端口（独立 IP 默认 `22`，NAT 机填面板给的公网 SSH 端口如 `12856`）、用户名 `root` 和密码，点连接。
- **Windows / Mac 自带终端**：打开终端输入下方命令（把端口和 IP 换成你的）：

```bash
# 独立 IP 机（默认 22 端口）
ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o GSSAPIAuthentication=no root@你的IP

# IPv4 NAT 机（示例：公网 SSH 端口 12856）
ssh -o ConnectTimeout=15 -o ServerAliveInterval=15 -o GSSAPIAuthentication=no -p 12856 root@你的IP
```

> 首次连接提示 `(yes/no)` 输入 **`yes`** 回车；输入密码时屏幕**不会显示星号**，鼠标右键粘贴一次直接回车即可。

---

## 第 1 步：粘贴 1 行一键命令，按 4 下键全自动建好节点

看到 `root@xxx:~#` 后，粘贴下面整行命令回车：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

脚本会自动识别系统、内存与 LXC 容器环境，照着红框按即可：

![sing-box v1.2.1 一键脚本在 256MB LXC NAT 机实跑菜单](docs/images/sb_01_menu.png)

1. 主菜单输入 **`1`** 回车（选 `VLESS + REALITY + Vision`，全客户端通吃，无需域名）。
2. 子模式输入 **`1`** 回车（直连/前置节点）。
3. **监听端口**：
   - 独立 IP 机：直接按**回车**（默认 `443`）。
   - IPv4 NAT 机：输入你在商家面板里映射好的**内网端口**（例如上面截图里的 **`80`**）。
4. **选择伪装域名（SNI）**：直接按**回车**（默认 `1`，脚本自动从 9 大地区非 CF 池测速挑最快域名）。
5. 节点命名、客户数量、是否中转家宽全部直接按**回车**走默认。

---

## 第 2 步：验收内存占用 + 导入客户端（NAT 机记得改公网端口！）

约 20~30 秒后部署完成，实测在 **256MB 内存 LXC 小鸡上仅占 ~29.8 MB 内存**：

![sing-box 部署完成验收与 NAT 公网端口修改指引](docs/images/sb_02_done.png)

> **所有示例链接均为演示假参数（无法连接），请复制你自己终端里打印出来的 `vless://...` 链接！**

- **独立 IP 机**：直接复制终端输出的 `vless://...` 链接导入客户端即可起飞。
- **IPv4 NAT 机（必做 1 步）**：把链接导入客户端（或粘贴到记事本）后，把 `@你的IP:80?` 里的内网端口 **`80`** 改成面板对应的公网端口 **`35543`**（即 `@你的IP:35543?`），保存后连接即可！

### 客户端官方下载地址（切勿百度搜索防木马）

- **Windows / macOS（v2rayN）**：[github.com/2dust/v2rayN/releases](https://github.com/2dust/v2rayN/releases)（Win 选 `v2rayN-windows-64.zip`，Mac M 芯片选 `v2rayN-macos-arm64.dmg`）-> 复制链接在软件窗口按 `Ctrl + V` -> 底部开启「自动配置系统代理」。
- **Android（v2rayNG）**：[github.com/2dust/v2rayNG/releases](https://github.com/2dust/v2rayNG/releases)（选 `arm64-v8a.apk`）-> 右上角 `+` 从剪贴板导入 -> 点右下角 `V` 启动。
- **iPhone / iPad（Shadowrocket）**：外区 App Store 下载最新版小火箭 -> 复制链接打开自动导入 -> 开启顶部开关。
- **Clash Verge Rev / Mihomo**：直接复制脚本输出的 Clash YAML 节点，配套防漏分流规则见 [`CatEacc/vps-clash-runbook`](https://github.com/CatEacc/vps-clash-runbook) 与 [`CatEacc/vps-ip-check`](https://github.com/CatEacc/vps-ip-check)。

---

## 第 3 步：忘记链接或想加 Hysteria 2 怎么办？

重新 SSH 连上 VPS，再运行同一行 `singbox.sh`：
- 选 **`[5] 一键导出所有节点链接 & Hy2 公钥指纹`**（只读，零改动），随时找回全部节点链接与 Clash YAML。
- 选 **`[3] Hysteria 2 + 端口跳跃`** 可一键追加 UDP 高速抗丢包节点（NAT 机需先在商家面板添加一条 UDP 端口映射）。

---

如果这份教程帮到了你，欢迎给项目点个 Star：[`CatEacc/vps-singbox-runbook`](https://github.com/CatEacc/vps-singbox-runbook)。

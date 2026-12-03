# 零基础纯小白 5 分钟 VPS 搭节点图文保姆教程（sing-box 无面板极简版 · 含 IPv4 NAT 端口映射）

> **适合人群**：刚买完 256MB/512MB 小内存 VPS、LXC 容器或 IPv4 NAT 共享小鸡，想用最省内存（实测仅占 ~29.8MB）的方式 5 分钟搭好稳定节点的新手。  
> **说明**：`vps-singbox-runbook` 是**无面板纯单内核版**（天生没有 3x-ui 网页后台，所以极致省内存）；如果你需要 3x-ui 可视化网页管理面板，请看 [`CatEacc/vps-xray-runbook/BEGINNER_GUIDE.md`](https://github.com/CatEacc/vps-xray-runbook/blob/main/BEGINNER_GUIDE.md)。

---

## 开始前：独立 IP 机 vs IPv4 NAT 机，先把这 3 项抄下来

- **常规独立 IPv4 VPS**：公网 IP、SSH 端口（一般为 `22`）、`root` 密码。
- **IPv4 NAT 共享小鸡**：额外多看一眼商家面板里的 **「端口映射」**，弄懂下面两对端口即可：

![IPv4 NAT 端口映射对应关系图解](docs/images/nat_01_panel.png)

---

## 第 0 步：在自己电脑 SSH 连上 VPS

- **推荐图形化工具**：下载 **Termius**（[termius.com](https://termius.com/)）或 **FinalShell**，填好公网 IP、SSH 端口（独立 IP 填 `22`，NAT 机填商家面板给的公网 SSH 端口）、用户名 `root` 和密码，点连接。
- **Windows / Mac 自带终端**：打开终端输入下面这行回车（把 IP 和端口换成你自己的）：

```bash
# 独立 IP 机（默认 22 端口）
ssh root@你的公网IP

# IPv4 NAT 机（把 10022 换成你面板给的公网 SSH 端口）
ssh -p 10022 root@你的公网IP
```

> 首次连接提示 `(yes/no)` 输入 **`yes`** 回车；输入密码时屏幕**不会显示星号**，鼠标右键粘贴一次直接回车即可。

---

## 第 1 步：粘贴 1 行一键命令，按 4 下键全自动建好节点

看到 `root@xxx:~#` 后，粘贴下面整行命令回车：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

![sing-box v1.2.1 一键脚本在 256MB LXC 实机输出](docs/images/sb_01_menu.png)

1. 主菜单输入 **`1`** 回车（选 `VLESS + REALITY + Vision`，全客户端通吃，无需域名）。
2. 子模式输入 **`1`** 回车（直连/前置节点）。
3. **监听端口**：
   - 独立 IP 机：直接按**回车**（默认 `443`）。
   - IPv4 NAT 机：输入你在商家面板里映射好的**内网端口**（例如上面图里的 **`80`**）。
4. **选择伪装域名（SNI）**：直接按**回车**（默认 `1`，脚本自动从 9 大地区非 CF 池测速挑最快域名）。
5. 节点命名、客户数量、是否中转家宽全部直接按**回车**走默认。

---

## 第 2 步：验收内存占用 + 导入客户端（NAT 机记得改公网端口）

约 20~30 秒后部署完成，实测在 **256MB 内存 LXC 小鸡上仅占 ~29.8 MB 内存**：

![sing-box 部署完成实机验收输出](docs/images/sb_02_done.png)

> **图中链接为演示假参数（无法连接），请复制你自己终端里打印出来的 `vless://...` 链接。**

- **独立 IP 机**：直接复制终端输出的 `vless://...` 链接导入客户端即可连接。
- **IPv4 NAT 机（必做 1 步）**：导入客户端后，把链接里的内网端口（如 `:80`）改成你商家面板对应的公网映射端口（如 `:30080`），保存后连接即可。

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

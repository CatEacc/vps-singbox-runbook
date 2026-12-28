<div align="center">

<a href="BEGINNER_GUIDE.md"><img src="cta_guide.svg" alt="vps-singbox-runbook Banner" width="100%" /></a>

<br />

[![Release](https://img.shields.io/github/v/release/CatEacc/vps-singbox-runbook?style=flat-square&color=6366f1&label=Release)](https://github.com/CatEacc/vps-singbox-runbook/releases)
[![Stars](https://img.shields.io/github/stars/CatEacc/vps-singbox-runbook?style=flat-square&color=38bdf8&label=Stars)](https://github.com/CatEacc/vps-singbox-runbook/stargazers)
[![sing-box](https://img.shields.io/badge/sing--box-v1.14.11-6366f1?style=flat-square)](https://github.com/SagerNet/sing-box/releases)
[![Memory](https://img.shields.io/badge/Memory-~20MB%20Single%20Binary-10b981?style=flat-square)](#)
[![CI Check](https://img.shields.io/github/actions/workflow/status/CatEacc/vps-singbox-runbook/ci.yml?style=flat-square&label=CI)](https://github.com/CatEacc/vps-singbox-runbook/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b?style=flat-square)](../LICENSE)

<p>
  <a href="../README.md"><b>中文</b></a> ·
  <a href="README_EN.md"><b>English</b></a> ·
  <b>Русский</b> ·
  <a href="../skills/cateacc-singbox/SKILL.md"><b>AI Agent Skill</b></a> ·
  <a href="https://github.com/CatEacc/vps-xray-runbook/blob/main/SNI_STATUS.md"><b>Монитор SNI (48 Non-CF)</b></a> ·
  <a href="https://cateacc.github.io/"><b>Портал</b></a>
</p>

<sub><b>Скрипт развертывания sing-box v1.14.11 без единого предупреждения об устаревании (zero-deprecation)</b> — ~20 МБ ОЗУ, один бинарный файл без панели и Docker, 7 режимов: VLESS REALITY Vision, Hysteria 2 (port hopping + Salamander + <code>pinSHA256</code> / SPKI), Cloudflare CDN WS, релей по <code>auth_user</code> и экспорт Clash/Mihomo/Loon.</sub>

</div>

---

## Быстрый старт

Выполните от имени `root` на Debian или Ubuntu (подходит для KVM, ARM64 и VPS/LXC/NAT с 256-512 МБ ОЗУ):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

Неинтерактивное развертывание VLESS REALITY в одну строку:

```bash
AUTO_YES=1 MODE=1 PORT=443 bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/vps-singbox-runbook/main/singbox.sh)
```

Перед каждым перезапуском скрипт запускает `sing-box check -c /etc/sing-box/config.json` и автоматически откатывается на резервную копию `.bak` при ошибке.

### Автоустановка через AI-агента (Claude Code / Codex / Cursor / Antigravity)
Установите встроенный [`skills/cateacc-singbox/SKILL.md`](skills/cateacc-singbox/SKILL.md) одной командой или передайте ссылку на репозиторий вашему AI-агенту:

```bash
npx skills add CatEacc/vps-singbox-runbook
```

---

## 7 режимов работы

| Режим | Протокол / Функция | Для чего подходит |
| :--- | :--- | :--- |
| **1** | **VLESS + TCP + REALITY (Vision)** | Основной быстрый узел с автовыбором из 48 проверенных Non-CF SNI |
| **2** | **Cloudflare CDN (VLESS + WS + TLS)** | Обход заблокированных IP через Cloudflare CDN с подбором оптимального входа |
| **3** | **Hysteria 2 (QUIC + 20000-50000 port hopping)** | Нестабильные сети с потерями пакетов; опциональный `obfs: salamander` и `pinSHA256` / SPKI |
| **4** | **Только тюнинг ядра Linux** | BBR + FQ, буферы по объему ОЗУ, 1 ГБ Swap, блокировка TCP 25, лимит journald 50M |
| **5** | **Экспорт ссылок и конфигов** | Вывод `vless://`, `hysteria2://`, QR-кодов, Clash/Mihomo YAML, iOS Loon и отпечатков SPKI |
| **6** | **Быстрая проверка IP и окружения** | Проверка PTR, RDAP, типа хостинга и статуса блокировки исходящего TCP 25 |
| **7** | **Тест 48 Non-CF SNI (только чтение)** | Параллельный замер пинга и 4-этапная проверка SNI без изменения конфигурации |

---

## Почему именно `sing-box v1.14.11` Zero-Deprecation?

- **Строгая схема v1.14+**: используются актуальные `route.rules` с явными действиями (`"action": "sniff"`, `"hijack-dns"`, `"reject"`, `"route"`), новый формат DNS-серверов, `http_clients` для `.srs` rule-sets и `default_domain_resolver` — ноль предупреждений при `sing-box check`.
- **~20 МБ ОЗУ**: один Go-бинарник под `systemd`, без веб-панелей и Docker — идеально для маломощных VPS с 256-512 МБ памяти.
- **Двухуровневая защита TCP 25**: блокировка исходящего SMTP одновременно на уровне `nftables` и маршрутизации `sing-box`.
- **Готовый клиентский шаблон**: в репозитории есть проверенный [client.json](client.json) с `Fake-IP` DNS без утечек и цепочкой `detour`.

---

## Экосистема CatEacc

| Репозиторий | Назначение |
| :--- | :--- |
| [CatEacc/vps-singbox-runbook](https://github.com/CatEacc/vps-singbox-runbook) | Чистый sing-box v1.14.11 (~20 МБ ОЗУ) |
| [CatEacc/vps-xray-runbook](https://github.com/CatEacc/vps-xray-runbook) | Xray-core и 3x-ui (`setup.sh` и `pure.sh`) |
| [CatEacc/vps-linux-tuning](https://github.com/CatEacc/vps-linux-tuning) | Тюнинг ядра Linux (BBR + FQ), защита от OOM и проверка SNI |
| [CatEacc/vps-clash-runbook](https://github.com/CatEacc/vps-clash-runbook) | Настройка клиентов Clash / Mihomo / Shadowrocket / v2rayN и правила защиты от утечек |
| [CatEacc/vps-ip-check](https://github.com/CatEacc/vps-ip-check) | Аудит чистоты IP по нескольким базам и проверка утечек VPS |

# Security Policy

## Supported Versions

Security fixes are applied to the latest commit on the `main` branch and the most recent tagged release.

| Version | Supported |
| :--- | :--- |
| `main` / latest release | Yes |
| Older releases | No |

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities (such as command injection, privilege escalation, credential exposure, or firewall bypass).

Instead, report vulnerabilities privately via one of the following channels:

1. **GitHub Security Advisories (Preferred)**: Open a private report under the repository's **Security -> Advisories -> Report a vulnerability** page.
2. **Direct Contact**: Reach out to `@yuanshenSHBot` on Telegram with reproduction steps and affected script/line numbers.

Please include:
- Affected script and commit SHA or release tag
- OS / environment details
- Minimal steps to reproduce and potential impact

We aim to acknowledge reports within 48 hours and release a fix promptly once verified.

## Scope Notes

- Scripts in this repository configure system networking, firewall (`nftables`), and `sing-box`. Always review changes or test on a non-production instance before deploying to production servers.
- Upstream vulnerabilities in `sing-box` should be reported to the upstream SagerNet maintainers.

# Security Policy

## Supported Versions

| Version | Supported |
| :--- | :--- |
| `1.3.x` | Yes |
| `< 1.3` | No |

## Reporting a Vulnerability

If you discover a security vulnerability in ResaleAI (for example, in JSON/CSV import parsing, file handling, or macOS sandbox entitlements):

1. **Do not** open a public GitHub issue with exploit details.
2. Report the issue privately via **GitHub Security Advisories** (`Security` tab → `Report a vulnerability`) or contact the repository maintainer directly.
3. Include steps to reproduce, affected version/build number, and any sample input file (stripped of personal data).

We aim to acknowledge reports within 72 hours and publish a fix or mitigation promptly.

## Security Model & Known Boundaries

- **Local-only storage:** Financial records are stored in macOS SwiftData (`default.store`) protected by macOS user permissions and FileVault (if enabled on your Mac).
- **Unencrypted exports:** Exported `.json` profiles and `.csv` files are plain text and are not encrypted by the app.
- **CSV safety:** Text cells in exported CSV files starting with `=`, `+`, `-`, `@`, `\t`, or `\r` are prefixed with `'` to prevent spreadsheet formula injection. Numeric cells are formatted separately with finite-value and bounds checks (`|value| <= 1e12`) so legitimate negative profits remain numeric while invalid or overflowing values abort export with an explicit error instead of silently writing `0.00`.
- **Input validation:** JSON profile imports validate `schemaVersion` (`1...3`) and clamp negative, `NaN`, or infinite numeric fields to `0`.
- **Release signing:** Official public releases built via `scripts/build_release_dmg.sh --release` require Apple Developer ID signing, notarization (`notarytool`), stapling, and strict `spctl` verification.

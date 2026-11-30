# Privacy Policy — ResaleAI

Last updated: November 30, 2026

ResaleAI is a local-first macOS financial tracking application designed so your personal financial records remain strictly under your control.

## 1. Local Data Storage (SwiftData)

All deals, custom income streams, entries, and preferences are stored **locally on your Mac** using Apple SwiftData:

- **Sandboxed builds:** `~/Library/Containers/com.flipper.resaleai/Data/Library/Application Support/default.store`
- **App preferences** (theme, currency, language, monthly goal): standard macOS `UserDefaults` for bundle ID `com.flipper.resaleai`.

Deleting the app and its container directory permanently removes local records unless you have exported a backup.

## 2. Exported Files (JSON Profiles & CSV)

- When you use **Export Profile (JSON)** or **Export CSV**, ResaleAI writes plain-text `.json` or `.csv` files to the folder you select via the macOS Save panel.
- **Important:** Exported JSON and CSV files are **not encrypted** by ResaleAI. Treat exported financial files as sensitive documents — store them on an encrypted volume (e.g., macOS FileVault or an encrypted DMG) and never commit personal profiles to public repositories.
- CSV exports neutralize leading spreadsheet formula characters (`=`, `+`, `-`, `@`, tab, CR) to mitigate formula-injection risk.

## 3. Network Activity & Telemetry

- **Zero automatic network requests:** ResaleAI operates **100% offline**. The app collects no analytics, telemetry, crash reports, or usage metrics, and does not sync data to any external server.
- ResaleAI does not run a background update checker; updates are downloaded manually by the user.

## 4. Contact

For privacy questions or security reports, use GitHub Security Advisories or contact the repository maintainer directly.

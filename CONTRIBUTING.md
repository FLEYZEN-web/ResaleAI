# Contributing to ResaleAI

Thank you for your interest in contributing to **ResaleAI**!

## Requirements

- **macOS:** 15.0 (Sequoia) or later
- **Xcode:** 16.0 or later (Swift 5 language mode, `SWIFT_VERSION = 5.0`)

## Getting Started

1. Clone the repository and open `ResaleAI.xcodeproj` in Xcode.
2. Select the **ResaleAI** scheme and press `⌘R` to run or `⌘U` to run unit tests.
3. The app starts with an empty database; click **Load Demo Profile** on the onboarding card or import `Profiles/Demo_Profile.json` via **Settings → Import Profile**.

## Running Tests & Static Analysis

```bash
# Build Release (unsigned)
xcodebuild build -project ResaleAI.xcodeproj -scheme ResaleAI -configuration Release CODE_SIGNING_ALLOWED=NO

# Run Unit Tests
xcodebuild test -project ResaleAI.xcodeproj -scheme ResaleAI -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO

# Run Static Analyzer
xcodebuild analyze -project ResaleAI.xcodeproj -scheme ResaleAI -configuration Debug CODE_SIGNING_ALLOWED=NO
```

## Pull Request Checklist

- Never commit personal profiles or real financial data. `.gitignore` ignores every `Profiles/*.json` file except `Profiles/Demo_Profile.json`.
- Add or update tests in `ResaleAITests/ResaleAITests.swift` when modifying calculations, JSON/CSV transfer, or localization.
- Keep `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` synchronized as the single source of truth.
- Ensure macOS CI (`.github/workflows/ci.yml`) passes cleanly.

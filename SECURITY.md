# Security Policy

## Supported Versions

Only the latest published release of each app and the ArtCraft Launcher (`arm64-v8a`, Android 12 / API 31+) receives security fixes and rebuilds.

## Reporting a Vulnerability

Please do **not** open a public issue for an unpatched security vulnerability.

- **Email:** `mrala@duck.com`
- **GitHub:** Private vulnerability reporting on [Mr-ALA/artcraft-android](https://github.com/Mr-ALA/artcraft-android/security/advisories) (when enabled)

Include the affected app or component, version string (including any `-android.<N>` suffix), device/Android version, and reproduction steps.

## How This Project Handles Patches (Upstream vs. Android Layer)

This repository does **not** maintain permanent forks of the upstream desktop apps, and we do not modify upstream repositories directly. Instead, our build pipeline clones upstream release tags (or `main` when requested) and applies **reproducible, build-time Android compatibility patches** (`lib/upstream_patches.py`, `lib/cargo_patches.py`, `templates/android/`, and `adapters/`).

- **Android-specific vulnerabilities** (launcher, updater, SAF bridge, adapters, Gradle/manifest config, signing, or CI workflows): Fixed directly in this repository and shipped in a new release (using an `-android.<N>` suffix when rebuilding the same upstream version).
- **Upstream application or dependency vulnerabilities**: Reported to and tracked against the upstream author's repository (Storytold or the respective community project). When upstream publishes a fix, the next `upstream-sync.yml` or manual build picks it up automatically. If an upstream issue is critical for Android users and has a small, safe fix, a temporary build-time patch may be added here until upstream ships a release.
- **External pre-built APKs (7 catalog apps)**: Built and signed by their respective authors and linked directly via `app-catalog.json`. Report vulnerabilities in those apps to their upstream repositories.

## Automated Security Scanning

See [`.github/workflows/security-scan.yml`](.github/workflows/security-scan.yml):

- **Blocking gates:** `codeql`, `gitleaks`, and `trufflehog` fail the workflow on findings.
- **Advisory scans:** `cargo-audit`, `cargo-deny`, `semgrep`, `mobsfscan`, `trivy`, `zizmor`, `bandit`, and `osv-scanner` upload SARIF/JSON reports for maintainer triage.

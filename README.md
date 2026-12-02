# SlowDNSChecker iOS

SwiftUI iOS app with a GitHub Actions build workflow.

## Build and release without a paid Apple Developer membership

Push to `main` or `master`. If the five Apple signing secrets are not configured, the workflow:

1. Builds the iOS app without code signing.
2. Packages the `.app` into an **unsigned `.ipa`** archive.
3. Uploads the IPA to GitHub Actions Artifacts.
4. Publishes a GitHub Release with the unsigned IPA attached.

**Important:** an unsigned IPA cannot be installed by tapping it on an iPhone. It must first be signed with your own Apple ID using a sideloading tool such as AltStore Classic (with AltServer) or Sideloadly. A free Apple ID has restrictions: app signing expires after 7 days and needs refreshing; AltStore Classic documents a limit of three sideloaded apps at once. See Apple's Personal Team documentation and AltStore's FAQ.

## Build a signed Ad Hoc IPA

For direct installation on registered devices without weekly free-account refresh, configure all five repository Actions secrets:

- `IOS_CERTIFICATE_P12_BASE64`
- `IOS_CERTIFICATE_PASSWORD`
- `IOS_PROVISIONING_PROFILE_BASE64`
- `APPLE_TEAM_ID`
- `IOS_BUNDLE_IDENTIFIER`

This requires an eligible paid Apple Developer Program team, an Apple Distribution certificate, and an Ad Hoc provisioning profile containing the target iPhone UDID(s).

## Download

- GitHub Actions → latest successful workflow run → Artifacts.
- GitHub repository → Releases → latest release assets.

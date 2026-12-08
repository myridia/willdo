# willdo compatibility matrix

Last updated: 2026-12-09

This document maps how willdo is built and where it is expected to run. It separates
values that are **confirmed by the repository/config** from values that are **expected**
based on Apple/Xcode behavior but not runtime-tested in this environment.

## 1. What the versions mean

| Term | Meaning | Why it matters |
|---|---|---|
| Xcode / toolchain | The compiler + build tools used to build the app (includes Swift/clang and simulators support). | Determines which SDKs, simulators and packaging rules are available. |
| Swift compiler/language mode | Swift toolchain and language setting (`SWIFT_VERSION`). | Affects syntax/features accepted at compile time. |
| iOS SDK | Apple frameworks/APIs compiled against. Bundled with Xcode. | You compile against one SDK; it does not by itself set the minimum device iOS. |
| Deployment target | Minimum iOS version the app declares it supports (`IPHONEOS_DEPLOYMENT_TARGET`). | Devices/simulators older than this cannot install/run the app. |
| Simulator runtime | The iOS version installed in Simulator (e.g. iOS 17.2 runtime). | You need a runtime that Xcode can target. Runtime availability is separate from SDK. |
| Device OS | Actual iOS/iPadOS version on an iPhone/iPad. | Must be >= deployment target and compatible with used APIs. |

## 2. Confirmed project settings

Source: `Willdo.xcodeproj/project.pbxproj`, `AGENTS.md`, `.github/workflows/iphone.yml`.

| Item | Value | Notes |
|---|---|---|
| App target | `Willdo` | Single app target. |
| Bundle ID | `myridia.com.Willdo` |  |
| Marketing version | `1.0` | `MARKETING_VERSION`. |
| Build number | `1` | `CURRENT_PROJECT_VERSION`. |
| Swift version | `5.0` | `SWIFT_VERSION = 5.0` (Debug/Release). |
| Target deployment target | **iOS 15.1** | Effective minimum for the Willdo target (Debug/Release). |
| Project-level deployment target | iOS 17.4 | Project default; target setting overrides it for the app target. |
| Device families | iPhone + iPad | `TARGETED_DEVICE_FAMILY = "1,2"`. |
| Signing style | Automatic (project setting) | Team `UTDH89K28Q`. CI builds disable signing. |
| Dependencies | No linked third-party package | `aheze/Setting` is referenced in project but not linked/used. |
| Project created with | Xcode 15.3 | From `AGENTS.md`. |
| Local build environment (reported) | Xcode 15.2 (15C500b), macOS 13.7.8 | From `AGENTS.md`. |
| Local simulator destinations (reported) | `X` iOS 16.4, `iphone14` iOS 17.2, `iphone15` iOS 17.2 | From `AGENTS.md`; actual IDs vary by machine. |
| CI runner | `macos-14` | `.github/workflows/iphone.yml`. |
| CI build mode | Unsigned | Simulator build + unsigned device archive/IPA; no App Store signing. |

## 3. Compatibility matrix

Legend: **Confirmed** = stated by repo/config; **Expected** = normal Xcode/Apple behavior; **Risk** = may work but needs validation; **No** = not supported.

| Environment | Build | Run | Status | Notes |
|---|---:|---:|---|---|
| Xcode 15.2 on macOS 13.7.8 (local, reported) | Yes | Yes (simulator) | Confirmed by AGENTS | Known usable local environment. |
| Xcode 15.3 | Yes | Yes | Expected | Project was created with 15.3. |
| Xcode 15.x with iOS 17.x SDK | Yes | Yes | Expected | Matches project era; target deployment is 15.1. |
| Xcode 16.x | Likely yes | Likely yes | Risk | Project format is Xcode 14.0-compatible; verify warnings/settings. |
| Xcode older than project expects (e.g. <15.2) | Maybe | Maybe | Risk | May fail on project settings/SDKs; not supported by repo docs. |
| CI `macos-14` GitHub runner + installed Xcode | Yes (unsigned) | Simulator build only | Confirmed by workflow | Produces simulator app + unsigned IPA/archive artifacts. |

## 4. Runtime / device matrix

| Target runtime | Install/run willdo? | Status | Notes |
|---|---:|---|---|
| iOS/iPadOS 15.1 | Yes | Expected (meets deployment target) | Minimum declared by target. Must be tested on real 15.1 device/sim runtime. |
| iOS/iPadOS 15.2–16.x | Yes | Expected | Above minimum; APIs used are compatible with iOS 15+. |
| iOS/iPadOS 17.x | Yes | Expected | Above minimum; local reported runtimes include 16.4/17.2. |
| iOS/iPadOS 18+ | Yes | Expected | Should run if APIs remain available; needs testing. |
| iOS/iPadOS < 15.1 | No | Confirmed by deployment target | App will not install. |
| iPhone simulator runtime 16.4 | Yes | Confirmed by AGENTS (available) | Reported local destination `X`. |
| iPhone simulator runtime 17.2 | Yes | Confirmed by AGENTS (available) | Reported local destinations `iphone14`/`iphone15`. |
| iOS 15.0 simulator (old device/runtime not exposed by Xcode) | Not selectable | Confirmed by AGENTS note | `ask.d/lib.sh` avoids IDs Xcode does not list as supported. |

## 5. Build-command matrix

| Command / path | What it does | Signing | Status |
|---|---|---|---|
| `./ask.sh` task 5 (build) | Builds Debug for a selected simulator (`xcodebuild ... -destination id=$SIM_UDID CODE_SIGNING_ALLOWED=NO build`) | No | Confirmed by scripts. |
| `./ask.sh` task 8 (run) | Builds, installs, launches on selected simulator | No | Confirmed by scripts. |
| `ask.d/lib.sh` simulator selection | Uses `xcodebuild -showdestinations`, keeps IDs Xcode lists, prefers booted simulator; `WILLDO_SIM` overrides | n/a | Confirmed by script/AGENTS. |
| CI simulator build | `xcodebuild -project Willdo.xcodeproj -scheme Willdo -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` | No | Confirmed by workflow. |
| CI device archive | `xcodebuild ... -configuration Release -destination 'generic/platform=iOS' ... CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" archive` | No (unsigned) | Confirmed by workflow. |
| Xcode Organizer / signed archive | Needed for TestFlight/App Store upload | Yes | Manual; not configured in CI. |

## 6. API / feature compatibility notes

These are source-level observations (not a substitute for runtime tests).

| Feature/API used | Minimum iOS concern | Notes |
|---|---|---|
| SwiftUI app lifecycle (`@main`, `Scene`) | iOS 14+ | OK for 15.1. |
| `NavigationView`, `@StateObject`, `@AppStorage` | iOS 14+ | OK. |
| `.searchable` | iOS 15+ | OK for 15.1 target. |
| `async/await`, `Task`, `@MainActor` | Swift 5.5 concurrency; iOS 15+ runtime support is standard | OK; keep deployment target >= 15.0. |
| `URLSession.shared.data(for:)` async | iOS 15+ | OK. |
| Keychain (`Security`) | iOS 2+ | OK. |
| SQLite3 | system library | OK. |
| `onChange(of:) { newValue in }` single-parameter form | iOS 14+ (deprecated in newer SDKs) | Works; can be migrated to two-parameter form when minimum iOS is raised. |
| Local-network CouchDB over plain HTTP | ATS/network policy | App now allows HTTP only for localhost/private LAN in code; ATS still applies. Prefer HTTPS for remote servers. |

## 7. App Store / submission compatibility

| Item | Status | Notes |
|---|---|---|
| Minimum app runtime | iOS 15.1 | Declared by target. |
| Local Xcode 15.2 for App Store submission | Risk / likely insufficient in late 2026 | Apple periodically requires recent Xcode/SDK for uploads. Verify current App Store Connect requirement before archiving. |
| CI upload to App Store Connect | No | Unsigned artifacts only; no signing/upload secrets. |
| Privacy manifest | Present | `PrivacyInfo.xcprivacy` declares UserDefaults CA92.1, no tracking. |
| Encryption/local network declarations | Present | `ITSAppUsesNonExemptEncryption=NO`, `NSLocalNetworkUsageDescription` set in build settings. |

## 8. Recommended test matrix

Minimum practical matrix before TestFlight/App Store submission:

| Priority | Environment | Why |
|---|---|---|
| P0 | Real iPhone on a current iOS version | Real install, Keychain, local network permission, sync UX. |
| P0 | Real iPad on a current iPadOS version | Universal target; layout check. |
| P0 | Simulator build with Xcode used for release | Confirms clean build with the same toolchain. |
| P1 | Oldest supported iOS/iPadOS 15.1 simulator or device | Validates deployment target claim. |
| P1 | Remote HTTPS CouchDB | Validates production sync path. |
| P1 | Local/LAN HTTP CouchDB | Validates allowed local exception and local-network prompt. |
| P2 | Xcode/SDK version required by current App Store Connect | Avoids upload rejection. |

## 9. Known gaps

- No automated UI/unit tests; compatibility is mostly by configuration and manual testing.
- The local machine's available runtimes are reported in `AGENTS.md` and may differ on other Macs.
- CI proves unsigned build/package steps, not App Store acceptance.
- The project-level deployment target (17.4) and target-level deployment target (15.1) differ; the target value is the effective one but this can confuse maintenance.

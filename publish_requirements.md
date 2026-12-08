# willdo — App Store publishing requirements

Status: **pre-release / paperwork in progress**
Owner: veto8
Last updated: 4 December 2026

This file is the single checklist for publishing willdo on the Apple App Store.
It records the known app details, the submission requirements, what is already
done, what is still missing, and the decisions only the owner can make.

A checked box means the item is present in the repository or has been confirmed.
A `TODO` item must be completed before submitting. `DECISION` means the owner
must choose. `N/A` means the rule does not currently apply.

## 1. App identity

| Item | Value | Status |
|---|---|---|
| App name | willdo | Confirmed |
| Display name | Willdo | TODO — set in App Store Connect |
| Bundle ID | `myridia.com.Willdo` | Confirmed in project |
| Apple team ID | `UTDH89K28Q` | Confirmed in project; verify it is a paid team |
| Version | 1.0 | Set in project (`MARKETING_VERSION`) |
| Build | 1 | Set in project (`CURRENT_PROJECT_VERSION`) |
| Deployment target | iOS 15.1 | Confirmed |
| Devices | iPhone and iPad | Confirmed (`TARGETED_DEVICE_FAMILY = 1,2`) |
| Primary category | Productivity | TODO — set in App Store Connect |
| Age rating | 4+ | TODO — complete the age-rating questionnaire |
| Price | Free | DECISION |
| In-app purchases | None | DECISION — no StoreKit code exists |
| Repository | <https://github.com/veto8/willdo> | Confirmed |
| App page | <https://veto8.github.io/willdo/> | TODO — enable GitHub Pages |
| Privacy policy URL | <https://veto8.github.io/willdo/privacy.html> | TODO — page added, deploy needed |
| Support URL | <https://veto8.github.io/willdo/support.html> | TODO — page added, deploy needed |
| Contact | <https://github.com/veto8/willdo/issues> | Placeholder; DECISION if an email is required |
| License | GPL-3.0 | DECISION — see §9 |

## 2. Apple account and App Store Connect

| Item | Requirement | Status |
|---|---|---|
| Apple Developer Program | Paid membership required for App Store distribution | TODO — confirm |
| Team access | Team `UTDH89K28Q` can create distribution certificates/profiles | TODO |
| Bundle ID registration | Register `myridia.com.Willdo` under the same team | TODO |
| App Store Connect app record | Create the app, choose the bundle ID | TODO |
| Agreements, tax and banking | Accept the paid-apps agreement if charging; free apps still need the account in good standing | TODO |
| App information | Name, subtitle, primary language, category, content rights | TODO |
| Availability | Countries/regions and release method | DECISION |
| EU DSA trader status | Declare trader/non-trader status if distributing in the EU | TODO |
| Export compliance | Standard HTTPS only; `ITSAppUsesNonExemptEncryption = NO` added to the project | Done in project; verify in App Store Connect |
| Content rights | No third-party content; the turtle logo is project artwork | TODO — confirm logo ownership |

## 3. Submission blockers in the app

These are the items that will fail validation or produce a broken review build.

| Item | Requirement | Status |
|---|---|---|
| App icon | 1024×1024 PNG, no alpha, no rounded corners | Done in repo (generated from `build/icon-source.svg`); review the artwork before submission |
| Privacy manifest | `PrivacyInfo.xcprivacy`; `UserDefaults` reason `CA92.1` | Done in repo |
| Privacy policy URL | Public page, linked in App Store Connect and in Settings | Page added and linked in Settings; TODO deploy to GitHub Pages / set App Store Connect |
| Support URL | Public page with contact method | Page added and linked in Settings; TODO deploy to GitHub Pages / set App Store Connect |
| Local network purpose string | `NSLocalNetworkUsageDescription` for LAN CouchDB sync | Done in project build settings |
| Encryption declaration | `ITSAppUsesNonExemptEncryption = NO` for standard HTTPS | Done in project build settings |
| Distribution signing | Distribution certificate + App Store provisioning profile | TODO — CI is unsigned |
| Current SDK | Build with the SDK version App Store Connect currently requires | TODO — Xcode 15.2 is likely too old by late 2026 |
| Screenshots | iPhone 6.9-inch and iPad 13-inch (current App Store sizes) | TODO |
| App privacy answers | Complete the App Store privacy questionnaire | TODO |
| Review notes | Explain optional self-hosted CouchDB sync and how to test | TODO |

## 4. Submission requirements in the repository

### 4.1 App icon
- [x] Add a 1024×1024 PNG to `Willdo/Assets.xcassets/AppIcon.appiconset/`.
- [x] Set `filename` in `Contents.json`.
- [x] Flatten any transparency; the App Store rejects icons with an alpha channel.
- [ ] Keep the turtle mark centred and readable at small sizes (review).

### 4.2 Privacy manifest
- [x] Add `Willdo/PrivacyInfo.xcprivacy` to the app target.
- [x] Declare `NSPrivacyTracking = false`.
- [x] Declare `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1`.
- [x] Keep `NSPrivacyCollectedDataTypes` empty while the developer does not operate a server.
- [ ] Re-check the manifest if a hosted server, analytics or crash reporting is added.

### 4.3 Info.plist keys
- [x] Add `NSLocalNetworkUsageDescription` explaining that the app connects to the CouchDB server the user configures, including local servers.
- [x] Add `ITSAppUsesNonExemptEncryption = NO` while only standard OS/HTTPS encryption is used.
- [x] Do not add broad ATS exceptions (`NSAllowsArbitraryLoads`).

### 4.4 Privacy and support pages
- [x] Add `pages/public/privacy.html`.
- [x] Add `pages/public/support.html`.
- [x] Link both from the app page footer and from Settings in the app.
- [ ] Deploy with the existing Pages workflow.
- [ ] Confirm both URLs load without authentication.

### 4.5 Sync security and data
- [x] Default a scheme-less host to `https://`.
- [x] Allow plain `http://` only for localhost and private/LAN addresses.
- [x] Show a clear error when a remote host uses `http://`.
- [x] Move the SQLite database into `Documents/` (or Application Support) so it follows the standard backup rules.
- [x] Migrate the old `Documents.willdo8.sqlite` file once.
- [x] Add a **Remove Server Settings** action that clears host, database, user, password and the sync toggle.
- [x] Reset `sync_state.last_seq` when the host or database changes so a different server does not inherit an old cursor.

### 4.6 Quality and testing
- [ ] Test create, edit, search, delete and Undo on a clean install.
- [ ] Test sync against a real CouchDB 3.x server with HTTPS.
- [ ] Test a conflict on the same note, a remote delete and a local delete.
- [ ] Test on an iPhone and an iPad, in light and dark mode.
- [ ] Test with a wrong password, a missing database, an unreachable host and airplane mode.
- [ ] Test on the oldest supported iOS version if possible.
- [ ] Install the TestFlight build on a physical device.

## 5. App Store Connect metadata

| Field | Draft / value | Status |
|---|---|---|
| Subtitle | Local notes, sync to your own CouchDB | TODO |
| Promotional text | A small offline-first notebook with optional CouchDB sync | TODO |
| Description | Notes, search, undo, optional self-hosted sync; no account required | TODO |
| Keywords | notes, notebook, CouchDB, sync, offline, SQLite | TODO |
| Support URL | `https://veto8.github.io/willdo/support.html` | TODO |
| Marketing URL | `https://veto8.github.io/willdo/` | Optional |
| Privacy policy URL | `https://veto8.github.io/willdo/privacy.html` | TODO |
| Screenshots | iPhone and iPad, current required sizes | TODO |
| App preview | Optional | N/A |
| Review contact | Name, phone, email | TODO |
| Review notes | See below | TODO |

### Review notes (draft)

> willdo is a local-first notes app. The core features work without an account
> or a server. CouchDB sync is optional and connects only to a server the user
> supplies in Settings; there is no developer-operated service and no sign-up.
> To test sync, use a CouchDB 3.x server over HTTPS, enter its URL, database,
> username and password, enable Sync Data and tap Sync Now. If a demo server is
> provided, list its URL and test credentials here. Do not treat the CouchDB
> username/password as an app account: it authenticates to the user's own
> database.

## 6. App privacy questionnaire

Current position while there is no developer-hosted server:

- Data linked to the user: **none**.
- Data not linked to the user: **none**.
- Tracking: **no**.
- Third-party advertising: **no**.
- Analytics/crash reporting: **no**.
- User content: stored on the device; optionally transmitted to a server the
  user chooses and controls. The developer does not receive it.

If a hosted CouchDB or any backend run by the developer is added, re-answer:
user content and identifiers may become “collected”, and account deletion under
Guideline 5.1.1(v) may apply.

## 7. App Review guideline mapping

| Guideline | Applies? | Notes / action |
|---|---|---|
| 1.2 User-generated content | No | Notes are private; there is no sharing, feed or public content. |
| 2.1 App completeness | Risk | Sync needs a user-supplied server. Make clear that local notes work without it; provide review notes and ideally a demo server. |
| 2.5.1 Public APIs | No issue | SwiftUI, SQLite3, Security and URLSession only. |
| 2.5.2 Code loading | No | The app does not download or execute code. |
| 3.1.1 In-app purchase | No | No paid content or IAP. If a paid account is added, use StoreKit. |
| 4.2 Minimum functionality | Risk | A simple notes app may be seen as too basic. Sync and the document model are the differentiators; explain them. |
| 4.8 Sign in with Apple | No | No third-party/social login and no app-created account. |
| 5.1.1(i) Privacy policy | Yes | Public privacy policy URL required; link it in the app. |
| 5.1.1(ii) Data minimisation | Yes | Only server details and notes are handled; no extra personal data. |
| 5.1.1(iii) Purpose strings | Yes | Add `NSLocalNetworkUsageDescription`; no other protected resource is used. |
| 5.1.1(v) Account deletion | Likely no | No app account is created. Add Remove Server Settings and explain that the server belongs to the user. |
| 5.1.2 Data use and sharing | Yes | The privacy policy must disclose optional sync to the user's server. |
| 5.1.5 Location services | No | No location access. |

## 8. Release process

1. Finish the code-side blockers in §4.
2. Build with the current Xcode/SDK and run the manual tests in §4.6.
3. Archive for distribution, upload to App Store Connect, and use TestFlight.
4. Complete the metadata, privacy answers, screenshots and review notes.
5. Submit for review.
6. After approval, release manually or automatically.
7. For later versions, increment the build number and repeat the affected checks.

### CI status

- `.github/workflows/control.yml` orchestrates Pages and iPhone builds.
- `.github/workflows/pages.yml` deploys `pages/public`.
- `.github/workflows/iphone.yml` builds the simulator app and an **unsigned**
  device archive/IPA on `macos-14`.
- The CI cannot upload to App Store Connect yet. Add distribution signing or
  archive locally in Xcode.
- Update the runner/Xcode to a version that satisfies the current App Store SDK
  requirement before archiving for submission.

## 9. Legal and administrative decisions

| Item | Issue | Decision |
|---|---|---|
| License | GPL-3.0 distribution through the App Store has known compatibility concerns with Apple's DRM/terms. If the copyright is owned by the project, relicense to MIT/Apache-2.0 before submitting; otherwise obtain legal advice. | DECISION |
| App name | Check that “willdo” is available on the App Store and does not conflict with a trademark. | DECISION |
| Turtle artwork | Confirm the logo is original or licensed for App Store use. | DECISION |
| CouchDB name | Use “CouchDB” descriptively; do not imply Apache endorsement or use Apache marks as the app identity. | Note |
| Privacy contact | GitHub Issues is a placeholder; some reviewers expect a monitored email. | DECISION |
| Hosted sync | If a developer-hosted CouchDB is offered, privacy labels, account deletion, security and cost all change. | DECISION — currently no |

## 10. Known product limitations to disclose honestly

- Sync runs on launch, on returning to the foreground, or from **Sync Now**;
  there is no background sync or continuous `_changes` feed.
- Conflicts are whole-document last-write-wins using `updated_at`; there is no
  field-level merge or revision history.
- Remote servers must use HTTPS. Plain HTTP is only for local development/LAN.
- The app has no account system; the user supplies their own CouchDB server.
- The app has no analytics, advertising or crash reporting.
- There are no automated tests yet.

## 11. Open questions for the owner

1. Is the Apple Developer Program membership active, and is `UTDH89K28Q` the paid
   team that will own the App Store record?
2. Free app, paid app, or free with an in-app purchase? If paid/IAP, StoreKit and
   restore-purchases work are required.
3. Which license should replace GPL-3.0, if any?
4. Which support contact should be published: GitHub Issues or an email?
5. Should sync stay “bring your own CouchDB”, or will a hosted option be offered?
6. Which countries/regions should the app be available in?
7. Is the turtle logo original artwork owned by the project?
8. Should the App Store listing say “Willdo” or “willdo”?

## 12. Change log

| Date | Change |
|---|---|
| 2026-12-04 | Initial publishing requirements, based on the current repository and App Store review checklist. |
| 2026-12-08 | Implemented icon, privacy manifest, Info.plist keys, privacy/support pages, HTTPS default/local-HTTP validation, DB move/migration, Remove Server Settings, and sync-cursor reset. |

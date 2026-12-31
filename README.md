# Lulie

Source code for Lulie, a free Apple Watch period tracker.

For help or feedback, email [roomers_spoked.98@icloud.com](mailto:roomers_spoked.98@icloud.com). See the [support guide](AppStore/Public/README.md) and [privacy policy](PRIVACY.md). Please do not send health records or screenshots of your history in support requests.

Release preparation is documented in [AppStore/README.md](AppStore/README.md). Apple requested additional review information for the submitted build 8. Build 12 fixes a startup layout timeout observed after the development Watch upgraded to watchOS 27.3.1; see [startup validation](AppStore/StartupValidation.md).

A watch-only period tracker. No iPhone app, login, network connection, HealthKit access, or specialized sensors are needed for logging.

## Compatibility

Deployment target: watchOS 10.0. Intended hardware coverage is Series 4 and later, all Apple Watch SE generations, and all Ultra models that run watchOS 10 or later. This is a compatibility target, not a claim of validation on every model. GPS watches are supported in ordinary paired setups; Apple's Family Setup requires a supported cellular model. The Watch itself must first be set up using an iPhone.

## Current features

- A cute pink-and-blue glass flower identity, with Crown-scrollable Today, next-period, and tools pages. Native Liquid Glass on watchOS 26+; a compatible fallback on older supported versions.
- Start and end a period, using today or another date. The end date is the last day of bleeding.
- Log or edit optional daily symptoms during any saved period: cramps, headache, tiredness, and bloating. An empty saved day explicitly records no symptoms.
- Review, add, edit, reopen, or delete periods under Past periods. Deleting a period also deletes its symptoms, with confirmation.
- Estimate the next start after three recorded period starts, using the median of up to six recent start-to-start intervals. Estimates are a guide and can vary; they are not Apple's prediction algorithm.
- Optional local reminders at **7 a.m.** by default, adjustable in Settings. One notification each day from five days before the estimate through the estimated day (six total), with past notification times skipped. Starting a period cancels remaining reminders; edits and time changes recalculate them.
- Store records atomically in the app's local Application Support directory.
- Preserve an unreadable history file and block overwriting it.
- Remove retired standalone logs and obsolete saved fields while preserving period dates and daily symptoms.
- No cloud sync, export, HealthKit integration, or phone companion.

Turn reminders on in **Settings > Reminders** and allow notifications when the Watch asks. With fewer than three starts, Lulie waits for enough history. Notifications are discreet: “A little check-in. Open Lulie when you have a moment.” Their scheduled delivery does not require the app to stay open or the phone to stay connected. Watch notification settings and Focus can affect presentation. The sequence ends on the estimated day rather than repeatedly notifying indefinitely if that date passes.

Data: `Lulie/history.json` in Application Support stores periods with inclusive first/last dates and per-day symptoms. The app identifier is `com.bjhaid.lulie`. Retired standalone logs are deleted, and older history files are rewritten without their obsolete log fields. No period dates are inferred from those logs. There is no in-app backup/export yet.

The app is named **Lulie**. Its App Store Connect record has been created, and version 0.3.4 (build 8) was uploaded for processing.

See [Design/README.md](Design/README.md) for the applied watchOS design skill, artwork, exact generation prompts, accessibility treatment, and saved simulator previews.

## Open and build

Open `Lulie.xcodeproj` in Xcode. Select the Lulie scheme and an Apple Watch simulator. For development installation on a traditionally paired Watch, add your Apple Account under Xcode Settings > Accounts, then select your development team in Signing & Capabilities. A free Personal Team has seven-day provisioning expiry. Device testing may require a newer Xcode version to match the Watch's OS.

Family Setup watches do not support direct Xcode development deployment according to [Apple engineering](https://developer.apple.com/forums/thread/698831). Do not assume free Personal Team installation will work in that configuration. A [recent Apple DTS response](https://developer.apple.com/forums/thread/848247) also indicates TestFlight is likely unsupported for Family Setup. Plan Family Setup acceptance testing through an App Store build; simulator and traditionally paired Watch testing can happen before that. Paid membership alone does not enable Xcode deployment to a Family Setup Watch.

### Current physical-device setup

The development Watch runs watchOS 27.3.1, traditionally paired to an iPhone running iOS 27.2.1. Development uses an Apple silicon Mac with Xcode 27.2 and the watchOS 27.2 simulator runtime. Build 12 is installed on the Watch, and the wearer confirmed the corrected home layout stays open. Full physical navigation testing remains manual because the UI test runner could not complete device authentication. See [startup validation](AppStore/StartupValidation.md) for automated screen coverage and remaining checks. Real notification delivery, minimum-OS operation, and Family Setup operation remain unverified.

The project is generated from `project.yml` with XcodeGen (`brew install xcodegen`, then `xcodegen generate`). The generated Xcode project is included so normal use does not require XcodeGen.

If command-line tools point to CommandLineTools, prefix commands with:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

Build without signing:

```sh
xcodebuild -project Lulie.xcodeproj -scheme Lulie -sdk watchsimulator \
  -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

Run persistence and civil-date tests on the Mac:

```sh
swift test
```

Run the style guard's tests:

```sh
python3 -B -m unittest discover -s Tests/StyleChecks -v
```

Xcode automatically checks that Watch pages use the shared design system before building.

Run the Watch UI journeys using the `Lulie-UI` scheme (select a Watch simulator in Xcode), or:

```sh
xcodebuild -project Lulie.xcodeproj -scheme Lulie-UI \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 12 (46mm)' test
```

The UI tests cover launch/resume, top-level paging, period and date editors, symptoms, history, deletion, Settings, Privacy, and Reminders. Test-only sessions use separate sample history files and preferences and suppress notification scheduling. They are compiled out of Release builds. Test results must be distinguished from physical-device acceptance checks.

## Device acceptance checks

Before public distribution, validate on a real Family Setup Watch: direct installation, launch without phone access, logging, editing past entries, deletion, persistence after app termination and Watch restart, and airplane-mode operation. Also test the smallest screen, large accessibility text, VoiceOver, and the minimum supported watchOS version.

There is no in-app backup or export. App removal, Watch reset, and device loss can cause data loss. Decide on recovery/export before relying on this for long-term records. The app icon is included. The privacy manifest, hosted privacy policy, store screenshots, and distribution signing are prepared, and build 8 is uploaded. Public release still needs the updated physical-device demonstration, the requested review information, remaining device acceptance checks, and App Review approval. A free App Store price still requires Apple Developer Program membership.

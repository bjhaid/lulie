# Lulie

A watch-only period logging prototype. No iPhone app, login, network connection, HealthKit access, or specialized sensors are needed for logging.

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
- Preserve earlier prototype flow/symptom logs in a separate history screen without guessing period boundaries from them.
- No cloud sync, export, HealthKit integration, or phone companion.

Turn reminders on in **Settings > Reminders** and allow notifications when the Watch asks. With fewer than three starts, Lulie waits for enough history. Notifications are discreet: “A little check-in. Open Lulie when you have a moment.” Their scheduled delivery does not require the app to stay open or the phone to stay connected. Watch notification settings and Focus can affect presentation. The sequence ends on the estimated day rather than repeatedly notifying indefinitely if that date passes.

Data: `Luma/history.json` in Application Support stores periods with inclusive first/last dates and per-day symptoms. The original `Luma/logs.json` remains untouched; its entries are copied into the new history when first saved. The existing storage directory, bundle identifier (`com.bjhaid.luma`), and reminder namespace are retained so the Lulie update preserves saved history, preferences, and existing reminder replacement. No period dates are inferred from old isolated logs. There is no backup/export yet.

The family selected **Lulie**. Public App Store searches found no exact-title match; registration availability still needs confirmation in App Store Connect.

See [Design/README.md](Design/README.md) for the applied watchOS design skill, artwork, exact generation prompts, accessibility treatment, and saved simulator previews.

## Open and build

Open `Lulie.xcodeproj` in Xcode. Select the Lulie scheme and an Apple Watch simulator. For development installation on a traditionally paired Watch, add your Apple Account under Xcode Settings > Accounts, then select your development team in Signing & Capabilities. A free Personal Team has seven-day provisioning expiry. Device testing may require a newer Xcode version to match the Watch's OS.

Family Setup watches do not support direct Xcode development deployment according to [Apple engineering](https://developer.apple.com/forums/thread/698831). Do not assume free Personal Team installation will work in that configuration. A [recent Apple DTS response](https://developer.apple.com/forums/thread/848247) also indicates TestFlight is likely unsupported for Family Setup. Plan Family Setup acceptance testing through an App Store build; simulator and traditionally paired Watch testing can happen before that. Paid membership alone does not enable Xcode deployment to a Family Setup Watch.

### Current physical-device setup

The development Watch runs watchOS 27.0.1, traditionally paired to an iPhone running iOS 27.0.1. Development uses an Apple silicon Mac with Xcode 27.2 and the watchOS 27.2 simulator runtime. Lulie 0.3.3 (build 6) passes 17 core tests and seven style-check tests, builds for simulator and signed physical-device deployment, and has been installed and launched on the physical Watch. Simulator home-screen states were visually inspected. Real notification delivery, full device interaction, minimum-OS operation, and Family Setup operation remain unverified.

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

## Device acceptance checks

Before public distribution, validate on a real Family Setup Watch: direct installation, launch without phone access, logging, editing past entries, deletion, persistence after app termination and Watch restart, and airplane-mode operation. Also test the smallest screen, large accessibility text, VoiceOver, and the minimum supported watchOS version.

There is no in-app backup or export. App removal, Watch reset, and device loss can cause data loss. Decide on recovery/export before relying on this for long-term records. The app icon is included. Public release still needs a privacy manifest for required-reason APIs (including UserDefaults), a hosted privacy policy and accurate App Store privacy disclosures, store screenshots and metadata, distribution signing, and App Review. A free App Store price still requires Apple Developer Program membership.

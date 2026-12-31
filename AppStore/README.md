# Lulie release preparation

Updated December 30, 2026. Build 8 was submitted and Apple requested additional information under Guideline 2.1. Build 12 fixes the startup timeout observed after upgrading the development Watch to watchOS 27.3.1. The [startup validation record](StartupValidation.md) distinguishes physical observations from simulator checks. Build 12 archives successfully but has not been uploaded or resubmitted.

## Ready

- User selected a free app with public support contact `roomers_spoked.98@icloud.com`.
- All 17 core tests and 7 style-check tests passed. The style checks also passed after adding the in-app policy.
- Added a required-reason privacy manifest for app-local UserDefaults (`CA92.1`), with no tracking or collected app data declared.
- Added an offline privacy policy and support contact under Settings.
- Added Apple's nonlaunchable iOS watch-only distribution container and the `Lulie-AppStore` scheme. The user-facing app remains Watch-only.
- Kept the installed Watch identifier `com.bjhaid.lulie`; the container uses its parent identifier `com.bjhaid`. App Store Connect must use the container identifier. Confirm the account's app record before upload.
- Built version 0.3.4, build 8 as a signed archive at `../DerivedData/Release/Lulie-Build8.xcarchive`.
- Successfully exported build 8 for App Store distribution: `../DerivedData/Release/AppStore-Build8/Lulie.ipa`. The bundle includes the privacy manifest and matching version/build numbers in the container and Watch app.
- Captured four 416×496 screenshots in `Screenshots/` on a 46mm Watch simulator, using synthetic records. Restored the simulator's original history afterward. Screenshots show the unchanged core tracking screens.
- Prepared [listing text](listing.md). Published the [support repository](https://github.com/bjhaid/lulie) and [privacy policy](https://github.com/bjhaid/lulie/blob/main/PRIVACY.md) with the approved public email. The repository includes the app source, tests, assets, release materials, and public support documents. Local support copies are in `Public/`; the root `PRIVACY.md` preserves the public privacy URL.

## Remaining

1. Complete the physical-device acceptance flow in [startup validation](StartupValidation.md), and capture a new demonstration on the updated Watch. The earlier recording predates the OS update and startup correction.
2. Upload the validated replacement build, select it for the existing App Store version, and update App Review Notes with the current recording and all seven requested answers. The existing App Store version is 1.0; build 8 previously had a binary marketing version of 0.3.4.
3. Reply to Apple's information request and resubmit once the evidence and physical checks are complete. The app remains free. Public support and privacy URLs stay unchanged.

Apple has already received build 8; do not upload it again. Physical notification delivery, minimum-OS operation, and Family Setup operation remain unverified. Do not advertise those as tested.

## Rebuild

```sh
xcodebuild -project Lulie.xcodeproj -scheme Lulie-AppStore \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath DerivedData/Release/Lulie-Build12.xcarchive \
  -allowProvisioningUpdates archive

xcodebuild -exportArchive \
  -archivePath DerivedData/Release/Lulie-Build12.xcarchive \
  -exportOptionsPlist AppStore/ExportOptions.plist \
  -exportPath DerivedData/Release/AppStore-Build12 \
  -allowProvisioningUpdates
```

Use the original `Lulie` scheme for Watch development. Use `Lulie-AppStore` for distribution. XcodeGen's `project.yml` includes both targets and schemes.

## Apple references

- [Watch-only app information](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-watchos-app-information)
- [Required-reason API declarations](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)
- [App privacy and on-device processing](https://developer.apple.com/app-store/app-privacy-details/)
- [Support URL and review contact](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)
- [Watch screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)

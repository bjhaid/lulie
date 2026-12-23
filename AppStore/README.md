# Lulie release preparation

Prepared December 23, 2026. Support documents are publicly hosted on GitHub. Version 0.3.4, build 8 was uploaded successfully at 15:22:49 America/Chicago on December 23, 2026. Apple reported that the uploaded package is processing. It has not been submitted to App Review.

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

1. GitHub publication is complete. Copy the verified public support and privacy URLs from `listing.md` into App Store Connect.
2. The user created the App Store Connect record and selected Full Access. Apple recognizes `com.bjhaid`, and the upload retry succeeded. Do not upload build 8 again. The log is `/tmp/lulie-appstore-upload-retry.log`. The Watch identifier stays `com.bjhaid.lulie`.
3. Set the price to Free; add the listing, Watch screenshots, support and privacy URLs, privacy answers, accurate age-rating answers, availability, and private App Review contact name/phone. Complete Apple's export compliance questions accurately.
4. Complete relevant device acceptance checks in the main README. Prior work did not verify real notification delivery, the minimum watchOS version, full device interaction, or Family Setup operation. Do not advertise those as tested.
5. Build 8 is uploaded. Wait for Apple processing, select the processed build for the matching version, and submit to App Review after the required metadata is complete. The user prefers to complete the remaining steps directly in the App Store Connect website using guided instructions. No API key is needed for that route. Use the prepared listing, public URLs, and Watch screenshots. If the new version page defaults to 1.0, change its Version field to 0.3.4 to match build 8. Fill in the private review contact, choose the processed build, complete pricing/privacy/age-rating and required account declarations, then Add for Review and Submit for Review. Publication can be automatic after approval or manual, as chosen by the user.

## Rebuild

```sh
xcodebuild -project Lulie.xcodeproj -scheme Lulie-AppStore \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath DerivedData/Release/Lulie-Build8.xcarchive \
  -allowProvisioningUpdates archive

xcodebuild -exportArchive \
  -archivePath DerivedData/Release/Lulie-Build8.xcarchive \
  -exportOptionsPlist AppStore/ExportOptions.plist \
  -exportPath DerivedData/Release/AppStore-Build8 \
  -allowProvisioningUpdates
```

Use the original `Lulie` scheme for Watch development. Use `Lulie-AppStore` for distribution. XcodeGen's `project.yml` includes both targets and schemes.

## Apple references

- [Watch-only app information](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-watchos-app-information)
- [Required-reason API declarations](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)
- [App privacy and on-device processing](https://developer.apple.com/app-store/app-privacy-details/)
- [Support URL and review contact](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)
- [Watch screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)

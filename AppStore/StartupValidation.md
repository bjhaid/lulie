# Startup and navigation validation

December 30, 2026; candidate version 0.3.4, build 12.

## Failure and correction

Physical watchOS 27.3.1 crash reports for builds 8 and 9 showed a scene-creation or scene-update watchdog termination (`0x8BADF00D`) after ten seconds. Captured main-thread stacks were in system UI layout; these were not application exceptions in history loading.

Removing the measured viewport/minimum-content-height dependency alone did not resolve the timeout. The working candidate also removes inner vertical scroll containers from Today and Forecast, leaving intrinsic stacks inside the system vertical pager. Tools remains the final, scrollable page. The wearer confirmed the working layout stays open on the upgraded Watch. Glass styling remains enabled.

This isolates the view arrangement that triggered the observed failure. It does not establish which internal OS change caused it, or imply that every nested scroll view is invalid. Apple's [watchOS navigation guidance](https://developer.apple.com/documentation/watchos-apps/creating-an-intuitive-and-effective-ui-in-watchos-10) recommends placing longer, scrollable pages after fixed-height pages.

## Checks

- Physical Watch: build 11 remained running with the same process at 5, 26, and 40 seconds; the wearer confirmed it stays open. Release build 12 was subsequently installed and observed running.
- New physical-device recording: the December 30 clip demonstrates responsive date/year pickers, history/detail, a deletion confirmation and return to history, Settings, and Reminders on watchOS 27.3.1. Expected overlapping-date alerts are visible. A later 67-second physical recording closes those gaps: About shows watchOS 27.3.1 and the Apple Watch Ultra 4 model, the app opens from its launcher around 00:18–00:19, symptoms show Saved by 00:38, the end date is saved by 00:42, and the completed entry is viewed in history afterward. Both recording links and timestamps are saved privately in App Review Notes.
- Physical UI automation: blocked before tests began by the system authentication step. Removed the UI test helper after repeated disappearing passcode prompts. Do not count either attempt as a passing navigation test.
- Simulator navigation: all three UI tests passed on the 46mm Series 12 simulator (watchOS 27.2): cold launch/relaunch/resume; period, date, year, symptom, history, edit, deletion, and past-period flows; Forecast, Settings, Privacy, and both Reminders entry points.
- Small-screen, large-text navigation: the combined UI journey passed on the 40mm SE 3 simulator (watchOS 27.2), with `.xxxLarge` text. It exercised the same editors, history, deletion confirmation, Forecast, Settings, Privacy, and Reminders.
- Core and style checks: all 17 core tests and all seven style-check tests passed. The prebuild Watch style guard and `git diff --check` also passed.
- Distribution: build 12 archives successfully with the original container and Watch identifiers, matching version/build values, and the privacy manifest embedded. Apple validated the upload and build 12 is now selected for store version 1.0. It has not been resubmitted. The Release binary contains neither UI-test session hooks nor temporary diagnostic routing.

Raw crash reports, screenshots, test result bundles, and personal device details remain under ignored `DerivedData/CrashDiagnostics/`.

## Physical acceptance before resubmission

Use the regular Release build, without the UI test helper. Keep each screen responsive beyond the previous ten-second cutoff and return using the system back controls:

1. Cold launch, all three Crown pages, background/foreground, and relaunch.
2. Start period, choose day/month/year, save; select and save symptoms, reopen them, change date, and end the period.
3. Past periods, period detail, edit dates, add a past period, and cancel a deletion confirmation. Delete only an intentionally disposable record.
4. Settings, scroll through Privacy, open and close Reminders from both entry points, and adjust reminder time if desired.
5. Wrist down/up: private information stays hidden when dimmed and the screen recovers when active.

The current physical-device flow has been recorded and verified for Apple's information request. The reviewer-thread reply and resubmission remain outstanding. Simulator checks do not establish real notification delivery, minimum-OS operation, every device model, or Family Setup behavior.

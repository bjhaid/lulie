# Pink and blue glass direction

The family selected **Lulie**, with a cute pink-and-blue identity and a glass flower logo. Public App Store searches found no exact-title match; registration availability still needs confirmation in App Store Connect.

## Applied design skill and platform references

- Installed and applied [watchOS Design Guidelines](https://github.com/ehmo/platform-design-skills/blob/main/skills/watchos/SKILL.md), MIT licensed, installed at `~/.codex/skills/watchos-design-guidelines`. Relevant guidance: glanceable primary action, shallow navigation, Crown-driven vertical pages, legible text, accessible controls, high contrast, Reduce Motion/Transparency, and Always On privacy.
- [Apple: Designing for watchOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-watchos)
- [Apple: Color](https://developer.apple.com/design/human-interface-guidelines/color)
- [Apple: Configuring your app icon](https://developer.apple.com/documentation/xcode/configuring-your-app-icon)
- Liquid Glass availability was checked against Xcode 27.2's watchOS SwiftUICore SDK interface: watchOS 26+. Older supported versions use a tinted gradient/stroke fallback.

## Palette and interface

- Pink: approximately `#FF99C7`, main actions.
- Sky blue: approximately `#99D9FF`, symptoms and estimates.
- Dark ink: approximately `#14172B`, labels on bright glass.
- Dark pink/blue surfaces support native dark-mode Watch UI.
- Three Crown-scrollable pages: Today, next-period estimate, and past periods/reminders/settings.
- The glass mascot appears on Today. Native Liquid Glass actions use stronger tint; informational cards use a weaker tint to preserve text contrast.
- Reduce Transparency or Increase Contrast selects opaque panels. Button press motion respects Reduce Motion. Home hides health information when luminance is reduced. Health content is marked privacy-sensitive.
- Symptom tiles use two columns only on sufficiently wide displays and standard text sizes; smaller screens and larger text use full-width rows. Selected state includes a checkmark and VoiceOver value.

## Artwork and provenance

Generated using the **built-in image generation tool**, then bundled locally. No API key or CLI image-generation workflow was used.

- Transparent glass mascot: `../Lulie/Watch/Assets.xcassets/Companion.imageset/companion-glass.png`.
- Full-resolution opaque icon source: `glass-flower-icon-source.png`.
- Production Watch icon, 1024×1024 RGB with no alpha: `../Lulie/Watch/Assets.xcassets/AppIcon.appiconset/app-icon.png`. Resized with the macOS image utility for asset-catalog packaging.
- Initial flat marks were explorations and are not bundled in the app.

### Final mascot edit prompt

Edit this exact friendly pink-and-blue flower buddy into a polished GLASS logo for an Apple Watch app. Preserve its recognizable rounded petal silhouette, alternating bubblegum pink and sky-blue palette, circular white face, navy dot eyes, tiny curved smile and pink cheeks. Change the flat surface into sculpted translucent colored glass: plump thick rounded lens-like petals, believable refractive edges, subtle internal light, soft curved specular highlights and delicate reflections. A premium cute little glass charm with real volume, not metallic, not hard plastic. Keep the face softly opaque ivory so the eyes and smile stay exceptionally readable at tiny icon size. One centered emblem, no lettering, no extra objects or decorations. Clean silhouette without any colored fringe, noise or particles outside it. Gentle studio lighting, controlled highlights, not overly shiny or photorealistically busy. Generous empty margin, genuine transparent background and clean alpha. This is the final UI mascot/logo asset, square composition, ideally 1024 by 1024 pixels.

### Final icon edit prompt

Create the production Apple Watch app icon from this exact cute GLASS pink-and-blue flower buddy. Preserve this character exactly: same six rounded translucent glass petals, pink and sky-blue colors, softly ivory round face, navy eyes and little smile, pink cheeks, sculpted curved highlights and refractive edges. Change only the background and icon framing. Place the mascot centered on an entirely opaque, uniform midnight-navy background (#171D36). The flower should occupy roughly 76 percent of the square's width, with comfortable margin around every petal so all fit inside the Watch's eventual circular system mask. No text, no outline frame, no rounded-square border, no circular border, no shadows cast onto the background, no additional decorations or objects. Clean finished edges with no colored fringe or stray pixels. Straight-on premium cute glass icon, gentle studio reflections. Square production app icon, 1024 by 1024 pixels. Full-bleed opaque navy background; absolutely no transparency.

## Simulator visual checks

In DEBUG simulator builds only, environment variables support visual inspection without changes to physical-device behavior:
- `LULIE_PREVIEW_PAGE=0|1|2`: Today / forecast / tools.
- `LULIE_PREVIEW_SYMPTOMS=1`: open the active period's symptoms.
- `LULIE_PREVIEW_LARGE_TEXT=1`: simulate XXXL Dynamic Type.
- `LULIE_PREVIEW_SOLID_PANELS=1`: force the opaque accessibility panel treatment.

Example: prefix `xcrun simctl launch <simulator> com.bjhaid.lulie` with `SIMCTL_CHILD_LULIE_PREVIEW_PAGE=1`.

The watchOS simulator reports `simctl ui content_size` and `increase_contrast` unsupported. The preview flags verify layout and the solid fallback; they do not replace real device accessibility testing. Temporary synthetic history is used only in the simulator, with original history restored afterward.

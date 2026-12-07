# Graphite branding assets

The product name is **Graphite**. "Steel" is only the colour-theme name of the
final icon kit; it is not a product name and must not appear as the app label.

## Mark

- Circular three-sector mark with a white ring and a blue centre.
- Steel palette: top `#78909C`, right `#ECEFF1`, left `#B0BEC5`, centre
  `#1A73E8`, ring `#FFFFFF`.
- Adaptive background: `#18181B` (the kit's dark default); `#F5F5F7` is the
  light alternative.
- The adaptive foreground stays inside the 66 dp safe zone.
- The monochrome themed icon uses the same ring/centre geometry and is tinted
  by Android 13+.

The Graphite Steel kit was supplied by the project maintainer for this project.
It is not a GrapheneOS, Vanadium or Chrome APK asset and does not imply
affiliation with those projects. The blue centre is a colour value, not a
Google Chrome logo. Unless a separate notice is supplied, the artwork is
distributed under the project's GPL-2.0-only terms.

## Files

- `graphite-icon.svg` — approved master SVG.
- `source/graphite-1024.png` and `source/graphite-2048.png` — transparent
  master rasters.
- `source/graphite-monochrome.svg` — monochrome master.
- `source/palette.json` — palette values.
- `res_graphite_base/mipmap-*/app_icon.png` — legacy launcher icon, 36–192 px.
- `res_graphite_base/mipmap-*/layered_app_icon.png` — transparent Chromium
  layered foreground asset.
- `res_graphite_base/mipmap-*/layered_app_icon_background.png` — adaptive
  background, 81–432 px.
- `res_graphite_base/mipmap-nodpi/layered_app_icon_foreground.xml` — vector
  adaptive foreground used by the Android build.
- `res_graphite_base/drawable/ic_launcher.xml` and
  `ic_launcher_round.xml` — Chromium overlay resources that replace the
  upstream white adaptive background with `#18181B`.
- `res_graphite_base/drawable/themed_app_icon.xml` — monochrome themed icon.
- `android/` — the kit's standard Android resources, layer PNGs and source
  SVGs.
- `github-web/` — logo, favicon, PWA and social-preview assets for the future
  repository page.
- `store/` — store-style 512 px artwork.
- `preview.png` — 512 px review image.

The final assets are committed so the build does not depend on Pillow or on
the original kit archive.

## Do not

- Do not label the browser "Steel"; it is Graphite.
- Do not use GrapheneOS or Vanadium logos.
- Do not imply affiliation with GrapheneOS, Vanadium or Google Chrome.
- Do not use the icon to represent a modified or unofficial build.

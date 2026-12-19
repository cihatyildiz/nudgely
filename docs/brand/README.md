# Nudgely brand assets

| File | What it is |
|---|---|
| `nudgely-icon.svg` | The app icon source (1024 × 1024, macOS rounded-square tile). Used for 32@2x and up |
| `nudgely-icon-small.svg` | A bolder version for 16 × 16, 16@2x and 32 × 32, so the "n" and ring stay readable |
| `nudgely-icon-1024.png` | The icon as a PNG, used at the top of the README |
| `social-preview.svg`, `.png` | GitHub's link preview image (1280 × 640). Upload it in Settings → General → Social preview |

**The idea:** a lowercase **n** for Nudgely, inside a ring. The orange arc is the time left, like the time disc in the menu bar during a focus session.

## Colours

| Use | Colour |
|---|---|
| Tile | `#2B2F3A` → `#15171D` (top to bottom) |
| Ring track | `#3A3F4D` (`#454B5C` in the small icon) |
| Time arc | `#FFC15E` → `#FF7A59` (`#FF9A5A` flat in the small icon) |
| Letter | `#FFFFFF` |

The social preview uses Helvetica Neue. The icon has no text.

## Regenerating the app icon

The icon set is `App/Resources/Assets.xcassets/AppIcon.appiconset`. With `brew install librsvg`:

```bash
A=App/Resources/Assets.xcassets/AppIcon.appiconset
r() { rsvg-convert -w "$2" -h "$2" "docs/brand/$1" -o "$A/$3"; }
r nudgely-icon-small.svg 16 icon_16x16.png;   r nudgely-icon-small.svg 32 icon_16x16@2x.png
r nudgely-icon-small.svg 32 icon_32x32.png;   r nudgely-icon.svg 64 icon_32x32@2x.png
r nudgely-icon.svg 128 icon_128x128.png;      r nudgely-icon.svg 256 icon_128x128@2x.png
r nudgely-icon.svg 256 icon_256x256.png;      r nudgely-icon.svg 512 icon_256x256@2x.png
r nudgely-icon.svg 512 icon_512x512.png;      r nudgely-icon.svg 1024 icon_512x512@2x.png
cp "$A/icon_512x512@2x.png" docs/brand/nudgely-icon-1024.png
```

## Using the name and icon

The MIT license covers the code, not the Nudgely name or icon. Linking to the project with the icon is fine. If you publish your own build or fork, please give it a different name and icon (see `CONTRIBUTING.md`).

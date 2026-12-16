# Credits and licenses

## Fonts

All fonts are bundled in `assets/fonts/` and are licensed under the
**SIL Open Font License 1.1** (OFL). The OFL allows bundling, embedding and
redistributing the fonts with the game, including commercially. The fonts may
not be sold on their own. Each font's full license text is next to it.

| Font | Used for | File | License | Source |
| --- | --- | --- | --- | --- |
| Barlow Regular, Medium | body text | `Barlow-Regular.ttf`, `Barlow-Medium.ttf` | OFL 1.1, `OFL-barlow.txt` | https://github.com/jpt/barlow |
| Barlow Condensed Bold, ExtraBold | headings, buttons, numbers, banners | `BarlowCondensed-Bold.ttf`, `BarlowCondensed-ExtraBold.ttf` | OFL 1.1, `OFL-barlowcondensed.txt` | https://github.com/jpt/barlow |

Fonts were taken unmodified from the Google Fonts repository
(https://github.com/google/fonts).

## Icons

UI icons are Google Material Symbols (Sharp, filled), licensed under the
**Apache License 2.0**: https://github.com/google/material-design-icons.
The icon path data is in `scripts/ui/brand/brand_icons.gd`; the license text is
`assets/ui/icons/LICENSE-material-symbols.txt`. Keep it with the game.

## Backgrounds and UI art

The app icon (`assets/icon/`) is an original placeholder drawn in code by
`tools/icon/make_icon.py`.

The Glory Cash coin (`assets/ui/glory_cash.png`) is the game's own art, supplied by the
project owner. It is drawn as a full-color icon (`BrandIcons.RASTER`) wherever the
currency is shown.

Panels, badges and UI shapes are original and drawn in code
(`scripts/ui/brand/`, `scripts/ui/ui_kit.gd`). No third-party images, logos or team marks are used. Team names and colors in
`data/career/world.json` are fictional. The score bug's network, "GRIDCAST", is fictional
too; its look is built from code-drawn panels and the bundled OFL fonts.

## Sound effects

`audio/kick.wav`, `audio/achievement.wav` and `audio/trait_unlock.wav` are supplied by the
project owner. Every other sound effect in `audio/` is original, synthesized in code by
`tools/audio/make_sfx.py` (no samples or third-party recordings).

## Engine

Built with Godot Engine (MIT license), https://godotengine.org/license

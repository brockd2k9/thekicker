# App icon

**Placeholder** (a goalpost and a red ball on the brand's dark ink), drawn by
`tools/icon/make_icon.py`. Replace these files with final art whenever it exists; keep the
names and sizes, and keep the subject of the adaptive foreground inside the center 66%.

| File | Size | Used for |
|---|---|---|
| `icon.png` | 1024 x 1024 | Project icon (`application/config/icon`): desktop window, web export, and the fallback for any export icon left empty. iOS export: App Store 1024 icon. |
| `icon_192.png` | 192 x 192 | Android export preset: *Launcher Icons > Main 192 x 192* |
| `icon_adaptive_foreground.png` | 432 x 432, transparent | Android: *Launcher Icons > Adaptive Foreground 432 x 432* |
| `icon_adaptive_background.png` | 432 x 432 | Android: *Launcher Icons > Adaptive Background 432 x 432* |
| `icon_monochrome.png` | 432 x 432, white on transparent | Android 13+ themed icons: *Launcher Icons > Adaptive Monochrome 432 x 432* |
| `icon_store_512.png` | 512 x 512, no transparency | Google Play Console store listing (uploaded there, not exported) |

The export presets live in `export_presets.cfg`, which is not committed (it can hold the
keystore password), so set the Android launcher icons once in **Project > Export** on your
machine.

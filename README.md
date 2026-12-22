# Flås 2027

Resources from the reboot of Flås as an Apple Watch Zone 2 app.

| Path | What it is |
|---|---|
| `analysis/index.html` | Product analysis: calorie model, zones, control loop, first-run data, projection, architecture, build order. Open in a browser. |
| `icon/flas-icon.svg`, `icon/flas-icon-1024.png` | App icon master, full-bleed square. watchOS and iOS apply their own mask. |
| `icon/layers/` | Ground and glyph as separate layers, for a layered icon. |
| `icon/flas-wordmark.svg`, `.png` | FLÅS wordmark on transparent, for the launch screen and the App Store. |
| `icon/reference/old-icon.webp` | The earlier icon. |
| `theme/tokens.json` | Night ride theme: colours, type, shape, rules. |
| `theme/FlasTheme.swift` | The same tokens as SwiftUI. Not compiled yet. |
| `design/project/` | Source of the design canvas (icon, theme, watch screens). |

Online copies: analysis https://claude.ai/artifact/NXbx9kX3KPVSQNTiwUc1K7 · design canvas https://claude.ai/artifact/DrfagZPYcDDEnTpFm13P71

Font: Exo 2 (SIL Open Font License). Download the static files and add them to the watch target before using `FlasTheme.swift`.

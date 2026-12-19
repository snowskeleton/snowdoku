New:
- Home has a new look. Continue, Daily, Lessons, General and Import are now big glass buttons.
- General and each difficulty's levels use the same glass buttons, one per tier or level.
- Lessons, a chapter's page, Statistics, Techniques and every Settings page now sit on glass panels, and so does the Smart Entry welcome screen. A technique's Drill and Puzzle are glass buttons.
- The number keys, hint cards, tutorial and drill cards, and the Solved card now use Liquid Glass.
- The tab bar shrinks while you scroll down a page.

Please test:
- Tap around Home, General, Lessons, Statistics, Techniques and Settings, and play a game, in light and dark mode. Check the keys and cards are easy to read.
- Open a hint and check you can still read it over the keys.

Internal:
- Shared helpers in `App/Shared/Glass.swift` (`glassCard`, `glassButton`, `glassProminentButton`, `glassGroup`) use Liquid Glass on iOS and macOS 26 and fall back to the old materials and bordered buttons on iOS 18 and macOS 15.
- Pad keys sit in one `GlassEffectContainer`.
- Pages built from `GlassPage`, `GlassTileStyle` + `TileLabel` (tiles) and `GlassSection` + `GlassRowStyle` (grouped rows) replace `List` on Home, General, Lessons, chapters, Statistics, Techniques, Settings and the Smart Entry introduction. DEBUG `-freePlay [tier]` opens General and `-settingsPage [page]` opens Settings or one of its pages.

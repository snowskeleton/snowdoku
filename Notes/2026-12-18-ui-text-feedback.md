New:
- The Play screen has shorter names, each in its own box: Daily, Lessons, General and Import.
- Settings use fewer words, and several options have new names: Auto-update notes, Skip rule conflicts, Dynamic grid sizing, Highlight mistakes and Offer autocomplete.
- Drag to add notes has a looping example, and each Highlighting option has a small board that shows what it shades.
- Auto-complete's cell count is a list now, not plus and minus buttons.
- The Keys and Solving method settings are hidden for now.
- Shorter wording across the rest of the app too: the game menu, hints, drills, Free Play, Lessons, Import, Techniques, Statistics and Snowdoku Plus.
- Import's buttons are now Camera, Photos and Files.

Please test:
- Read through Settings and the Play screen and flag anything that reads oddly.
- Turn Drag to add notes off: Skip rule conflicts greys out instead of disappearing.
- Mistakes explains only the option that's picked.

Internal:
- CLAUDE.md no longer requires an explanation under every setting.
- New project skill `ui-labels`: how to word what players see, with the user's own before and after edits and a script that lists long on-screen strings.
- `Scripts/uitests.py` runs the UI tests split by method across simulators on this Mac and the laptop: about 4 minutes instead of 7.

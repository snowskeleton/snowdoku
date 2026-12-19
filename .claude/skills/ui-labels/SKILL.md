---
name: ui-labels
description: How to word anything a player sees in Snowdoku (button and row titles, toggle labels, section headers, footers and helper text, subtitles, picker options, icons). Use before adding or changing any user-visible string in App/, and when reviewing the app's wording.
---

# Labels in Snowdoku

Above all, assume nobody will read your words. Players scan, and most never read a footer. So fewer words are better than more, and a single word is best whenever one will do. Every label has to work for someone who only glances at it.

This is for UI text. Prose (lessons, build notes, What's New) follows the humanizer skill instead.

## Rules

1. **Fewer words. One if you can.** "Import a Puzzle" → "Import". "Today's puzzle" → "Daily". If a word can go without losing the meaning, it goes.
2. **Name the feature; don't describe it.** A label is a proper name, not a sentence about what happens. "Catch near misses" → "Dynamic grid sizing". "Remove notes when placing a digit" → "Auto-update notes". A name is short and something people can talk about. The helper text explains it, if anything does.
3. **Let the screen supply the context.** Don't repeat what the section, page or app already says. Under Lessons, "1 of 37 chapters done" is just "1 of 37".
4. **Numbers and choices go in the control, not the label.** "When 15 or fewer cells remain" plus a stepper → "Remaining cells" plus a picker showing 15. If a label has a value in it, the value belongs in a control.
5. **Helper text: one short line that starts with a strong verb and says what happens.** "Prevent changing a digit after entry." "Removes conflicting notes after entering a digit." "Redoes undo." Don't tell the player what to do ("Clear a cell before you change its digit"), and don't restate the label.
6. **No helper text is fine.** Most settings don't need one. Drop a subtitle or footer that only repeats the label, lists a range ("Any level, Beginner 1 to Impossible") or adds a caveat ("Besides the digits on the board."). The technique toggles on Smart Entry's page have none.
7. **Show it instead.** When a behavior really needs explaining, draw it: a looping demo (`SmartEntryDemoView`, `DragNotesDemoView`) or a small board (`HighlightExampleView`). A picture gets looked at; a paragraph doesn't get read.
8. **Explain only what's picked.** A picker's footer describes the current choice, never every option (`MistakeMode.detail`). Off often needs nothing.
9. **Use the player's sudoku words.** Candidates, entries, rule conflicts, techniques, naked pairs. Sudoku players know them, so don't paraphrase. Prefer "candidates" to "notes" in new text.
10. **Hide what isn't ready instead of explaining it.** If a setting needs a paragraph to justify itself, ask whether it should be shown yet (the Keys and Solving method sections are commented out for this reason).
11. **Literal icons.** Pick the SF Symbol that is the thing: `camera`, not `camera.viewfinder`; `gift` for What's New, not `sparkles`. Avoid decorative symbols, sparkles above all.
12. **Group related things.** A setting goes under the header it belongs to (Dynamic grid sizing went under Typo protection), not under a new header of its own.

## Before and after (the user's own edits, Dec 2026)

| Before | After | Rule |
|---|---|---|
| Today's puzzle | Daily | 1 |
| Campaign | Lessons | 2 |
| 1 of 37 chapters done | 1 of 37 | 3 |
| Free Play / "Any level, Beginner 1 to Impossible" | General (no subtitle) | 1, 6 |
| Import a Puzzle | Import | 1 |
| The pad adds notes. When only one digit can fit in a cell, tapping that digit places it. | Automatically switch between candidates and full entries based on your notes. | 9 |
| What it can use | Techniques | 2, 9 |
| (a sentence under each technique toggle) | (none) | 6 |
| Puts back what Undo took away. | Redoes undo. | 1, 5 |
| Remove notes when placing a digit / "Placing a digit removes that digit from the notes in its row, column and box." | Auto-update notes / "Removes conflicting notes after entering a digit." | 2, 5 |
| Skip notes that break a rule | Skip rule conflicts | 1, 9 |
| Catch near misses (under Touch) | Dynamic grid sizing (under Typo protection) | 2, 12 |
| Clear a cell before you change its digit. | Prevent changing a digit after entry. | 5 |
| Enter the same digit again to take it back. | Undo consequences after removing the most recently entered digit. | 5 |
| Show mistakes / one footer for every option | Highlight mistakes / footer for the picked option only | 2, 8 |
| A note turns red when its row, column or box already has that digit. | Show errors in candidates, not just entries. | 5, 9 |
| Offer to finish obvious endgames | Offer autocomplete | 1, 2 |
| When 15 or fewer cells remain (stepper) | Remaining cells (picker) | 4 |
| Shows a Finish button near the end, when the rest is easy. Not on Beginner. | Offer to autocomplete a game with only obvious moves. | 5 |
| Matching digits (text only) | Matching digits + a small board | 7 |
| `camera.viewfinder`, `sparkles` | `camera`, `gift` | 11 |

## Checklist for every new string

- Can it be one word? Two? Cut until it breaks, then add one back.
- Is it a name, or a sentence describing behavior? Make it a name.
- Does the page or section already say part of it? Cut that part.
- Is there a number or a choice in it? Move that into a control.
- Does it need helper text at all? If it does, is it one line starting with a verb?
- Would a picture explain it better?
- Does the icon literally show the thing?
- Run `.claude/skills/ui-labels/long-labels.py` to list on-screen strings over four words, and look hard at each one.

When you rename something, update the UI tests that find it by label (`app.switches["…"]`, `app.staticTexts["…"]`), and mention any page titles the new name now disagrees with.

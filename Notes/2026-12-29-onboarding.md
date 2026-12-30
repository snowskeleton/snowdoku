New:
- New players get a new introduction. It asks how much sudoku you know, then teaches you on a real board, from the first rule if you need it.
- The introduction ends with a choice of play style, with a small demo of each.
- New players see a Start button on Home until they've played something, and a few one-line tips in their first games.
- General is now called Open Play. Each difficulty shows how many levels it has. The techniques are listed on the levels themselves.

Please test:
- Go to Settings, About, Introduction and try all three answers. You have to finish it to get back, and picking "I am very good at Sudoku" is the shortest way.
- Tap wrong digits and wrong squares during the lessons. Tell us if a step ever confuses you or won't move on.

Internal:
- The introduction plays on a real `Game` with default entry settings, so its steps follow `BoardRules`. It replaces the Smart Entry introduction and its simplified practice row.
- Metrics: `onboarding_level`, `onboarding_step`, `onboarding_finished` and `first_puzzle_finished` replace `intro_finished`.

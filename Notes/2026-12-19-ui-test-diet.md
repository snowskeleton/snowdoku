New:
- The board stays put when you turn on Guide Me or find a drill's move. It used to shift down a little.

Please test:
- Turn on Guide Me from the game menu, then finish a drill. The board shouldn't move either time.

Internal:
- The UI tests now check only layout and gestures: 7 tests in about 3.5 minutes instead of 118 tests in about 18. LayoutTests steps each configuration through every floating panel on an iPhone SE and an iPad mini (both orientations) and checks that nothing covers the board, keys fit and don't overlap, and the board never moves. BoardGestureTests checks that taps, drags, long presses and near-miss taps reach the right cells, and SmokeTests runs once through the app.
- The rules the old UI tests checked are covered by logic and engine tests. New: BoardInputGameTests, CampaignProgressTests, and when Finish is offered in AutoCompleteGameTests.
- `Scripts/uitests.sh` replaces `Scripts/uitests.py`, and CLAUDE.md now says what each kind of test is for, with a 5 minute budget for the UI run.
- Known: on the iPhone SE the Finish pill sits over the bottom of the board.

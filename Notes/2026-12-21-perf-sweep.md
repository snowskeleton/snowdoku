New:
- The Smart Entry examples in Settings and in the first-launch introduction use much less battery while they play.
- The first new game or daily after opening the app starts faster.

Please test:
- Open Settings > Entry > Smart Entry, and the introduction on a fresh install, and check the examples look and play as before.
- Start a new game from General, then play today's daily.

Internal:
- The window's game store is made once. It used to be rebuilt every time the app's body re-ran, and in Debug builds a saved tutorial game made that loop forever at full CPU, writing a huge move log.
- The puzzle bank is read through an index (BankIndex): one pass finds each line's level, and only the served puzzle is parsed. Same puzzles and dailies as before.
- The looping demos draw their digits as Canvas symbols, laid out once, and pause when off screen.
- RevenueCat starts after the first frame instead of in the app's init.
- Saved statistics with one unreadable entry keep the rest, and report it; unreadable saves are kept under a .unreadable key before being replaced.
- Fixed the app's and UI tests' compiler warnings, and ads ask for consent again after a failed attempt.

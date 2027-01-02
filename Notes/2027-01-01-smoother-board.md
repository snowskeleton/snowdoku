New:
- The board is smoother: selecting cells, writing notes, highlighting a digit, Fill and the numbers arriving at the start of a game.
- Hints and Guide Me no longer freeze the app on Impossible puzzles. If the next move takes a moment to find, the Hint key pulses or the last guide card fades until it's ready.

Please test:
- On an Impossible puzzle, use Hint and Guide Me for a while. Keep tapping cells while one is being worked out.
- With Glass on and every candidate filled in, switch between digits quickly. Does it keep up, and does the glass look the same as before?
- Leave a few puzzles half done, close the app and open it again. Each one should be where you left it.

Internal:
- The planner's searches (Master 2 and up) run off the main thread and reuse the boards they have already solved. The moves are the same as before.
- A cell is drawn again only when something it shows changes (`CellContext`). Glass with nothing in it isn't drawn, and the light on all the glass is one layer.
- A move saves once, and encodes only the game being played.

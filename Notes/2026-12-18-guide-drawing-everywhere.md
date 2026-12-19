New:
- Hints now draw their move the same way Guide Me does. For a technique that takes notes out (wings, X-Wings and other fish, Skyscrapers, Kites, Pointing, Claiming, pairs and triples), "Show more" frames the pattern in orange. The answer then adds teal arrows to every note it removes. For a hidden single or a Pair Single, each reason gets its own color and a line that crosses off the other spots.
- The guided first puzzle of a campaign tutorial draws its move the same way. So do the "In a real puzzle" examples in lessons and on technique pages.
- A Pair Single's marks and locks show in their color even before you've noted them, so every crossed-off cell has a reason on the board.

Please test:
- Ask for hints in a Hard or Expert game and press Show more. The pattern stage should show the frames without arrows, and the answer should show the arrows.
- Ask for a hint on a hidden single and on a Pair Single (Beginner levels). Every other spot in the box or line should be crossed off.
- Play the first tutorial of the X-Wing, XY-Wing, Skyscraper and Pair Singles chapters, and check the drawing makes the move clear.
- Open a lesson's "In a real puzzle" example and check the boards draw the same way.

Internal:
- GuideDrawing (engine) builds the guide's rays or shape for any Step. GuideShape.all lays one shape per removed digit over each other, and gives nil unless every digit has one. Pair Singles add rays from the step's own marks and locks for spots the board's notes don't explain.
- BoardContext now picks the drawing for guided mode, hints (from the pattern level, arrows only at the answer) and guided tutorials. The board keys the animation on drawingKey. While a drawing shows, the hint's house tint and highlights give way to it, except the single's own cell and ghost notes.
- NotesView shows a ray's cause notes even when they aren't on the board.
- GuideDrawingTests: over the bundled drills, singles cross off every other spot and shapes reach every removed note.

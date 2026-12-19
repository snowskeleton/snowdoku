New:
- The board stays the same size at every text size, even the largest accessibility sizes. The difficulty and timer now sit in the bar at the top, so the board has more room.
- Digits on the number keys get bigger with your text size. The keys stay the same size.
- At large text sizes, hints, tutorial cards and drill results stay on screen. Long text scrolls inside the card, and the buttons stack when they don't fit in one row.
- A tutorial's card now sits over the number keys, like a hint, so the whole board stays in view. Close it to get back to the keys.
- Home, What's New, Import and the Smart Entry intro no longer split words or cut off titles at the largest text sizes.

Please test:
- Turn up the text size in iOS Settings (Accessibility, Display & Text Size, Larger Text). Then play a game, open a hint and try a lesson's tutorial.
- In a tutorial, close the card and check the keys still work.

Internal:
- The board takes its size first and the keys shrink to fit under it, down to 70% of their height. Key heights no longer scale with text size; their digits and icons do, up to what the key holds.
- Hint, drill, guide and coach cards are capped at the AX2 text size and scroll past their height limit (`FitsOrScrolls`); card buttons stack when they don't fit (`CardButtons`).
- LayoutTests.testSmartPadWithLargestText checks that the board is exactly the same at the default size and at AX5, with every hint level fitting beside it.

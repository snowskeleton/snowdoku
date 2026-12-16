Internal:
- Nightly builds run on GitHub Actions instead of this Mac, and take their build number from the tag.
- Build notes are written with each change, as files in Notes/. The nightly merges them, with no AI step.
- CI is shorter: the photo import tests run only locally, the engine tests only when the engine or its data changes, and the macOS build runs beside the iOS tests.

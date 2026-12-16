# Build notes

Every change that lands on `dev` adds a note file here, in the same commit or
PR: `Notes/<YYYY-MM-DD>-<short-slug>.md`. The nightly build merges the files
added since the previous build into its notes (`.github/scripts/build_notes.py`),
so no notes get written at build time. Files are never edited or removed after
they land; they're the change log.

```
New:
- What changed, in player terms. Testers see it (What to Test).

Please test:
- What to try. Testers see it.

Internal:
- Engine, tooling or data work players can't see. Kept in the build tag
  and here; testers never see it.
```

Every section is optional, but a file needs at least one line. Lines start
with `- ` (two spaces continue one). Keep them short and plain, run through the
humanizer skill, with no en or em dashes. CI checks the files of every PR
(`build_notes.py --check`) and fails a PR that adds none.

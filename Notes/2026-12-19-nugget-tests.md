Internal:
- Tests run on nugget, the Mac mini, as a self-hosted runner. The nightly build runs the whole suite there, UI tests included, before uploading.
- A PR needs a "Logic tests" pass from a Mac before it merges: nugget through the Tests workflow, or tests.sh --post on any checkout. GitHub runs no Mac jobs by itself anymore.

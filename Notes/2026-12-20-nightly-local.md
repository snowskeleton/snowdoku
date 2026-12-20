Internal:
- Nightly builds no longer use GitHub Actions at all: nugget runs the tests, tags and uploads to TestFlight from a local script. Pushing a build tag no longer starts an upload on GitHub; the TestFlight workflow is now a by-hand fallback for when nugget is down. A tag that never made it to TestFlight gets uploaded the next night.

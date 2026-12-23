New:
- Snowdoku for the Mac is in TestFlight now, with every build.

Internal:
- The nightly uploads each build for iOS and macOS, with the same build number (upload.sh takes ios or macos to do only one). testflight.sh takes the platform, and nightly.sh re-uploads only the platforms a build is missing.

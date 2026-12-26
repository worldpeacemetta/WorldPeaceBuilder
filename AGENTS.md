# WorldPeaceBuilder

Use the existing checkout. Cloud tasks are isolated. Do not create a worktree unless requested. Check git status and compare with origin/main before starting. Preserve local changes.

## À Table (MacroTracker)

- The Android app is Flutter in mobile/. The root React app is separate. Read mobile/RELEASING.md for Android changes, updates and delivery.
- Use Flutter 3.41.9, matching private CI. In mobile/ run `flutter pub get --enforce-lockfile`, `flutter test --no-pub` and `flutter analyze --no-pub`. Compare existing findings before attributing failures. Keep the lockfile tracked.
- Work on a feature branch for review. Keep extra costs at $0. Personal account worldpeacemetta only. Never use a professional account, upload credentials, or add public signing workflows.
- Android signing and private delivery belong exclusively in worldpeacemetta/AppDistribution. Never sign with a local debug key for delivery. Do not publish, merge or install without user authorization.

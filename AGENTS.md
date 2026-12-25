# AGENTS.md

How to build and test. The rules are in `CLAUDE.md`.

## Folders

- `ios/`: the iOS app (SwiftUI, iOS 26 and up). No outside packages, no project generator:
  folders are synchronized, so a new file needs no project change.
- `android/`: the Android app. Not there yet.
- `src/`, `App.tsx`: the Expo app. Reference only, no changes.
- `assets/`: original pictures and the truck model.
- `docs/`: design and plans.

## iOS

Run from the repository, with the ID of a simulator (`xcrun simctl list devices`):

```
xcodebuild build -project ios/Trucky.xcodeproj -scheme Trucky -destination "id=<simulator>"
xcodebuild test -project ios/Trucky.xcodeproj -scheme Trucky -destination "id=<simulator>"
```

The tests never call real services.

For a phone, or another route server: copy `ios/Config/Local.example.xcconfig` to
`ios/Config/Local.xcconfig` (not in git).

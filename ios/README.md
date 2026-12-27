# Attendance Profiler for iPhone

A native SwiftUI app with the same features, backend and look as the Android app in `../app`.
Both apps read and write the same Firebase project, so an organizer on Android and a participant
on iPhone see the same events, applications, teams and results.

> **Not yet built.** This code was written without access to a Mac, so the app has never been
> compiled or run. The rules package (`AttendanceCore`) is tested; the screens and the Firebase
> layer have only been syntax-checked. Expect to fix some compiler errors the first time you open
> it in Xcode.

## What's here

| Folder | What it is |
| --- | --- |
| `AttendanceCore/` | A Swift package with no UI or Firebase in it: the models, attendance profiling, judging and leaderboard rules, QR pass and team code formats, and date wording. It is a port of the Android `data/` and `profiling/` code, with tests. |
| `AttendanceProfiler/App/` | App start-up, the signed-in session, the tab bar and the routes between screens. |
| `AttendanceProfiler/Data/` | Firebase: sign-in (`AuthService`), every read and write (`Repository`, which follows the Android `AttendanceRepository` function for function), and `Live`, which keeps a screen's data up to date. |
| `AttendanceProfiler/Design/` | The shared look: palette, backdrop, moulded (neumorphic) cards and rows, stat tiles, hero cards with generated cover art, badges, the attendance ring, QR codes and the camera scanner. |
| `AttendanceProfiler/Features/` | The screens: sign-in, Home, events and the check-in desk, applications, people, teams and projects, judging and results. |
| `project.yml` | The project definition for [XcodeGen](https://github.com/yonaskolb/XcodeGen). The Xcode project itself is generated, not checked in. |

## Building

You need a Mac with Xcode 16 or later.

```sh
brew install xcodegen
cd ios
xcodegen                         # writes AttendanceProfiler.xcodeproj
open AttendanceProfiler.xcodeproj
```

Xcode downloads the Firebase SDK the first time. Then choose one backend:

**Your Firebase project.** In the Firebase console, add an iOS app with the bundle id
`com.example.attendanceprofiler` to the same project the Android app uses, download
`GoogleService-Info.plist`, and put it in `ios/AttendanceProfiler/`. Run `xcodegen` again so the
file is included. The file is ignored by git.

**The local emulators.** Start them from `../firebase` (`npm run emulators`, and `npm run seed` for
sample data; see the main README). In Xcode choose Product > Scheme > Edit Scheme > Run >
Arguments and tick the `FIREBASE_EMULATOR_HOST` environment variable. The value `127.0.0.1` works
in the iOS Simulator; on a real iPhone, change it to your Mac's address on the local network. No
plist is needed.

Without either, the app opens on a "Backend not configured" screen.

To run on your own iPhone, pick your team under Signing & Capabilities. The camera scanner needs a
real device; the Simulator has no camera, so use manual search at the check-in desk there.

## Testing the rules

`AttendanceCore` builds and tests on macOS and Linux without Xcode:

```sh
cd ios/AttendanceCore
swift test
```

## How it differs from Android

- **Colour.** Android 12+ takes its colours from the wallpaper. iOS has no equivalent, so iPhone
  always uses the indigo and plum brand palette. Light and dark follow the phone, with the same
  Auto / Light / Dark setting on the Home screen.
- **Navigation.** Standard iOS: a tab bar, swipe back, large titles on the tab screens, and sheets
  for the pass, settings and the scanner.
- **Scanner.** AVFoundation rather than Google's code scanner, so it needs camera permission.
- **Keeping the two in step.** The Firestore layout and the limits it enforces live in
  `../firebase/firestore.rules`. A change to the rules, to a model, or to a limit such as the team
  lock period needs the same change in `AttendanceCore` and in the Android `data/` package.

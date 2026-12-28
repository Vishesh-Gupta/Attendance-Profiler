# Attendance Profiler

[![Android](https://github.com/Vishesh-Gupta/Attendance-Profiler/actions/workflows/android.yml/badge.svg)](https://github.com/Vishesh-Gupta/Attendance-Profiler/actions/workflows/android.yml)
[![Firebase](https://github.com/Vishesh-Gupta/Attendance-Profiler/actions/workflows/firebase.yml/badge.svg)](https://github.com/Vishesh-Gupta/Attendance-Profiler/actions/workflows/firebase.yml)

An Android app (Kotlin + Jetpack Compose + Firebase) for running check-in at recurring events like
Hack the North, and profiling everyone by their attendance history across events.

Organizers, participants, judges and volunteers all use the same app. What each person can do
depends on their role.

There is also a native **iPhone app** (SwiftUI) in [`ios/`](ios/README.md) with the same features
and look. Both apps use the same Firebase project, so people can mix Android and iPhone at one
event.

## Roles

After signing in, everyone lands on their **Profile**. Each role gets its own tabs and only sees
data that's meant for it.

| | Participant | Judge | Volunteer | Organizer |
|---|:-:|:-:|:-:|:-:|
| Tabs | Profile, Events, My projects | Profile, Events, Judging | Profile, Events | Profile, Events, People, Projects |
| Own profile, QR pass, own attendance, event calendar, apply to events | ✓ | ✓ | ✓ | ✓ |
| Create, join or switch team projects at events they've confirmed for | ✓ | | | |
| See published results; teams see their own scores and notes | ✓ | ✓ | ✓ | ✓ |
| See and score the projects assigned to them (only their own scores) | | ✓ | | |
| Check people in (QR or manual), see arrivals; participants must be confirmed | | | ✓ | ✓ |
| See everyone: people directory, attendance profiles, event stats, all scores, leaderboard | | | | ✓ |
| Review applications (approve, waitlist, decline); applicants are emailed and confirm by email | | | | ✓ |
| Assign judges, publish results, create/delete events, remove projects, change roles | | | | ✓ |

Everyone signs up as a **participant**. Organizers promote people from the person's profile
(People tab → tap someone → *Change role*). The Firestore security rules in
`firebase/firestore.rules` enforce this table on the server, so a modified client can't get around it.

## Features

- **Sign in / create account** with email and password, including password reset.
- **Profile**: your details (editable), a full-brightness QR check-in pass, your attendance history,
  and a role-specific section:
  - Participants: your team projects.
  - Judges: how many projects you've been assigned, scored and have left.
  - Volunteers: how many people you've checked in, total and today.
  - Organizers: an overview of people by role, upcoming events, check-ins and projects.
- **Events: list or calendar.** The calendar is a month grid with a dot on days that have events.
  Multi-day events (like a hackathon weekend) appear on every day they span. Tap a day to see its
  events. Organizers can tap + to create an event starting on the selected day, then pick its
  dates from a calendar. They can edit an event's details and dates later from the event page (the
  team deadline moves with the start date).
- **Applications**: registering for an event is an application that organizers review by hand.
  1. People **apply**. Their status shows on the event page.
  2. Organizers open **Applications** from the event page and **approve, waitlist or decline**.
     Each applicant shows their attendance history from other events (tier, attendance rate,
     no-shows) to help decide. Every decision asks for confirmation, and Undo moves a decision back
     to pending.
  3. The applicant is **emailed the decision automatically**. The approval email has a
     **Confirm my spot** button.
  4. The button opens a small page with a Confirm button. Tapping it marks the spot **Confirmed**
     and emails a receipt with next steps. Merely opening the link changes nothing, so email
     security scanners that open every link can't confirm on someone's behalf.
  - **Only confirmed people continue.** Only confirmed participants can form or join teams, and
    participants can't be checked in until they're confirmed. Judges, volunteers and organizers
    can be checked in without applying.
  - Confirmation links can't be guessed, are stored only on the server, and stop working if an
    organizer undoes or changes the approval.
  - Approved people who lost the email can tap **Resend confirmation email** in the app (at most
    once every 5 minutes).
  - Organizers can **Mark confirmed** someone who confirmed another way, and can
    **Approve/Confirm & check in** at the desk, including walk-ins who never applied.
  - Organizers see where each applicant is: "Approval emailed. Waiting for them to confirm",
    "Confirmed from the email", and so on.
  - Applicants can withdraw ("I can't make it" once confirmed), and applying again puts them back
    in the queue. **Approved and confirmed people can't withdraw in the final 14 days before the
    event.** Pending applicants still can, and organizers can still remove anyone.
  - Anyone who stops being confirmed (they withdraw, or an organizer changes or removes their
    application) is taken off their team automatically. A team left with nobody is deleted.
- **QR check-in desk** (volunteers and organizers): scan someone's pass, or search for them by name
  if they don't have their phone. A large green, amber or red card shows the result. Each person can
  only check in once per event. The desk opens the day before an event starts (for early badge
  pickup) and closes when the event ends.
- **Teams**: everyone registers with their own account, then builds a project together. Teams can
  form as soon as people confirm their spot; nobody has to wait for check-in. One teammate creates
  the team project and gets a **team code** (like `ABCDE-FGHJK`) with a QR code and a Share button.
  Teammates join by scanning that QR code or typing the code. Rules:
  - Teams have at most 4 members.
  - You must be approved and have confirmed your spot to create or join a team (check-in isn't
    needed).
  - **Teams lock 14 days before the event starts.** After that nobody can create, join, leave or
    switch teams. Members can keep editing the project details until the event ends. The app, the
    approval email and the confirmation email all show the deadline.
  - Each person can be on only one team per event. To switch, leave your current team first, then
    join or start another.
  - Any member can edit the project until the event ends. Before the lock, the last member to
    leave deletes the project.
- **Judge assignment** (organizers): *Auto-assign judges* gives every project the chosen number of
  judges and balances the load across judges, keeping any existing assignments. Organizers can also
  assign or unassign judges by hand on each project. Judges only see and score the projects
  assigned to them.
- **Judging**: judges get a to-do list with progress for each event. They score each project 1–10
  on Innovation, Technical difficulty, Design and Impact, plus notes. Judges can't see each other's
  scores.
- **Leaderboard** (organizers): projects ranked by average total across judges (ties share a rank),
  showing how many assigned judges have scored each one. Tap a project to see every judge's
  breakdown.
- **Published results**: organizers publish a snapshot of the leaderboard, and can update or
  unpublish it later. Once results are published:
  - Everyone can see the rankings from the event page.
  - Each team also sees its own per-criterion averages and judges' notes. Judges are shown as
    "Judge 1", "Judge 2" and so on, not by name.
- **People** (organizers): search, filter by role, sort by attendance, and open anyone's profile
  with their attendance history and projects.

## How profiling works

The logic is in `profiling/AttendanceProfiler.kt`. It's plain Kotlin and has unit tests.

- A person's history starts at their **first engagement**: the first event they checked in to, or
  registered for and missed. Events before that don't count against them.
- A **no-show** is an event that has ended, which they confirmed a spot for but never checked in
  to. Unconfirmed, pending, waitlisted and declined applications never count against anyone.
  Events that are still running or haven't started never count as missed.
- **Attendance rate** = events attended ÷ eligible events since first engagement.
- **Tiers**: 1 event is First-timer, 2 to 3 is Returning, 4 or more is Veteran.
- At an event, someone is a **first-timer** if they have no check-in at any earlier event.

## Backend: Firebase

Data lives in **Cloud Firestore**, and accounts use **Firebase Authentication**.

```
users/{uid}                                       name, email, organization, role, createdAt
events/{eventId}                                  name, location, description, startEpochDay,
                                                  endEpochDay, createdBy, createdAt
events/{eventId}/checkIns/{uid}                   userId, checkedInAt, checkedInBy, method (QR | MANUAL)
events/{eventId}/registrations/{uid}              userId, registeredAt, status (PENDING | APPROVED |
                                                  CONFIRMED | WAITLISTED | DECLINED), reviewedBy,
                                                  reviewedAt, confirmedAt, confirmedVia,
                                                  resendRequestedAt, notifiedStatus, notifiedAt
events/{eventId}/projects/{teamCode}              title, description, link, memberIds,
                                                  members {uid: name}, createdBy, assignedJudges,
                                                  createdAt, updatedAt
events/{eventId}/projects/{teamCode}/scores/{judgeUid}
                                                  judgeId, innovation, technical, design, impact,
                                                  comment, updatedAt
events/{eventId}/teamMembers/{uid}                projectId
events/{eventId}/results/leaderboard              entries, publishedAt, publishedBy
mail/{id}                                         outgoing email (Cloud Functions only)
confirmTokens/{token}                             confirmation links (Cloud Functions only)
```

Using people's uids as document ids gives each person at most one check-in and registration per
event, and each judge one score per project. `teamMembers/{uid}` can only be created once, which
limits each person to one team per event. The rules use `getAfter()` to require that every write
changing a team updates the project and these records together.

### One-time setup

1. Create a project in the [Firebase console](https://console.firebase.google.com/).
2. **Authentication** → Sign-in method → enable **Email/Password**.
3. **Firestore Database** → create a database.
4. **Project settings** → add an Android app with package name `com.example.android.htn`, download
   `google-services.json` and put it in `app/`. Without this file the app still builds, but it only
   shows setup instructions.
5. **Email** (for application decisions). This needs the pay-as-you-go **Blaze** plan, because it
   uses Cloud Functions and an extension.
   - Upgrade the project to Blaze in the Firebase console.
   - Get SMTP credentials from an email provider (for example SendGrid, Mailgun, or a Gmail app
     password).
   - Install the Trigger Email extension, and set its collection to `mail` and its SMTP connection
     to your provider:
     ```
     cd firebase
     npx firebase ext:install firebase/firestore-send-email
     ```
6. Deploy the security rules, indexes and the Cloud Functions (`onRegistrationDecision` sends
   emails; `confirmAttendance` is the page behind the "Confirm my spot" button;
   `removeFromTeamWhenUnconfirmed` and `syncTeamMemberName` keep teams consistent):
   ```
   cd firebase
   npm install && (cd functions && npm install)
   npx firebase login
   npx firebase use --add        # pick your project
   npm run deploy
   ```
   By default the button links to
   `https://us-central1-<project-id>.cloudfunctions.net/confirmAttendance`. To use your own domain,
   set the `CONFIRM_BASE_URL` environment variable for the functions (in `firebase/functions/.env`).
7. **Create the first organizer**: sign up in the app, then in the Firebase console open
   Firestore → `users` → your document and change `role` to `ORGANIZER`. After that, promote
   everyone else from inside the app.

## Project layout

```
app/src/main/java/com/example/android/htn/
├── data/        Firebase auth + Firestore repositories, models, QR pass format
├── profiling/   AttendanceProfiler (attendance profiles, event stats) and Judging (leaderboard)
└── ui/          Compose screens: auth, profile, events + calendar + check-in desk, projects, people
firebase/        Firestore security rules, indexes, the email Cloud Function, and their tests
ios/             The iPhone app (SwiftUI). See ios/README.md
```

## Design

The app uses Material 3 Expressive (`MaterialExpressiveTheme`, Compose Material 3 1.5) and adapts
to the phone and the person without any settings:

- **Colour** comes from the phone's wallpaper on Android 12+ (the indigo brand palette in
  `ui/theme/Theme.kt` elsewhere), in light and dark, including the screen shown while the app starts.
- **Light and dark** follow the phone's own setting by default (Auto). Settings on the Home screen
  can pin the app to Light or Dark instead; the choice is remembered on that phone.
- **App icon** has a one-colour layer, so it joins Android 13+ themed icons.
- **Home** greets you by time of day and leads with your next event: a countdown, your progress
  from applied to checked in, and what to do next. Organizers see how many applications are waiting.
- **People and events** each keep their own accent colour and shape, drawn from the current palette.
- **Status** is colour-coded the same way everywhere (green confirmed or checked in, amber waiting
  for confirmation, red declined), and the check-in desk buzzes differently for "in" and "stop".

Every screen shares one look, defined in `ui/components/Surfaces.kt`:

- **Backdrop:** a wash of the theme's colours with large, slowly turning watermark shapes
  (`AppBackground`), visible through transparent scaffolds (`AppScaffold`).
- **Cards and rows:** one soft, moulded (neumorphic) style (`AppCard`, `AppListItem`): surfaces
  look raised out of the backdrop, with a highlight on one side and a tinted shadow on the other,
  and wells, dials and bars look pressed in (`ui/components/Neumorphic.kt`). Cards can carry a
  watermark icon in the corner. Coloured cards are reserved for status.
- **Pictures:** there are no bundled images. Each event gets generated cover art (`CoverArt`) and
  empty and welcome screens get an `Illustration`, both built from Material shapes in theme colours.
- **Density:** layouts are compact so more fits before you scroll: list rows are two lines tall,
  stat tiles carry their icon in the corner, attendance fits in one card, headings share a line
  with their shortcut, and long descriptions start at three lines with "Read more".
- **Motion:** cards ease in, numbers count up, the attendance ring sweeps, screens fade and scale
  between each other, and the cover art and backdrop drift slowly.

The other shared pieces (hero cards, step tracker, attendance ring, status pills, avatars) live in
`ui/components/Components.kt`. New screens should use these rather than raw Material cards.

## Building and testing

Requires JDK 21 and the Android SDK (compileSdk 37.2, minSdk 26). QR scanning uses Google's code
scanner, which needs Google Play services on the device and no camera permission.

```
./gradlew assembleDebug         # build the APK
./gradlew testDebugUnitTest     # profiler, judging, calendar, QR pass and role unit tests
cd firebase && npm install && (cd functions && npm install) && npm test
                                # security rules, email templates, the email function and the
                                # confirmation page
                                # (runs the Firestore and Functions emulators; needs Java)
cd firebase && npm run test:app # drives the real app from sign-up to check-in (see below)
```

## Running locally without a Firebase project

The app can run entirely against the [Firebase emulators](https://firebase.google.com/docs/emulator-suite)
on your machine: no Firebase project, `google-services.json` or billing plan needed.

1. Start the emulators (Auth, Firestore and the Cloud Functions) and leave them running:
   ```
   cd firebase
   npm install && (cd functions && npm install)
   npm run emulators
   ```
   The Emulator UI at http://localhost:4000 shows the data, including the emails queued in the
   `mail` collection. Data is discarded when the emulators stop.
2. Install a build that points at them on an Android emulator (`10.0.2.2` is how an Android emulator
   reaches your computer; for a phone, use your computer's address on the Wi-Fi network):
   ```
   ./gradlew installDebug -PfirebaseEmulatorHost=10.0.2.2
   ```
3. Create an account in the app, then make it an organizer:
   ```
   cd firebase && npm run make-organizer -- you@example.com
   ```
4. To confirm an approved applicant, open the "Confirm your spot" link from their message in the
   `mail` collection in a browser on your computer.

### Automated flow test

`npm run test:app` (in `firebase/`) starts the emulators and runs `AppFlowTest`, which drives the
app's real screens through a whole event: an organizer signs up, creates and edits an event; a
participant signs up and applies; the organizer approves; the participant confirms from the emailed
link and creates a team; and the organizer checks them in. It runs on the JVM with Robolectric, so
it needs no device, and saves a screenshot of each step to `app/build/flow-screenshots/`. The camera
QR scanner isn't covered: it needs Google Play services on a real device.

### Sample data

`npm run seed` (in `firebase/`, with the emulators running) fills them with a realistic amount of
made-up data: 48 accounts across all four roles, 13 events from last year to next year, applications
in every state, check-ins, teams, scores and published results. It deliberately includes awkward
content, such as very long names and titles, names in other scripts, and events with nothing filled
in. Every account's password is `password123`; `organizer@demo.test`, `ada@demo.test`,
`judge@demo.test` and `volunteer@demo.test` are good ones to start with.

`npm run test:screens` seeds the emulators and then walks every screen as each role, once on a
typical phone and once on a small phone with large text, saving screenshots to
`app/build/flow-screenshots/seeded/`. It fails if a screen can't be reached; the screenshots are for
checking by eye that nothing is cut off or squeezed.

## Continuous integration

GitHub Actions runs on every pull request and on every push to `main`:

- **Android** (`.github/workflows/android.yml`): builds the debug APK, runs the unit tests and runs
  Android Lint on JDK 21. Lint fails the build on errors; warnings are listed in the report.
  Test and lint reports are uploaded as the `android-reports` artifact. A second job runs the
  automated flow test above and uploads its screenshots as `flow-screenshots`.
- **Firebase** (`.github/workflows/firebase.yml`): installs `firebase/` and `firebase/functions/`
  and runs `npm test`, which tests the security rules, email templates and Cloud Functions on the
  Firestore and Functions emulators.
- **iOS** (`.github/workflows/ios.yml`): on a Mac runner, tests the shared rules package, builds
  the iPhone app and walks every screen in the Simulator against sample data. Screenshots are
  uploaded as `ios-screenshots`. It runs on any push that changes `ios/`.

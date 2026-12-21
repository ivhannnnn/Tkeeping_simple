# Tkeeping Simple (OJT, no location)

Daily time record (DTR) app for an OJT program. Two kinds of users:

- **Admin** (OJT supervisor): creates the program and gets an invite code,
  approves interns, sees today's attendance (present, on the clock, late,
  not in), each intern's DTR, exports one intern's DTR as PDF, and prints all interns' DTRs
  combined in one PDF (Interns tab → Print all DTRs).
- **Intern**: registers with the admin's invite code, waits for approval,
  then gets one Time In and one Time Out per day (no location is recorded), and
  tracks rendered vs. required OJT hours.

Flutter + Firebase (Auth, Cloud Firestore).

> A copy of Tkeeping with the location feature removed. It is a separate
> app (Android package `tkeeping.simple`, shown as "Tkeeping Simple") and
> must use **its own Firebase project**, not the original `tkeeping` one.

## Firebase setup (one time, in a new Firebase project)

0. Create a new Firebase project (free Spark plan), then **Add app → Android**
   with package name **`tkeeping.simple`**, and save the downloaded
   `google-services.json` in `android/app/`. For the web version, add a Web
   app and put its config in `lib/firebase_options.dart`.

1. **Authentication → Sign-in method → Email/Password → Enable.**
2. **Firestore Database → Create database** (production mode, a region near your users).
3. **Firestore → Rules:** paste the contents of `firestore.rules` and Publish,
   or with the Firebase CLI: `firebase deploy --only firestore:rules`.

The Google services Gradle plugin is already set up; it needs the
`google-services.json` from step 0 before Android builds work.

## Run

```bash
flutter pub get
flutter run
```

## Web version (iPhone)

The web version runs from your new project's Firebase Hosting site. iPhone users
open it in Safari and tap Share → Add to Home Screen. It uses the "Tkeeping
Web" Firebase app (settings in `lib/firebase_options.dart`).

Update the site after changes:

```bash
flutter build web --release && firebase deploy --only hosting
```

## How the data is stored

| Collection | Document | Holds |
|---|---|---|
| `users` | `{uid}` | role (admin / intern), status (pending / approved / declined), name, email, programId; intern: school, course, requiredHours; admin: company, position |
| `programs` | `{id}` | company name, admin, invite code, shift start/end, lunch minutes |
| `inviteCodes` | `{TK-1234}` | programId |
| `punches` | `{uid}_{yyyy-MM-dd}` | timeIn / timeOut: server time only |

`firestore.rules` enforces on the server: only approved interns can punch,
2 punches per day, Time Out only after Time In, times from the server clock,
records can't be deleted, interns see only their own records, and an admin
sees only their own program's interns.

Rules the app applies when showing records: a Time In after the shift start
is **Late**; hours rendered subtract the lunch break on days of 5 hours or
more; absences are weekdays with no Time In since the intern registered.

## Code map

- `lib/main.dart`: Firebase start-up; sends each user to the Admin app, the Intern app, or the waiting-for-approval screen
- `lib/data/repo.dart`: every Firebase read and write
- `lib/data/models.dart`: users, program (late / lunch rules), punches
- `lib/data/dtr.dart`: DTR counts, one intern's PDF, and the combined PDF for all interns
- `lib/ui/admin/print_dtr.dart`: admin picks the month and interns, then prints or shares the combined PDF
- `lib/ui/auth_screens.dart`: Welcome, Log in, Register (Intern / Admin), Forgot password
- `lib/ui/intern/`: Today, My DTR
- `lib/ui/admin/`: Today's attendance, Interns (approvals, invite code, shift), one intern's DTR

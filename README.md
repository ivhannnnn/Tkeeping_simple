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

Update the site by hand:

```bash
flutter build web --release && firebase deploy --only hosting
```

## Automatic updates (GitHub Actions)

`.github/workflows/pipeline.yml` checks every pull request: formatting, analysis,
tests, database rules and the web build. Once switched on, a push to `master` also publishes a
preview link (staging), then `firestore.rules` and the web app (production).

- The preview link is on the run's Summary page and lasts 7 days. It uses the
  **live** accounts and database, so don't test with real interns' records.
- `firestore.rules` in this repo replaces the rules in the Firebase console, so
  change the rules here, not there.
- The Android app is not built or updated by the pipeline.

To run the `firestore.rules` tests yourself (needs Node, Java 25+ and the Firebase
CLI; they use a local emulator, never the live database):

```bash
npm ci --prefix rules_test
firebase emulators:exec --only firestore --project demo-tkeeping-simple "npm --prefix rules_test test"
```

To switch it on:

1. In Google Cloud console, project `tkeeping-simple`, open **IAM & Admin > Service
   Accounts** and create `github-deploy` with these roles: Firebase Hosting Admin,
   Firebase Rules Admin, Cloud Datastore Index Admin, Service Usage Consumer.
   Then **Keys > Add key > JSON**.
2. In the GitHub repo, **Settings > Secrets and variables > Actions**: add the
   secret `FIREBASE_SERVICE_ACCOUNT` with the whole JSON file as its value, then
   delete the file. Never commit it.
3. To approve each release yourself, add the environment `production` under
   **Settings > Environments** and tick **Required reviewers**. Without this,
   production updates right after staging.
4. On the **Variables** tab, add `DEPLOY_ENABLED` = `true`.

## How the data is stored

| Collection | Document | Holds |
|---|---|---|
| `users` | `{uid}` | role (admin / intern), status (pending / approved / declined), name, email, programId; intern: school, course, requiredHours; admin: company, position |
| `programs` | `{id}` | company name, admin, invite code, shift start/end, `countLunch` |
| `inviteCodes` | `{TK-1234}` | programId |
| `punches` | `{uid}_{yyyy-MM-dd}` | timeIn / timeOut: server time only |

`firestore.rules` enforces on the server: only approved interns can punch,
2 punches per day, Time Out only after Time In, times from the server clock,
records can't be deleted, interns see only their own records, and an admin
sees only their own program's interns.

## Importing old DTRs (Excel / CSV)

Admins can bring in days from before an intern used the app: **Interns tab →
Import old DTR**, or the button on one intern's page. The file needs a
heading row with **Date, Time In, Time Out** (also read: In / Out, Arrival /
Departure, the A.M./P.M. DTR form with day numbers, where the first arrival is
Time In and the last departure is Time Out). An **Email** or **Name** column
lets one file hold several interns. Files: .xlsx and .csv (old .xls: save as
.xlsx first). Every row is shown before saving; days that already have a
today or later or listed twice are skipped. A day that already has a record
is replaced by the file's times (a switch on the import screen can skip those
instead). Imported days are marked `imported`, show an "Imported" tag, count
toward rendered hours, and can't be timed out by the intern; only the
program's admin can import or replace (enforced in `firestore.rules`).

Rules the app applies when showing records: a Time In after the shift start
is **Late**; hours rendered leave out the time between 12:00 and 1:00 PM
(lunch), unless the admin turns on **Count lunch (12:00–1:00 PM)** on the
Interns screen (stored as `countLunch` on the program); absences are weekdays with no Time In since the intern registered.

## Code map

- `lib/main.dart`: Firebase start-up; sends each user to the Admin app, the Intern app, or the waiting-for-approval screen
- `lib/data/repo.dart`: every Firebase read and write
- `lib/data/models.dart`: users, program (late / lunch rules), punches
- `lib/data/dtr.dart`: DTR counts, one intern's PDF, and the combined PDF for all interns
- `lib/data/dtr_import.dart`, `lib/data/xlsx_reader.dart`: reading old DTR files and checking each row
- `lib/ui/admin/import_dtr.dart`: the admin's import screen
- `lib/ui/admin/print_dtr.dart`: admin picks the month and interns, then prints or shares the combined PDF
- `lib/ui/auth_screens.dart`: Welcome, Log in, Register (Intern / Admin), Forgot password
- `lib/ui/intern/`: Today, My DTR
- `lib/ui/admin/`: Today's attendance, Interns (approvals, invite code, shift), one intern's DTR

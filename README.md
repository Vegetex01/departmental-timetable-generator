# Departmental Timetable Generation System: admin app (v0.1)

Dark-themed Flutter admin app for the Department of Computer Science,
styled after the UI mockups. This is the first increment.

## Included
- App shell: sidebar + top bar on wide screens, drawer on narrow screens
- Dashboard: live counts, quick actions, recent activity
- Manage Courses (code, title, level 100-400, duration, lecturer)
- Manage Lecturers and Venues (days + daily time window of availability)
- Cloud Firestore for data (courses, lecturers, venues, timetable, activity)

- Generate Timetable: constraint-based generator (backtracking, with a greedy
  fallback that reports courses it cannot place)
- View Timetable: Mon-Fri weekly grid, filter by level, tap a lecture to move it
- Conflict Report: lecturer, venue and same-level clashes plus lectures outside
  lecturer/venue availability; courses that could not be placed
- Upload Data: import courses, lecturers and venues from .xlsx or .csv, with a
  column check, row-by-row validation preview and downloadable CSV templates
  (existing records with the same code/name are updated, not duplicated)
- Export: CSV (opens in Excel) and a printable page per level that can be saved
  as PDF from the browser's print dialog
- Admin login: Firebase Authentication (email + password, checked on the
  server, with built-in rate limiting and password-reset email). Data is
  protected by Firestore security rules (`firestore.rules`) that only allow the
  admin's account.
- Settings: change password, log out, clear timetable, erase all data
- Unit tests for the generator and conflict checker: `flutter test`

## Not yet built
Nothing from the proposal's list is outstanding; see the notes below.

## How generation works
Each course gets 1 to 3 weekly lectures (set per course), each on a different
day, starting on the hour between 08:00 and 18:00, Mon-Fri. A lecture is only placed where the lecturer and venue are available
for the whole lecture and nothing overlaps for that lecturer, venue or level.
Courses with the fewest options are placed first.

## Set up Firebase first
Follow `FIREBASE_SETUP.md`, then:

## Run
```bash
flutter create --platforms=web .   # once, adds the web folder
flutter pub get
flutter run -d chrome
```

Availability is stored as chosen weekdays (Mon-Fri) with one start/end time
per record. If you need different hours on different days, say so and we
will extend the model before the generator is built.

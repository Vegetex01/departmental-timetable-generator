# Firebase setup (one time, about 15 minutes)

The app signs the administrator in with Firebase Authentication and keeps all
data in Cloud Firestore. The free "Spark" plan is enough.

## 1. Create the project
1. Go to https://console.firebase.google.com and sign in with a Google account.
2. **Add project**, give it a name (for example `dept-timetable`). You can turn
   Google Analytics off.

## 2. Turn on email/password sign-in
1. **Build > Authentication > Get started**.
2. **Sign-in method** tab > **Email/Password** > enable > Save.

## 3. Create the administrator account
1. **Authentication > Users > Add user**. Enter the admin's email and a strong
   password (at least 8 characters, ideally 12+).
2. Copy the **User UID** shown for that user. You need it in step 5.
3. Optional: **Authentication > Settings > User actions**, turn off
   "Enable create (sign-up)" so nobody can register new accounts. The app has
   no sign-up screen anyway, and the rules in step 5 are what really protect
   the data.

## 4. Create the database
1. **Build > Firestore Database > Create database**.
2. Choose a location near you and start in **production mode**.

## 5. Add the security rules (this is what protects the data)
1. **Firestore Database > Rules** tab.
2. Open `firestore.rules` from this project, replace `PASTE_ADMIN_UID_HERE`
   with the User UID from step 3, paste the whole file into the console, and
   **Publish**.

## 6. Connect the app
1. **Project settings** (gear icon) > **General** > **Your apps** > click the
   web icon `</>` > register an app (no hosting needed).
2. Copy the config values into `lib/firebase_config.dart`
   (`apiKey`, `authDomain`, `projectId`, `storageBucket`,
   `messagingSenderId`, `appId`).

## 7. Run
```
flutter pub get
flutter run -d chrome
```
Sign in with the admin email and password. Use **Forgot password?** on the
sign-in page to get a reset email.

## Notes
- `localhost` is already an allowed domain for sign-in while you test. If you
  host the app later, add its domain under **Authentication > Settings >
  Authorized domains**.
- To let a second person in, create their user and add their UID to the rule,
  for example `request.auth.uid in ['UID_ONE', 'UID_TWO']`.

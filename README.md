# Sprout

Plant care assistant built with Flutter for iOS 15.0+. The current laboratory 6 version uses Firebase Authentication, Cloud Firestore, Supabase Storage and Provider. The interface uses bundled Manrope, Figma SVGs and Navigator/CupertinoPageRoute.

Public repository: https://github.com/yuriiDaniuk/sprout, branch `main`.

## Run

Install Flutter, Xcode and FlutterFire CLI. The generated Crashlytics build phase uses the FlutterFire executable from the Pub cache.

```sh
flutter pub get
dart pub global activate flutterfire_cli
flutter devices
flutter run -d <your-iOS-simulator-id>
```

On this machine iPhone 17 Pro is `9FD8F88B-BC61-4A91-A25E-17FD7892CE7D`. An iOS 15 runtime was not available; device verification uses iOS 26.5.

## Firebase

Project: `sprout-a6523`. iOS bundle ID: `com.example.sprout`. FlutterFire configuration is in `lib/firebase_options.dart`, `firebase.json`, and `ios/Runner/GoogleService-Info.plist`. These are client configuration files, not administrator credentials. Never add service-account keys, passwords, refresh tokens or reset links to the repository.

If configuring a different project, install the official Firebase CLI (`npm install -g firebase-tools`), sign in with `firebase login`, and run:

```sh
flutterfire configure --project=<your-project-id> --platforms=ios --ios-bundle-id=com.example.sprout
```

Email/Password must be enabled. Password enforcement is Require with a minimum length of 8 and an uppercase character. Other complexity requirements are not enabled. Auth uses the same policy locally when creating a new password. Reset emails open the standard Firebase browser page.

Authentication restores the SDK-managed session. Signup requires a name, valid email and compliant password. Profile editing saves a display name and photo URL. Current-password reauthentication precedes a password change. Sign Out clears the authenticated navigation stack. Failed requests show user-facing errors; in-flight requests block repeated submissions. No email verification gate or social login is required by the accepted scope.

The eight profile avatars are user-selected SHAREit characters extracted from a supplied screenshot, with user-approved PNG publication in commit `5d4edfc2da3409a50ae610e600095021d68af82b`. Their HTTPS URLs are stored in Firebase; bundled copies are a fallback. See `assets/avatars/README.md` for provenance.

Plant data and watering remain local demonstrations. They reset with a new session or restart. Plant cards and Add Plant show the later-lab message. No plant database, media uploads or push notifications are included in No. 4.

## Architecture

`lib/main.dart` initializes Firebase and error reporting, then launches `SproutApp`. `AuthScope` provides an injectable `AuthRepository` and `AnalyticsService`. `AuthGate` selects the signed-out or authenticated navigation stack by user identity. It also handles completing a restored profile without a name.

`FirebaseAuthRepository` is the only class that talks to Firebase Auth. It listens to Firebase user changes and publishes immutable `AppUser` values. Profile changes preserve the same user's task/tab state; a changed uid resets the session. Screens keep only form state and invoke repository methods. Tests inject a local fake repository, without network credentials.

`SessionScreen` listens directly to the repository and passes its current user to both Home and Profile. Saving a name updates the greeting immediately; Home displays the first word of the name.

`lib/core/widgets` contains shared fields, buttons, headers and avatar display; `lib/core/theme` contains visual styles. Authentication forms live in `lib/features/auth`, profile forms in `lib/features/profile`, and the authenticated shell in `lib/features/session`.

## Analytics and Crashlytics

Analytics records successful login/signup and explicit screen views. Page views are tracked on entry and return using RouteObserver/RouteAware. Home/Profile views are also tracked when tabs change, because they use IndexedStack rather than pushed routes. Passwords, email addresses and names are not event parameters.

Crashlytics captures framework and uncaught asynchronous errors. The generated Xcode build phase uploads symbols. A development-only controlled non-fatal error can be sent with:

```sh
flutter run -d <your-iOS-simulator-id> --dart-define=CRASHLYTICS_TEST=true
```

Use a normal run after this check to avoid repeating the intentional error. The test hook is disabled in release builds. Confirm the issue in the Firebase console; local logging alone does not prove delivery.

Debug builds generate dSYM symbols, including Runner.debug.dylib. If the console reports missing symbols for a simulator build, upload the matching `build/ios/Debug-iphonesimulator/Runner.app.dSYM` using the Firebase SDK's `Crashlytics/upload-symbols` script. The controlled non-fatal report was verified with readable Dart source locations; evidence is saved in `artifacts/lab4/crashlytics-readable-stack.png`.

## Validation

```sh
flutter analyze
flutter test
```

Widget tests cover validation, request errors/loading, session routing, profile drafts, avatars, password changes, keyboard layouts and the retained local plant interactions. Profile and password forms block back navigation while saving. Repository unit tests verify partial registration recovery and preserve errors for attempts with another email. Real authentication, reset email delivery, session restoration, Analytics and Crashlytics require the configured Firebase project and a simulator/device. Verification progress and remaining manual checks are recorded in `LAB4_PLAN.md`. `LAB3_PLAN.md` preserves the completed UI-stage history.

On 2026-10-19, analysis passed with no issues and all 30 tests passed. Real registration, password change, reset email, session restoration, profile updates, Analytics DebugView and the controlled Crashlytics report were confirmed. Real device network disconnection has not been manually verified; repository error handling and retries are covered by automated tests.

The No. 4 report is outside the current implementation scope.

## Laboratory 5 — local plants and Provider

Home starts with an empty catalogue. Use + to create a plant, choose a bundled photo or a JPEG/PNG from the gallery (up to 10 MB), and set a watering interval of 1–365 days. Tap a plant to view care rules/history, log today's watering or plan/edit/delete watering records. Edit Plant also offers deletion of the plant and its history. One completed watering per plant/calendar day is allowed; completed future records are rejected. New plants are due today, then the next due date follows the latest completed watering and current interval. Overdue plants remain due.

Provider supplies the authentication repository, per-form AuthOperation loading/error state and per-account PlantsModel. Local UI state still uses StatefulWidget. PlantStore separates persistence from state; FilePlantStore writes versioned JSON atomically under Documents/sprout/<encoded Firebase UID>/plants.json and keeps imported photos in that account's photos directory. Logout clears the visible session, while local files remain available on the next login to the same account. This paragraph describes the laboratory 5 checkpoint. The laboratory 6 runtime below uses cloud persistence. Firebase manages its own credentials.

Run `flutter analyze`, `flutter test`, then `flutter devices` and `flutter run -d <device-id>`. The gallery uses the iOS system picker; camera access is not used. See LAB5_PLAN.md for decisions and validation evidence.

## Laboratory 6 — cloud data and photographs

The normal entry point uses Firestore in Firebase project sprout-a6523 (europe-west3) and the private plant-photos bucket in Supabase project biscpectalwstcqkjano, organization KPP (eu-central-1). Firebase Auth tokens identify the user in both services. Supabase accepts tokens from sprout-a6523 through its third-party authentication integration. Storage policies verify issuer, audience and the UID directory. Client configuration uses a publishable key.

Plants and watering records live in users/{uid}/plants and users/{uid}/careLogs. PlantsModel subscribes to account changes through FirestorePlantStore. A transaction checks the account revision and applies changed documents. A stale save reloads the current catalogue and permits retry. PlantFormModel owns save/delete/photo progress and errors, and retains the selected photo and form inputs on failure.

The running app reads plants and watering logs directly from Firestore and writes changes in transactions. Firestore disk persistence supports read-only offline catalogue viewing after a successful online load. On login, legacy per-account JSON and gallery files are migrated with verification before cleanup. Project backups are retained.

The cloud implementation keeps the existing create/edit/delete, gallery selection, watering history and 15-second undo behavior. Replaced or removed images are deleted when unused, with persisted cleanup jobs available for retry. Bundled plant images remain application resources.

Run the standard validation commands above. The live integration test exercises actual cloud services with temporary test accounts and verifies cloud saving, photo access, realtime updates and stale-save rejection:

    flutter test integration_test/cloud_backend_test.dart -d <iOS-simulator-id>

LAB6_PLAN.md records provisioning decisions and verification results. Firestore rules are in firestore.rules and Supabase Storage setup is in supabase/storage.sql.

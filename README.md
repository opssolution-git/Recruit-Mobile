# Recruit-Mobile

OPS Talent: the Flutter app for https://recruitment.opssolution.tech. Job seekers browse jobs and verified companies, save jobs and manage their profile. Employers sign in on the same screen and get their own tabs: Home, Candidates, Interviews, Jobs and Account (`lib/employer/`). The account's role decides which side opens.

## Run

```sh
flutter pub get
flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=<web OAuth client id>
```

- `RECRUIT_API` (dart-define) points the app at another API; it defaults to production.
- Without `GOOGLE_SERVER_CLIENT_ID` the Google button says sign-in is not set up; email sign-in still works.
- Glass buttons use `liquid_glass_renderer`, which needs Impeller and Flutter GPU (enabled in `Info.plist` and `AndroidManifest.xml`).

Company admins and recruiters can create jobs from **Home → Post job** or **Jobs → Create job**. The form follows the website's three steps: job details, description, and interview questions. It supports department/industry, team notifications, public job addresses with optional map visibility, eligibility, salaries, posting/closing dates, AI description drafts, and review or AI interview flows with English interview questions. The question editor supports AI generation batches of 10/20/30/50, editable question categories, selection controls, and a per-candidate count with pool readiness feedback. Only selected complete questions are saved, with AI provenance preserved. Job title and description use the app's language; the form does not expose requisitions, extra language versions, or screening questions, matching the current website. Publishing uses the website's plan and job-limit checks. Partial failures preserve the saved draft; retries do not recreate it or append interview questions twice. The field order matches the website. Skills use a full-height search sheet connected to the skill recommendations API, with removable chips, custom entries and a 15-skill limit. Department and industry use searchable selectors with the same canonical choices, and company defaults are prefilled. Address selectors search both Khmer and English names, support custom names, and advance from province through village in one full-height sheet with Back/Done navigation. Province, district, commune and village suggestions use the same Cambodian address lists, bundled in `assets/geo/` for offline use. Existing posts can be edited on the website.

## Test

```sh
flutter analyze && flutter test
```

`integration_test/employer_test.dart` signs in as a recruiter, an admin and a job seeker on a simulator. It changes data, so run it only against a local server; the command is at the top of the file.

## Release

### Android signing
Release bundles are signed with the upload key from `android/key.properties`, which is never committed. `flutter build appbundle` stops if that file is missing.

```sh
keytool -genkey -v -keystore ~/ops-talent-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

`android/key.properties`:

```properties
storeFile=/home/you/ops-talent-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Keep the `.jks` file and its passwords backed up. Turn on Play App Signing, and add the upload key's SHA-1 (and Play's app signing SHA-1) to the Android OAuth client in Google Cloud for Google sign-in.

### Push notifications (Firebase)
Push is off until the Firebase files are added. In the Firebase console, add the apps `tech.opssolution.recruitment` (Android and iOS), then:

- Android: put `google-services.json` in `android/app/`.
- iOS: put `GoogleService-Info.plist` in `ios/Runner/` (add it to the Runner target in Xcode), upload an APNs key in Firebase, and turn on Push Notifications and Background Modes → Remote notifications in Xcode.

### Session storage
The session cookie is kept in the iOS Keychain or Android Keystore-encrypted storage (`flutter_secure_storage`), never in plain preferences.

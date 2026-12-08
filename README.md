# Recruit-Mobile

OPS Talent: the Flutter app for https://recruitment.opssolution.tech. Browse jobs and verified companies, save jobs, and manage your candidate profile.

## Run

```sh
flutter pub get
flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=<web OAuth client id>
```

- `RECRUIT_API` (dart-define) points the app at another API; it defaults to production.
- Without `GOOGLE_SERVER_CLIENT_ID` the Google button says sign-in is not set up; email sign-in still works.
- Glass buttons use `liquid_glass_renderer`, which needs Impeller and Flutter GPU (enabled in `Info.plist` and `AndroidManifest.xml`).

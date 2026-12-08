/// Google sign-in settings.
///
/// The web client ID (the server's GOOGLE_CLIENT_ID) is read from the server at
/// /api/v1/auth/providers, so only the phone clients live here.
///
/// iOS: an "iOS" OAuth client in the same Google Cloud project as the website,
/// with bundle ID tech.opssolution.recruitment. Also add its reversed ID
/// (com.googleusercontent.apps.…) as a URL scheme in ios/Runner/Info.plist.
const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

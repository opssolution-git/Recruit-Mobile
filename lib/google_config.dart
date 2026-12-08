/// Google sign-in settings.
///
/// The web client ID (the server's GOOGLE_CLIENT_ID) is read from the server at
/// /api/v1/auth/providers, so only the iPhone client lives here.
///
/// To turn Google sign-in on for iPhone:
///  1. Google Cloud Console → the same project as the website → APIs & Services
///     → Credentials → Create credentials → OAuth client ID → iOS,
///     bundle ID `tech.opssolution.recruitment`.
///  2. Paste its client ID below.
///  3. Paste its "iOS URL scheme" (com.googleusercontent.apps.…) into
///     ios/Flutter/Google.xcconfig as GOOGLE_REVERSED_CLIENT_ID.
const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID', defaultValue: '');

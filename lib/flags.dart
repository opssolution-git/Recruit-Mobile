// Flags as emoji, picked the same way as the website
// (client/src/components/common/CountryFlag.tsx and pages/candidate/profileMeta.ts).

/// 'KH' -> 🇰🇭
String flagEmoji(String iso) => String.fromCharCodes(iso.toUpperCase().codeUnits.where((c) => c >= 65 && c <= 90).map((c) => 0x1F1E6 + c - 65));

/// The flag shown next to a spoken language ('en' -> 🇬🇧), or null.
String? languageFlag(String code) {
  final iso = _languageCountry[code.toLowerCase()];
  return iso == null ? null : flagEmoji(iso);
}

/// The flag of the candidate's country, guessed from country or city like the website.
String? countryFlag(String? country, String? location) {
  final c = country?.trim().toLowerCase();
  if (c != null && c.isNotEmpty) {
    final iso = _countryIsos[c] ?? (c.length == 2 ? c.toUpperCase() : null);
    if (iso != null) return flagEmoji(iso);
  }
  final loc = location?.trim().toLowerCase() ?? '';
  if (loc.contains('phnom penh') || loc.contains('cambodia') || loc.contains('siem reap')) return flagEmoji('KH');
  return null;
}

const _languageCountry = {
  'km': 'KH', 'en': 'GB', 'zh': 'CN', 'th': 'TH', 'vi': 'VN', 'fr': 'FR', 'ja': 'JP', 'ko': 'KR', 'lo': 'LA', 'my': 'MM', //
  'ms': 'MY', 'id': 'ID', 'tl': 'PH', 'hi': 'IN', 'ar': 'SA', 'de': 'DE', 'es': 'ES', 'it': 'IT', 'pt': 'PT', 'ru': 'RU', //
  'nl': 'NL', 'tr': 'TR', 'pl': 'PL', 'uk': 'UA', 'bn': 'BD', 'ur': 'PK', 'fa': 'IR', 'he': 'IL', 'sv': 'SE', 'no': 'NO', //
  'da': 'DK', 'fi': 'FI', 'el': 'GR', 'cs': 'CZ', 'hu': 'HU', 'ro': 'RO', 'ta': 'IN', 'te': 'IN',
};

const _countryIsos = {
  'cambodia': 'KH', 'thailand': 'TH', 'vietnam': 'VN', 'singapore': 'SG', 'malaysia': 'MY', 'china': 'CN', 'japan': 'JP', //
  'korea': 'KR', 'south korea': 'KR', 'laos': 'LA', 'myanmar': 'MM', 'indonesia': 'ID', 'philippines': 'PH', 'india': 'IN', //
  'france': 'FR', 'germany': 'DE', 'uk': 'GB', 'united kingdom': 'GB', 'usa': 'US', 'united states': 'US',
};

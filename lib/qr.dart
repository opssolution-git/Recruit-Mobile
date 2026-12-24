import 'api.dart';

/// The computer asking to sign in, shown before the person confirms.
class QrComputer {
  QrComputer({this.browser, this.os, this.ip});
  final String? browser, os, ip;

  /// "Chrome · macOS", or null when the server could not tell.
  String? get label {
    final parts = [?browser, ?os];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  factory QrComputer.fromJson(Map<String, dynamic> j) =>
      QrComputer(browser: j['browser'] as String?, os: j['os'] as String?, ip: j['ipAddress'] as String?);
}

/// Website sign-in confirmed on this phone (the server side is in docs/QR-LOGIN.md of the backend).
extension QrLoginApi on Api {
  /// Tells the website the code was scanned, and returns which computer is asking.
  Future<QrComputer> qrScan(String token) async {
    final j = await send('POST', '/auth/qr/scan', body: {'token': token});
    return QrComputer.fromJson(Map<String, dynamic>.from(j['data']));
  }

  Future<void> qrDecide(String token, {required bool approve}) => send('POST', '/auth/qr/decide', body: {'token': token, 'approve': approve});
}

/// What a scanned code is.
sealed class ScannedCode {}

/// The website's sign-in code.
class LoginCode extends ScannedCode {
  LoginCode(this.token);
  final String token;
}

/// Someone's contact details ("My QR code").
class ContactCode extends ScannedCode {
  ContactCode({required this.name, this.phone, this.email, this.company});
  final String name;
  final String? phone, email, company;
}

final _login = RegExp(r'^https?://[^/?#]+/qr-login#([A-Za-z0-9_-]{43})$');

/// Null when the code is neither a website sign-in nor a contact.
ScannedCode? readCode(String text) {
  final value = text.trim();
  final token = _login.firstMatch(value)?.group(1);
  if (token != null) return LoginCode(token);
  if (!value.toUpperCase().startsWith('BEGIN:VCARD')) return null;
  final fields = <String, String>{};
  for (final line in value.split(RegExp(r'\r?\n'))) {
    final colon = line.indexOf(':');
    if (colon < 1) continue;
    fields.putIfAbsent(line.substring(0, colon).split(';').first.toUpperCase(), () => _unescape(line.substring(colon + 1)).trim());
  }
  String? field(String key) => (fields[key] ?? '').isEmpty ? null : fields[key];
  final name = field('FN');
  return name == null ? null : ContactCode(name: name, phone: field('TEL'), email: field('EMAIL'), company: field('ORG'));
}

/// A contact card any phone camera can read and save.
String contactCard({required String name, String? phone, String? email, String? company}) => [
  'BEGIN:VCARD',
  'VERSION:3.0',
  'N:;${_escape(name)};;;',
  'FN:${_escape(name)}',
  if (company != null && company.isNotEmpty) 'ORG:${_escape(company)}',
  if (phone != null && phone.isNotEmpty) 'TEL;TYPE=CELL:${_escape(phone)}',
  if (email != null && email.isNotEmpty) 'EMAIL:${_escape(email)}',
  'END:VCARD',
].join('\r\n');

String _escape(String s) =>
    s.replaceAll(r'\', r'\\').replaceAll(RegExp(r'\r?\n'), ' ').replaceAll(',', r'\,').replaceAll(';', r'\;');
String _unescape(String s) => s.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!.toLowerCase() == 'n' ? ' ' : m[1]!);

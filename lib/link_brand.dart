import 'package:flutter/material.dart';

import 'i18n.dart';
import 'theme.dart';

// Profile links: which site a link is, its name and its mark.
// The server keeps only these kinds: linkedin, github, portfolio, behance, telegram, other.
// Other sites (GitLab, Facebook, X...) are told apart by their address, like on the website
// (client/src/components/recruit/ProfileLinks.tsx).

/// The kind the server stores for [url] ('gitlab.com' -> github, 'facebook.com' -> other...).
String detectLinkKind(String url, String fallback) {
  final u = url.toLowerCase();
  if (u.contains('linkedin.com')) return 'linkedin';
  if (u.contains('github.com') || u.contains('gitlab.com') || u.contains('bitbucket.org')) return 'github';
  if (u.contains('behance.net') || u.contains('dribbble.com') || u.contains('figma.com')) return 'behance';
  if (u.contains('t.me/') || u.contains('telegram.me/')) return 'telegram';
  final b = _brandFor(u);
  if (b != null) return 'other';
  return fallback == 'portfolio' || fallback == 'other' ? fallback : 'portfolio';
}

/// Name and mark to show for a link.
({String label, Widget mark}) linkBrand(String kind, String url, {double size = 16}) {
  final b = _brandFor(url.toLowerCase());
  if (b != null) return (label: b.$1, mark: _box(b.$2, b.$3, b.$4, size));
  return switch (kind) {
    'linkedin' => (label: 'LinkedIn', mark: _box(const Color(0xFF0A66C2), 'in', Colors.white, size)),
    'github' => (label: 'GitHub', mark: _box(const Color(0xFF181717), 'GH', Colors.white, size, round: true)),
    'behance' => (label: 'Behance', mark: _box(const Color(0xFF1769FF), 'Bē', Colors.white, size)),
    'telegram' => (
      label: 'Telegram',
      mark: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: Color(0xFF26A5E4), shape: BoxShape.circle),
        child: Icon(Icons.send_rounded, size: size * 0.56, color: Colors.white),
      ),
    ),
    'portfolio' => (
      label: t('Portfolio'),
      mark: ShaderMask(
        shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEC4899), Color(0xFF6366F1)]).createShader(r),
        child: Icon(Icons.auto_awesome_rounded, size: size, color: Colors.white),
      ),
    ),
    _ => (label: t('Website'), mark: Icon(Icons.language_rounded, size: size, color: XC.primary)),
  };
}

/// Known sites by address: name, background, letters, letter colour.
(String, Color, String, Color)? _brandFor(String u) {
  bool has(String d) => u.contains(d);
  if (has('gitlab.com')) return ('GitLab', const Color(0xFFFC6D26), 'GL', Colors.white);
  if (has('bitbucket.org')) return ('Bitbucket', const Color(0xFF0052CC), 'Bb', Colors.white);
  if (has('github.com')) return ('GitHub', const Color(0xFF181717), 'GH', Colors.white);
  if (has('linkedin.com')) return ('LinkedIn', const Color(0xFF0A66C2), 'in', Colors.white);
  if (has('facebook.com') || has('fb.com') || has('fb.me')) return ('Facebook', const Color(0xFF1877F2), 'f', Colors.white);
  if (has('instagram.com')) return ('Instagram', const Color(0xFFE1306C), 'IG', Colors.white);
  if (has('twitter.com') || RegExp(r'(^|//|\.)x\.com').hasMatch(u)) return ('X', Colors.black, '𝕏', Colors.white);
  if (has('youtube.com') || has('youtu.be')) return ('YouTube', const Color(0xFFFF0000), '▶', Colors.white);
  if (has('tiktok.com')) return ('TikTok', Colors.black, '♪', Colors.white);
  if (has('dribbble.com')) return ('Dribbble', const Color(0xFFEA4C89), 'Dr', Colors.white);
  if (has('figma.com')) return ('Figma', const Color(0xFF1E1E1E), 'F', const Color(0xFFA259FF));
  if (has('behance.net')) return ('Behance', const Color(0xFF1769FF), 'Bē', Colors.white);
  if (has('medium.com')) return ('Medium', Colors.black, 'M', Colors.white);
  if (has('stackoverflow.com')) return ('Stack Overflow', const Color(0xFFF48024), 'SO', Colors.white);
  if (has('t.me/') || has('telegram.me/')) return ('Telegram', const Color(0xFF26A5E4), '✈', Colors.white);
  return null;
}

Widget _box(Color bg, String text, Color fg, double size, {bool round = false}) => Container(
  width: size,
  height: size,
  alignment: Alignment.center,
  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(round ? size / 2 : size * 0.2)),
  child: Text(
    text,
    maxLines: 1,
    style: TextStyle(color: fg, fontSize: size * (text.length > 1 ? 0.5 : 0.62), fontWeight: FontWeight.w800, height: 1),
  ),
);

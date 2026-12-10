import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// How often this person searched each term, kept on the phone, so their
/// "Popular" chips put what they look for most first.
class SearchHistory {
  static const _key = 'search_counts';
  static const _max = 40;

  /// Terms, most searched first (ties: most recent first).
  static Future<List<String>> top() async {
    final m = await _read();
    final e = m.entries.toList()
      ..sort((a, b) {
        final c = (b.value['n'] as int).compareTo(a.value['n'] as int);
        return c != 0 ? c : (b.value['t'] as int).compareTo(a.value['t'] as int);
      });
    return [for (final x in e) x.value['q'] as String];
  }

  /// Counts one search. Case and extra spaces don't make a new term.
  static Future<void> add(String q) async {
    final term = q.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (term.length < 2) return;
    try {
      final m = await _read();
      final k = term.toLowerCase();
      final old = m[k];
      m[k] = {'q': term, 'n': ((old?['n'] as int?) ?? 0) + 1, 't': DateTime.now().millisecondsSinceEpoch};
      // Keep the list short: drop the least searched.
      if (m.length > _max) {
        final drop = (m.entries.toList()..sort((a, b) => (a.value['n'] as int).compareTo(b.value['n'] as int))).first.key;
        m.remove(drop);
      }
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode(m));
    } catch (_) {}
  }

  static Future<Map<String, Map<String, dynamic>>> _read() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)));
    } catch (_) {
      return {};
    }
  }
}

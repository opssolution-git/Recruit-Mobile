import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n_table.dart';
import 'theme.dart';

/// App languages. English text is the key; [kTr] holds Khmer and Chinese.
enum Lang {
  km('ភាសាខ្មែរ', '🇰🇭'),
  en('English', '🇬🇧'),
  zh('中文', '🇨🇳');

  const Lang(this.label, this.flag);
  final String label, flag;
  Locale get locale => Locale(name);
}

/// Current language. Saved on this phone; the first start follows the phone's language.
class LangController extends ChangeNotifier {
  static const _key = 'lang';
  Lang lang = Lang.en;

  Future<void> load() async {
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance()).getString(_key);
    } catch (_) {}
    final device = PlatformDispatcher.instance.locale.languageCode;
    lang = Lang.values.where((l) => l.name == (saved ?? device)).firstOrNull ?? Lang.en;
  }

  Future<void> set(Lang l) async {
    if (l == lang) return;
    lang = l;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_key, l.name);
    } catch (_) {}
  }
}

final lang = LangController();

/// Translate English text. `{name}` placeholders are filled from [args].
/// Text with no translation yet stays in English.
String t(String en, [Map<String, Object?> args = const {}]) {
  var s = en;
  final row = kTr[en];
  if (row != null && lang.lang != Lang.en) {
    final v = row[lang.lang == Lang.km ? 0 : 1];
    if (v.isNotEmpty) s = v;
  }
  for (final e in args.entries) {
    s = s.replaceAll('{${e.key}}', '${e.value}');
  }
  return s;
}

/// Short month names for dates.
String tMonth(int month) => t(const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][month - 1]);

/// Rebuilds the whole app when the language changes, keeping every screen's state
/// (open tab, typed text, pushed pages).
class LangScope extends StatefulWidget {
  const LangScope({super.key, required this.child});
  final Widget child;
  @override
  State<LangScope> createState() => _LangScopeState();
}

class _LangScopeState extends State<LangScope> {
  @override
  void initState() {
    super.initState();
    lang.addListener(_changed);
  }

  @override
  void dispose() {
    lang.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The flag filling a round badge edge to edge (the emoji is drawn larger and clipped).
Widget _flag(Lang l, double size) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    border: Border.all(color: XC.line, width: 1.5),
    boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
  ),
  child: ClipOval(
    child: OverflowBox(
      maxWidth: size * 3,
      maxHeight: size * 3,
      child: Text(
        l.flag,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: size * 1.55, height: 1),
      ),
    ),
  ),
);

/// Bottom sheet: Khmer / English / Chinese with flags, current one ticked.
Future<void> showLanguagePicker(BuildContext context) => showModalBottomSheet(
  context: context,
  backgroundColor: const Color(0xFFF3F4F8),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (c) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: XC.ink3, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 18),
          Text(t('Language'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(color: XC.card, borderRadius: BorderRadius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final l in Lang.values)
                  InkWell(
                    onTap: () {
                      Navigator.pop(c);
                      lang.set(l);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      decoration: BoxDecoration(
                        border: l == Lang.values.last ? null : const Border(bottom: BorderSide(color: XC.bg)),
                      ),
                      child: Row(
                        children: [
                          _flag(l, 44),
                          const SizedBox(width: 14),
                          Expanded(child: Text(l.label, style: const TextStyle(fontSize: 18))),
                          if (l == lang.lang)
                            Container(
                              width: 26,
                              height: 26,
                              decoration: const BoxDecoration(color: Color(0xFF7DBE75), shape: BoxShape.circle),
                              child: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import '../widgets.dart';
import 'job_list.dart';

/// Job search: glass search bar on top, results update smoothly as you type.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initial = '', this.suggestions = const []});
  final String initial;

  /// Popular searches, shown as chips while the box is empty.
  final List<String> suggestions;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();
  late final JobPager pager = JobPager(context.read<AppState>().api, q: widget.initial)..addListener(_update);
  Timer? _debounce;

  void _update() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    pager.refresh();
    _text.addListener(_update);
    if (widget.initial.isEmpty) {
      // Open the keyboard after the page has slid in, so the slide stays smooth.
      Future.delayed(const Duration(milliseconds: 320), () {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    _focus.dispose();
    pager.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () => pager.search(v));
  }

  void _pick(String q) {
    _text.text = q;
    _text.selection = TextSelection.collapsed(offset: q.length);
    _debounce?.cancel();
    pager.search(q);
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final showChips = _text.text.isEmpty && widget.suggestions.isNotEmpty;
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          // Results scroll under the glass header.
          GestureDetector(
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            behavior: HitTestBehavior.translucent,
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: top + 78)),
                SliverToBoxAdapter(
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: showChips
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t('Popular'),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: XC.ink2),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [for (final s in widget.suggestions) _Chip(label: s, onTap: () => _pick(s))],
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: SizedBox(
                      height: 20,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(
                          key: ValueKey('${pager.loaded}-${pager.searching}-${pager.total}'),
                          !pager.loaded
                              ? ''
                              : pager.searching
                              ? t('Searching…')
                              : t('{n} jobs', {'n': pager.total}),
                          style: tSub,
                        ),
                      ),
                    ),
                  ),
                ),
                // Old results dim a little while new ones load, then fade back.
                SliverAnimatedOpacity(
                  opacity: pager.searching ? 0.45 : 1,
                  duration: const Duration(milliseconds: 180),
                  sliver: SliverMainAxisGroup(slivers: jobSlivers(context, pager)),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
          // Fade under the header so cards don't cut hard under the glass.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 70,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [XC.bg, XC.bg.withValues(alpha: 0.85), XC.bg.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 16,
            top: top + 8,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: t('Back'), onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 10),
                  Expanded(child: _searchBar()),
                ],
              ),
            ),
          ),
          // Thin progress line under the bar while a search runs.
          Positioned(
            left: 72,
            right: 32,
            top: top + 58,
            child: AnimatedOpacity(
              opacity: pager.searching ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(2)),
                child: LinearProgressIndicator(minHeight: 2.5, color: kSky, backgroundColor: Colors.transparent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() => SizedBox(
    height: 50,
    child: LiquidGlass(
      shape: const LiquidRoundedSuperellipse(borderRadius: 25),
      appearance: const LiquidGlassAppearance.ios27RegularLight(tint: Color(0x14229CEB)),
      shadows: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 14, offset: Offset(0, 4))],
      child: Row(
        children: [
          const SizedBox(width: 16),
          const Icon(Icons.search_rounded, color: XC.ink2, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              onChanged: _changed,
              onSubmitted: (v) {
                _debounce?.cancel();
                pager.search(v);
              },
              cursorColor: kSky,
              style: const TextStyle(fontSize: 16.5, color: XC.ink),
              decoration: InputDecoration(
                hintText: t('Search job title, skill or company'),
                hintStyle: const TextStyle(fontSize: 16, color: XC.ink3),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: _text.text.isEmpty
                ? const SizedBox(width: 14)
                : GestureDetector(
                    key: const ValueKey('clear'),
                    onTap: () {
                      _text.clear();
                      _debounce?.cancel();
                      pager.search('');
                    },
                    child: Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: const BoxDecoration(color: Color(0x1F0F172A), shape: BoxShape.circle),
                      child: const Icon(Icons.close_rounded, size: 16, color: XC.ink2),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const StadiumBorder(side: BorderSide(color: XC.line)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.trending_up_rounded, size: 16, color: kSky),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 14, color: XC.ink)),
          ],
        ),
      ),
    ),
  );
}

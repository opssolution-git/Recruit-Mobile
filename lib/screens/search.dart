import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import 'job_list.dart';

/// Job search: results update as you type.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initial = ''});
  final String initial;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _text = TextEditingController(text: widget.initial);
  late final JobPager pager = JobPager(context.read<AppState>().api, q: widget.initial)..addListener(() => setState(() {}));
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    pager.refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    pager.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      pager.q = v;
      pager.refresh();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: XC.bg,
          surfaceTintColor: Colors.transparent,
          titleSpacing: 0,
          title: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: TextField(
              controller: _text,
              autofocus: widget.initial.isEmpty,
              textInputAction: TextInputAction.search,
              onChanged: _changed,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: t('Search job title, skill or company'),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                suffixIcon: _text.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _text.clear();
                          _changed('');
                        },
                      ),
              ),
            ),
          ),
        ),
        body: CustomScrollView(slivers: [
          if (pager.loaded)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Text(t('{n} jobs', {'n': pager.total}), style: tSub),
              ),
            ),
          ...jobSlivers(context, pager),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ]),
      );
}

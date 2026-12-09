import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/api.dart';
import 'package:ops_recruitment/app_state.dart';
import 'package:ops_recruitment/tab_bar.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('tab bar: tap, slide and flick pick a tab and settle', (tester) async {
    var tab = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppState(Api()),
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (context, set) => Center(
              child: SizedBox(
                width: 400,
                height: 56,
                child: TabBarTouch(
                  tabs: [for (final l in const ["Explore", "Companies", "Saved", "Profile"]) (Icons.abc, Icons.abc, l)],
                  tab: tab,
                  onChanged: (i) => set(() => tab = i),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final bar = tester.getTopLeft(find.byType(TabBarTouch));
    await tester.tapAt(bar + const Offset(250, 28));
    await tester.pumpAndSettle();
    expect(tab, 2);
    await tester.timedDragFrom(bar + const Offset(250, 28), const Offset(-200, 0), const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tab, 0);
    await tester.flingFrom(bar + const Offset(50, 28), const Offset(60, 0), 900);
    await tester.pumpAndSettle();
    expect(tab, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}

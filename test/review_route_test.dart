import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page.dart';
import 'review_harness.dart';

void main() {
  testWidgets('详情页返回与完整前后台切换都保留标签页', (t) async {
    await launch(t);
    await tapSettle(t, find.byIcon(Icons.explore_outlined));
    final root = FlyNavigatorPageState.navigatorKey.currentState!;
    root.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('详情'))));
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('详情'), findsOneWidget);
    root.pop();
    await t.pumpAndSettle();
    expectTab(t, 1);
    await tapSettle(t, find.byIcon(Icons.person_outline));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pumpAndSettle();
    expectTab(t, 2);
  });
}

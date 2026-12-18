import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page.dart';
import 'review_harness.dart';

void main() {
  testWidgets('慢速胶囊不延迟页面，拖动停手后页面不跟随回弹', (t) async {
    await launch(t, data: {'theme.softGlass': true});
    final state = t.state<FlyNavigatorPageState>(find.byType(FlyNavigatorPage));
    expect(state.themeProvider.navSlideMs, 315.0);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.explore_outlined));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    final page = find.byKey(const ValueKey('tab-1'));
    expect(t.getTopLeft(page).dx, closeTo(0, 0.01));
    expect(state.navigatorPose.value.position, lessThan(1));
    await t.pumpAndSettle();
    final g = await t.startGesture(t.getCenter(find.byIcon(Icons.explore_outlined)));
    await g.moveBy(const Offset(35, 0));
    await g.moveBy(const Offset(10, 0));
    await t.pump();
    final held = t.getTopLeft(page).dx;
    expect(held, lessThan(0));
    await t.pump(const Duration(milliseconds: 80));
    expect(t.getTopLeft(page).dx, closeTo(held, 0.01));
    await g.cancel();
    await t.pumpAndSettle();
    expectTab(t, 1);
    final next = await t.startGesture(t.getCenter(find.byIcon(Icons.explore_outlined)));
    await next.moveBy(const Offset(75, 0));
    await next.cancel();
    await t.pumpAndSettle();
    expectTab(t, 2);
  });
  testWidgets('普通和柔光底栏在短暂失焦后保持页面、高亮和选中项', (t) async {
    await launch(t);
    final state = t.state<FlyNavigatorPageState>(find.byType(FlyNavigatorPage));
    for (final glass in [false, true]) {
      state.themeProvider.softGlass = glass;
      await t.pumpAndSettle();
      for (final target in [1, 2]) {
        await tapSettle(
            t,
            find.byIcon(
                target == 1 ? Icons.explore_outlined : Icons.person_outline));
        expectTab(t, target);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await t.pump();
        expectTab(t, target);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expectTab(t, target);
      }
    }
  });
  testWidgets('点击切页和拖动过程中失焦，恢复后仍可以继续切换', (t) async {
    await launch(t, data: {'theme.softGlass': true});
    Future<void> interrupt() async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
    }

    await t.tap(find.byIcon(Icons.person_outline));
    await t.pump();
    await t.pump(const Duration(milliseconds: 25));
    await interrupt();
    expectTab(t, 2);
    final gesture =
        await t.startGesture(t.getCenter(find.byIcon(Icons.person_outline)));
    await gesture.moveBy(const Offset(-110, 0));
    for (int i = 0; i < 45; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    await interrupt();
    await gesture.cancel();
    await t.pumpAndSettle();
    expectTab(t, 1);
    await tapSettle(t, find.byIcon(Icons.person_outline));
    expectTab(t, 2);
  });
}

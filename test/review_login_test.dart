import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/cumt_login/components/state_text.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/cumt_login/util/util.dart';
import 'review_harness.dart';

void main() {
  testWidgets('空账号启动后首次保存可自动登录，网络查询异常后下次仍可重试', (t) async {
    int checks = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (call) async {
      checks++;
      if (checks == 1) throw PlatformException(code: 'offline');
      return ['none'];
    });
    await launch(t,
        home: Scaffold(
            body: CumtLoginStateText(
                defaultText: '第1周',
                onDirection: (_) => StateTextAnimationDirection.up)));
    expect(checks, 0);
    CumtLoginAccount.fill(
            'A', 'test', CumtLoginLocation.nh, CumtLoginMethod.cumt)
        .refreshAccountPrefs();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(checks, 0);
    for (int n = 1; n <= 2; n++) {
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
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(checks, n);
    }
  });
  testWidgets('打开历史列表不改变当前账号、校区、密码或运营商，清除后不残留缓存', (t) async {
    await setupReview(t);
    final a = CumtLoginAccount.fill(
        'A', 'first', CumtLoginLocation.nh, CumtLoginMethod.cumt);
    final b = CumtLoginAccount.fill(
        'B', 'second', CumtLoginLocation.wc, CumtLoginMethod.telecom);
    CumtLoginPrefs.cumtLoginAccountList = jsonEncode([a, b]);
    a.refreshAccountPrefs();
    expect(CumtLoginAccount.list, [a, b]);
    expect(CumtLoginAccount(), a);
    b.refreshAccountPrefs();
    expect(CumtLoginAccount(), b);
    CumtLoginPrefs.clear();
    expect(CumtLoginAccount.list, isEmpty);
    expect(CumtLoginAccount().isEmpty, true);
  });
}

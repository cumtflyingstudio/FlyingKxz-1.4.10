import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/cumt_login/components/state_text.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/cumt_login/util/util.dart';
import 'review_harness.dart';

void main() {
  for (final delayed in [false, true]) {
    testWidgets('切换账号后自动登录使用新选择，旧请求延迟返回=$delayed', (t) async {
      await setupReview(t);
      final a = CumtLoginAccount.fill(
          'demo1', 'fake1', CumtLoginLocation.nh, CumtLoginMethod.cumt);
      final b = CumtLoginAccount.fill(
          'demo2', 'fake2', CumtLoginLocation.wc, CumtLoginMethod.telecom);
      a.refreshAccountPrefs();
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => ['wifi']);
      final used = <String>[];
      void Function()? resolveOld;
      CumtLogin.dio.interceptors.clear();
      CumtLogin.dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        used.add(o.uri.queryParameters['user_account']!);
        void success() => h.resolve(Response(
            requestOptions: o, statusCode: 200, data: '({"result":"1"})'));
        if (delayed && used.length == 1) {
          resolveOld = success;
        } else {
          success();
        }
      }));
      Future<void> finish() async {
        for (int i = 0; i < 5; i++) {
          await t.pump(const Duration(milliseconds: 450));
        }
        await t.pumpAndSettle();
      }

      await t.pumpWidget(reviewApp(Scaffold(
          body: CumtLoginStateText(
              defaultText: '第1周',
              onDirection: (_) => StateTextAnimationDirection.up))));
      await finish();
      expect(used, ['demo1']);
      b.refreshAccountPrefs();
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
      await finish();
      expect(used, ['demo1', 'demo2@telecom']);
      resolveOld?.call();
      await finish();
      expect(CumtLoginAccount(), b);
    });
  }
}

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/model/global.dart';
import 'package:flying_kxz/pages/navigator_page.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:flying_kxz/util/network/network.dart';
import 'package:flying_kxz/pages/background/background_provider.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/balance/provider.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/power/utils/provider.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/cumt_login/util/prefs.dart';

Future<void> setupReview(WidgetTester t,
    {Map<String, Object> data = const {}}) async {
  t.view.devicePixelRatio = 3;
  t.view.physicalSize = const Size(1170, 2532);
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
  SharedPreferences.setMockInitialValues({
    'localMode': true,
    'course_page_init': true,
    'admissionDate1': '2026-09-07',
    ...data
  });
  await Prefs.init();
  await CumtLoginPrefs.init();
  Global.nowDate = DateTime(2026, 12, 16, 14, 0);
  Global.examList = [];
  Network.dio.interceptors.clear();
  Network.dio.interceptors
      .add(InterceptorsWrapper(onRequest: (options, handler) {
    handler.resolve(
        Response(requestOptions: options, statusCode: 200, data: '{}'));
  }));
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/package_info'),
      (call) async => {
            'appName': '矿小助',
            'version': '1.4.10',
            'buildNumber': '11',
            'packageName': 'com.atcumt.kxz'
          });
  initConfigInfo();
  ThemeProvider.init();
  deviceWidth = 1080;
  deviceHeight = 1920;
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

Widget reviewApp(Widget home) {
  final theme = ThemeProvider();
  return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: PowerProvider()),
        ChangeNotifierProvider.value(value: BalanceProvider()),
        ChangeNotifierProvider.value(value: BackgroundProvider()),
      ],
      child: MaterialApp(
          theme: FlyThemes.lightThemeTest(theme),
          navigatorKey: FlyNavigatorPageState.navigatorKey,
          navigatorObservers: [BotToastNavigatorObserver()],
          builder: BotToastInit(),
          home: Builder(builder: (context) {
            ScreenUtil.init(context,
                designSize: Size(deviceWidth, deviceHeight));
            initSize();
            return home;
          })));
}

Future<void> launch(WidgetTester t,
    {Map<String, Object> data = const {},
    Widget home = const FlyNavigatorPage()}) async {
  await setupReview(t, data: data);
  await t.pumpWidget(reviewApp(home));
  await t.pumpAndSettle(const Duration(milliseconds: 25));
}

Future<void> tapSettle(WidgetTester t, Finder f) async {
  await t.tap(f);
  await t.pumpAndSettle(const Duration(milliseconds: 25));
}

void expectTab(WidgetTester t, int index) {
  final state = t.state<FlyNavigatorPageState>(
      find.byType(FlyNavigatorPage, skipOffstage: false));
  final page = find.byKey(ValueKey('tab-$index'));
  expect(t.getTopLeft(page).dx, closeTo(0, 0.01));
  expect(page.hitTestable(), findsOneWidget);
  expect(state.navigatorPose.value.position, index);
  expect(state.navigatorPose.value.speed, 0);
  final icon = [
    Icons.home_outlined,
    Icons.explore_outlined,
    Icons.person_outline
  ][index];
  final selected =
      find.ancestor(of: find.byIcon(icon), matching: find.byType(Semantics));
  expect(
      t
          .widgetList<Semantics>(selected)
          .any((w) => w.properties.selected == true),
      isTrue);
}

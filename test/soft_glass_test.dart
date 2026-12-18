import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/ui/container.dart';
import 'package:flying_kxz/ui/theme.dart';
import 'package:flying_kxz/ui/config.dart';
import 'package:flying_kxz/ui/soft_glass.dart';

void main() {
  test('重叠课不透出下层文字', () {
    final surface = glassLesson(Colors.blue, BorderRadius.circular(10), false,
        opaque: true);
    expect(surface.gradient!.colors.every((color) => color.alpha == 255), true);
  });
  test('课程玻璃卡片默认不泛白、不太暗、不描边', () {
    final d = glassLesson(Colors.blue, BorderRadius.circular(10), false);
    // 左上高光默认 0：首色就是课程本色，不再混白。
    expect(d.gradient!.colors.first.withAlpha(255).value, Colors.blue.value);
    // 右下暗部默认 0：中间两段暗部就是课程本色，不再往深色压。
    expect(d.gradient!.colors[1].withAlpha(255).value, Colors.blue.value);
    expect(d.gradient!.colors[2].withAlpha(255).value, Colors.blue.value);
    // 末色保留配方里固定的 19% 白色提亮（与滑杆无关）。
    expect(d.gradient!.colors.last.withAlpha(255).value,
        Color.lerp(Colors.blue, Colors.white, .19)!.value);
    // 描边亮度默认 0：白边完全透明。
    expect((d.border as Border).top.color.alpha, 0);
    // 滑杆调大时仍生效：高光/暗部/描边都回来。
    final on = glassLesson(Colors.blue, BorderRadius.circular(10), false,
        shine: 0.33, shade: 0.21, border: 0.376);
    expect(on.gradient!.colors.first.withAlpha(255).value,
        isNot(Colors.blue.value));
    expect(on.gradient!.colors[2].withAlpha(255).value,
        isNot(Colors.blue.value));
    expect((on.border as Border).top.color.alpha, greaterThan(0));
  });
  testWidgets('柔光默认开启，开关即时生效、保存并还原普通卡片', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Prefs.prefs = await SharedPreferences.getInstance();
    borderRadiusValue = 10;
    boxShadowMain = const BoxShadow();
    ThemeProvider.init();
    final theme = ThemeProvider();
    expect(theme.softGlass, true);
    final previous = Prefs.themeData;
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: theme,
        child: MaterialApp(
            home: Center(child: FlyContainer(child: const Text('课程'))))));
    expect(find.byType(SoftGlass), findsOneWidget);
    theme.softGlass = false;
    await tester.pump();
    expect(ThemeProvider().softGlass, false);
    expect(find.byType(SoftGlass), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
    theme.softGlass = true;
    await tester.pump();
    expect(find.byType(SoftGlass), findsOneWidget);
    expect(ThemeProvider().softGlass, true);
    expect(find.text('课程'), findsOneWidget);
    theme.softGlass = false;
    await tester.pump();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(Prefs.themeData, previous);
  });
}

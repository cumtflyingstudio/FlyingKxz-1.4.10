import 'package:flutter/material.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/accounts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/cumt/cumt_format.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/power/campus.dart';
import 'package:flying_kxz/ui/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Prefs.prefs = await SharedPreferences.getInstance();
  });
  testWidgets('账号默认隐藏，取消更换保留登录', (tester) async {
    Prefs.username = 'mock123';
    Prefs.password = 'original';
    await tester.pumpWidget(const MaterialApp(home: Accounts()));
    expect(find.text('mock123'), findsNothing);
    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pump();
    expect(find.text('mock123'), findsOneWidget);
    await tester.tap(find.text('更换账号'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(Prefs.username, 'mock123');
    expect(Prefs.password, 'original');
  });
  test('旧研梅和文昌楼栋发送对应校区编号，房间号按文本保留', () {
    final old =
        Campus.of('研梅').request('a', '研梅', 'M2B401')['query_elec_roominfo'];
    expect(old['building']['buildingid'], '14');
    expect(old['building']['building'], '兰梅');
    final data =
        Campus.of('学08楼').request('a', '学08楼', '08101')['query_elec_roominfo'];
    expect(data['area']['area'], '22');
    expect(data['building']['buildingid'], '181');
    expect(data['room']['roomid'], '08101');
    expect(data['aid'], isNot(old['aid']));
    expect(() => Campus.nanhu.request('a', '学08楼', '1'), throwsArgumentError);
    expect(Campus.nanhu.search('研'), contains('兰梅'));
    for (final campus in Campus.all) {
      for (final name in campus.buildings.keys) {
        expect(Campus.of(name), campus);
      }
    }
  });
  test('教务成绩只读目标表，不跳过首门课，忽略占位行', () {
    const row =
        '<tr><td aria-describedby="tabGrid_kcmc">数学</td><td aria-describedby="tabGrid_xf">2</td><td aria-describedby="tabGrid_jd">4</td><td aria-describedby="tabGrid_cj">90</td><td aria-describedby="tabGrid_ksxz">正常考试</td></tr>';
    final result = CumtFormat.parseScoreAll(
        '<table><tr></tr></table><table id="tabGrid">$row<tr></tr>$row</table>');
    expect(result!.length, 2);
    expect(result.first['courseName'], '数学');
    expect(CumtFormat.parseScoreAll('<html></html>'), isNull);
  });
  test('退出门户保留教务和课表，只清除对应记录', () async {
    Prefs.username = 'A';
    Prefs.password = 'pass';
    Prefs.usernameJw = 'B';
    Prefs.passwordJw = 'test';
    Prefs.powerBuilding = '桃苑';
    Prefs.cardNum = '123';
    await Prefs.prefs!.setString('courseData', 'saved');
    await Prefs.prefs!.setString('loanCache.A.loan', 'cache');
    await Prefs.forgetPortal();
    expect(Prefs.localMode, true);
    expect(Prefs.password, isNull);
    expect(Prefs.usernameJw, 'B');
    expect(Prefs.powerBuilding, isNull);
    expect(Prefs.cardNum, isNull);
    expect(Prefs.prefs!.getString('loanCache.A.loan'), isNull);
    expect(Prefs.prefs!.getString('courseData'), 'saved');
    Prefs.username = 'C';
    await Prefs.forgetJw();
    expect(Prefs.username, 'C');
    expect(Prefs.passwordJw, isNull);
  });
  test('跟随系统可保存且手动切换时解除', () {
    ThemeProvider.init();
    final theme = ThemeProvider()..followSystem = true;
    expect(ThemeProvider().followSystem, true);
    theme.darkMode = true;
    expect(theme.followSystem, false);
  });
}

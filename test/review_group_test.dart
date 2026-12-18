import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/course_table_child.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';
import 'package:provider/provider.dart';
import 'review_harness.dart';

void main() {
  testWidgets('旧版同组重复列只绘制一个矩形，删第19周不动第20周或相邻独立块', (t) async {
    await setupReview(t);
    final p = CourseProvider();
    CourseData part(int d, int length, List<int> weeks, [int start = 1]) =>
        CourseData(title: '好的', groupId: 'old', weekNum: d,
            lessonNum: start, durationNum: length, weekList: weeks);
    p.addAll([
      for (int d=2; d<=5; d++) part(d, 7, [19]),
      for (int d=1; d<=7; d++) part(d, 10, [19,20]),
      part(1, 2, [19], 11),
    ]);
    await t.pumpWidget(reviewApp(Scaffold(body: ChangeNotifierProvider.value(
        value: p, child: SizedBox(width: 350, height: 600,
        child: CourseTableChild(p.info[19],350,600,12))))));
    await t.pumpAndSettle();
    final cards = t.widgetList<CourseCard>(find.byType(CourseCard)).toList();
    expect(cards.length, 2);
    final full = cards.firstWhere((c)=> c.cells.width==7);
    expect(full.intersects, isFalse);
    expect(full.repeated, isFalse);
    final members = full.blocks[full.courseData]!;
    expect(members.length, 11);
    await tapSettle(t, find.byWidget(full));
    await tapSettle(t, find.byIcon(Icons.delete_outline_rounded));
    expect(find.textContaining('仅删除第19周'), findsOneWidget);
    await tapSettle(t, find.text('确定'));
    for (final state in [p,CourseProvider()]) {
      expect(state.info[19].single.lessonNum,11);
      expect(state.info[20].length,7);
      expect(state.pointArray[19][1][3],0);
      expect(state.pointArray[20][1][3],1);
      expect(state.info[20].every((c)=>c.weekList!.single==20),isTrue);
    }
  });
  for (final undergraduate in [true, false]) {
    testWidgets('教务导入后点击课程显示详情，含学分字段 $undergraduate', (t) async {
      await setupReview(t);
      final p = CourseProvider();
      p.handleCourseList([
        {
          'title': '形势与政策',
          'location': '博3-A301',
          'teacher': '测试教师',
          if (undergraduate) 'credit': '0.5',
          'weekList': [16, 17],
          'weekNum': 4,
          'lessonNum': 3,
          'durationNum': 2,
        }
      ]);
      for (final provider in [p, CourseProvider()]) {
        await t.pumpWidget(reviewApp(Scaffold(
          body: ChangeNotifierProvider.value(
            value: provider,
            child: SizedBox(
              width: 350,
              height: 650,
              child: CourseTableChild(provider.info[16], 350, 650, 10),
            ),
          ),
        )));
        await t.pumpAndSettle();
        await t.tap(find.byType(CourseCard));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.edit), findsOneWidget);
        expect(find.text('测试教师'), findsOneWidget);
        expect(find.text('16-17'), findsOneWidget);
        expect(find.text('0.5'), undergraduate ? findsOneWidget : findsNothing);
        expect(find.text('备注'), findsNothing);
        Navigator.of(t.element(find.byIcon(Icons.edit))).pop();
        await t.pumpAndSettle();
      }
    });
  }
  testWidgets('批量增改删每次只通知一次，保持图层顺序与各周点阵', (t) async {
    await setupReview(t);
    final p = CourseProvider();
    int updates = 0;
    p.addListener(() => updates++);
    CourseData course(int day) => CourseData(title: '课程$day', weekNum: day,
        weekList: [1, 2], lessonNum: 1, durationNum: 2);
    final a = course(1), b = course(2), c = course(3), d = course(4);
    p.addAll([a, b, c]);
    expect(updates, 1);
    p.replaceGroup([a, b], [d]);
    expect(updates, 2);
    for (final week in [1, 2]) {
      expect(p.info[week], [d, c]);
      expect(p.pointArray[week][1].sublist(1, 5), [0, 0, 1, 1]);
    }
    p.replaceGroup([d, c], const []);
    expect(updates, 3);
    expect(p.info[1], isEmpty);
    expect(p.pointArray[2][1].sublist(1, 5), [0, 0, 0, 0]);
  });
  testWidgets('跨天新课盖在旧课上，详情只命中实际点击的星期和节次', (t) async {
    await setupReview(t);
    final p = CourseProvider();
    void add(String title, int day, int start, int length, [String? group]) {
      p.add(CourseData(title: title, weekNum: day, weekList: [p.curWeek],
          lessonNum: start, durationNum: length, groupId: group));
    }
    add('旧课', 1, 1, 2);
    add('尾课', 1, 5, 2);
    add('跨天', 1, 2, 4, 'g');
    add('跨天', 2, 2, 4, 'g');
    add('同起点', 2, 2, 1);
    add('重复甲', 3, 1, 3);
    add('重复乙', 3, 1, 3);
    await t.pumpWidget(reviewApp(Scaffold(body: ChangeNotifierProvider.value(
        value: p, child: SizedBox(width: 350, height: 650,
          child: CourseTableChild(p.info[p.curWeek], 350, 650, 10))))));
    await t.pumpAndSettle();
    final cards = find.byType(CourseCard);
    expect(t.widgetList<CourseCard>(cards).map((c) => c.courseData.title),
        ['旧课','尾课','跨天','同起点','重复乙']);
    expect(find.text('重叠课'), findsOneWidget);
    expect(t.getSize(cards.last).height, 195);
    expect(t.widgetList<CourseCard>(cards).map((c) => c.coversOlder),
        [false, false, true, true, false]);
    final origin = t.getTopLeft(find.byType(CourseTableChild));
    Future<void> check(int day, int lesson, List<String> titles) async {
      await t.tapAt(origin + Offset((day - .5) * 50, (lesson - .5) * 65));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.edit), findsNWidgets(titles.length));
      for (final title in titles) {
        expect(find.text(title), findsNWidgets(title.startsWith('重复') ? 1 : 2));
      }
      Navigator.of(t.element(find.byIcon(Icons.edit).first)).pop();
      await t.pumpAndSettle();
    }
    await check(1, 2, ['跨天','旧课']);
    await check(1, 3, ['跨天']);
    await check(1, 5, ['跨天','尾课']);
    await check(2, 2, ['同起点','跨天']);
    await check(2, 5, ['跨天']);
    await check(3, 3, ['重复甲','重复乙']);
  });
  testWidgets('合并课程能修改并保存，重载后保留各段信息', (t) async {
    await setupReview(t);
    final provider = CourseProvider();
    for (final d in [1, 2]) {
      provider.add(CourseData(
          title: '小组',
          teacher: '老师',
          credit: '2',
          remark: '备注',
          weekNum: d,
          weekList: [provider.curWeek],
          lessonNum: 1,
          durationNum: 2,
          groupId: 'group-1'));
    }
    await t.pumpWidget(reviewApp(Scaffold(
        body: ChangeNotifierProvider.value(
            value: provider,
            child: SizedBox(
                height: 650,
                width: 350,
                child: CourseTableChild(
                    provider.info[provider.curWeek], 350, 650, 10))))));
    await t.pumpAndSettle();
    await tapSettle(t, find.byType(CourseCard).first);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    await tapSettle(t, find.byIcon(Icons.edit));
    expect(find.text('修改课程'), findsOneWidget);
    expect(find.text('周1-周2  第1-2节'), findsOneWidget);
    final fields = t.widgetList<TextFormField>(find.byType(TextFormField));
    expect(fields.map((f) => f.controller!.text), ['小组', '', '老师', '备注']);
    await t.enterText(find.byType(TextFormField).first, '改名');
    await tapSettle(t, find.text('确定'));
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    final courses = CourseProvider().infoByCourse;
    expect(courses.map((c) => c.weekNum), [1, 2]);
    for (final c in courses) {
      expect(c.title, '改名');
      expect(c.teacher, '老师');
      expect(c.remark, '备注');
      expect(c.credit, '2');
      expect(c.groupId, 'group-1');
    }
  });
}

import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/lessonWeekNum_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/weekList_picker.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/course_grid_selector.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/course_add_view.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'review_harness.dart';

void main() {
  testWidgets('单点、反向跨行拖选和收缩周次', (t) async {
    await setupReview(t);
    await t.pumpWidget(reviewApp(Scaffold(
        body: SizedBox(width: 300, child: WeekListPicker(initial: [22])))));
    await t.pumpAndSettle();
    await t.tap(find.text('1'));
    await t.pumpAndSettle();
    final g = await t.startGesture(t.getCenter(find.text('15')));
    await t.pump(const Duration(milliseconds: 700));
    await g.moveTo(t.getCenter(find.text('2')));
    await t.pump();
    await g.moveTo(t.getCenter(find.text('6')));
    await g.up();
    await t.pumpAndSettle();
    expect(
        t
            .widgetList<ChoiceChip>(find.byType(ChoiceChip))
            .map((c) => c.selected),
        [
          for (int i = 1; i <= 22; i++) i == 1 || i == 22 || (i >= 6 && i <= 15)
        ]);
    final quick = await t.startGesture(t.getCenter(find.text('2')));
    await quick.moveTo(t.getCenter(find.text('6')));
    await quick.up();
    await t.pumpAndSettle();
    expect(
        t
            .widgetList<ChoiceChip>(find.byType(ChoiceChip))
            .where((c) => c.selected)
            .length,
        16);
  });

  for (final fromGrid in [false, true]) {
    testWidgets('点选第12节，再框选跨天并保存，主页框选入口 $fromGrid', (t) async {
      await setupReview(t);
      List<CourseData>? result;
      await t.pumpWidget(reviewApp(Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                  onPressed: () async {
                    result = await Navigator.push(
                        context,
                        MaterialPageRoute<List<CourseData>>(
                            builder: (_) => Scaffold(
                                body: CourseAddView(
                                    maxLesson: 12,
                                    initialSegments: fromGrid
                                        ? [
                                            for (int day = 1; day <= 7; day++)
                                              CourseData(
                                                  title: '示例课',
                                                  weekList: [19, 20],
                                                  weekNum: day,
                                                  lessonNum: 1,
                                                  durationNum: 10,
                                                  groupId: 'grid'),
                                          ]
                                        : null,
                                    initialCourseData: fromGrid
                                        ? null
                                        : CourseData(
                                            title: '示例课',
                                            weekList: [1],
                                            weekNum: 1,
                                            lessonNum: 1,
                                            durationNum: 1)))));
                  },
                  child: Text('打开'))))));
      await t.tap(find.text('打开'));
      await t.pumpAndSettle();
      Future<void> open() async {
        await t.ensureVisible(find.text('节次'));
        await t.tap(find.text('节次'));
        await t.pumpAndSettle();
        expect(find.text('下一步'), findsNothing);
      }

      Offset cell(int day, int lesson) {
        final r = t.getRect(find.byType(CourseGridSelector));
        return r.topLeft +
            Offset((day - .5) * r.width / 7, (lesson - .5) * r.height / 12);
      }

      await open();
      final picker = find.byType(LessonWeekNumPicker);
      Future<void> press(String label) async {
        expect(picker, findsOneWidget);
        await t.tap(find.descendant(of: picker, matching: find.text(label)));
        await t.pumpAndSettle();
      }

      await t.tapAt(cell(2, 2));
      await t.pumpAndSettle();
      await press('取消');
      expect(find.text(fromGrid ? '周1-周7  第1-10节' : '周1  第1节'), findsOneWidget);
      await open();
      await t.tapAt(cell(3, 3));
      await t.pumpAndSettle();
      await t.tapAt(cell(7, 12));
      await t.pumpAndSettle();
      await press('确定');
      expect(find.text('周7  第12节'), findsOneWidget);
      await open();
      void checkSelection(String title, int count) {
        expect(find.descendant(of: picker, matching: find.text(title)),
            findsOneWidget);
        expect(
            t
                .widgetList<ChoiceChip>(find.descendant(
                    of: picker, matching: find.byType(ChoiceChip)))
                .where((c) => c.selected)
                .length,
            count);
      }

      checkSelection('周7  第12节', 1);
      final g = await t.startGesture(cell(5, 9));
      await t.pump(const Duration(milliseconds: 600));
      await g.moveTo(cell(3, 4));
      await t.pump();
      checkSelection('周3-周5  第4-9节', 18);
      await g.up();
      await t.pumpAndSettle();
      await press('确定');
      expect(find.text('周3-周5  第4-9节'), findsOneWidget);
      await open();
      checkSelection('周3-周5  第4-9节', 18);
      await press('取消');
      await t.tap(find.text('确定'));
      await t.pumpAndSettle();
      expect(result!.map((c) => c.weekNum), [3, 4, 5]);
      expect(result!.map((c) => c.groupId).toSet().length, 1);
      if (fromGrid) {
        for (final c in result!) {
          expect(c.weekList, [19, 20]);
        }
      }
      expect(
          result!.every((c) => c.durationNum == 6 && c.lessonNum == 4), isTrue);
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/course_add_view.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/exam/exam_data.dart';
import 'review_harness.dart';
import 'package:flying_kxz/model/prefs.dart';

void main() {
  testWidgets('旧缓存中三条重复考试只显示并保存一条', (t) async {
    final date = DateTime.now().add(const Duration(days: 9));
    final exam = ExamData(courseName: '液压与机电传动控制', location: '博1-C104',
        dateTime: '${date.toIso8601String().substring(0, 10)}(16:15-17:55)');
    await launch(t, data: {
      'examData': ExamData.examJsonEncode([exam, exam, exam])!,
    });
    await tapSettle(t, find.byIcon(Icons.explore_outlined));
    expect(find.text('液压与机电传动控制'), findsOneWidget);
    expect(ExamData.examJsonDecode(Prefs.examData!), hasLength(1));
  });

  test('重复导入保留首条，不合并不同时间、日期、名称或考场', () {
    ExamData entry([String time = '2027-01-06(08:00-09:40)']) =>
        ExamData(courseName: '数学', location: 'A101', dateTime: time);
    final first = entry();
    final exams = [first, entry(), entry('2027-1-6(08:00-09:40)'),
      entry('2027-01-06(08:00-09:50)'), entry('2027-01-07(08:00-09:40)'),
      entry('2027-01-06'), entry()..location = 'A102', entry()..courseName = '英语'];
    expect(ExamData.mergeDuplicates(exams), 2);
    expect(exams.first, same(first));
    expect(ExamData.mergeDuplicates(exams), 0);
    expect(exams, hasLength(6));
  });
  for (final save in [false, true]) {
    testWidgets('考试导入课表后${save ? "保存" : "取消"}，立即点发现可以返回', (t) async {
      final day = DateTime.now().add(const Duration(days: 8));
      final start = day.subtract(Duration(days: day.weekday + 6));
      final exam = ExamData(
          courseName: '数学',
          location: '一教 A101',
          dateTime: '${day.toIso8601String().substring(0, 10)}(08:00-09:40)');
      await launch(t, data: {
        'examData': ExamData.examJsonEncode([exam])!,
        'admissionDate1': start.toIso8601String().substring(0, 10),
        'theme.softGlass': save,
      });
      await tapSettle(t, find.byIcon(Icons.explore_outlined));
      expectTab(t, 1);
      await tapSettle(t, find.text('数学'));
      await tapSettle(t, find.byIcon(Icons.event_available));
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
      final form = t.widget<CourseAddView>(find.byType(CourseAddView));
      expect(form.initialSegments!.single.weekList, [2]);
      await tapSettle(t, find.text(save ? '确定' : '取消'));
      expectTab(t, 0);
      expect(find.text('第2周'), findsOneWidget);
      await tapSettle(t, find.byIcon(Icons.explore_outlined));
      expectTab(t, 1);
    });
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefs.init();
  });
  CourseData lesson(int start, [int duration = 1]) => CourseData(
      weekList: [1],
      lessonNum: start,
      durationNum: duration,
      weekNum: 3,
      title: '晚自习');
  test('课表文件和旧缓存里的第12节可重载和显示', () {
    final p = CourseProvider();
    p.replaceAll([lesson(12)], '2026-09-07');
    expect(p.info[1].single.lessonNum, 12);
    expect(Prefs.courseData, contains('"lessonNum":12'));
    final restored = CourseProvider();
    expect(restored.maxLesson, 12);
    expect(restored.info[1].single.lessonNum, 12);
    expect(restored.pointArray[1][6][3], 1);
  });
  test('第12节新增、修改和删除不会越界，跨段点阵同步更新', () {
    final p = CourseProvider();
    final one = lesson(12);
    p.add(one);
    expect(CourseProvider().infoByCourse.single.lessonNum, 12);
    final multi = lesson(10, 3);
    p.update(one, multi);
    expect(p.pointArray[1][5][3], 1);
    expect(p.pointArray[1][6][3], 1);
    p.del(multi);
    expect(p.pointArray[1][5][3], 0);
    expect(p.pointArray[1][6][3], 0);
    expect(CourseProvider().infoByCourse, isEmpty);
  });
  test('教务导入按每两节一行汇总，不遗漏偶数节次', () {
    final p = CourseProvider();
    p.handleCourseList([for (int i = 1; i <= 12; i++) lesson(i).toJson()]);
    for (final data in [p, CourseProvider()]) {
      expect([for (final row in data.pointArray[1]) row[3]],
          [0, 2, 2, 2, 2, 2, 2]);
    }
  });
}

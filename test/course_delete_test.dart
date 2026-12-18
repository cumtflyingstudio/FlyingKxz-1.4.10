import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final selected in [0, 1]) {
    test('第4周完全重叠，删除第${selected + 1}条只影响该记录', () async {
      SharedPreferences.setMockInitialValues({});
      Prefs.prefs = await SharedPreferences.getInstance();
      final provider = CourseProvider();
      for (final weeks in [
        [4],
        [4],
        [5]
      ]) {
        provider.add(CourseData(
            title: '考试',
            weekList: weeks,
            weekNum: 3,
            lessonNum: 1,
            durationNum: 2,
            location: 'A101'));
      }
      final other = provider.info[4][1 - selected];
      final target = provider.info[4][selected];
      provider.del(target);
      provider.del(target);
      expect(provider.info[4].single, same(other));
      expect(provider.pointArray[4][1][3], 1);
      final restored = CourseProvider();
      expect(restored.infoByCourse.length, 2);
      expect(restored.info[4].single.title, '考试');
      expect(restored.info[5].length, 1);
      expect(restored.pointArray[4][1][3], 1);
    });
  }
}

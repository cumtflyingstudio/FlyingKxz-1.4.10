import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';

void main() {
  final course = <String, dynamic>{
    'title': '示例课',
    'weekList': [1, 2],
    'weekNum': 1,
    'lessonNum': 3,
    'durationNum': 2,
  };

  test('缺少备注或其他选填字段时，详情页能用空字符串过滤空行', () {
    final data = CourseData.fromJson({...course, 'teacher': null});
    expect(data.location, isEmpty);
    expect(data.teacher, isEmpty);
    expect(data.credit, isEmpty);
    expect(data.remark, isEmpty);
    expect(CourseData.fromJson(data.toJson()).remark, isEmpty);
  });

  test('保留课程信息，将数值学分转为文本', () {
    final data = CourseData.fromJson({
      ...course,
      'location': '教室',
      'teacher': '教师',
      'credit': 0.5,
      'remark': '调课',
    });
    expect(data.credit, '0.5');
    expect(data.location, '教室');
    expect(data.teacher, '教师');
    expect(data.remark, '调课');
    expect(data.weekList, [1, 2]);
  });
}

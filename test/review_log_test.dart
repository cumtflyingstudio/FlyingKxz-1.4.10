import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';
import 'package:flying_kxz/util/network/network.dart';
import 'review_harness.dart';

void main() {
  testWidgets('课表导入不发送行为日志，调试输出不含个人数据', (t) async {
    await setupReview(t);
    Prefs.username = 'FAKE_STUDENT';
    Prefs.name = 'FAKE_NAME';
    final requests = <RequestOptions>[];
    final messages = <String?>[];
    Network.dio.interceptors.clear();
    Network.dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      requests.add(o);
      h.resolve(Response(requestOptions: o, statusCode: 200, data: '{}'));
    }));
    final old = debugPrint;
    try {
      debugPrint = (message, {wrapWidth}) => messages.add(message);
      CourseProvider().handleCourseList([
        {
          'weekList': [1, 2],
          'weekNum': 3,
          'lessonNum': 1,
          'durationNum': 2,
          'location': 'FAKE_ROOM',
          'title': 'FAKE_COURSE',
          'teacher': 'FAKE_TEACHER'
        }
      ]);
      await t.pump(const Duration(milliseconds: 100));
    } finally {
      debugPrint = old;
    }
    expect(CourseProvider().info[1].single.title, 'FAKE_COURSE');
    expect(requests, isEmpty);
    expect(messages.join(), isNot(contains('FAKE_')));
  });
}

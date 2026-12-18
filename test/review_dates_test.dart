import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/model/global.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/exam/exam_page.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/exam/exam_data.dart';
import 'review_harness.dart';

void main() {
  testWidgets('昨日进入已结束，次年同日不显示今天', (t) async {
    await setupReview(t);
    Prefs.examData = ExamData.examJsonEncode([
      ExamData(courseName: '前天', location: 'A', dateTime: '2026-12-14'),
      ExamData(courseName: '昨天', location: 'A', dateTime: '2026-12-15'),
      ExamData(courseName: '明年', location: 'A', dateTime: '2027-12-16'),
    ]);
    await t.pumpWidget(reviewApp(Scaffold(
        body: SingleChildScrollView(
            child: ExamView(now: () => DateTime(2026, 12, 16, 14))))));
    await t.pumpAndSettle();
    expect(Global.examList.length, 3);
    await tapSettle(t, find.text('已结束考试（2）'));
    expect(find.text('前天'), findsOneWidget);
    expect(find.text('昨天'), findsOneWidget);
    expect(find.text('明年'), findsOneWidget);
    expect(find.text('今天'), findsNothing);
    expect(find.text('365'), findsOneWidget);
  });
  testWidgets('过午夜与恢复前台都会刷新考试日期', (t) async {
    await setupReview(t);
    var now = DateTime(2026, 12, 31, 23, 59, 55);
    Prefs.examData = ExamData.examJsonEncode([
      ExamData(courseName: '跨年', dateTime: '2027-1-1', location: 'A'),
    ]);
    await t.pumpWidget(reviewApp(Scaffold(
        body: SingleChildScrollView(child: ExamView(now: () => now)))));
    await t.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    now = DateTime(2027, 1, 1);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('今天'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    now = DateTime(2027, 1, 2, 10);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('已结束考试（1）'), findsOneWidget);
    expect(find.text('今天'), findsNothing);
  });
}

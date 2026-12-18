import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/course_grid_selector.dart';
import 'review_harness.dart';

void main() {
  testWidgets('select a grid cell after resizing the view', (t) async {
    await setupReview(t);
    final results = <String>[];
    Widget grid(double w, double h) => MaterialApp(
        home: Scaffold(
            body: CourseGridSelector(
                width: w,
                height: h,
                maxLesson: 10,
                colorMain: Colors.blue,
                onConfirm: (a, b, c, d) =>
                    results.add('weekday=$a lesson=$c'))));
    Future<void> choose() async {
      final r = t.getRect(find.byType(CourseGridSelector));
      final pos = r.topLeft + Offset(r.width * 1.5 / 7, r.height * 2.5 / 10);
      await t.tapAt(pos);
      await t.pump();
      await t.tapAt(pos);
      await t.pump();
    }

    await t.pumpWidget(grid(350, 600));
    await choose();
    await t.pumpWidget(grid(280, 300));
    await choose();
    expect(results, ['weekday=2 lesson=3', 'weekday=2 lesson=3']);
  });
}

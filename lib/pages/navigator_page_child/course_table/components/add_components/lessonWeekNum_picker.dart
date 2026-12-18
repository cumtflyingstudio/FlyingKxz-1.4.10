// Modified by changan0617. See docs/campus-flow.md.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:provider/provider.dart';
import 'course_grid_selector.dart';

class LessonWeekNumPicker extends StatefulWidget {
  final int maxLesson, day, lastDay, lesson, duration;
  const LessonWeekNumPicker(
      {Key? key,
      this.maxLesson = 10,
      this.day = 1,
      this.lastDay = 1,
      this.lesson = 1,
      this.duration = 1})
      : super(key: key);

  @override
  State<LessonWeekNumPicker> createState() => _LessonPickerState();
}

class _LessonPickerState extends State<LessonWeekNumPicker> {
  late int left = widget.day.clamp(1, 7);
  late int right = widget.lastDay.clamp(left, 7);
  late int top = widget.lesson.clamp(1, widget.maxLesson);
  late int bottom = (top + widget.duration - 1).clamp(top, widget.maxLesson);

  void select(int l, int r, int t, int b) {
    if (left == l && right == r && top == t && bottom == b) return;
    setState(() {
      left = l;
      right = r;
      top = t;
      bottom = b;
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = context.watch<ThemeProvider>().colorMain;
    final days = left == right ? '周$left' : '周$left-周$right';
    final lessons = top == bottom ? '$top' : '$top-$bottom';
    final count = widget.maxLesson;
    Widget label(String text, bool active) => Center(
        child: active
            ? FlyText.mini30(text, color: color, fontWeight: FontWeight.bold)
            : FlyText.miniTip30(text));

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .7,
      child: FlyBottomSheetScaffold(
        context,
        title: '$days  第$lessons节',
        onCancel: () => Navigator.pop(context),
        onDetermine: () =>
            Navigator.pop(context, [left, top, bottom - top + 1, right]),
        child: Column(children: [
          Row(children: [
            Expanded(child: label('节', false)),
            for (int d = 1; d <= 7; d++)
              Expanded(flex: 2, child: label('周$d', left <= d && d <= right)),
          ]),
          Expanded(child: LayoutBuilder(builder: (context, size) {
            final h = math.min(40.0, size.maxHeight / count);
            final w = size.maxWidth / 15;
            final side = math.min(30.0, math.min(h * .8, w * 1.5));
            return Stack(children: [
              Column(children: [
                for (int i = 1; i <= count; i++)
                  SizedBox(
                      height: h,
                      child: Row(children: [
                        Expanded(child: label('$i', top <= i && i <= bottom)),
                        for (int d = 1; d <= 7; d++)
                          Expanded(
                              flex: 2,
                              child: Center(
                                  child: ChoiceChip(
                                padding: EdgeInsets.zero,
                                labelPadding: EdgeInsets.zero,
                                showCheckmark: false,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(5)),
                                label: SizedBox(width: side, height: side),
                                selected: left <= d &&
                                    d <= right &&
                                    top <= i &&
                                    i <= bottom,
                                onSelected: (_) => select(d, d, i, i),
                              ))),
                      ])),
              ]),
              Positioned(
                  left: w,
                  top: 0,
                  child: CourseGridSelector(
                    width: 14 * w,
                    height: h * count,
                    maxLesson: count,
                    colorMain: color,
                    liveSelection: true,
                    onConfirm: select,
                  )),
            ]);
          })),
        ]),
      ),
    );
  }
}

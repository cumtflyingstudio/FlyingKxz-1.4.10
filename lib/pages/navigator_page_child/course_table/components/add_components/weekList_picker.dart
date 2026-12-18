// Modified by changan0617. See docs/campus-flow.md.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/ui/ui.dart';

class WeekListPicker extends StatefulWidget {
  final List<int> initial;
  const WeekListPicker({Key? key, this.initial = const []}) : super(key: key);

  @override
  _WeekListPickerState createState() => _WeekListPickerState();
}

class _WeekListPickerState extends State<WeekListPicker> {
  late List<int> weekList = widget.initial.toSet().toList()..sort();
  final keys = List.generate(22, (_) => GlobalKey());
  bool get chooseAll =>
      List.generate(22, (i) => i + 1).every(weekList.contains);
  int? anchor;
  int? last;
  List<int> before = [];

  int? weekAt(Offset point) {
    for (int i = 0; i < keys.length; i++) {
      final box = keys[i].currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.size.contains(box.globalToLocal(point)))
        return i + 1;
    }
    return null;
  }

  void begin(Offset point) {
    anchor = weekAt(point);
    last = null;
    before = List.of(weekList);
  }

  void extend(Offset point) {
    final start = anchor;
    final end = weekAt(point);
    if (start == null || end == null || end == last) return;
    last = end;
    final low = start < end ? start : end;
    final high = start > end ? start : end;
    setState(() {
      weekList = {...before, for (int i = low; i <= high; i++) i}.toList()
        ..sort();
    });
  }

  void cancelDrag() {
    if (last != null) setState(() => weekList = before);
    anchor = last = null;
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Wrap(
        runSpacing: 20,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildTitle('选择周次'),
              FlyTextButton(chooseAll ? "取消全选" : "全部选择", onTap: () {
                setState(() {
                  weekList = chooseAll ? [] : List.generate(22, (i) => i + 1);
                });
              })
            ],
          ),
          _buildWeekPicker(),
          Wrap(
            runSpacing: 20,
            children: [_buildPreview(), _buildButton(onTap: () => _submit())],
          )
        ],
      ),
    );
  }

  Widget _buildPreview() {
    return Center(
      child: FlyText.miniTip30(
        CourseData.weekListToString(weekList),
        maxLine: 5,
      ),
    );
  }

  Widget _buildWeekPicker() {
    return GestureDetector(
      onPanDown: (d) => begin(d.globalPosition),
      onPanStart: (d) => extend(d.globalPosition),
      onPanUpdate: (d) => extend(d.globalPosition),
      onPanCancel: cancelDrag,
      onLongPressStart: (d) {
        begin(d.globalPosition);
        extend(d.globalPosition);
      },
      onLongPressEnd: (d) => extend(d.globalPosition),
      onLongPressMoveUpdate: (d) => extend(d.globalPosition),
      child: Wrap(
        spacing: 10,
        children: List.generate(22, (index) {
          final week = index + 1;
          return ChoiceChip(
            key: keys[index],
            showCheckmark: false,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
            label: FlyText.mini30('$week'),
            selected: weekList.contains(week),
            onSelected: (selected) => setState(() {
              if (selected) {
                weekList.add(week);
                weekList.sort();
              } else {
                weekList.remove(week);
              }
            }),
          );
        }),
      ),
    );
  }

  Widget _buildTitle(String title) {
    return Center(
      child: FlyText.title50(
        title,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  _submit() {
    if (weekList.isEmpty) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pop(weekList);
    }
  }

  Widget _buildButton({GestureTapCallback? onTap}) {
    return Center(
      child: FlyTextButton(
        "确定",
        onTap: onTap,
      ),
    );
  }
}

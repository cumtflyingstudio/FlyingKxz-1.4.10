import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 课表网格选点层（编辑模式）
///
/// 使用底层指针事件（Listener）而非手势竞技场，避免与课表/滚动容器争抢手势。
/// 交互：
///  1. 单击某格 -> 选中该格（高亮）
///  2. 再次单击选区内 -> 进入编辑（onConfirm）
///  3. 按下后拖动 -> 高亮随手指形成矩形（可跨列、跨行），松手仅保持高亮
/// 回调参数：startDay/endDay（周几 1-7）、startLesson/endLesson（节次 1-based）
/// 矩形跨多列时，由外部为每一列生成一段课程
class CourseGridSelector extends StatefulWidget {
  final double width;
  final double height;
  final int maxLesson;
  final Color colorMain;
  final bool liveSelection;

  final void Function(
      int startDay, int endDay, int startLesson, int endLesson) onConfirm;

  const CourseGridSelector({
    Key? key,
    required this.width,
    required this.height,
    required this.maxLesson,
    required this.colorMain,
    this.liveSelection = false,

    required this.onConfirm,
  }) : super(key: key);

  @override
  State<CourseGridSelector> createState() => _CourseGridSelectorState();
}

class _CourseGridSelectorState extends State<CourseGridSelector> {
  double get unitW => widget.width / 7.0;
  double get unitH => widget.height / widget.maxLesson;

  // 当前选区（1-based，矩形：起始列 + 跨列数 + 起始节 + 跨节数）
  int? _selDay;
  int? _selStart;
  int _selSpanDay = 1;
  int _selDuration = 1;

  // 指针状态
  Offset? _downPos;
  List<int>? _downCell;
  bool _dragging = false;

  static const _moveTolerance = 18.0;

  @override
  void didUpdateWidget(CourseGridSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.maxLesson == widget.maxLesson && widget.liveSelection) return;
    if (oldWidget.width != widget.width ||
        oldWidget.height != widget.height ||
        oldWidget.maxLesson != widget.maxLesson) {
      _downCell = null;
      _downPos = null;
      _dragging = false;
      _selDay = null;
      _selStart = null;
    }
  }

  /// 坐标 -> [day, lesson]（1-based，超出边界返回 null）
  List<int>? _cellOf(Offset localPos) {
    if (localPos.dx < 0 || localPos.dy < 0) return null;
    if (localPos.dx >= widget.width || localPos.dy >= widget.height) return null;
    int day = (localPos.dx / unitW).floor() + 1;
    int lesson = (localPos.dy / unitH).floor() + 1;
    day = day.clamp(1, 7);
    lesson = lesson.clamp(1, widget.maxLesson);
    return [day, lesson];
  }

  /// 由起点格与当前格构成的矩形选区（可跨列、跨行）
  void _applyRect(int startDay, int startLesson, int endDay, int endLesson) {
    int minD = startDay <= endDay ? startDay : endDay;
    int maxD = startDay >= endDay ? startDay : endDay;
    int minL = startLesson <= endLesson ? startLesson : endLesson;
    int maxL = startLesson >= endLesson ? startLesson : endLesson;
    setState(() {
      _selDay = minD;
      _selStart = minL;
      _selSpanDay = maxD - minD + 1;
      _selDuration = maxL - minL + 1;
    });
    if (widget.liveSelection) widget.onConfirm(minD, maxD, minL, maxL);
  }

  void _handleDown(PointerDownEvent event) {
    _dragging = false;
    _downPos = event.localPosition;

    final cell = _cellOf(event.localPosition);
    if (cell == null) {
      _downCell = null;
      return;
    }
    if (widget.liveSelection) {
      _applyRect(cell[0], cell[1], cell[0], cell[1]);
    }
    // 记录按下时的格子，移动超阈值后从这里开始拖选（无长按时长限制）
    _downCell = cell;
  }

  void _handleMove(PointerMoveEvent event) {
    // 按下后移动超过阈值 -> 立即进入拖动选区（拖动才是重点，无需长按等待）
    if (!_dragging && _downCell != null && _downPos != null) {
      if (widget.liveSelection || (event.localPosition - _downPos!).distance > _moveTolerance) {
        _dragging = true;
        HapticFeedback.selectionClick();
        _applyRect(_downCell![0], _downCell![1], _downCell![0], _downCell![1]);
      }
    }
    if (_dragging) {
      final cell = _cellOf(event.localPosition);
      if (cell == null) return;
      _applyRect(_downCell![0], _downCell![1], cell[0], cell[1]);
    }
  }

  void _handleUp(PointerUpEvent event) {
    if (_downCell == null) return;
    _downCell = null;
    if (widget.liveSelection) {
      _dragging = false;
      return;
    }
    // 拖动结束 -> 仅保持高亮，留出反应时间；
    // 之后单击选中区域内任意格才进入编辑
    if (_dragging) {
      _dragging = false;
      return;
    }

    // 普通点击
    final cell = _cellOf(event.localPosition);
    if (cell == null) return;
    final day = cell[0];
    final lesson = cell[1];
    // 点击位置落在当前选区内（含单格重复点击）-> 确认进入编辑
    final insideSelection = _selDay != null &&
        _selStart != null &&
        day >= _selDay! &&
        day <= _selDay! + _selSpanDay - 1 &&
        lesson >= _selStart! &&
        lesson <= _selStart! + _selDuration - 1;
    if (insideSelection) {
      // 用当前选区进入编辑（矩形选区保留完整范围）
      final endDay = _selDay! + _selSpanDay - 1;
      final endLesson = _selStart! + _selDuration - 1;
      widget.onConfirm(_selDay!, endDay, _selStart!, endLesson);
      return;
    }
    setState(() {
      _selDay = day;
      _selStart = lesson;
      _selSpanDay = 1;
      _selDuration = 1;
    });
  }

  void _handleCancel(PointerCancelEvent event) {

    _dragging = false;
    _downCell = null;
  }

  @override
  Widget build(BuildContext context) {
    final hasSel = _selDay != null && _selStart != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _handleDown,
      onPointerMove: _handleMove,
      onPointerUp: _handleUp,
      onPointerCancel: _handleCancel,
      child: Container(
        width: widget.width,
        height: widget.height,
        color: Colors.transparent,
        child: Stack(
          children: [
            if (hasSel && !widget.liveSelection)
              Positioned(
                left: (_selDay! - 1) * unitW,
                top: (_selStart! - 1) * unitH,
                width: unitW * _selSpanDay,
                height: unitH * _selDuration,
                child: IgnorePointer(
                  child: Container(
                    margin: EdgeInsets.all(unitW / 40),
                    decoration: BoxDecoration(
                      // 配色/边框保持原样，仅圆角与课程卡片一致(10)
                      color: widget.colorMain.withOpacity(0.28),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: widget.colorMain, width: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

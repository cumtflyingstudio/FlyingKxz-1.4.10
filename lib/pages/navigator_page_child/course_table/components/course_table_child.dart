// Modified by changan0617. See docs/campus-flow.md.
import '../utils/course_blocks.dart';
import 'package:flutter/material.dart';
import 'package:flying_kxz/ui/soft_glass.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/course_add_view.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_color.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:provider/provider.dart';

class CourseTableChild extends StatefulWidget {
  final List<CourseData> courseList;//本周的课程数据
  final double height;
  final double width;
  final double maxLessonNum;
  CourseTableChild(this.courseList,this.width,this.height,this.maxLessonNum);
  @override
  _CourseTableChildState createState() => _CourseTableChildState();
}

class _CourseTableChildState extends State<CourseTableChild> {
  late double unitHeight;
  late double unitWidth;
  final cards = <CourseCard>[];
  int _lastRevision = -1;

  @override
  void initState() {
    super.initState();
    _lastRevision = Provider.of<CourseProvider>(context, listen: false).revision;
    _init();
  }

  @override
  void didUpdateWidget(CourseTableChild oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 仅在数据版本或尺寸变化时重建卡片，避免翻页时全量重建导致卡顿
    final revision = Provider.of<CourseProvider>(context, listen: false).revision;
    if (revision != _lastRevision ||
        oldWidget.courseList != widget.courseList ||
        oldWidget.height != widget.height ||
        oldWidget.width != widget.width ||
        oldWidget.maxLessonNum != widget.maxLessonNum) {
      _lastRevision = revision;
      _init();
    }
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.watch<ThemeProvider>().softGlass;
    return Stack(children: [
      ...cards,
      // 文字单独绘制在卡片背景上方，较新的标题最后绘制。
      for (int i = 0; i < cards.length; i++)
        if (cards[i].intersects)
          _CourseLabel(cards[i], [
            for (final upper in cards.skip(i + 1))
              if (upper.cells.overlaps(cards[i].cells)) upper.cells,
          ], glass),
    ]);
  }

  void _init() {
    cards.clear();
    unitHeight = widget.height / widget.maxLessonNum;
    unitWidth = widget.width / 7;
    final chains = courseBlocks(widget.courseList);
    // 一个矩形对应一个图层。相同范围再次出现时移到最新位置。
    final layers = <Rect, CourseData>{};
    final repeats = <Rect>{};
    for (final course in widget.courseList) {
      final chain = chains[course];
      if (chain != null && !identical(course, chain.first)) continue;
      final rect = Rect.fromLTWH(
        course.weekNum! - 1.0, course.lessonNum! - 1.0,
        chain == null ? 1.0 : chain.last.weekNum! - course.weekNum! + 1.0, course.durationNum!.toDouble());
      if (layers.remove(rect) != null) repeats.add(rect);
      layers[rect] = course;
    }
    final painted = <Rect>[];
    layers.forEach((rect, course) {
      cards.add(CourseCard(course, unitHeight, unitWidth, widget.courseList, chains,
          rect, repeats.contains(rect),
          layers.keys.any((other) => other != rect && other.overlaps(rect)),
          painted.any(rect.overlaps)));
      painted.add(rect);
    });
  }

}

class CourseCard extends StatefulWidget {
  final CourseData courseData;
  final double unitHeight;
  final double unitWidth;
  final List<CourseData> courseList;
  final Map<CourseData, List<CourseData>> blocks;
  final Rect cells;
  final bool repeated;
  final bool intersects;
  final bool coversOlder;
  CourseCard(this.courseData, this.unitHeight, this.unitWidth, this.courseList, this.blocks,
      this.cells, this.repeated, this.intersects, this.coversOlder);

  @override
  _CourseCardState createState() => _CourseCardState();
}

class _CourseCardState extends State<CourseCard> {
  late CourseProvider courseProvider;
  late ThemeProvider themeProvider;
  late Color cardColor;
  late bool isRepeat;
  @override
  Widget build(BuildContext context) {
    // 性能：卡片不监听 provider（数据刷新由父级 CourseTableChild 统一驱动），
    // 否则每次翻页 notify 都会导致所有卡片各自重建
    courseProvider = Provider.of<CourseProvider>(context, listen: false);
    themeProvider = Provider.of<ThemeProvider>(context);
    isRepeat = widget.repeated;
    cardColor = isRepeat ? Colors.grey : CourseColor.fromStr(widget.courseData.title.toString());
    return _buildCard();
  }

  EdgeInsets cardPadding()=>EdgeInsets.all(widget.unitWidth/35);

  void _handleClick(TapUpDetails tap) {
    final day = widget.cells.left.toInt() + 1 +
        (tap.localPosition.dx / widget.unitWidth).floor();
    final lesson = widget.cells.top.toInt() + 1 +
        (tap.localPosition.dy / widget.unitHeight).floor();
    final hits = widget.courseList.reversed.where((c) =>
        c.weekNum == day && c.lessonNum! <= lesson &&
        lesson < c.lessonNum! + c.durationNum!);
    List<Widget> children = [];
    final shown = <List<CourseData>>{};
    for (final c in hits) {
      final block = widget.blocks[c];
      if (block == null || block.length == 1) {
        children.add(_buildDialogCard(c));
      } else if (shown.add(block)) {
        children.add(_buildGroupDialogCard(block));
      }
    }
    showFlyDialog(context,
        child: SingleChildScrollView(
          child: Wrap(
            runSpacing: fontSizeMini38,
            children: children,
          ),
        ));
  }

  Widget _buildGroupDialogCard(List<CourseData> group){
    final first = group.first;
    int minLesson = 99, maxLessonEnd = 0;
    for(var c in group){
      if(c.lessonNum! < minLesson) minLesson = c.lessonNum!;
      final end = c.lessonNum! + c.durationNum! - 1;
      if(end > maxLessonEnd) maxLessonEnd = end;
    }
    // 周次取组内并集
    final weekSet = <int>{};
    for(var c in group){ weekSet.addAll(c.weekList ?? []); }
    final weeks = weekSet.toList()..sort();

    return Container(
      padding: EdgeInsets.fromLTRB(
          fontSizeMini38 * 2, 0,
          fontSizeMini38,
          fontSizeMini38),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadiusValue),
          color: Theme.of(context).dialogBackgroundColor),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Column(
            children: [
              SizedBox(height: fontSizeMini38 * 1.5,),
              Row(
                children: [
                  Container(
                    height: fontSizeTitle45,
                    width: fontSizeTitle45 / 4.5,
                    decoration: BoxDecoration(
                        color: CourseColor.fromStr(first.title),
                        borderRadius: BorderRadius.circular(100)
                    ),
                  ),
                  SizedBox(width: fontSizeTitle45 * 0.6,),
                  Expanded(
                    child: FlyText.title45(first.title ?? '', maxLine: 3),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.all(fontSizeTitle45 * 0.8),
                child: Column(
                  children: [
                    (first.location ?? '').isNotEmpty?rowGroupContent('地点', first.location!):Container(),
                    (first.teacher ?? '').isNotEmpty?rowGroupContent('老师', first.teacher!):Container(),
                    (first.credit ?? '').isNotEmpty?rowGroupContent('学分', first.credit!):Container(),
                    rowGroupContent('节次', "$minLesson-${maxLessonEnd}节"),
                    rowGroupContent('周次', CourseData.weekListToString(weeks)),
                  ],
                ),
              )
            ],
          ),),
          Column(
            children: [
              SizedBox(height: fontSizeTip33,),
              IconButton(icon: Icon(Icons.delete_outline_rounded),onPressed: ()=>_delGroup(group),),
              IconButton(icon: Icon(Icons.edit),onPressed: ()=>_editGroup(group),),
            ],
          )
        ],
      ),
    );
  }

  Widget rowGroupContent(String title, String content){
    return Column(
      children: [
        SizedBox(height: fontSizeMini38 / 2,),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FlyText.mainTip35("$title     ",),
            Expanded(child: FlyText.main35(content, maxLine: 3),)
          ],
        ),
      ],
    );
  }

  Future<void> _delGroup(List<CourseData> group) async {
    final week = courseProvider.info.indexOf(widget.courseList);
    if (week < 1) return;
    final ok = await showDialogConfirm(context,
        title: '仅删除第$week周的「${group.first.title}」这一块？其他周和其他课程保留。');
    if (!mounted || ok != true) return;
    courseProvider.removeBlockInWeek(group, week);
    Navigator.of(context).pop();
  }
  /// 整组修改：打开编辑表单（预填组内各段），确认后按段对齐替换
  void _editGroup(List<CourseData> group)async{
    List<CourseData>? resultList = await showFlyModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: Theme.of(context).cardColor.withOpacity(1),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadiusValue)),
      builder: (BuildContext context) {
        return CourseAddView(editingGroup: group, maxLesson: courseProvider.maxLesson);
      },
    );
    if (resultList == null || resultList.isEmpty) return;
    courseProvider.replaceGroup(group, resultList);
    Navigator.of(context).pop();
    showToast("🎉修改成功！");
  }
  
  Widget _buildCard(){
    final rect = widget.cells;
    final radius = BorderRadius.circular(widget.unitWidth * (themeProvider.softGlass ? 0.27 : 0.20));


    return Positioned(
      top: rect.top * widget.unitHeight,
      left: rect.left * widget.unitWidth,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _handleClick,
        child: Container(
          height: rect.height * widget.unitHeight,
          width: rect.width * widget.unitWidth,
          padding: EdgeInsets.all(widget.unitWidth / 40),
          child: Container(
            padding: cardPadding(),
            decoration: themeProvider.softGlass
                ? glassLesson(cardColor, radius, false,
                    opaque: isRepeat,
                    opacity: themeProvider.cardOpacity,
                    shine: themeProvider.cardShine,
                    shade: themeProvider.cardShade,
                    border: themeProvider.cardBorder)
                : BoxDecoration(borderRadius: radius, color: cardColor.withOpacity(
                    isRepeat ? 1.0 : 0.96)),
            child: _buildCardInfo(),
          ),
        ),
      ),
    );
  }

  Widget _buildCardInfo(){
    return Stack(alignment:Alignment.center,fit:StackFit.expand,children:[
      if (!widget.intersects) _LabelText(widget),
      if(widget.intersects)const Positioned(right:2,top:2,child:Icon(Icons.layers_outlined,size:11,color:Colors.white))
    ]);
  }
  //详细信息卡片
  Widget _buildDialogCard(CourseData courseData) {
    Widget rowKbContent(
        String title, String content) {
      return Column(
        children: [
          SizedBox(height: fontSizeMini38 / 2,),
          title=="周次"?SizedBox(height: fontSizeMini38,):Container(),
          Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: <Widget>[
              FlyText.mainTip35(
                "$title     ",
              ),
              Expanded(
                child: FlyText.main35(content, maxLine: 3),
              )
            ],
          ),

        ],
      );
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
          fontSizeMini38 * 2, 0,
          fontSizeMini38,
          fontSizeMini38),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
              borderRadiusValue),
          color: Theme.of(context)
              .dialogBackgroundColor),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Column(
            children: [
              SizedBox(height: fontSizeMini38 * 1.5,),
              Row(
                children: [
                  Container(
                    height: fontSizeTitle45,
                    width: fontSizeTitle45 / 4.5,
                    decoration: BoxDecoration(
                        color: CourseColor.fromStr(courseData.title),
                        borderRadius: BorderRadius.circular(100)
                    ),
                  ),
                  SizedBox(
                    width: fontSizeTitle45 * 0.6,
                  ),
                  Expanded(
                    child: FlyText.title45(
                      courseData.title,
                      maxLine: 3,
                    ),
                  ),

                ],
              ),
              Padding(
                padding: EdgeInsets.all(
                    fontSizeTitle45 * 0.8),
                child: Column(
                  children: [
                    courseData.location!=''?rowKbContent('地点', courseData.location!):Container(),
                    courseData.teacher!=''?rowKbContent('老师', courseData.teacher!):Container(),
                    courseData.remark!=''?rowKbContent('备注', courseData.remark!):Container(),
                    courseData.credit!=''?rowKbContent('学分', courseData.credit!):Container(),
                    rowKbContent('周次', CourseData.weekListToString(courseData.weekList)),
                    isRepeat?rowKbContent('节次', "${courseData.lessonNum}-${courseData.lessonNum!+courseData.durationNum!-1}"):Container(),
                  ],
                ),
              )
            ],
          ),),
          Column(
            children: [
              SizedBox(height: fontSizeTip33,),
              IconButton(icon: Icon(Icons.delete_outline_rounded),onPressed: ()=>_delCourse(courseData),),
              // 修改按钮（删除图标正下方）：进入编辑表单并预填原信息
              IconButton(
                icon: Icon(Icons.edit),
                onPressed: ()=>_editCourse(courseData),
              ),
            ],
          )
        ],
      ),
    );
  }
  void _delCourse(CourseData delCourseData)async{
    if (delCourseData.groupId != null) {
      await _delGroup([delCourseData]);
      return;
    }
    final confirmed = await showDialogConfirm(context,
      title: '仅删除选中的「${delCourseData.title}」这条记录（第${CourseData.weekListToString(delCourseData.weekList)}周），其他重叠课程将保留。确定删除吗？',
    );
    if (!mounted || confirmed != true) return;
    courseProvider.del(delCourseData);
    Navigator.of(context).pop();
  }
  /// 修改课程：打开编辑表单（预填原信息），确认后替换原课程数据
  void _editCourse(CourseData oldData)async{
    List<CourseData>? resultList = await showFlyModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: Theme.of(context).cardColor.withOpacity(1),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadiusValue)),
      builder: (BuildContext context) {
        return CourseAddView(initialCourseData: oldData, maxLesson: courseProvider.maxLesson);
      },
    );
    if (resultList == null || resultList.isEmpty) return;
    courseProvider.replaceGroup([oldData], resultList);
    // 修改完成，关闭课程详情弹窗
    Navigator.of(context).pop();
    showToast("🎉修改成功！");
  }
}

class _CourseLabel extends StatelessWidget {
  final CourseCard card;
  final List<Rect> above;
  final bool glass;
  const _CourseLabel(this.card, this.above, this.glass);

  @override
  Widget build(BuildContext context) {
    final w = card.unitWidth;
    final h = card.unitHeight;
    final origin = Offset(card.cells.left * w, card.cells.top * h);
    final inset = w / 40 + w / 35;
    Widget label = _LabelText(card);
    if (above.isNotEmpty) {
      final mask = Path();
      for (final rect in above) {
        final bounds = Rect.fromLTWH(rect.left * w, rect.top * h,
            rect.width * w, rect.height * h).deflate(w / 40)
            .shift(-origin - Offset(inset, inset));
        mask.addRRect(RRect.fromRectAndRadius(bounds,
            Radius.circular(w * (glass ? 0.27 : 0.20))));
      }
      // 独立图层保证 dstOut 只削弱被遮住的字形，不影响底色。
      label = ClipRect(
        clipBehavior: Clip.antiAliasWithSaveLayer,
        child: CustomPaint(foregroundPainter: _CoveredTextMask(mask), child: label),
      );
    }
    return Positioned(
      left: origin.dx + inset, top: origin.dy + inset,
      width: card.cells.width * w - 2 * inset,
      height: card.cells.height * h - 2 * inset,
      child: IgnorePointer(child: label),
    );
  }
}

class _CoveredTextMask extends CustomPainter {
  final Path mask;
  _CoveredTextMask(this.mask);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(mask, Paint()
      ..blendMode = BlendMode.dstOut
      ..color = const Color(0x73000000));
  }

  @override
  bool shouldRepaint(_CoveredTextMask oldDelegate) => oldDelegate.mask != mask;
}

class _LabelText extends StatelessWidget {
  final CourseCard widget;
  const _LabelText(this.widget);

  @override
  Widget build(BuildContext context) =>
Center(child:FittedBox(fit:BoxFit.scaleDown,child:SizedBox(width:widget.unitWidth*(widget.cells.width-0.13),child:Column(
      mainAxisSize:MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildCardText(widget.repeated?"重叠课":widget.courseData.title!, fontSizeTip33),
        if (widget.repeated || (widget.courseData.location ?? "").isNotEmpty) SizedBox(height: ScreenUtil().setSp(10),),
        _buildCardText(widget.repeated?"点击查看":(widget.courseData.location ?? ""), fontSizeTipMini25)
      ],
    ))));
  Widget _buildCardText(String text,double sp){
    int maxLines = widget.courseData.durationNum==1?1:3;
    return Text(
      text,
      style: TextStyle(
          fontSize:
          sp,
          color: Colors.white,
          shadows: widget.intersects
              ? const [Shadow(color: Colors.black87, blurRadius: 3, offset: Offset(0, 1))]
              : null),
      textAlign: TextAlign.center,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }


}

// Modified by changan0617. See docs/campus-flow.md.
import '../../utils/course_blocks.dart';
import 'package:flutter/material.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/add_components/weekList_picker.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/ui/ui.dart';

import 'lessonWeekNum_picker.dart';

class CourseAddView extends StatefulWidget {
  final int maxLesson;
  /// 预填的星期几（1-7），来自课表网格选点；为 null 时需用户手动选择
  final int? initialWeekNum;
  /// 预填的起始节次（1-based）
  final int? initialLessonNum;
  /// 预填的持续节数
  final int? initialDurationNum;
  /// 预填的周数（当前查看的周）：编辑模式下点选格子后默认勾上当前周，仍可手动修改
  final int? initialCurWeek;
  /// 矩形选区预填：多段课程位置（每列一段），表单内仍可增删段
  final List<CourseData>? initialSegments;
  /// 整组修改模式：传入原组合（框选生成的课程块），预填信息，确认后按段对齐替换
  final List<CourseData>? editingGroup;
  /// 编辑模式：传入原课程数据，表单预填其全部信息，确认后用于替换
  final CourseData? initialCourseData;

  const CourseAddView({
    Key? key,
    this.maxLesson = 10,
    this.initialWeekNum,
    this.initialLessonNum,
    this.initialDurationNum,
    this.initialCurWeek,
    this.initialSegments,
    this.editingGroup,
    this.initialCourseData,
  }) : super(key: key);

  @override
  _CourseAddViewState createState() => _CourseAddViewState();
}

class _CourseAddViewState extends State<CourseAddView> {
  //构建页面所需数据
  var titleController = new TextEditingController();
  var locationController = new TextEditingController();
  var teacherController = new TextEditingController();
  var remarkController = new TextEditingController();
  List<String> lessonStrList = ["未选择"];
  List<String> weekStrList = ["未选择"];
  //需要返回的数据
  String? title;
  String? location;
  String? teacher;

  List<CourseData> courseDataList = [new CourseData()];
  int? durationNum;
  bool get _isEditMode =>
      widget.initialCourseData != null || widget.editingGroup?.isNotEmpty == true;

  @override
  void initState() {
    super.initState();
    final group = widget.editingGroup;
    if (group != null && group.isNotEmpty) {
      _applySegments(group);
    } else if (widget.initialCourseData != null) {
      _applyEditingCourse();
    } else if (widget.initialSegments != null &&
        widget.initialSegments!.isNotEmpty) {
      _applySegments(widget.initialSegments!);
    } else {
      _applyInitialSelection();
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    locationController.dispose();
    teacherController.dispose();
    remarkController.dispose();
    super.dispose();
  }

  /// 矩形选区预填：每一列生成一段课程（同信息、各自周几/节次），一次填完批量添加
  void _applySegments(List<CourseData> segments) {
    courseDataList = segments
        .map((s) => CourseData(
              title: s.title,
              location: s.location,
              teacher: s.teacher,
              credit: s.credit,
              remark: s.remark,
              weekList:
                  s.weekList == null ? null : List<int>.from(s.weekList!),
              weekNum: s.weekNum,
              lessonNum: s.lessonNum,
              durationNum: s.durationNum,
              groupId: s.groupId,
            ))
        .toList();
    // Keep a rectangle as one editable range until submission.
    final first = courseDataList.first;
    if (first.groupId != null && courseDataList.every((c) =>
        c.groupId == first.groupId && sameCourseFields(c, first) &&
        c.weekList!.join(',') == first.weekList!.join(','))) {
      final blocks = courseBlocks(courseDataList);
      final rows = blocks.values.toSet();
      courseDataList = [
        for (final row in rows) row.first,
      ];
      for (final row in rows) {
        _endDays[row.first] = row.last.weekNum!;
      }
    }
    lessonStrList = [];
    weekStrList = [];
    // 预填文本框（如考试导入：课程名/地点来自考试信息）
    titleController.text = courseDataList.first.title ?? '';
    locationController.text = courseDataList.first.location ?? '';
    teacherController.text = courseDataList.first.teacher ?? '';
    remarkController.text = courseDataList.first.remark ?? '';
    for (var d in courseDataList) {
      final wn = d.weekNum ?? 1;
      final ln = d.lessonNum ?? 1;
      final du = d.durationNum ?? 1;
      final end = _endDays[d] ?? wn;
      final days = end == wn ? '周$wn' : '周$wn-周$end';
      lessonStrList.add('$days  第$ln' + (du != 1 ? '-${ln + du - 1}' : '') + '节');
      weekStrList.add(CourseData.weekListToString(d.weekList));
    }
  }

  /// 编辑模式：预填原课程全部信息（保留原有内容，仅允许修改）
  void _applyEditingCourse() {
    final data = widget.initialCourseData!;
    courseDataList[0] = CourseData(
      title: data.title,
      location: data.location,
      teacher: data.teacher,
      credit: data.credit,
      weekList: data.weekList == null ? null : List<int>.from(data.weekList!),
      weekNum: data.weekNum,
      lessonNum: data.lessonNum,
      durationNum: data.durationNum,
      remark: data.remark,
      groupId: data.groupId,
    );
    titleController.text = data.title ?? '';
    locationController.text = data.location ?? '';
    teacherController.text = data.teacher ?? '';
    remarkController.text = data.remark ?? '';
    weekStrList[0] = CourseData.weekListToString(data.weekList);
    final weekNum = data.weekNum ?? -1;
    final lessonNum = data.lessonNum ?? -1;
    final dur = data.durationNum ?? 1;
    if (weekNum > 0 && lessonNum > 0) {
      lessonStrList[0] = '周$weekNum  第$lessonNum' +
          (dur != 1 ? '-${lessonNum + dur - 1}' : '') +
          '节';
    }
  }

  /// 若从课表网格进入，则预填位置信息（周几/节次/持续节数），其余字段仍为空
  void _applyInitialSelection() {
    if (widget.initialWeekNum == null ||
        widget.initialLessonNum == null ||
        widget.initialDurationNum == null) {
      return;
    }
    final weekNum = widget.initialWeekNum!;
    final lessonNum = widget.initialLessonNum!;
    final dur = widget.initialDurationNum!;
    courseDataList[0].weekNum = weekNum;
    courseDataList[0].lessonNum = lessonNum;
    courseDataList[0].durationNum = dur;
    lessonStrList[0] = '周$weekNum  第$lessonNum' +
        (dur != 1 ? '-${lessonNum + dur - 1}' : '') +
        '节';
    // 默认勾选当前正在查看的周（仍可手动修改）
    if (widget.initialCurWeek != null && courseDataList[0].weekList!.isEmpty) {
      courseDataList[0].weekList = [widget.initialCurWeek!];
      weekStrList[0] = CourseData.weekListToString([widget.initialCurWeek!]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FlyBottomSheetScaffold(context,
        title: _isEditMode ? "修改课程" : "添加课程",
        onDetermine: ()=>_onDetermine(),
        onCancel: ()=>Navigator.of(context).pop(),
        child: SingleChildScrollView(
          child: Wrap(
            runSpacing: spaceCardMarginBigTB*2,
            children: <Widget>[
              inputBar('课程', titleController),
              inputBar('地点(选填)', locationController),
              inputBar('老师(选填)', teacherController),
              inputBar('备注(选填)', remarkController,maxLines: 3),
              Wrap(
                children: List.generate(lessonStrList.length, (index){
                  return  _buildPickers(index);
                },growable: true),
              ),
              Divider(),
              // 编辑模式固定单段，不显示增减按钮
              _isEditMode?Container():_buildAddSubButtons()
            ],
          ),
        )
    );
  }
  Widget _buildAddSubButtons(){
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        courseDataList.length>1?IconButton(icon: Icon(Icons.remove,), onPressed: ()=>_subDate()):Container(),
        IconButton(icon: Icon(Icons.add), onPressed: ()=>_addDate()),
      ],
    );
  }
  _addDate(){
    courseDataList.add(new CourseData());
    lessonStrList.add('未选择');
    weekStrList.add('未选择');
    setState(() {

    });
  }
  _subDate(){
    courseDataList.removeLast();
    lessonStrList.removeLast();
    weekStrList.removeLast();
    setState(() {
    });
  }
  Widget _buildPickers(int index){
    return Wrap(
      runSpacing: spaceCardMarginBigTB*2,
      children: [
        Divider(height: 0,),
        Center(child: FlyText.miniTip30('No.${index+1}'),),
        _buildChooseButton("周数", weekStrList[index], ()=>_weekPick(index)),
        _buildChooseButton("节次", lessonStrList[index], ()=>_lessonPick(index)),
      ],
    );
  }
  _weekPick(int index)async{
    final List<int>? weekList = await FlyDialogDIYShow(context, content: WeekListPicker(initial: courseDataList[index].weekList ?? const []));
    if(!mounted || weekList==null)return;
    courseDataList[index].weekList = weekList;
    weekStrList[index] = CourseData.weekListToString(weekList);
    setState(() {

    });
  }
  final _endDays = <CourseData, int>{};

  _lessonPick(int index)async{
    int weekNum;
    int lessonNum;
    int durationNum;
    final result = await showModalBottomSheet<List<int>>(
      enableDrag: false,
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor.withOpacity(1),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadiusValue)
      ),
      builder: (BuildContext context) {
        final course = courseDataList[index];
        return LessonWeekNumPicker(
          maxLesson: widget.maxLesson,
          day: course.weekNum ?? 1,
          lastDay: _endDays[course] ?? course.weekNum ?? 1,
          lesson: course.lessonNum ?? 1,
          duration: course.durationNum ?? 1,
        );
      },
    );
    if(!mounted || result==null) return;
    weekNum = result[0];
    lessonNum = result[1];
    durationNum = result[2];
    setState(() {
      _endDays[courseDataList[index]] = result[3];
      final days = weekNum == result[3] ? '周$weekNum' : '周$weekNum-周${result[3]}';
      lessonStrList[index] = '$days  第$lessonNum'+(durationNum!=1?'-${lessonNum+durationNum-1}':'')+'节';
    });
    courseDataList[index].weekNum = weekNum;
    courseDataList[index].lessonNum = lessonNum;
    courseDataList[index].durationNum = durationNum;
  }

  Widget _buildChooseButton(String title,String subTitle,GestureTapCallback onTap){
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.all(spaceCardMarginRL),
        child: Row(
          children: [
            Expanded(
              child: FlyText.title45(title),
            ),
            Expanded(
              flex: 3,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      alignment: Alignment.centerRight,
                      child: FlyText.main40(subTitle,maxLine: 2,),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_right_rounded,)
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
  bool _checkCompleteness(){
    for(int i = 0;i<lessonStrList.length;i++){
      if(lessonStrList[i]=="未选择"||weekStrList[i]=="未选择"){
        showToast("请填写完整哦");
        return false;
      }
    }
    if(titleController.text.isEmpty){
      showToast( "请填写完整哦");
      return false;
    }
    return true;
  }
  _onDetermine(){
    FocusScope.of(context).requestFocus(FocusNode());
    //确定回调
    if(_checkCompleteness()){
      for(var courseData in courseDataList){
        courseData.title = titleController.text;
        courseData.location = locationController.text;
        courseData.teacher = teacherController.text;
        courseData.remark = remarkController.text;
      }
      final segments = <CourseData>[];
      final batch = DateTime.now().microsecondsSinceEpoch;
      for (final course in courseDataList) {
        final start = course.weekNum!;
        final end = _endDays[course] ?? start;
        course.groupId ??= 'block-$batch-${segments.length}';
        segments.add(course);
        for (int day = start + 1; day <= end; day++) {
          segments.add(CourseData.fromJson(course.toJson())
            ..weekNum = day
            ..weekList = List<int>.from(course.weekList!));
        }
      }
      Navigator.of(context).pop(segments);
    }
  }

  Widget inputBar(String hintText,TextEditingController controller,
      {FormFieldSetter<String>? onSaved,bool autofocus = false,int maxLines = 1}){
    return Container(
      padding: EdgeInsets.fromLTRB(spaceCardPaddingRL, 0, spaceCardPaddingRL, 0),
      decoration: BoxDecoration(
          color: Theme.of(context).disabledColor,
          borderRadius: BorderRadius.circular(borderRadiusValue)
      ),
      child: TextFormField(
        cursorColor: colorMain,
        autofocus: autofocus,
        maxLines: maxLines,
        style: TextStyle(fontSize: fontSizeTitle45,),
        controller: controller, //控制正在编辑的文本。通过其可以拿到输入的文本值
        decoration: InputDecoration(
          hintStyle: TextStyle(fontSize: fontSizeTitle45,),
          border: InputBorder.none, //下划线
          hintText: hintText, //点击后显示的提示语
        ),
        onSaved: onSaved,
      ),
    );
  }
}

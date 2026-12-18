// Modified by changan0617. See docs/campus-flow.md.
import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flying_kxz/model/global.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/util/logger/log.dart';
import 'package:flying_kxz/pages/navigator_page.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/course_page.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/exam/exam_add_page.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/exam/exam_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/exam/import_exam_page.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:provider/provider.dart';

class ExamView extends StatefulWidget {
  final DateTime Function()? now;
  const ExamView({Key? key, this.now}) : super(key: key);

  @override
  _ExamViewState createState() => _ExamViewState();
}

class _ExamViewState extends State<ExamView>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  Timer? _midnight;
  late DateTime _today;
  bool show = false;
  final examCurList = <ExamData>[];
  final examOutList = <ExamData>[];
  late ThemeProvider themeProvider;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final saved = Prefs.examData;
    Global.examList = saved == null ? <ExamData>[] : ExamData.examJsonDecode(saved);
    if (ExamData.mergeDuplicates(Global.examList) > 0) {
      Prefs.examData = ExamData.examJsonEncode(Global.examList);
    }
    _today = DateUtils.dateOnly(_now);
    _groupExams();
    _scheduleMidnight();
  }

  void _groupExams() {
    examCurList.clear();
    examOutList.clear();
    for (final exam in Global.examList.whereType<ExamData>()) {
      final target = exam.daysUntil(_today) < 0 ? examOutList : examCurList;
      target.add(exam);
    }
    examCurList.sort((a, b) => a.date.compareTo(b.date));
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = _now;
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(nextDay.difference(now), _refreshDate);
  }

  void _refreshDate() {
    final now = _now;
    if (!DateUtils.isSameDay(_today, now)) {
      _today = DateUtils.dateOnly(now);
      setState(_groupExams);
    }
    _scheduleMidnight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshDate();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  import()async{
    var importList = await Navigator.push(context, CupertinoPageRoute(builder: (context)=>ImportExamPage()));
    if(!mounted || importList==null||importList.isEmpty) return;
    // List<Map<String,dynamic>> importList = CumtFormat.parseExam(html);
    //写入教务考试
    for(var item in importList){
      Global.examList.add(
          ExamData(
            courseName: item['courseName'],
            location: item['location'],
            dateTime: item['dateTime'],
          )
      );
    }
    final merged = ExamData.mergeDuplicates(Global.examList);
    Prefs.examData = ExamData.examJsonEncode(Global.examList);
    setState(_groupExams);
    showToast(merged == 0 ? '导入成功' : '已合并 $merged 条重复考试');
    Logger.log('Exam', '导入,成功');
  }
  //添加自定义倒计时
  void _add()async{
    await showFlyModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: Theme.of(context).cardColor.withOpacity(1),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10)),
      builder: (BuildContext context) {
        return ExamAddView();
      },
    );
    if (mounted) setState(_groupExams);
  }
  //确定退出
  Future<bool> willSignOut(context) async {
    return await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(10))),
        content: FlyText.main40('确定删除此倒计时卡片？'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: FlyText.main40('确定',color: themeProvider.colorMain),),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: FlyText.mainTip40('取消',),
          ),
        ],
      ),
    ) ??
        false;
  }
  @override
  Widget build(BuildContext context) {
    super.build(context);
    themeProvider = Provider.of<ThemeProvider>(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(spaceCardMarginRL, 0, spaceCardMarginRL, 0),
      child: Column(
        children: [
          flyTContainer(
            action: [
              _buildActionIconButton(Icons.add,onTap: ()=>_add()),
              _buildActionIconButton(Icons.cloud_download_outlined,onTap: ()=>import()),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                curView(examCurList),
                filterButton(),
                outView(examOutList),
                SizedBox(height: spaceCardPaddingTB,)
              ],
            )
          ),
          SizedBox(height: 500,)
        ],
      ),
    );
  }

  InkWell _buildActionIconButton(IconData iconData,{GestureTapCallback? onTap}) {
    return InkWell(
              onTap: onTap,
              child: Icon(iconData,size: fontSizeMain40*1.5,color: themeProvider.colorNavText.withOpacity(0.5),),);
  }
  Widget filterButton(){
    return InkWell(
      onTap: (){
        setState(() {
          show = !show;
        });
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FlyText.main35('已结束考试（${examOutList.length}）',color:themeProvider.colorNavText.withOpacity(0.5),),
          Container(
            child: Icon(!show?Icons.keyboard_arrow_down:Icons.keyboard_arrow_up,color: themeProvider.colorNavText.withOpacity(0.5),),
          )
        ],
      ),
    );
  }
  Widget flyTContainer({Widget? child,List<Widget>? action}){
    return FlyContainer(
      transValue: themeProvider.transCard*0.6,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(spaceCardPaddingRL, spaceCardPaddingTB, spaceCardPaddingRL, spaceCardPaddingTB),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  FlyText.main35('考试倒计时',color: themeProvider.colorNavText.withOpacity(0.5),),
                  Wrap(
                    spacing: 15,
                    children: action??[],
                  )
                ],
              ),
            ),
            SizedBox(height: spaceCardPaddingTB,),
            child??Container()
          ],
        ));
  }

  // ===== 考试详情弹窗：全面信息 + 删除/修改/导入到课表 =====
  void _showExamDetail(ExamData exam) {
    // 倒计时天数
    final daysLeft = exam.daysUntil(_today);
    final statusText = daysLeft < 0 ? '已结束' : daysLeft == 0 ? '今天' : '剩余 $daysLeft 天';
    showFlyDialog(context,
        child: SingleChildScrollView(
          child: Wrap(
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(
                    fontSizeMini38 * 2, 0, fontSizeMini38, fontSizeMini38),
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
                                  color: themeProvider.colorMain,
                                  borderRadius: BorderRadius.circular(100)
                              ),
                            ),
                            SizedBox(width: fontSizeTitle45 * 0.6,),
                            Expanded(
                              child: FlyText.title45(exam.courseName ?? '', maxLine: 3),
                            ),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsets.all(fontSizeTitle45 * 0.8),
                          child: Column(
                            children: [
                              _examRow('地点', exam.location ?? ''),
                              _examRow('时间', exam.dateTime ?? ''),
                              _examRow('状态', statusText),
                            ],
                          ),
                        )
                      ],
                    ),),
                    Column(
                      children: [
                        SizedBox(height: fontSizeTip33,),
                        IconButton(
                          icon: Icon(Icons.delete_outline_rounded),
                          onPressed: ()=>_delExam(exam),
                        ),
                        IconButton(
                          icon: Icon(Icons.edit),
                          onPressed: ()=>_editExam(exam),
                        ),
                        // 修改图标正下方：导入到课表
                        IconButton(
                          icon: Icon(Icons.event_available),
                          onPressed: ()=>_importExam(exam),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            ],
          ),
        ));
  }

  Widget _examRow(String title, String content){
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

  /// 删除考试（原确认逻辑移入详情弹窗）
  Future<void> _delExam(ExamData exam) async {
    Navigator.of(context).pop(); // 关详情弹窗
    if (!await willSignOut(context) || !mounted) return;
    if (!Global.examList.remove(exam)) return;
    setState(_groupExams);
    Prefs.examData = ExamData.examJsonEncode(Global.examList);
    Logger.log('Exam', '删除考试');
    showToast('已删除');
  }

  /// 修改考试（打开倒计时编辑表单，预填原信息）
  Future<void> _editExam(ExamData exam) async {
    Navigator.of(context).pop(); // 关详情弹窗
    await showFlyModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: Theme.of(context).cardColor.withOpacity(1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      builder: (BuildContext context) {
        return ExamAddView(initialExam: exam);
      },
    );
    if (mounted) setState(_groupExams);
  }

  /// 导入到课表：换算周几/周次/节次 → 切到课表页 → 编辑模式 + 预填表单
  void _importExam(ExamData exam) {
    Navigator.of(context).pop(); // 关详情弹窗
    if (exam.year == null || exam.month == null || exam.day == null) {
      showToast('考试日期缺失，无法导入');
      return;
    }
    final examDate = DateTime(exam.year!, exam.month!, exam.day!);
    final day = examDate.weekday; // 1=周一 ... 7=周日

    // 周次：相对开学日期
    DateTime admission;
    try {
      admission = DateTime.parse(Prefs.admissionDate ?? '');
    } catch (e) {
      showToast('课表日期异常，无法导入');
      return;
    }
    final admissionDay = DateTime(admission.year, admission.month, admission.day);
    final weekNum = examDate.difference(admissionDay).inDays ~/ 7 + 1;
    if (weekNum < 1 || weekNum > 22) {
      showToast('考试不在本学期课表范围内（第${weekNum}周），无法导入');
      return;
    }

    // 节次：解析 "yyyy-MM-dd(hh:mm-hh:mm)"
    final dtStr = exam.dateTime ?? '';
    int startLesson = -1, endLesson = -1;
    if (dtStr.contains('(') && dtStr.contains(')') && dtStr.length >= 12) {
      final timeStr = dtStr.substring(dtStr.indexOf('(') + 1, dtStr.indexOf(')'));
      final parts = timeStr.split('-');
      if (parts.length == 2) {
        int toMin(String t) {
          t = t.trim();
          final p = t.split(':');
          if (p.length != 2) return -1;
          return (int.tryParse(p[0]) ?? -1) * 60 + (int.tryParse(p[1]) ?? -1);
        }
        final startMin = toMin(parts[0]);
        final endMin = toMin(parts[1]);
        if (startMin > 0 && endMin > startMin) {
          for (int i = 0; i < CoursePageState.lessonTimes.length; i++) {
            if (toMin(CoursePageState.lessonTimes[i][1]) >= startMin) {
              startLesson = i + 1;
              break;
            }
          }
          for (int i = CoursePageState.lessonTimes.length - 1; i >= 0; i--) {
            if (toMin(CoursePageState.lessonTimes[i][0]) <= endMin) {
              endLesson = i + 1;
              break;
            }
          }
        }
      }
    }
    if (startLesson < 0 || endLesson < startLesson) {
      showToast('未识别考试时间对应的节次，无法导入');
      return;
    }

    // 调课表页：切换到考试周并进入编辑模式（预填表单）
    final course = context.findAncestorStateOfType<FlyNavigatorPageState>()?.showCoursePage();
    if (course != null) {
      course.handleExamImport(exam, day, day, startLesson, endLesson, weekNum);
    } else {
      showToast('课表页未就绪，请先进入主页后再试');
    }
  }

  Widget examCard(ExamData exam, {bool outView = false}) {
    final courseName = exam.courseName;
    final location = exam.location;
    final dateTime = exam.dateTime;
    Color colorCardText;
    Color colorLine;
    double percent;
    //计算剩余天数
    final timeLeftInt = exam.daysUntil(_today);
    String timeLeft = timeLeftInt.toString();
    percent = timeLeftInt/30.0;
    if(percent>1.0)percent=1.0;
    if(timeLeftInt<0){
        colorLine = Colors.grey;
        percent = 0.0;
    }else if(timeLeftInt<=7){
      colorLine = colorExamCard[0];
    }else if(timeLeftInt<=15){
      colorLine = colorExamCard[1];
    }else if(timeLeftInt<=30){
      colorLine = colorExamCard[2];
    }else{
      colorLine = colorExamCard[3];
    }
    colorCardText = colorLine;
    if(!themeProvider.simpleMode&&!themeProvider.darkMode){
      colorCardText = themeProvider.colorNavText;
      colorLine = themeProvider.colorNavText.withOpacity((timeLeftInt%30)/30.0);
    }
    return Container(
      margin: EdgeInsets.fromLTRB(spaceCardPaddingRL/2, 0, spaceCardPaddingRL/2, spaceCardPaddingTB),
      padding: EdgeInsets.fromLTRB(spaceCardPaddingRL, spaceCardPaddingTB/2, spaceCardPaddingRL*0.8, spaceCardPaddingTB),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withOpacity(themeProvider.transCard),
        borderRadius: BorderRadius.circular(borderRadiusValue),
        boxShadow: [
          boxShadowMain
        ]
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                //课程名 + 剩余天数
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: FlyText.main35(courseName,fontWeight: FontWeight.w500,color: themeProvider.colorNavText,),
                    ),
                    SizedBox(width: 10,),
                    (timeLeftInt == 0)?Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('',style: TextStyle(fontSize: ScreenUtil().setSp(60),),),
                        FlyText.title45('今天',color: colorCardText.withAlpha(200),fontWeight: FontWeight.w600),
                        FlyText.mini30(' 加油 !!~',color: colorCardText.withAlpha(200)),

                      ],
                    ):Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FlyText.mini30(outView?'已结束':'剩余',color: colorCardText),
                        SizedBox(width: 10,),
                        Text(outView?'':timeLeft.toString(),style: TextStyle(fontSize: ScreenUtil().setSp(60),color: colorCardText,fontWeight: FontWeight.bold,),textAlign: TextAlign.center,),
                        SizedBox(width: 10,),
                        FlyText.mini30(outView?'':'天',color: colorCardText)
                      ],
                    )
                  ],
                ),
                SizedBox(height: spaceCardPaddingTB/2,),
                LinearPercentIndicator(
                  animation: true,
                  lineHeight: 7,
                  animationDuration: 500,
                  percent: percent,
                  barRadius: Radius.circular(10),
                  progressColor: colorLine,
                  backgroundColor: Theme.of(context).unselectedWidgetColor.withOpacity(0.2),
                ),
                SizedBox(height: spaceCardPaddingTB/2,),
                //考试地点 + 考试时间
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: FlyText.main35(location, maxLine: 2,
                        color: themeProvider.colorNavText.withOpacity(0.5))),
                    const SizedBox(width: 4),
                    Flexible(flex: 2, child: FlyText.main35(dateTime,
                        autoscaling: true, maxLine: 2, color: colorCardText.withAlpha(180)))
                  ],
                ),


              ],
            ),
          )
        ],
      ),
    );
  }

  // Widget nullView(){
  //   return Text("hello");
  // }
  // Widget loadingView(){
  //   return Container();
  // }
  // Widget infoView(){
  //   return SingleChildScrollView(
  //     physics: BouncingScrollPhysics(),
  //     child: Column(
  //       children: [
  //         Column(
  //           children: Global.examInfo.data.map((item){
  //             return examCard(item.course, item.local, item.time, item.year, item.month, item.day);
  //           }).toList(),
  //         ),
  //
  //       ],
  //     ),
  //   );
  // }
  // Widget infoEmptyView(){
  //   // return Container();
  //   return Container(
  //     width: double.infinity,
  //     child: InkWell(
  //       onTap: ()async{
  //         if (countdownTime == 0) {
  //           await getShowExamView(year: Prefs.schoolYear,term: Prefs.schoolTerm);
  //           setState(() {
  //           countdownTime = 5;
  //         });
  //         startCountdownTimer();//倒计时
  //         }
  //       },
  //       child: Column(
  //         mainAxisAlignment: MainAxisAlignment.center,
  //         children: [
  //           FlyText.main40("ヾ(๑╹◡╹)ﾉ'  暂时还没有考试",color: colorMainTextWhite),
  //           FlyText.mini30(countdownTime==0?"(点击空白处刷新)":"$countdownTime秒后可再次刷新",color: colorMainTextWhite.withOpacity(0.8))
  //         ],
  //       ),
  //     ),
  //   );
  // }
  Widget outView(List<ExamData> list){
    return AnimatedCrossFade(
      firstCurve: Curves.easeOutCubic,
      secondCurve: Curves.easeOutCubic,
      sizeCurve: Curves.easeOutCubic,
      firstChild: Container(),
      secondChild:Column(
        children: [
          SizedBox(height: spaceCardPaddingTB,),
          curView(list,outView: true)
        ],
      ),
      duration: Duration(milliseconds: 300),
      crossFadeState: show?CrossFadeState.showSecond:CrossFadeState.showFirst,
    );
  }
  Widget curView(List<ExamData> list, {bool outView = false}){

    return Column(
      children: list.map((item){
        return InkWell(
        onTap: (){
          // 打开考试详情（全面信息 + 删除/修改/导入到课表）
          _showExamDetail(item);
        },
        child: examCard(item, outView: outView),
        );
      }).toList(),
    );
  }
  Widget addDiyExamButton(){
    return InkWell(
      onTap: ()=>_add(),
      child: FlyContainer(
        decoration: BoxDecoration(
            color: Theme.of(context).cardColor.withOpacity(themeProvider.transCard),
            borderRadius: BorderRadius.circular(100),
            boxShadow: [
              boxShadowMain
            ]
        ),

        padding: EdgeInsets.all(spaceCardPaddingRL/1.5),
        child: Icon(Icons.add,color: themeProvider.colorNavText,),
      ),
    );
  }


  @override
  bool get wantKeepAlive => true;
}

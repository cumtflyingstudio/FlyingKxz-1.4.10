// Modified by changan0617. See docs/campus-flow.md.
//主页
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/exam/exam_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/import_course/import_page.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/import_course/import_selector.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/import_course/import_selector_new.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/cumt_login/components/state_text.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:provider/provider.dart';
import '../../../model/prefs.dart';
import 'components/add_components/course_add_view.dart';
import 'components/add_components/course_grid_selector.dart';
import 'components/back_curWeek.dart';
import 'components/course_table_child.dart';
import 'components/output_ics/output_ics_page.dart';
import 'components/point_components/point_main.dart';

class CoursePage extends StatefulWidget {
  final double bottomOverflow;
  const CoursePage({Key? key, this.bottomOverflow = 0}) : super(key: key);

  @override
  CoursePageState createState() => CoursePageState();
}

class CoursePageState extends State<CoursePage>
    with AutomaticKeepAliveClientMixin {
  late CourseProvider courseProvider;
  late ThemeProvider themeProvider;
  final OverlayPortalController overlayPortalController =
      OverlayPortalController();
  GlobalKey<PointMainState> _rightGlobalKey = new GlobalKey<PointMainState>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  static late PageController coursePageController;
  /// 标记 controller 是否已被 dispose（setAdmissionDateTime 中会重建）
  static bool _pageControllerDisposed = true;
  static void markControllerRecreated() {
    _pageControllerDisposed = false;
  }
  final GlobalKey<PopupMenuButtonState> _popupMenuKey = GlobalKey(); // 用于打开PopupMenuButton

  // ===== 网格选点编辑模式 =====
  bool _selectMode = false;

  void _enterSelectMode() {
    // 点菜单时若翻页动画尚未结束，固定到标题显示的这一周。
    if (coursePageController.hasClients) {
      coursePageController.jumpToPage(courseProvider.curWeek - 1);
    }
    setState(() {
      _selectMode = true;
    });
    // 顶部已有绿色提示条说明用法，不再弹 toast
  }

  void _exitSelectMode() {
    if (!_selectMode) return;
    setState(() {
      _selectMode = false;
    });
  }

  /// 网格选点确认后：打开编辑表单，矩形选区每一列生成一段课程
  /// （填一次课程名可批量添加到多天），其余字段留空
  /// 添加完成后仍停留在编辑模式，方便连续添加多门课；只有点顶栏"退出编辑"才退出
  Future<void> _onGridSelected(
      int startDay, int endDay, int startLesson, int endLesson) async {
    final durationNum = endLesson - startLesson + 1;
    // 同一次框选生成的课程共享 groupId，渲染时相邻卡片无缝合并
    final groupId = DateTime.now().millisecondsSinceEpoch.toString();
    List<CourseData> segments = [];
    for (int d = startDay; d <= endDay; d++) {
      segments.add(CourseData(
        weekNum: d,
        lessonNum: startLesson,
        durationNum: durationNum,
        weekList: [courseProvider.curWeek],
        groupId: groupId,
      ));
    }
    await _openCourseForm(segments);
  }

  /// 打开课程表单（多段预填），确定后批量加入课表
  Future<void> _openCourseForm(List<CourseData> segments) async {
    List<CourseData>? newCourseDataList;
    newCourseDataList = await showFlyModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: Theme.of(context).cardColor.withOpacity(1),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadiusValue)),
      builder: (BuildContext context) {
        return CourseAddView(initialSegments: segments, maxLesson: maxLesson);
      },
    );
    if (newCourseDataList == null) return;
    courseProvider.addAll(newCourseDataList);
    // 不弹"添加成功"提示：编辑模式下新卡片直接可见，避免遮挡
  }

  void _openPopupMenu() {
    final dynamic popupMenuState = _popupMenuKey.currentState;
    popupMenuState.showButtonMenu();
  }

  int get maxLesson => courseProvider.maxLesson;

  set maxLesson(int value) {
    Prefs.prefs?.setInt("maxLessonNum", value);
  }

  static const List<List<String>> lessonTimes = [
    ["08:00", "08:50"],
    ["08:55", "09:45"],
    ["10:15", "11:05"],
    ["11:10", "12:00"],
    ["14:00", "14:50"],
    ["14:55", "15:45"],
    ["16:15", "17:05"],
    ["17:10", "18:00"],
    ["19:00", "19:50"],
    ["19:55", "20:45"],
    ["20:50", "21:40"],
    ["21:45", "22:35"],
  ];

  //导出ICS课表文件
  _outputIcs() {
    Navigator.of(context).push(CupertinoPageRoute(
        builder: (context) => OutputIcsPage(courseProvider.infoByCourse)));
  }

  _showDialogForSetCourse()async{
    List? result = await FlyDialogDIYShow(context,
        content: ImportSelector(
          courseProvider: courseProvider,
        ));
    this._setCourse(result);
  }

  // 导入课表
  _setCourse(List? result) async {
    if (result == null || result.isEmpty) {
      return;
    }
    // 进入网格选点编辑模式（添加自定义课程）
    if (result[0] == "selectMode") {
      _enterSelectMode();
      return;
    }
    if (result[0] == "import" && result[2] == true) {
      showToast('🎉导入成功！');
      if (result[1] == ImportCourseType.YJS) {
        maxLesson = 12;
      }
      if (result[1] == ImportCourseType.BK) {
        maxLesson = 10;
      }
      Future.delayed(Duration(seconds: 1), () {
        _changePageWithAnimation(0);
      });
    }
    if (result[0] == "date") {
      Future.delayed(Duration(seconds: 1), () {
        _changePageWithAnimation(0);
      });
    }
  }

  _changePageWithAnimation(int page) {
    coursePageController.animateToPage(
      page,
      curve: Curves.easeOutQuint,
      duration: Duration(seconds: 1),
    );
  }

  // 回到本周
  _backToCurWeek() {
    _changePageWithAnimation(courseProvider.initialWeek - 1);
  }

  _introduce() {
    String prefsTag = "course_page_init";
    if (Prefs.prefs?.getBool(prefsTag) == null) {
      _openPopupMenu();
      Prefs.prefs?.setBool(prefsTag, true);
    }
  }

  late final Widget _weekPicker = PointMain(key: _rightGlobalKey);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      _introduce();
    });
  }

  /// 考试导入：切换到考试所在周 → 进入编辑模式 → 弹预填表单（课程名/地点来自考试）
  void handleExamImport(ExamData exam, int startDay, int endDay,
      int startLesson, int endLesson, int weekNum) {
    courseProvider.changeWeek(weekNum);
    setState(() {
      _selectMode = true;
    });
    showToast('已定位到第${weekNum}周，填写信息后点"确定"加入课表');
    // 在主页恢复布局后定位，避免固定延时覆盖用户后续的翻页操作。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !coursePageController.hasClients) return;
      coursePageController.jumpToPage(weekNum - 1);
    });
    final durationNum = endLesson - startLesson + 1;
    final groupId = DateTime.now().millisecondsSinceEpoch.toString();
    final segments = <CourseData>[];
    for (int d = startDay; d <= endDay; d++) {
      segments.add(CourseData(
        // 标题加【考】前缀，与普通课程/调课卡片明显区分
        title: '【考】${exam.courseName ?? ''}',
        location: exam.location,
        weekNum: d,
        lessonNum: startLesson,
        durationNum: durationNum,
        weekList: [weekNum],
        groupId: groupId,
      ));
    }
    _openCourseForm(segments);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CourseProvider()),
      ],
      builder: (context, _) {
        courseProvider = Provider.of<CourseProvider>(context);
        themeProvider = Provider.of<ThemeProvider>(context);
        // 性能：不要在每次 build 重建 PageController（会导致滑动状态重置、翻页卡顿）。
        // 仅在首次构建时创建；修改课表日期时由 setAdmissionDateTime 负责重建。
        if (_pageControllerDisposed) {
          coursePageController =
              PageController(initialPage: courseProvider.curWeek - 1);
          _pageControllerDisposed = false;
        }

        return PopScope(
          // 编辑模式下拦截返回键：先退出编辑状态，避免误退出 App
          canPop: !_selectMode,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && _selectMode) {
              _exitSelectMode();
            }
          },
          child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: Colors.transparent,
          appBar: _buildAppBar(),
          body: Stack(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _buildTop(),
                        const SizedBox(height:2),
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildLeft(),
                              ),
                              Expanded(
                                child: _buildBody(),
                                flex: 8,
                              )
                            ],
                          ),
                        ),
                        SizedBox(
                          height: fontSizeTip33 / 5,
                        ),
                      ],
                    ),
                  ),
                  _weekPicker
                ],
              ),
              BackCurWeekButton(
                weekOffset: courseProvider.curWeek - courseProvider.initialWeek,
                onTap: () => _backToCurWeek(),
              ),
              // 编辑模式提示条
              if (_selectMode)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _buildSelectModeBar(),
                ),
            ],
          ),
          ),
        );
      },
    );
  }

  /// 编辑模式的顶部提示条（含取消）
  Widget _buildSelectModeBar() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: fontSizeMini38, vertical: 4),
      padding: EdgeInsets.symmetric(
          horizontal: fontSizeMini38, vertical: fontSizeMini38 / 2),
      decoration: BoxDecoration(
        color: themeProvider.colorMain.withOpacity(0.92),
        borderRadius: BorderRadius.circular(borderRadiusValue),
      ),
      child: FlyText.mini30(
        "编辑中：点选格子后再次点击进入编辑，长按拖动可选多节",
        color: Colors.white,
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    String defaultText = '第${courseProvider.curWeek}周';
    return AppBar(
      systemOverlayStyle: themeProvider.simpleMode
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      backgroundColor: Colors.transparent,
      title: CumtLoginStateText(
        defaultText: defaultText,
        onDirection: (String oldText) {
          String? week = RegExp(r'\d+').stringMatch(oldText);
          if (week != null && int.parse(week) > courseProvider.curWeek) {
            return StateTextAnimationDirection.up;
          }
          return StateTextAnimationDirection.down;
        },
      ),
      // 编辑模式下只显示"退出"键，其它入口隐藏，避免误操作
      actions: _selectMode
          ? [_buildExitEditAction()]
          : [
              _buildPopupAction(Icons.add,
                  child: ImportSelectorNew(
                    onImport: (result)=> this._setCourse(result as List?),
                    courseProvider: courseProvider,
                  )),
              _buildAction(Icons.share_outlined, onPressed: () => _outputIcs()),
              _buildAction(Icons.menu_open_rounded,
                  onPressed: () => _rightGlobalKey.currentState?.show())
            ],
    );
  }

  Widget _buildPopupAction(IconData iconData, {Widget? child}) {
    return PopupMenuButton(
      key: _popupMenuKey,
      popUpAnimationStyle: AnimationStyle(
        duration: Duration(milliseconds: 200),
        reverseDuration: Duration(milliseconds: 200),
      ),
      menuPadding: EdgeInsets.all(0),
      padding: EdgeInsets.all(0),
      color: Colors.transparent,
      iconColor: themeProvider.colorNavText,
      shadowColor: Colors.black,
      icon: Icon(
        iconData,
        color: themeProvider.colorNavText,
      ),
      elevation: 0,
      itemBuilder: (context) => [
        PopupMenuItem(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3), // 设置模糊程度
            child: child,
          ),
        ),
      ],
      offset: Offset(-5, kToolbarHeight),
    );
  }

  /// 编辑模式下的"退出"按钮（唯一退出编辑状态的入口）
  Widget _buildExitEditAction() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: fontSizeMini38 / 2),
      child: InkWell(
        onTap: _exitSelectMode,
        borderRadius: BorderRadius.circular(100),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: themeProvider.colorMain,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.close_rounded, size: 18, color: Colors.white),
              SizedBox(width: 4),
              FlyText.mini30("退出编辑", color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAction(IconData iconData, {VoidCallback? onPressed}) {
    return IconButton(
      icon: Icon(
        iconData,
        color: themeProvider.colorNavText,
      ),
      onPressed: onPressed,
    );
  }

  bool _isToday(DateTime dateTime) {
    var todayDate = DateTime.now();
    if (todayDate.day == dateTime.day && todayDate.month == dateTime.month) {
      return true;
    } else {
      return false;
    }
  }

  //顶部 周次+日期
  Widget _buildTop() {
    var mondayDate = courseProvider.getCurMondayDate;
    final weeks = [
      '周一',
      '周二',
      '周三',
      '周四',
      '周五',
      '周六',
      '周日',
    ];
    List<DateTime> subDates = [];
    for (int i = 0; i < 7; i++) {
      subDates.add(mondayDate.add(Duration(days: i)));
    }
    return Row(
      children: [
        Expanded(
          child: Container(),
        ),
        Expanded(
          flex: 8,
          child: Builder(builder: (context) {
            List<Widget> children = [];
            for (int i = 0; i < 7; i++) {
              bool isToday = _isToday(subDates[i]);
              children.add(Expanded(
                child: Container(
                  decoration: BoxDecoration(
                      color: isToday ? themeProvider.colorMain.withOpacity(0.36) : Colors.transparent,
                      borderRadius:BorderRadius.circular(12),
                      border:Border.all(color:isToday?Colors.white38:Colors.transparent,width:0.7)),
                  margin:const EdgeInsets.symmetric(horizontal:1),
                  padding:const EdgeInsets.symmetric(vertical:3),
                  child: _buildTopItem(weeks[i], subDates[i]),
                ),
              ));
            }
            return Row(
              children: children,
            );
          }),
        )
      ],
    );
  }

  Widget _buildTopItem(String week, DateTime subDate) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FlyText.mini30(
          week,
          color: themeProvider.colorNavText,
        ),
        FlyText.mini25(
          "${subDate.month}/${subDate.day}",
          color: themeProvider.colorNavText,
        )
      ],
    );
  }

  //左侧 节次+时间段
  Widget _buildLeft() {
    DateTime _formatTime(String timeStr) {
      //"08:00" -> DateTime
      DateTime result;
      DateTime now = courseProvider.getCurMondayDate
          .add(Duration(days: DateTime.now().weekday - 1));
      result = DateTime(now.year, now.month, now.day,
          int.parse(timeStr.substring(0, 2)), int.parse(timeStr.substring(3)));
      return result;
    }

    bool _isNow(List<String> times) {
      var now = DateTime.now();
      var firstTime = _formatTime(times[0]);
      var secondTime = _formatTime(times[1]);
      if (now.isAfter(firstTime) && now.isBefore(secondTime)) return true;
      return false;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < maxLesson; i++)
          Expanded(
            child: FlyWidgetBuilder(
              whenFirst: _isNow(lessonTimes[i]),
              firstChild: _buildLeftNowItem("${i + 1}", lessonTimes[i]),
              secondChild: _buildLeftItem("${i + 1}", lessonTimes[i]),
            ),
          ),
      ],
    );
  }

  Widget _buildLeftItem(String num, List<String> subTimeList) {
    return LayoutBuilder(builder: (context, parSize) {
      return Container(
        width: parSize.maxWidth,
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              width: 5, //宽度
              color: Colors.transparent, //边框颜色
            ),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FlyText.mini30(num, color: themeProvider.colorNavText),
            SizedBox(
              height: 3,
            ),
            for (int i = 0; i < subTimeList.length; i++)
              FlyText.mini20(subTimeList[i] + (i != 0 ? '\n' : ''),
                  color: themeProvider.colorNavText)
          ],
        ),
      );
    });
  }

  Widget _buildLeftNowItem(String num, List subTimeList) {
    return LayoutBuilder(builder: (context, parSize) {
      return Container(
        width: parSize.maxWidth,
        decoration: BoxDecoration(
          color: themeProvider.colorMain.withOpacity(0.1),
          border: Border(
            left: BorderSide(
              width: 5, //宽度
              color: themeProvider.colorMain, //边框颜色
            ),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FlyText.mini30(num, color: themeProvider.colorNavText),
            SizedBox(
              height: 3,
            ),
            for (int i = 0; i < subTimeList.length; i++)
              FlyText.mini20(subTimeList[i] + (i != 0 ? '\n' : ''),
                  color: themeProvider.colorNavText)
          ],
        ),
      );
    });
  }

  // ===== PageView 页面缓存 =====
  // 翻周(changeWeek)只是"当前查看的周"变化，课程数据没变；
  // 若每次翻周都新建 22 页 widget，滑动越过半页触发 onPageChanged 那一帧
  // 会全量重建 PageView 子树，造成画面断裂感。
  // 因此仅当课程数据版本(revision)或节数变化时才重建页面列表。
  List<Widget> _cachedPages = [];
  int _pagesRevision = -1;
  int _pagesMaxLesson = -1;
  double _pagesWidth = -1;
  double _pagesHeight = -1;

  Widget _buildBody() {
    return LayoutBuilder(
      builder: (context, parSize) {
        double height = parSize.maxHeight;
        double width = parSize.maxWidth;
        final revision = courseProvider.revision;
        if (_cachedPages.isEmpty ||
            revision != _pagesRevision ||
            maxLesson != _pagesMaxLesson ||
            width != _pagesWidth ||
            height != _pagesHeight) {
          List<Widget> children = [];
          for (int i = 1; i <= 22; i++) {
            children.add(new CourseTableChild(
                courseProvider.info[i], width, height, maxLesson * 1.0));
          }
          _cachedPages = children;
          _pagesRevision = revision;
          _pagesMaxLesson = maxLesson;
          _pagesWidth = width;
          _pagesHeight = height;
        }

        // 编辑前后使用同一个 PageView，只在上方叠加选点层。
        return Stack(
          children: [
            IgnorePointer(
              ignoring: _selectMode,
              child: ClipRect(
                clipper: _WeekClipper(widget.bottomOverflow),
                child: PageView(
                clipBehavior: Clip.none,
                physics: const BouncingScrollPhysics(),
                controller: coursePageController,
                onPageChanged: (value) => courseProvider.changeWeek(value + 1),
                scrollDirection: Axis.vertical,
                children: _cachedPages,
                ),
              ),
            ),
            if (_selectMode)
              Positioned.fill(
                child: CourseGridSelector(
                  width: width,
                  height: height,
                  maxLesson: maxLesson,
                  colorMain: themeProvider.colorMain,
                  onConfirm: _onGridSelected,
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}

// 仅放宽下边界的绘制范围，不改变每周的翻页距离和课表行高。
class _WeekClipper extends CustomClipper<Rect> {
  final double extra;
  const _WeekClipper(this.extra);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height + extra);

  @override
  bool shouldReclip(_WeekClipper oldClipper) => oldClipper.extra != extra;
}


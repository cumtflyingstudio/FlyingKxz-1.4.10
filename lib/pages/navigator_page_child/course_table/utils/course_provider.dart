// Modified by changan0617. See docs/campus-flow.md.
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/util/logger/log.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/course_page.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';


/* 课程数据类
 * CourseProvider().init("myToken","2019","1");
 * CourseProvider.db["1"]["2"]["3"] 返回第1周第2行第3列的课程数据
 * CourseProvider.remove("English");
 * CourseProvider.add(CourseData(map));
 */
class CourseProvider extends ChangeNotifier{
  // ignore: deprecated_member_use
  var info = List<List<CourseData>>.generate(26, (index) => []);
  // ignore: deprecated_member_use
  var infoByCourse = <CourseData>[];
  var pointArray = List.generate(26, (index) => []);
  late int curWeek;
  late int initialWeek;
  late DateTime curMondayDate;
  late DateTime admissionDate;
  DateTime get getCurMondayDate => curMondayDate;
  List get getPointArray => pointArray;
  /// 课程数据版本号：add/del/导入时递增，供卡片缓存判断是否需要重建
  int revision = 0;
  CourseProvider(){
    init();
  }
  void init() {
    initDateTime();
    _initData();
    if (Prefs.courseData != null) _handlePrefs();
    notifyListeners();
  }

  // 文件和旧缓存可能包含 11、12 节，即使当前按本科 10 节显示也要展示它们。
  bool? _hasLateLessons;
  int get maxLesson {
    if (Prefs.prefs?.getInt('maxLessonNum') == 12) return 12;
    _hasLateLessons ??= infoByCourse.any((c) =>
        (c.lessonNum ?? 1) + (c.durationNum ?? 1) - 1 > 10);
    return _hasLateLessons! ? 12 : 10;
  }

  void handleCourseList(List<dynamic> list) {
    _initData();
    initDateTime();
    for (final item in list) {
      _insert(CourseData.fromJson(item));
    }
    _saveChanges();
    Logger.log('Course', '导入成功');
  }

  // 点阵的行列从 1 开始，1、2 节共用第 1 行，11、12 节共用第 6 行。
  // 所有写入和恢复路径共用相同的索引，跨时段的课程覆盖每个占用的时段。
  void _index(CourseData course, {bool removing = false, int? onlyWeek}) {
    final day = course.weekNum;
    final start = course.lessonNum;
    if (day == null || day < 1 || day > 7 ||
        start == null || start < 1 || start > 12) return;
    final end = (start + (course.durationNum ?? 1) - 1).clamp(start, 12);
    for (final week in (course.weekList ?? const <int>[]).toSet()) {
      if (onlyWeek != null && week != onlyWeek) continue;
      if (week < 1 || week >= info.length) continue;
      if (removing) {
        if (!info[week].remove(course)) continue;
      } else {
        info[week].add(course);
      }
      for (int row = (start + 1) ~/ 2; row <= (end + 1) ~/ 2; row++) {
        pointArray[week][row][day] += removing ? -1 : 1;
      }
    }
  }

  void _insert(CourseData course) {
    infoByCourse.add(course);
    _index(course);
  }

  void _saveChanges() {
    _hasLateLessons = null;
    revision++;
    _savePrefs();
    notifyListeners();
  }

  /// 修改当前周
  /// CourseProvider().changeWeek(5);
  changeWeek(int week){
    curWeek = week;
    curMondayDate = admissionDate.add(Duration(days: 7*(curWeek-1)));
    notifyListeners();
  }
  void add(CourseData course) => addAll([course]);

  void addAll(List<CourseData> courses) {
    if (courses.isEmpty) return;
    for (final course in courses) {
      _insert(course);
    }
    _saveChanges();
  }

  void removeBlockInWeek(List<CourseData> block, int week) {
    if (week < 1 || week >= info.length) return;
    final targets = block.where(info[week].contains).toSet();
    if (targets.isEmpty) return;
    for (final course in targets) {
      _index(course, removing: true, onlyWeek: week);
      course.weekList = course.weekList!.where((w) => w != week).toList();
    }
    infoByCourse.removeWhere((c) => targets.contains(c) && c.weekList!.isEmpty);
    _saveChanges();
  }

  void del(CourseData course) => replaceGroup([course], const []);

  void update(CourseData oldData, CourseData newData) =>
      replaceGroup([oldData], [newData]);

  // 同一次编辑只刷新一次索引和存储。保留原位置，新增段追加到最上层。
  void replaceGroup(List<CourseData> old, List<CourseData> updated) {
    final slots = Map<CourseData, int>.identity();
    for (int i = 0; i < old.length; i++) {
      slots[old[i]] = i;
    }
    final next = <CourseData>[];
    bool changed = updated.length > old.length;
    for (final course in infoByCourse) {
      final slot = slots[course];
      if (slot == null) {
        next.add(course);
        continue;
      }
      changed = true;
      _index(course, removing: true);
      if (slot < updated.length) {
        next.add(updated[slot]);
        _index(updated[slot]);
      }
    }
    if (!changed) return;
    infoByCourse..clear()..addAll(next);
    for (final course in updated.skip(old.length)) {
      _insert(course);
    }
    if (updated.isNotEmpty && old.isNotEmpty) {
      final order = Map<CourseData, int>.identity();
      for (int i = 0; i < infoByCourse.length; i++) {
        order[infoByCourse[i]] = i;
      }
      final weeks = updated.expand((c) => c.weekList ?? const <int>[]).toSet();
      for (final week in weeks) {
        if (week > 0 && week < info.length) {
          info[week].sort((a, b) => order[a]!.compareTo(order[b]!));
        }
      }
    }
    _saveChanges();
  }

  /// 设置开学日期
  /// CourseProvider().setAdmissionDateTime()
  void setAdmissionDateTime(String newDateTimeStr){
    _setCurrentWeek(DateTime.parse(newDateTimeStr));
    Prefs.admissionDate = newDateTimeStr;
    CoursePageState.coursePageController.dispose();
    CoursePageState.coursePageController = PageController(initialPage: curWeek - 1);
    CoursePageState.markControllerRecreated();
    notifyListeners();
  }
  //课程列表打包存储到本地
  _savePrefs(){
    var result = [];
    for(CourseData courseData in infoByCourse){
      result.add(courseData.toJson());
    }
    Prefs.courseData = jsonEncode(result);
  }
  /// 用外部文件数据整体替换课表（课表文件导入）
  void replaceAll(List<CourseData> list, String newAdmissionDate){
    // 解析成功后才替换原有课表。
    final date = DateTime.parse(newAdmissionDate);
    _initData();
    Prefs.admissionDate = newAdmissionDate;
    _setCurrentWeek(date);
    list.forEach(_insert);
    _saveChanges();
  }

  void _handlePrefs() {
    final List courses = jsonDecode(Prefs.courseData!);
    for (final course in courses) {
      _insert(CourseData.fromJson(course));
    }
  }

  initDateTime(){
    String admissionDateStr;
    if(Prefs.admissionDate==null){
      DateTime nowDate = DateTime.now();
      int year,term;
      if(nowDate.isBefore(DateTime(nowDate.year,2,1))){
        year = nowDate.year-1;
        term = 1;
      }else if(nowDate.isAfter(DateTime(nowDate.year,8,1))){
        year = nowDate.year;
        term = 1;
      }else{
        year = nowDate.year-1;
        term = 2;
      }
      if(term == 2){
        admissionDateStr = (year+1).toString()+'-03-01';
      }else{
        admissionDateStr = year.toString()+'-09-01';
      }
      Prefs.admissionDate = admissionDateStr;
    }
    _setCurrentWeek(DateTime.parse(Prefs.admissionDate!));
  }

  void _setCurrentWeek(DateTime date) {
    admissionDate = date;
    final difference = DateTime.now().difference(admissionDate);
    curWeek = difference.inDays~/7 + 1;
    if(curWeek<=0||curWeek>22) curWeek = 1;
    initialWeek = curWeek;
    curMondayDate = admissionDate.add(Duration(days: 7*(curWeek-1)));
  }
  _initData(){
    _hasLateLessons = null;
    infoByCourse = [];
    for(int i =0;i<info.length;i++){
      info[i] = [];
      pointArray[i] = [
        [0, 0, 0, 0, 0,0,0,0],
        [0, 0, 0, 0, 0,0,0,0],
        [0, 0, 0, 0, 0,0,0,0],
        [0, 0, 0, 0, 0,0,0,0],
        [0, 0, 0, 0, 0,0,0,0],
        [0, 0, 0, 0, 0,0,0,0],
        [0, 0, 0, 0, 0,0,0,0],
      ];
    }
  }


  //用于周次转换
  //"5周"->[5]    "5-12周(单)"->[5, 7, 9, 11]   "13-18周(双)"->[14, 16, 18]   "11-14周"->[11, 12, 13, 14]
  List<int> _strWeekToList(String week) {
    List<int> weekList = <int>[];
    if (week.contains("单")) {
      week = week.replaceAll("周(单)", "");
      List temp = week.split('-');
      int i = int.parse(temp[0]).isOdd
          ? int.parse(temp[0])
          : int.parse(temp[0]) + 1;
      int j = int.parse(temp[1]);
      for (; i <= j; i += 2) weekList.add(i);
    } else if (week.contains("双")) {
      week = week.replaceAll("周(双)", "");
      List temp = week.split('-');
      int i = int.parse(temp[0]).isEven
          ? int.parse(temp[0])
          : int.parse(temp[0]) + 1;
      int j = int.parse(temp[1]);
      for (; i <= j; i += 2) weekList.add(i);
    } else {
      week = week.replaceAll("周", "");
      List temp = week.split('-');
      if (temp.length != 1) {
        int i = int.parse(temp[0]);
        int j = int.parse(temp[1]);
        for (; i <= j; i++) weekList.add(i);
      } else {
        weekList.add(int.parse(temp[0]));
      }
    }
    return weekList;
  }
}

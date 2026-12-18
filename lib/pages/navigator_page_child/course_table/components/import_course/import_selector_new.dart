// Modified by changan0617. See docs/campus-flow.md.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/components/import_course/course_date_picker.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';
import 'package:flying_kxz/ui/text.dart';
import 'package:flying_kxz/ui/theme.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../../model/prefs.dart';
import '../../../../../ui/config.dart';
import '../../../../../ui/toast.dart';
import '../../utils/course_data.dart';
import 'import_page.dart';
import 'import_selector_arrow.dart';

class ImportSelectorNew extends StatefulWidget {
  final CourseProvider courseProvider;
  final void Function(Object? object) onImport;
  ImportSelectorNew({Key? key,required this.courseProvider,required this.onImport}) : super(key: key);

  @override
  State<ImportSelectorNew> createState() => _ImportSelectorNewState();
}

class _ImportSelectorNewState extends State<ImportSelectorNew> {
  late ThemeProvider themeProvider;
  late CourseProvider courseProvider;

  void importCourse({required ImportCourseType type})async{
    bool ok = false;
    List<dynamic>? list = await Navigator.of(context)
        .push(CupertinoPageRoute(builder: (context) => ImportPage(importType: type,)));
    ok = list!=null&&list.isNotEmpty?true:false;
    if(ok){
      courseProvider.handleCourseList(list);
    }
    widget.onImport(["import",type,ok]);
  }

  /// 不再直接弹出表单，而是关闭菜单并通知课程页进入"网格选点编辑模式"
  void addCourse() async {
    // 关闭弹出菜单
    Navigator.of(context).pop();
    // 通知课程页进入选点编辑模式
    widget.onImport(["selectMode", true]);
  }

  /// 应用外部私有目录（无需存储权限；USB 文件传输/adb 均可直接访问）
  Future<Directory?> _appFilesDir() async {
    return await getExternalStorageDirectory();
  }

  /// 导出课表文件：JSON 写入应用目录并弹系统分享
  void exportCourseFile() async {
    Navigator.of(context).pop(); // 关闭菜单
    try {
      final dir = await _appFilesDir();
      if (dir == null) {
        showToast('获取存储目录失败');
        return;
      }
      final courses = courseProvider.infoByCourse.map((e) => e.toJson()).toList();
      final data = jsonEncode({
        "type": "kxz-course-table",
        "version": 1,
        "admissionDate": Prefs.admissionDate,
        "exportTime": DateTime.now().toIso8601String(),
        "count": courses.length,
        "courses": courses,
      });
      final f = File(
          '${dir.path}/course_export_${DateTime.now().millisecondsSinceEpoch}.json');
      await f.writeAsString(data);
      showToast('已导出 ${courses.length} 门课程');
      await Share.shareXFiles([XFile(f.path)]);
    } catch (e) {
      showToast('导出失败：$e');
    }
  }

  /// 导入课表文件：优先读应用目录固定路径（AI/adb 工作流），
  /// 没有则弹系统文件选择器（手机上从微信下载/文件管理等任意位置选取）
  void importCourseFile() async {
    Navigator.of(context).pop(); // 关闭菜单
    File? f;
    // 1) 固定路径优先
    try {
      final dir = await _appFilesDir();
      if (dir != null) {
        final fixed = File('${dir.path}/course_import.json');
        if (await fixed.exists()) f = fixed;
      }
    } catch (_) {}
    // 2) 弹系统文件选择器（SAF，无需存储权限）
    if (f == null) {
      try {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['json'],
        );
        final path = result?.files.single.path;
        if (path == null) return; // 用户取消
        f = File(path);
      } catch (e) {
        showToast('选择文件失败：$e');
        return;
      }
    }
    await _parseAndImport(f);
  }

  /// 解析并导入课表文件
  Future<void> _parseAndImport(File f) async {
    try {
      final json = jsonDecode(await f.readAsString());
      if (json is! Map || json["type"] != "kxz-course-table" || json["courses"] is! List) {
        showToast('文件格式不正确');
        return;
      }
      final list = <CourseData>[];
      for (var m in json["courses"]) {
        if (m is! Map) continue;
        final cd = CourseData.fromJson(m);
        // 数据容错：范围钳制
        cd.weekList = (cd.weekList ?? [])
            .map((w) => w.clamp(1, 22))
            .where((w) => w >= 1)
            .toList();
        if (cd.weekNum == null || cd.weekNum! < 1 || cd.weekNum! > 7) {
          cd.weekNum = 1;
        }
        if (cd.lessonNum == null || cd.lessonNum! < 1 || cd.lessonNum! > 12) {
          cd.lessonNum = 1;
        }
        if (cd.durationNum == null || cd.durationNum! < 1) cd.durationNum = 1;
        if (cd.durationNum! > 12) cd.durationNum = 12;
        list.add(cd);
      }
      if (list.isEmpty) {
        showToast('文件中没有课程数据');
        return;
      }
      final admission =
          (json["admissionDate"] is String && (json["admissionDate"] as String).isNotEmpty)
              ? json["admissionDate"]
              : Prefs.admissionDate;
      courseProvider.replaceAll(list, admission);
      showToast('🎉已导入 ${list.length} 门课程');
      widget.onImport(["date", true]);
    } catch (e) {
      showToast('导入失败：$e');
    }
  }


  void selectDate(BuildContext context)async{
    CourseDatePicker picker = CourseDatePicker();
    var dateTime = await picker.show(context);
    if(dateTime==''){
      showToast('日期选择失败');
      Navigator.of(context).pop(["date",false]);
      return;
    }
    courseProvider.setAdmissionDateTime(dateTime);
    showToast("🎉日期选择成功！");
    widget.onImport(["date",true]);
  }

  @override
  Widget build(BuildContext context) {
    themeProvider = Provider.of<ThemeProvider>(context);
    courseProvider = widget.courseProvider;
    return CustomPaint(
      child: Container(
        padding: EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(borderRadiusValue),
            bottomRight: Radius.circular(borderRadiusValue),
            bottomLeft: Radius.circular(borderRadiusValue),
          ),
        ),
        child: Wrap(
          runSpacing: spaceCardMarginTB,
          children: [
            button("导入本科课表",iconData: Icons.cloud_download_outlined,onTap: ()=>importCourse(type: ImportCourseType.BK)),
            button("导入研究生课表",iconData: Icons.cloud_download_outlined,onTap: ()=>importCourse(type: ImportCourseType.YJS)),
            button("添加自定义课程",iconData: Icons.add,solid: false,onTap: ()=>addCourse()),
            Divider(height: 5,),
            button("修改课表日期",iconData: Icons.date_range,solid: false,onTap: ()=>selectDate(context)),
            button("导出课表文件",iconData: Icons.ios_share,solid: false,onTap: ()=>exportCourseFile()),
            button("导入课表文件",iconData: Icons.file_upload_outlined,solid: false,onTap: ()=>importCourseFile()),

          ],
        ),
      ),
      painter: ImportSelectorArrow(Theme.of(context).cardColor),
    );
  }

  Widget button(String title,
      {GestureTapCallback? onTap,IconData? iconData,bool solid = true}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(10),
        decoration: BoxDecoration(
            border: solid?null:Border.all(color: themeProvider.colorMain,width: 1.5),
            borderRadius: BorderRadius.circular(borderRadiusValue),
            color: solid?themeProvider.colorMain:Colors.transparent),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(iconData, color: solid?Colors.white:themeProvider.colorMain),
            SizedBox(
              width: 5,
            ),
            FlyText.main40(title, color: solid?Colors.white:themeProvider.colorMain,fontWeight: solid?FontWeight.bold:null,),
          ],
        ),
      ),
    );
  }
}

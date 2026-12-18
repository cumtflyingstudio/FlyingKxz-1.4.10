// Modified by changan0617. See docs/campus-flow.md.
import 'package:flying_kxz/cumt/service_rules.dart';
import 'dart:convert';
import 'score_pager.dart';
import 'package:badges/badges.dart' as badges;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_boxicons/flutter_boxicons.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flying_kxz/cumt/cumt.dart';
import 'package:flying_kxz/cumt/cumt_format.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/score/new/new_import_help_page.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:flying_kxz/ui/webview_inapp.dart';
import 'package:provider/provider.dart';
import '../../../../tip_page.dart';
import 'view/score_temp_list_new_view.dart';

class ImportScoreNewPage extends StatefulWidget {
  @override
  _ImportScoreNewPageState createState() => _ImportScoreNewPageState();
}

class _ImportScoreNewPageState extends State<ImportScoreNewPage> {
  late InAppWebViewController _controller;
  late ThemeProvider themeProvider;
  double progress = 0.0;
  bool loadingWeb = true;
  bool loading = false;

  List<Map<String, dynamic>> result = [];

  @override
  void initState() {
    super.initState();
    init();
  }

  init() async {
    if (!await Cumt.checkConnect()) {
      toTipPage();
    }
  }

  _showDetail() async {
    if (result.isEmpty) {
      showToast('列表为空');
      return;
    }
    var temp = await showFlyModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: Theme.of(context).cardColor.withOpacity(1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      builder: (BuildContext context) {
        return ScoreTempListNewView(list: result);
      },
    );
    if (temp == null) return;
    result = temp;
    seen.clear();
    setState(() {});
  }

  bool running = false;
  bool stopped = false;
  String status = '查询成绩后点「自动提取」，长按可仅提取当前页。核对后点对勾保存。';
  final Set<String> seen = {};
  Future<void> _add({bool single = false}) async {
    if (running) {
      setState(() => stopped = true);
      return;
    }
    running = true;
    stopped = false;
    setState(() => status = '正在读取成绩表…');
    var move = 'read';
    int? expected;
    String? previous;
    final collected = <Map<String, dynamic>>[];
    final visited = <String>{};
    try {
      while (visited.length < (ServiceRules.pager?['maxPages']??100)) {
        Map? page;
        for (int attempt = 0; attempt < 60; attempt++) {
          if (!mounted || stopped) return;
          final raw =
              await _controller.evaluateJavascript(source: scoreScript(move));
          move = 'read';
          if (!mounted || stopped) return;
          if (raw is! Map || raw['error'] == true) throw FormatException();
          if (raw['html'] is String &&
              raw['html'] != previous &&
              (expected == null || raw['number'] == expected)) {
            page = raw;
            break;
          }
          await Future.delayed(const Duration(milliseconds: 250));
        }
        if (page == null) throw FormatException();
        final html = page['html'] as String;
        final number = page['number'] as int?;
        if (!single &&
            visited.isEmpty &&
            expected == null &&
            page['first'] == true) {
          move = 'first';
          expected = 1;
          previous = html;
          continue;
        }
        if (!single && visited.isEmpty && number != null && number > 1)
          throw FormatException();
        final rows = CumtFormat.parseScoreAll(html);
        if (rows == null || rows.isEmpty) throw FormatException();
        final key = '$number:${jsonEncode(rows)}';
        if (!visited.add(key)) throw FormatException();
        collected.addAll(rows);
        setState(
            () => status = '已提取 ${visited.length} 页，共 ${collected.length} 条');
        if (single || page['next'] != true) {
          if (single && seen.contains(key)) {
            status = '本页已提取，请勿重复添加';
            return;
          }
          if (!single) {
            result.clear();
            seen.clear();
          }
          seen.addAll(visited);
          result.addAll(collected);
          status = '已提取 ${result.length} 条，点左侧列表核对，点对勾导入';
          return;
        }
        previous = html;
        expected = number == null ? null : number + 1;
        move = 'next';
      }
      throw FormatException();
    } catch (_) {
      status = '未能读取完整分页，已保留原列表。请查询后重试或长按逐页提取。';
    } finally {
      if (mounted)
        setState(() {
          running = false;
          if (stopped) status = '已停止，保留原列表';
        });
    }
  }

  _ok() {
    if (result.isEmpty) {
      showToast('列表为空');
      return;
    }
    result.sort((a, b) => a['courseName'].compareTo(b['courseName']));
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    themeProvider = Provider.of<ThemeProvider>(context);
    return FlyWebViewInApp(
      initialUrl:
          "http://jwxt.cumt.edu.cn/jwglxt/cjcx/cjcx_cxDgXscj.html?gnmkdm=N305005&layout=default",
      title: "矿大教务",
      autoLogin: true,
      actions: [
        FlyWebViewAction(
            iconData: Boxicons.bx_help_circle,
            onPressed: () {
              Navigator.of(context).push(CupertinoPageRoute(
                  builder: (context) => ImportHelpNewPage()));
            })
      ],
      onWebViewCreated: (controller) {
        _controller = controller;
      },
      stackChildren: [
        _bottomBar(),
        Positioned(
          top: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: MediaQuery.of(context).size.width,
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                ),
                child: FlyText.main40(
                  status,
                  color: Colors.white,
                  maxLine: 10,
                ),
              )
            ],
          ),
        )
      ],
    );
    // return Scaffold(
    //   appBar: FlyAppBar(context,loadingWeb?"从教务获取成绩(加载中……)":"矿大教务",
    //       actions: [
    //         IconButton(icon: Icon(Boxicons.bx_help_circle,color: Theme.of(context).primaryColor,), onPressed: (){
    //           Navigator.of(context).push(CupertinoPageRoute(builder: (context)=>ImportScoreNewPage()));
    //         })
    //       ],
    //       bottom: PreferredSize(
    //         preferredSize: Size.fromHeight(3.0),
    //         child: LinearProgressIndicator(
    //           backgroundColor: Colors.white70.withOpacity(0),
    //           value: progress>0.99?0:progress,
    //           valueColor: new AlwaysStoppedAnimation<Color>(colorMain),
    //         ),
    //       )),
    //   body: Stack(
    //     alignment: Alignment.center,
    //     children: [
    //       InAppWebView(
    //         initialUrlRequest: URLRequest(url: WebUri("http://jwxt.cumt.edu.cn/jwglxt/cjcx/cjcx_cxDgXscj.html?gnmkdm=N305005&layout=default")),
    //         onWebViewCreated: (controller){
    //           _controller = controller;
    //         },
    //         onLoadStart: (controller,url){
    //           setState(() {
    //             loadingWeb = true;
    //           });
    //         },
    //         onLoadStop: (controller,url){
    //           setState(() {
    //             loadingWeb = false;
    //           });
    //         },
    //         onProgressChanged: (controller,process){
    //           setState(() {
    //             progress = process/100.0;
    //           });
    //         },
    //       ),
    //       _bottomBar(),
    //       Positioned(
    //         top: 0,
    //         child: Row(
    //           mainAxisAlignment: MainAxisAlignment.center,
    //           children: [
    //             Container(
    //               width: MediaQuery.of(context).size.width,
    //               padding: EdgeInsets.all(10),
    //               decoration: BoxDecoration(
    //                 color: Colors.black.withOpacity(0.5),
    //               ),
    //               child: FlyText.main40('矿小姬Tip：登录后，逐一提取每页成绩，最后点对勾即可',color: Colors.white,maxLine: 10,),
    //             )
    //           ],
    //         ),
    //       )
    //     ],
    //   ),
    // );
  }

  Widget _bottomBar() {
    Color textColor = Theme.of(context).brightness == Brightness.light
        ? themeProvider.colorMain
        : Colors.white;
    return Positioned(
      width: MediaQuery.of(context).size.width,
      bottom: 0,
      child: FlyContainer(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadiusValue),
            color: Theme.of(context).cardColor.withOpacity(0.9),
            boxShadow: [boxShadowMain]),
        margin: EdgeInsets.fromLTRB(
            10, 10, 10, MediaQuery.of(context).padding.bottom),
        padding: EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            InkWell(
              onTap: running ? null : () => _showDetail(),
              child: badges.Badge(
                badgeContent: Text(
                  result.length.toString(),
                  style: TextStyle(color: Colors.white),
                ),
                child: Icon(
                  Icons.list,
                  size: 35,
                  color: textColor,
                ),
              ),
            ),
            Center(
              child: InkWell(
                onTap: () => _add(),
                onLongPress: running ? null : () => _add(single: true),
                child: Container(
                  padding: EdgeInsets.fromLTRB(30, 10, 30, 10),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      color: textColor.withOpacity(0.1),
                      boxShadow: [boxShadowMain]),
                  child: FlyText.title45(
                    running ? '停止提取' : '自动提取',
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: running ? null : () => _ok(),
              child: Icon(
                Icons.check,
                size: 30,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

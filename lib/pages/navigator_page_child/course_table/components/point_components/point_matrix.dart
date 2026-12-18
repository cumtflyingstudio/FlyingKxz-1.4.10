// Modified by changan0617. See docs/campus-flow.md.

//单个点阵组件
import 'package:flutter/material.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_data.dart';
import 'package:flying_kxz/pages/navigator_page_child/course_table/utils/course_provider.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:provider/provider.dart';

import '../../course_page.dart';

class PointMatrix extends StatefulWidget {
  final bool visible;
  PointMatrix({Key? key, this.visible = true}):super(key: key);
  @override
  PointMatrixState createState() => PointMatrixState();

}
class PointMatrixState extends State<PointMatrix> {
  late CourseProvider courseProvider;
  late ThemeProvider themeProvider;
  ScrollController scrollController = new ScrollController();
  ///格子高度
  late double gridHeight;
  late double gridWidth;
  late List<CourseData> dl;
  late ThemeData themeData;

  // ===== 点阵卡缓存 =====
  // "第X周+点阵"是静态内容（仅课程数据变化时才变），
  // 当前周高亮外壳每帧独立构建（轻量），翻周时静态部分复用，避免 550 个格子重建。
  List<Widget>? _cachedCards;
  int _cardsRevision = -1;
  int _cardsRows = 0;
  Color _cardsNavText = const Color(0x00000000);
  Color _cardsMain = const Color(0x00000000);

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 收起时不跟随翻周刷新，展开时读取最新周次和课程版本。
    final visible = widget.visible;
    context.select<CourseProvider, int>((p) => visible ? p.curWeek : 0);
    context.select<CourseProvider, int>((p) => visible ? p.revision : -1);
    courseProvider = context.read<CourseProvider>();
    themeProvider = Provider.of<ThemeProvider>(context);
    _init(context);
    // 课程数据或主题色变化时才重建静态点阵
    final rows = courseProvider.maxLesson ~/ 2;
    if (_cachedCards == null ||
        _cardsRows != rows ||
        _cardsRevision != courseProvider.revision ||
        _cardsNavText != themeProvider.colorNavText ||
        _cardsMain != themeProvider.colorMain) {
      _cardsRows = rows;
      List<Widget> cards = [];
      for (int i = 1; i <= 22; i++) {
        cards.add(_buildStaticCard(i));
      }
      _cachedCards = cards;
      _cardsRevision = courseProvider.revision;
      _cardsNavText = themeProvider.colorNavText;
      _cardsMain = themeProvider.colorMain;
    }
    return SingleChildScrollView(
      controller: scrollController,
      scrollDirection: Axis.vertical,
      physics: BouncingScrollPhysics(),
      child: _buildColumn(),
    );
  }

  void changeWeekOffset(int week){
    var aimPosition = gridHeight*(week-1);
    var mMaxScrollExtent = gridHeight*22;
    if (aimPosition > mMaxScrollExtent) {
      scrollController.jumpTo(mMaxScrollExtent);
      return;
    }
    scrollController.jumpTo(aimPosition);
  }

  void _init(BuildContext context){
    this.gridHeight = MediaQuery.of(context).size.height/13.0;
    this.gridWidth = gridHeight*0.618;
    this.themeData = Theme.of(context);
  }
  void handleCurWeekChange(int week){
    courseProvider.changeWeek(week);
    CoursePageState.coursePageController.jumpToPage(week-1,);
  }
  Widget _buildColumn(){
    final List<Widget> col = [];
    for(int i = 1;i<=22;i++){
      col.add(_buildButtons(i));
    }
    return Column(
      children: col,
    );
  }
  Widget _buildButtons(int week){
    return InkWell(
      onTap: () => handleCurWeekChange(week),
      child: Container(
        width: gridWidth,
        height: gridHeight,
        child: FlyWidgetBuilder(
          whenFirst: week == courseProvider.curWeek,
          firstChild: Container(
            decoration: BoxDecoration(
              color: themeProvider.colorNavText.withOpacity(0.1),
              borderRadius: BorderRadius.circular(5),
            ),
            child: _cachedCards![week-1],
          ),
          secondChild: _cachedCards![week-1],
        ),
      ),
    );
  }

  /// 静态卡：周次文本 + 点阵（不含高亮外壳）
  Widget _buildStaticCard(int week){
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text("第",style: TextStyle(fontSize: gridHeight*0.15,color: themeProvider.colorNavText),),
            Text("$week",style: TextStyle(fontSize: gridHeight*0.21,color: themeProvider.colorNavText),),
            Text("周",style: TextStyle(fontSize: gridHeight*0.15,color: themeProvider.colorNavText),)
          ],
        ),
        _buildPoints(week)
      ],
    );
  }
  Widget _buildPoints(int week) {
    List pointArray = courseProvider.getPointArray[week];
    //一个点
    Widget singlePoint(int light) {
      return Container(
        width: gridWidth / 9,
        height: gridWidth / 9,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(100),
            color: (light > 0)
                ? themeProvider.colorMain.withOpacity(0.8)
                : themeProvider.colorNavText.withOpacity(0.15)),
      );
    }
    return Container(
      height: gridWidth * 0.9,
      width: gridWidth * 0.9,
      padding: EdgeInsets.all(gridWidth * 0.1),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for(int i = 1;i<=_cardsRows;i++)
            Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: <Widget>[for(int j = 1;j<=5;j++)singlePoint(pointArray[i][j])],
                ),
                SizedBox(
                  height: gridWidth / 100,
                )
              ],
            )
        ],
      ),
    );
  }

}

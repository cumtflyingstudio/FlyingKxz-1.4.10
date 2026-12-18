// Modified by changan0617. See docs/campus-flow.md.
import 'package:flying_kxz/ui/soft_glass.dart';

import 'package:flutter/material.dart';
import 'app_upgrade.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import 'package:flying_kxz/util/logger/log.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:flying_kxz/ui/navigator_liquid.dart';

import 'package:provider/provider.dart';

import 'navigator_page_child/course_table/course_page.dart';

//跳转到当前页面
void toNavigatorPage(BuildContext context) {
  Navigator.of(context).pushAndRemoveUntil(
      FadeTransitionRouter(FlyNavigatorPage(), milliseconds: 500),
      (_) => false);
}

// 底部Navigator按钮数据类
class BottomNavigationBarModel {
  final String title;
  final IconData iconData;
  BottomNavigationBarModel(this.title, this.iconData);
}

//底部导航栏页面,位于子页面的顶端
class FlyNavigatorPage extends StatefulWidget {
  const FlyNavigatorPage({Key? key}) : super(key: key);

  @override
  State<FlyNavigatorPage> createState() => FlyNavigatorPageState();
}

class FlyNavigatorPageState extends State<FlyNavigatorPage>
    with AutomaticKeepAliveClientMixin,
        WidgetsBindingObserver,
        TickerProviderStateMixin {
  late final AnimationController _page;
  final _moving = ValueNotifier<bool>(false);
  double _dragPage = 0;
  int _pageTarget = 0;
  final _selected = ValueNotifier<int>(0);
  final navigatorPose = ValueNotifier<NavigatorPose>(const NavigatorPose(0, 0));
  final _courseKey = GlobalKey<CoursePageState>();
  // 高亮胶囊一格的横向行程（逻辑像素）。胶囊在底栏内缩 4px 的层里占 1/3 宽，
  // 每跨一项实际移动 (栏宽 - 8) / 3，不是栏宽的 1/3。
  double _pillStep = 0;
  // 底栏液体弹簧：拖动中手指只移动平衡点，胶囊带着速度追过去；松手后回弹吸附。
  final NavigatorLiquidPhysics _physics = NavigatorLiquidPhysics(pages: 3);
  Ticker? _ticker;
  Duration? _lastTick;
  static GlobalKey<NavigatorState> navigatorKey = GlobalKey();
  late ThemeProvider themeProvider;

  @override
  void initState() {
    super.initState();
    _page = AnimationController(vsync: this, upperBound: 2)
      ..addListener(() {
        _selected.value = _page.value.round();
        _moving.value = _page.value != _page.value.round();
      });
    WidgetsBinding.instance.addObserver(this);
    checkUpgrade(context);
    Logger.log("Navigator", "打开");
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _page.dispose();
    _moving.dispose();
    _ticker?.dispose();
    _selected.dispose();
    navigatorPose.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 截图浮窗、通知栏都可能短暂抢走焦点。静止时不动，手势中断时
    // 就近吸附，已点选或松手的动画则保留用户指定的目标。
    if (state != AppLifecycleState.inactive ||
        (!_page.isAnimating && _ticker?.isActive != true)) return;
    _snapToTab(_physics.dragging ? _page.value.round() : _pageTarget);
  }

  void _snapToTab(int index) {
    _stopTicker();
    _physics.snapTo(index);
    _publishPose();
    _pageTarget = _physics.target;
    _page.value = _pageTarget.toDouble();

  }

  CoursePageState? showCoursePage() {
    final course = _courseKey.currentState;
    if (course != null) _snapToTab(0);
    return course;
  }

  void _publishPose() {
    final old = navigatorPose.value;
    if (old.position == _physics.position && old.speed == _physics.velocity.abs()) return;
    navigatorPose.value =
        NavigatorPose(_physics.position, _physics.velocity.abs());
  }

  /// 启动帧循环（已经在跑就不重启）。
  void _startTicker() {
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) {
      _lastTick = null;
      _ticker!.start();
    }
  }

  void _stopTicker() {
    if (_ticker != null && _ticker!.isActive) _ticker!.stop();
    _lastTick = null;
  }

  /// 弹簧只驱动胶囊，页面停稳后不再随弹簧重绘。
  void _onTick(Duration elapsed) {
    final last = _lastTick;
    _lastTick = elapsed;
    final dt = last == null
        ? 0.0
        : (elapsed.inMicroseconds - last.inMicroseconds) / 1000000.0;
    final active = _physics.tick(dt, themeProvider);
    _publishPose();

    // 拖动中或还没停稳继续跑；停稳就停掉 Ticker，不再空转耗电。
    if (!active) {
      _ticker?.stop();
      _lastTick = null;
    }
  }

  void _movePage(int target) {
    _pageTarget = target;
    final distance = (target - _page.value).abs().clamp(0.0, 1.0);
    _page.animateTo(target.toDouble(),
        duration: Duration(milliseconds: (100 + 115 * distance).round()),
        curve: Curves.easeOutCubic);
  }

  final List<BottomNavigationBarModel> _buttonBarItem = [
    BottomNavigationBarModel("主页", Icons.home_outlined),
    BottomNavigationBarModel('发现', Icons.explore_outlined),
    BottomNavigationBarModel('我的', Icons.person_outline),
  ];

  @override
  Widget build(BuildContext context) {
    super.build(context);
    themeProvider = Provider.of<ThemeProvider>(context);
    return FlyNavBackground(
        child: Scaffold(
      backgroundColor: Colors.transparent,
      body: themeProvider.softGlass
          ? Stack(fit: StackFit.expand, children: [
              _buildBody(),
              Positioned(left: 0, right: 0, bottom: 0,
                  child: _buildBottomNavigationBar()),
            ])
          : _buildBody(),
      bottomNavigationBar: themeProvider.softGlass ? null : _buildBottomNavigationBar(),
    ));
  }

  Widget _buildBottomNavigationBar() {
    final light = themeProvider.simpleMode;
    final bar = ValueListenableBuilder<int>(
        valueListenable: _selected,
        builder: (context, selected, _) => SizedBox(
        height: 48,
        child: LayoutBuilder(builder: (context, constraints) {
          // 底栏在 48 高的盒子内；软玻璃模式下外面还有 Padding(16,3,16,5) 与
          // 胶囊层内缩 4px。这里拿到的宽度已是去掉横向 Padding 后的内容宽。
          final inset = themeProvider.softGlass ? 8.0 : 0.0;
          _pillStep = (constraints.maxWidth - inset) / _buttonBarItem.length;
          return Row(children: [
                for (int i = 0; i < _buttonBarItem.length; i++)
                  Expanded(
                      child: Semantics(
                          selected: selected == i,
                          button: true,
                          child: InkWell(
                              onTap: () => _goToPage(i),
                              child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(_buttonBarItem[i].iconData,
                                        size: 18,
                                        color: i == selected
                                            ? (light
                                                ? themeProvider.colorMain
                                                : Colors.white)
                                            : (light
                                                ? Colors.black45
                                                : Colors.white54)),
                                    const SizedBox(height: 2),
                                    Text(_buttonBarItem[i].title,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: i == selected
                                                ? (light
                                                    ? themeProvider.colorMain
                                                    : Colors.white)
                                                : (light
                                                    ? Colors.black45
                                                    : Colors.white54)))
                                  ]))))
              ]);
        })));
    if (!themeProvider.softGlass) return SafeArea(top: false, child: bar);
    final pill = BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white38, width: .7),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withOpacity(.32),
                  themeProvider.colorMain.withOpacity(.25)
                ]));
    // 复用原有几何和装饰，位置变化只触发绘制，不触发布局。
    final pillLayer = ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: CustomPaint(
          painter: _PillPainter(navigatorPose, themeProvider, pill),
        ),
    );
    // 横向拖动手势归整个底栏所有：从底栏任意位置左右拖都能带动胶囊和页面。
    // DragStartBehavior.down 让越过触摸阈值前积累的位移也作为第一次 onUpdate
    // 补进来，从起拖起就随手指走，不会拖到一半才「跟上」。
    return SafeArea(
        top: false,
        child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            // 只有识别成横向拖动才接管（点击不接管）；down 行为会把越过
            // 触摸阈值之前累积的位移作为第一次 onHorizontalDragUpdate 补上。
            onHorizontalDragStart: (_) => _beginDrag(),
            onHorizontalDragUpdate: (details) {
              final step = _pillStep > 0 ? _pillStep : 1.0;
              if (!_physics.dragging) return;
              final delta = (details.primaryDelta ?? 0) / step;
              _dragPage += delta;
              _page.value = _dragPage;
              _physics.dragBy(delta, themeProvider);
            },
            onHorizontalDragEnd: (details) =>
                _endDrag(details.primaryVelocity ?? 0),
            onHorizontalDragCancel: _cancelDrag,
            child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 3, 16, 5),
            child: SoftGlass(
                radius: BorderRadius.circular(28),
                tint: light ? Colors.white60 : const Color(0x48051931),
                child: Stack(children: [
                  Positioned.fill(
                      child: Padding(
                          padding: const EdgeInsets.all(4), child: pillLayer)),
                  bar,
                ])))));
  }

  /// 手指按下 / 起拖：从这一刻接管胶囊。胶囊从它当前所在位置出发，
  /// 页面也从当前滑动到的位置跟着走，点一下或中途抓住都不会瞬移。
  void _beginDrag() {
    if (_physics.dragging) return;
    _lastTick = null;
    _page.stop();
    _dragPage = _page.value;
    _physics.beginDrag();
    _publishPose();
    _startTicker();
  }

  void _cancelDrag() {
    if (!_physics.dragging) return;
    // 手势输给了点击（手指没移动就被抬起）：原地松手，速度为零。
    _finishDrag(0);
  }

  /// 底栏横向拖动结束：按手指落点（四舍五入）与甩动速度决定目标页，
  /// 保留胶囊此刻的速度，交给回弹弹簧冲过头再回正（液体感）。
  void _endDrag(double velocityPx) {
    if (!_physics.dragging) return;
    _finishDrag(velocityPx);
  }

  void _finishDrag(double velocityPx) {
    final step = _pillStep > 0 ? _pillStep : 1.0;
    final velocity = velocityPx / step;
    final target = _physics.targetForRelease(velocity, from: _dragPage);
    _movePage(target);
    _physics.release(target);
    _publishPose();
    _startTicker();
  }

  void _goToPage(int index) {
    final dest = index.clamp(0, _buttonBarItem.length - 1).toInt();
    if (_physics.dragging || dest == _pageTarget) return;
    _movePage(dest);
    _physics.slideTo(dest, themeProvider);
    _publishPose();
    _lastTick = null;
    _startTicker();
  }

  Widget _buildBody() {
    // 只有课表延伸至胶囊下方，其余页面保留底栏和系统手势区的空间。
    final inset = themeProvider.softGlass
        ? 48.0 + 3 + 5 + MediaQuery.of(context).padding.bottom
        : 0.0;
    final pages = [
      CoursePage(key: _courseKey, bottomOverflow: inset),
      DiyPage(),
      MyselfPage(),
    ];
    return Flow(
      delegate: _TabFlow(_page),
      children: [
        for (int i = 0; i < pages.length; i++)
          ValueListenableBuilder<int>(
            valueListenable: _selected,
            child: Padding(
              key: ValueKey('tab-$i'),
              padding: EdgeInsets.only(bottom: inset),
              child: i == 0 ? pages[i] : MovingTab(moving: _moving, child: pages[i]),
            ),
            builder: (context, selected, child) => ExcludeSemantics(
              excluding: i != selected,
              child: ExcludeFocus(excluding: i != selected, child: child!),
            ),
          ),
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;
}

// Flow 为每个页面提供独立的重绘边界，避免每帧滚动布局。
class _TabFlow extends FlowDelegate {
  final Animation<double> page;
  _TabFlow(this.page) : super(repaint: page);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(constraints.biggest);

  @override
  void paintChildren(FlowPaintingContext context) {
    final x = page.value;
    // 静止时也记录屏幕外页面的绘制指令，首次切换即可复用。
    // 动画中仅提交可见页，避免拖动时重复处理屏幕外的图层。
    final idle = x == x.round();
    final first = idle ? 0 : x.floor();
    final last = idle ? context.childCount - 1 : x.ceil();
    for (int i = first; i <= last; i++) {
      context.paintChild(i,
          transform: Matrix4.translationValues((i - x) * context.size.width, 0, 0));
    }
  }

  @override
  bool shouldRepaint(_TabFlow oldDelegate) => page != oldDelegate.page;
}


class _PillPainter extends CustomPainter {
  final ValueNotifier<NavigatorPose> pose;
  final ThemeProvider theme;
  final BoxDecoration decoration;

  _PillPainter(this.pose, this.theme, this.decoration) : super(repaint: pose);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = NavigatorPillLayout.forPose(
      position: pose.value.position,
      speed: pose.value.speed,
      trackWidth: size.width,
      trackHeight: size.height,
      theme: theme,
    );
    final painter = decoration.createBoxPainter();
    painter.paint(canvas, Offset(rect.left, rect.top),
        ImageConfiguration(size: Size(rect.width, rect.height),
            textDirection: TextDirection.ltr));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_PillPainter oldDelegate) => true;
}

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flying_kxz/ui/theme.dart';

/// 底栏高亮胶囊的位置与速度快照，供 AnimatedBuilder 只重画胶囊这一层。
class NavigatorPose {
  /// 胶囊位置，单位「第几项」；1.0 即一个底栏项宽。
  final double position;

  /// 胶囊速度，单位：项/秒。
  final double speed;
  const NavigatorPose(this.position, this.speed);
}

/// 高亮胶囊在一帧里的绘制矩形（逻辑像素，原点为胶囊轨道左上角）。
///
/// 它负责把「胶囊中心位置 + 随速度拉伸」换算成不会越出轨道的实际矩形：
/// 拉伸只在轨道内部发生，贴到左/右墙时以墙为锚点只往内伸长，而不是把
/// 一半伸到玻璃边框外面去（那样会被圆角裁成穿模的样子）。
class NavigatorPillRect {
  final double left;
  final double top;
  final double width;
  final double height;
  const NavigatorPillRect(
      this.left, this.top, this.width, this.height);

  double get right => left + width;
  double get bottom => top + height;

  @override
  String toString() =>
      'NavigatorPillRect(left: $left, top: $top, width: $width, height: $height)';
}

class NavigatorPillLayout {
  /// 底栏项数（与 _buttonBarItem 一致）。
  static const int items = 3;

  /// 距左右墙多少项以内开始把「速度拉伸」平滑淡出。贴到墙时拉伸为 0，
  /// 这样从墙内滑到墙外（进入压缩）宽度是连续的，不会跳一下。
  static const double edgeZone = 0.25;

  /// 越界后每多拉出 1 项，胶囊长度缩短的比例（线性，夹在 [minEdgeWidthFactor, 1]）。
  static const double edgeCompressGain = 0.95;

  /// 边缘压缩时最短保留基础宽度的多少（默认橡皮筋最多越界 1/r≈0.41 项，
  /// 对应长度约缩到 61%；继续拉也不会缩得看不见）。
  static const double minEdgeWidthFactor = 0.55;

  /// [trackWidth] / [trackHeight]：胶囊轨道净尺寸（底栏内容去掉 4px 内边距）。
  /// [position]：物理位置（单位「第几项」，可因橡皮筋/回弹暂时越界）。
  /// [speed]：胶囊速度绝对值（项/秒），只用于中段的速度拉伸；越界后不再参与
  /// 长度计算，否则手一直往边缘拉时速度先升后降会让胶囊「先变长再缩」抽搐。
  ///
  /// 规则：
  /// - 轨道内、远离两端：速度越快横向越长、纵向越薄（液体拉伸）。
  /// - 轨道内、靠近左右墙：速度拉伸按距离平滑淡出，贴墙时是标准大小。
  /// - 越界（被橡皮筋拉住还继续往外拉）：像被墙压住一样**长度缩短**、保持满高
  ///   （不再变细变长），贴墙的一端固定不动，只从另一端往内缩；越往外拉越短。
  static NavigatorPillRect forPose({
    required double position,
    required double speed,
    required double trackWidth,
    required double trackHeight,
    required ThemeProvider theme,
  }) {
    if (!(trackWidth > 0) || !(trackHeight > 0)) {
      return const NavigatorPillRect(0, 0, 0, 0);
    }
    final last = (items - 1).toDouble();
    final baseWidth = trackWidth / items;
    final double widthFactor;
    final double heightFactor;
    final bool pastLeft = position < 0;
    final bool pastRight = position > last;
    if (pastLeft || pastRight) {
      // 越界：被墙压住 → 只缩短长度、保持满高，且与速度无关。
      final over = pastLeft ? -position : position - last;
      widthFactor = (1 - over * edgeCompressGain)
          .clamp(minEdgeWidthFactor, 1.0)
          .toDouble();
      heightFactor = 1.0;
    } else {
      // 轨道内：速度拉伸，靠近左右墙时按距离平滑淡出到 0。
      final stretch = NavigatorLiquidPhysics.stretchForSpeed(speed, theme);
      final edgeDistance = math.min(position, last - position);
      final influence =
          (edgeDistance / edgeZone).clamp(0.0, 1.0).toDouble();
      widthFactor = 1 + (stretch - 1) * influence;
      heightFactor = 1 / widthFactor;
    }
    final width =
        (baseWidth * widthFactor).clamp(0.0, trackWidth).toDouble();
    final height =
        (trackHeight * heightFactor).clamp(0.0, trackHeight).toDouble();
    final double left;
    if (pastLeft) {
      left = 0;
    } else if (pastRight) {
      left = trackWidth - width;
    } else {
      final maxLeft = math.max(0.0, trackWidth - width);
      left = ((position + 0.5) * baseWidth - width / 2)
          .clamp(0.0, maxLeft)
          .toDouble();
    }
    final top = ((trackHeight - height) / 2).clamp(0.0, trackHeight).toDouble();
    return NavigatorPillRect(left, top, width, height);
  }
}

/// 高亮胶囊的绘制层：按 [NavigatorPillLayout] 的矩形摆放 [pill]，再套一层与
/// 胶囊同半径的圆角裁剪兜底。只重建这一层，底栏图标/文字不跟着每帧重建。
class NavigatorPillLayer extends StatelessWidget {
  final double position;
  final double speed;
  final ThemeProvider theme;
  final Widget pill;
  final double radius;
  const NavigatorPillLayer(
      {Key? key,
      required this.position,
      required this.speed,
      required this.theme,
      required this.pill,
      this.radius = 24})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
      final rect = NavigatorPillLayout.forPose(
          position: position,
          speed: speed,
          trackWidth: constraints.maxWidth,
          trackHeight: constraints.maxHeight,
          theme: theme);
      return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned(
                left: rect.left,
                top: rect.top,
                width: rect.width,
                height: rect.height,
                child: pill),
          ]));
    });
  }
}

/// 底栏「液体」惯性模型：位置单位是「第几项」，1.0 即一个底栏项宽。
///
/// 关键点：不在每个拖动事件里重开一次弹簧，而是把同一个二阶弹簧连续积分。
/// 手指只移动平衡点，胶囊带着自己的速度追过去，所以拖动中是「随拖随到」而不是
/// 拖完才响应；手停下时阻尼让胶囊顺势滑过一点再被拉回。松手后改用回弹弹簧
/// （刚度/阻尼/拉伸仍是 ThemeProvider 的 nav* 参数，实时生效）。
class NavigatorLiquidPhysics {
  /// 底栏项数（本 App 固定 3）。
  final int pages;

  /// 当前胶囊位置（可位于项与项之间；拖出首/末项时进入橡皮筋区）。
  double position;

  /// 当前胶囊速度，单位：项/秒。
  double velocity = 0;

  /// 松手后要吸附到的项。
  int target;

  /// 手指按下时的胶囊位置，以及相对按下的累计移动（项）。
  double _dragAnchor = 0;
  double _dragOffset = 0;

  /// 拖动时弹簧的平衡点（橡皮筋阻尼后的位置），以及上帧的平衡点。
  double _goal = 0;
  double _goalAtLastTick = 0;

  /// 手指速度的平滑估计（项/秒），拖动时作为阻尼项的参考速度。
  double _goalVelocity = 0;

  /// 是否正在被手指拖动。
  bool dragging = false;

  NavigatorLiquidPhysics({this.position = 0, this.pages = 3})
      : target = position.round().clamp(0, pages - 1);

  /// 拖动中：手指相对按下的累计位移（项）。
  double get dragOffset => _dragOffset;

  /// 拖动中：未经阻尼的手指目标位置（可越界）。
  double get rawPosition => _dragAnchor + _dragOffset;

  /// 手指速度估计的平滑时间常数（秒）。
  static const double _velocitySmoothSeconds = 0.045;

  /// 积分步长上限：参数允许到刚度 1200/阻尼 2，小步长保证整个范围都稳定。
  static const double _maxStep = 0.002;

  /// 单帧时间上限（例如刚恢复前台时的巨大间隔不补跑）。
  static const double _maxFrame = 0.05;

  static const double _positionTolerance = 0.0005;
  static const double _velocityTolerance = 0.012;

  /// 当前是否已经静止（不需要再调度帧）。
  bool get isSettled {
    if (dragging) return false;
    final t = target.toDouble();
    return (position - t).abs() < _positionTolerance &&
        velocity.abs() < _velocityTolerance;
  }

  /// 是否正处在点击切页的定时滑动中。
  bool get isSliding => _sliding;

  /// 开始拖动：清掉上一次回弹的残余速度，保留胶囊当前所在位置，按下瞬间不跳。
  /// [from] 传页面当前实际位置（点击切页动画播到一半又被抓住时，胶囊回到页面所在处）。
  void beginDrag({double? from}) {
    _sliding = false;
    if (from != null) {
      position = from.clamp(0.0, (pages - 1).toDouble()).toDouble();
    }
    dragging = true;
    velocity = 0;
    _dragAnchor = position;
    _dragOffset = 0;
    _goal = position;
    _goalAtLastTick = position;
    _goalVelocity = 0;
  }

  /// 拖动更新：只移动弹簧平衡点，不让胶囊瞬移。
  void dragBy(double dxInItems, ThemeProvider theme) {
    if (!dragging) return;
    _dragOffset += dxInItems;
    _goal = rubber(rawPosition, theme);
  }

  /// 拖出首/末项时的橡皮筋阻尼：越界越多越难拖，最大越界量 < 1/r。
  double rubber(double raw, ThemeProvider theme) {
    final top = (pages - 1).toDouble();
    if (raw < 0) return -_band(-raw, theme);
    if (raw > top) return top + _band(raw - top, theme);
    return raw;
  }

  double _band(double over, ThemeProvider theme) {
    if (over <= 0) return 0;
    final r = theme.navRubber;
    // 阻尼调到 0 时不做橡皮筋（越界位移线性），保证滑杆最小值也有确定含义。
    if (r <= 0) return over;
    return over / (1 + over * r);
  }

  /// 松手目标：手指落点附近最近的一项（自动吸附），甩动只按「手指还会往前
  /// 走一小段」做很短的前瞻，不额外借整半格。
  ///
  /// 之前的写法是「只要速度 > 1.2 项/秒就加半格」，结果手指明明均匀拖到
  /// 下一项、松手时还在动，也会再往前跳一项。这里改成按手指速度前瞻
  /// [_releaseProjectionSeconds] 秒再取最近项：轻快一甩能越过中线进到下一项，
  /// 但正常拖到某一项上松手就停在那项，不会跳过它。
  /// 看手指（rawPosition）而不是胶囊：胶囊可能略微过冲，但意图由手指落点决定。
  int targetForRelease(double velocityInItemsPerSecond, {double? from}) {
    final pos = (from ?? rawPosition) +
        (velocityInItemsPerSecond * _releaseProjectionSeconds)
            .clamp(-_maxReleaseProjection, _maxReleaseProjection);
    // 原来的语义是四舍五入；用 floor(x+0.5) 对负数也对称。
    return (pos + 0.5).floor().clamp(0, pages - 1).toInt();
  }

  /// 松手时按手指速度前瞻的时间（秒）。手感要更「甩」就调大，要更贴近
  /// 手指停的位置就调小；0 = 完全按手指当前落点四舍五入。
  static const double _releaseProjectionSeconds = 0.10;

  /// 前瞻最多只多走这么多（项）：手机上一甩速度能到每秒十几项，不封顶的话
  /// 0.8 项的轻甩会直接跳过中间页。封顶后最多只可能比手指当前落点前进一项。
  static const double _maxReleaseProjection = 0.45;

  /// 松手：锁定吸附目标并切到回弹弹簧；速度保留，由已配置的回弹参数决定冲过头多少。
  void release(int to) {
    dragging = false;
    target = to.clamp(0, pages - 1).toInt();
    _goal = target.toDouble();
    _goalAtLastTick = _goal;
    _goalVelocity = 0;
  }

  /// 直接对齐到某一项，同时结束未完成的点击动画和手势。
  void snapTo(int to) {
    _sliding = false;
    dragging = false;
    target = to.clamp(0, pages - 1).toInt();
    position = target.toDouble();
    velocity = 0;
    _goal = position;
    _goalAtLastTick = position;
    _goalVelocity = 0;
  }

  /// 点击某一项：从当前位置/速度弹向目标项（不瞬移）。
  void springTo(int to) {
    dragging = false;
    _sliding = false;
    target = to.clamp(0, pages - 1).toInt();
    _goal = target.toDouble();
    _goalAtLastTick = _goal;
    _goalVelocity = 0;
  }

  // 点击切页用的定时滑动：与「滑动时长」参数一致，胶囊和页面走同一条曲线。
  bool _sliding = false;
  double _slideFrom = 0;
  double _slideTo = 0;
  double _slideDuration = 0;
  double _slideElapsed = 0;
  double _slidingVelocity = 0;

  /// 点击切页：按「滑动时长」从当前位置 easeOutCubic 滑到目标项。
  /// 这是定时位移（不是弹簧），只有拖动松手才走回弹弹簧。
  void slideTo(int to, ThemeProvider theme) {
    final dest = to.clamp(0, pages - 1).toInt();
    _goalVelocity = 0;
    dragging = false;
    target = dest;
    _slideDuration = theme.navSlideMs / 1000.0;
    if (_slideDuration <= 0.001) {
      snapTo(dest);
      _sliding = false;
      return;
    }
    _slideFrom = position;
    _slideTo = dest.toDouble();
    _slideElapsed = 0;
    _slidingVelocity = 0;
    _sliding = (dest.toDouble() - position).abs() > _positionTolerance;
    if (!_sliding) {
      snapTo(dest);
    }
  }

  /// 推进 [dtSeconds]，读取 [theme] 的当前参数。返回是否还需要下一帧。
  bool tick(double dtSeconds, ThemeProvider theme) {
    if (!(dtSeconds > 0)) return _sliding || dragging || !isSettled;
    final dt = dtSeconds > _maxFrame ? _maxFrame : dtSeconds;
    if (_sliding) {
      final before = position;
      _slideElapsed += dt;
      final u = (_slideElapsed / _slideDuration).clamp(0.0, 1.0).toDouble();
      // 与先前页面切换同一曲线：easeOutCubic。
      final e = 1 - math.pow(1 - u, 3).toDouble();
      position = _slideFrom + (_slideTo - _slideFrom) * e;
      _slidingVelocity = (position - before) / dt;
      velocity = _slidingVelocity;
      // 时钟按毫秒累加，100ms 可能累成 0.0999999999；给一个极小容差，避免多跑一帧。
      if (_slideElapsed >= _slideDuration - 1e-6) {
        position = _slideTo;
        _sliding = false;
        _slidingVelocity = 0;
        velocity = 0;
        return false;
      }
      return true;
    }
    if (dragging) {
      // 手指速度：平衡点的逐帧位移，再做一阶平滑，单帧抖动不会直接顶到胶囊。
      final instant = (_goal - _goalAtLastTick) / dt;
      _goalAtLastTick = _goal;
      final a = 1 - math.exp(-dt / _velocitySmoothSeconds);
      _goalVelocity += (instant - _goalVelocity) * a;
      final k = theme.navFollowStiffness;
      final c = theme.navFollowDamping;
      final goal = _goal;
      // 胶囊追平衡点，阻尼作用在「胶囊相对手指」的速度上：
      // 手匀速拖时参考速度≈手指速度，胶囊只落后很小一段，是「随拖随到」；
      // 手停下时 instant=0，参考速度按 _velocitySmoothSeconds 衰减，胶囊顺势前滑一点再被拉回。
      _integrate(
          dt,
          (x, v, elapsed) => k * (goal - x) + c * (_goalVelocity - v));
      return true;
    }
    final k = theme.navReleaseStiffness;
    final c = theme.navReleaseDamping;
    final t = target.toDouble();
    _integrate(dt, (x, v, elapsed) => -k * (x - t) - c * v);
    if (isSettled) {
      position = t;
      velocity = 0;
      _goal = t;
      _goalAtLastTick = t;
      _goalVelocity = 0;
      return false;
    }
    return true;
  }

  /// 半隐式欧拉 + 固定小步长；兼容刚度 100–1200、阻尼 2–80 的整个滑杆范围。
  void _integrate(double dt, double Function(double x, double v, double elapsed) acceleration) {
    final steps = math.max(1, (dt / _maxStep).ceil());
    final h = dt / steps;
    for (var i = 0; i < steps; i++) {
      final a = acceleration(position, velocity, i * h);
      velocity += a * h;
      position += velocity * h;
    }
  }

  /// 胶囊随速度拉伸后的横向缩放：1 = 不变。速度越快越扁（液体拉伸）。
  double stretchFor(double speedInItemsPerSecond, ThemeProvider theme) {
    return stretchForSpeed(speedInItemsPerSecond, theme);
  }

  /// 与实例无关的拉伸系数：绘制几何与物理模型共用同一套封顶规则。
  static double stretchForSpeed(
      double speedInItemsPerSecond, ThemeProvider theme) {
    final s = theme.navStretch;
    if (s <= 0) return 1;
    return 1 + (speedInItemsPerSecond * s).clamp(0.0, 0.32).toDouble();
  }

  /// 胶囊对齐值：Align 的 x 从 -1（首项）到 1（末项），这里是「位置 - 1」。
  double get alignFraction => position - 1.0;
}

/// 给 PageView 用的物理：位置由 [FlyNavigatorPageState] 每帧用同一根液体弹簧
/// 通过 jumpTo 交给它，页面自己不识别拖动、也不做整页吸附，避免把胶囊的
/// 欠阻尼回弹再拉成「半路停住」。所以这里直接关闭用户滚动并返回空模拟。
class LiquidPagePhysics extends ScrollPhysics {
  const LiquidPagePhysics({ScrollPhysics? parent}) : super(parent: parent);

  @override
  LiquidPagePhysics applyTo(ScrollPhysics? ancestor) =>
      LiquidPagePhysics(parent: buildParent(ancestor));

  @override
  bool get allowUserScrolling => false;

  @override
  Simulation? createBallisticSimulation(
          ScrollMetrics position, double velocity) =>
      null;
}

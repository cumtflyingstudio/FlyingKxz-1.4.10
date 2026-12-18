import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/ui/theme.dart';
import 'package:flying_kxz/ui/navigator_liquid.dart';

/// 模拟真实帧率：每帧手指移动 [dxPerFrame] 项（dx=0 表示手停住），
/// 每帧调用一次 tick；[theme] 的 nav* 参数决定弹簧。
void _frames(NavigatorLiquidPhysics physics, ThemeProvider theme, int frames,
    {double dxPerFrame = 0, double dt = 1 / 60}) {
  for (var i = 0; i < frames; i++) {
    if (physics.dragging && dxPerFrame != 0) physics.dragBy(dxPerFrame, theme);
    physics.tick(dt, theme);
  }
}

class _MotionTheme extends ThemeProvider {
  @override
  double navFollowStiffness = 100;
  @override
  double navFollowDamping = 50;
  @override
  double navReleaseStiffness = 800;
  @override
  double navReleaseDamping = 40.4;
  @override
  double navStretch = 0.045;
  @override
  double navRubber = 2.44;
  @override
  double navSlideMs = 215;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MotionTheme theme;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Prefs.prefs = await SharedPreferences.getInstance();
    ThemeProvider.init();
    theme = _MotionTheme();
  });

  group('拖动跟手', () {
    test('匀速拖 1 项 / 0.4 秒：拖动过程中胶囊紧跟手指，不是松手后才追', () {
      final p = NavigatorLiquidPhysics();
      p.beginDrag();
      // 24 帧 × 1/24 项 = 1 项。
      var maxLag = 0.0;
      for (var i = 0; i < 24; i++) {
        p.dragBy(1 / 24, theme);
        p.tick(1 / 60, theme);
        final finger = p.rawPosition;
        final lag = finger - p.position;
        if (lag > maxLag) maxLag = lag;
        if (i == 3) {
          // 才拖了 4 帧（1/6 项，约 70ms），胶囊必须已经开始跟，不能纹丝不动。
          expect(p.position, greaterThan(0.02));
        }
        if (i == 11) {
          // 拖到一半时胶囊已在手指附近（误差 < 1/10 个项宽）。
          expect((p.position - finger).abs(), lessThan(0.12));
          expect(p.velocity, greaterThan(1.0));
        }
      }
      // 默认跟手刚度 100 / 阻尼 50（用户截图拍板）：整个拖动中最多只落后
      // < 0.12 项（约一个图标的可见范围）。
      expect(maxLag, lessThan(0.12));
      // 松手瞬间胶囊已有速度（不是每次都从 0 开始）。
      expect(p.velocity.abs(), greaterThan(1.5));
      expect(p.position, greaterThan(0.85));
    });

    test('手指停下不动：胶囊会被拉回平衡点并停住', () {
      final p = NavigatorLiquidPhysics();
      p.beginDrag();
      _frames(p, theme, 12, dxPerFrame: 0.05);
      expect(p.dragging, true);
      final goal = p.rawPosition;
      _frames(p, theme, 90); // 1.5 秒不动
      expect((p.position - goal).abs(), lessThan(0.01));
      expect(p.velocity.abs(), lessThan(0.1));
      // 手还按着时拖动继续有效：停一会儿再拖也没丢状态。
      p.dragBy(0.1, theme);
      p.tick(1 / 60, theme);
      expect(p.dragging, true);
    });

    test('拖出右端/左端：橡皮筋阻尼，越界越多越难，且松手目标不会越界', () {
      final p = NavigatorLiquidPhysics(position: 2);
      p.beginDrag();
      for (var i = 0; i < 60; i++) {
        p.dragBy(1 / 30, theme); // 试图拖出 2 项
        p.tick(1 / 60, theme);
      }
      // 手指在「第 4 项」处，胶囊越界被橡皮筋压到 2 + 1/r 以内。
      expect(p.rawPosition, greaterThan(3.5));
      expect(p.position, lessThan(2 + 1 / theme.navRubber + 0.02));
      expect(p.position, greaterThan(2.0));
      expect(p.targetForRelease(0), 2);
      p.release(p.targetForRelease(5));
      var active = true;
      for (var i = 0; i < 400 && active; i++) {
        active = p.tick(1 / 60, theme);
      }
      expect(active, false);
      expect(p.position, 2.0);

      final q = NavigatorLiquidPhysics();
      q.beginDrag();
      _frames(q, theme, 60, dxPerFrame: -1 / 30);
      expect(q.rawPosition, lessThan(-1.0));
      expect(q.position, greaterThan(-1 / theme.navRubber - 0.02));
      expect(q.targetForRelease(-8), 0);
    });

    test('橡皮筋阻尼参数为 0 时退化为线性，不出现除以零', () {
      theme.navRubber = 0;
      final p = NavigatorLiquidPhysics(position: 2);
      p.beginDrag();
      p.dragBy(1.0, theme);
      expect(p.rawPosition, closeTo(3.0, 1e-9));
      // 直接调用 rubber 也成立
      expect(p.rubber(3.0, theme), 3.0);
    });
  });

  group('松手回弹与落点', () {
    test('松手后保留速度：回弹弹簧冲过目标再回正，最后精确停在目标页', () {
      final p = NavigatorLiquidPhysics();
      p.beginDrag();
      _frames(p, theme, 24, dxPerFrame: 1 / 24); // 1 项 / 0.4 秒
      printOnFailure('release velocity = ${p.velocity}');
      expect(p.velocity, greaterThan(1.2));
      // 手指正好拖到下一项（1.0）并带着正常速度松手：自动吸附到 1，不会跳过它去 2。
      expect(p.rawPosition, closeTo(1.0, 1e-9));
      final target = p.targetForRelease(p.velocity);
      expect(target, 1);
      p.release(target);
      var maxBeyond = 0.0;
      var active = true;
      var frames = 0;
      while (active && frames < 600) {
        active = p.tick(1 / 60, theme);
        frames++;
        final beyond = p.position - target;
        if (beyond > maxBeyond) maxBeyond = beyond;
        expect(p.position.isFinite, true);
      }
      expect(active, false);
      expect(frames, lessThan(240)); // 必须在几秒内收敛
      expect(p.position, target.toDouble());
      expect(p.velocity.abs(), lessThan(0.02));
      // 默认回弹刚度 800 / 阻尼 40.4 仍是欠阻尼（阻尼比约 0.71），会冲过目标
      // 一点再回正（约 0.013 项宽，屏幕上约 2px），不是单向硬吸附。
      expect(maxBeyond, greaterThan(0.008));
    });

    test('慢拖 1 项后停住再松手：目标取四舍五入最近项，不额外借半格', () {
      final p = NavigatorLiquidPhysics();
      p.beginDrag();
      // 拖 1.1 项，然后停住 0.3 秒（手速归零）。
      _frames(p, theme, 66, dxPerFrame: 1.1 / 66);
      _frames(p, theme, 18);
      final target = p.targetForRelease(0);
      expect(target, 1);
      p.release(target);
      var active = true;
      for (var i = 0; i < 600 && active; i++) {
        active = p.tick(1 / 60, theme);
      }
      expect(p.position, 1.0);
    });

    test('落在当前页附近轻拖（0.3 项）松手：弹回原页，不会停在半路', () {
      final p = NavigatorLiquidPhysics(position: 1);
      p.beginDrag();
      _frames(p, theme, 30, dxPerFrame: 0.3 / 30);
      expect(p.targetForRelease(0), 1);
      p.release(p.targetForRelease(0));
      var minPos = 1.0;
      var maxPos = 1.0;
      var active = true;
      for (var i = 0; i < 600 && active; i++) {
        active = p.tick(1 / 60, theme);
        if (p.position < minPos) minPos = p.position;
        if (p.position > maxPos) maxPos = p.position;
      }
      expect(active, false);
      expect(p.position, 1.0);
      // 欠阻尼回拉：先被拉到目标左侧一点再回来，不会单向硬归位。
      expect(minPos, lessThan(0.99));
    });

    test('自动吸附：按手指落点最近项，甩动只做很短的前瞻，不多借整格', () {
      final f = NavigatorLiquidPhysics();
      f.beginDrag();
      _frames(f, theme, 6, dxPerFrame: 0.05); // raw=0.3 项
      // 拖到 0.3 项：慢慢松手（或手已停）回主页；快速一甩则进到 1。
      expect(f.targetForRelease(1.21), 0);
      expect(f.targetForRelease(3.0), 1);
      expect(f.targetForRelease(0), 0);
      expect(f.targetForRelease(-5), 0); // 首项向左甩仍吸附 0
      f.release(0);
      for (var i = 0; i < 600; i++) {
        if (!f.tick(1 / 60, theme)) break;
      }
      expect(f.position, 0.0);

      // 手指已经拖到 1.0 项：再快也只吸附 1，不多借。
      final g = NavigatorLiquidPhysics();
      g.beginDrag();
      _frames(g, theme, 20, dxPerFrame: 0.05); // raw=1.0
      for (final v in [1.3, 3.0, 4.0]) {
        expect(g.targetForRelease(v), 1, reason: 'v=$v');
      }
      // 速度再大也不会从 1.0 项跳过 2 去 3（只有 3 页，这里验证不越界也不多跳）。
      // 0.1 秒的前瞻封顶 0.45 项：1.0+0.45 < 1.5，仍吸附 1。
      expect(g.targetForRelease(6.6), 1);
      expect(g.targetForRelease(100.0), 1);

      // 轻甩 0.8 项（手指停在 0.8 项，速度十几项/秒）只进到相邻的 1，不跳过它。
      final lightFling = NavigatorLiquidPhysics();
      lightFling.beginDrag();
      _frames(lightFling, theme, 9, dxPerFrame: 0.8 / 9);
      expect(lightFling.rawPosition, closeTo(0.8, 1e-9));
      expect(lightFling.targetForRelease(8.0), 1);
      expect(lightFling.targetForRelease(30.0), 1);

      // 从 发现 向右快速拖过 1 项的落点：可前进到 2。
      final fromMiddle = NavigatorLiquidPhysics(position: 1);
      fromMiddle.beginDrag();
      _frames(fromMiddle, theme, 14, dxPerFrame: 0.8 / 14); // raw=1.8
      expect(fromMiddle.targetForRelease(8.0), 2);
      expect(fromMiddle.targetForRelease(0), 2);

      // 落点刚过中线时，快慢会决定是留在前一项还是进到后一项。
      final mid = NavigatorLiquidPhysics();
      mid.beginDrag();
      _frames(mid, theme, 11, dxPerFrame: 0.05); // raw=0.55
      expect(mid.targetForRelease(0), 1);
      expect(mid.targetForRelease(-4.0), 0);
    });

    test('physics 不会把非法目标页放出去', () {
      final p = NavigatorLiquidPhysics();
      p.release(9);
      expect(p.target, 2);
      p.release(-3);
      expect(p.target, 0);
      p.springTo(99);
      expect(p.target, 2);
    });
  });

  group('参数实时生效', () {
    test('跟手刚度/阻尼：调高刚度后同样的拖动 lag 更小；改值后同一实例立即按新参数算', () {
      List<double> lagProfile() {
        final p = NavigatorLiquidPhysics();
        p.beginDrag();
        final lags = <double>[];
        for (var i = 0; i < 24; i++) {
          p.dragBy(1 / 24, theme);
          p.tick(1 / 60, theme);
          lags.add(p.rawPosition - p.position);
        }
        return lags;
      }

      final soft = lagProfile();
      theme.navFollowStiffness = 1200;
      theme.navFollowDamping = 60;
      final stiff = lagProfile();
      expect(stiff[10], lessThan(soft[10]));
      expect(stiff.reduce((a, b) => a > b ? a : b),
          lessThan(soft.reduce((a, b) => a > b ? a : b)));
    });

    test('回弹刚度/阻尼：改大阻尼后过冲幅度明显变小', () {
      double overshoot() {
        final p = NavigatorLiquidPhysics();
        p.beginDrag();
        _frames(p, theme, 24, dxPerFrame: 1 / 24);
        p.release(2);
        var maxBeyond = 0.0;
        for (var i = 0; i < 600; i++) {
          final active = p.tick(1 / 60, theme);
          if (p.position - 2 > maxBeyond) maxBeyond = p.position - 2;
          if (!active) break;
        }
        expect(p.position, 2.0);
        return maxBeyond;
      }

      final bouncy = overshoot();
      expect(bouncy, greaterThan(0.01));
      theme.navReleaseStiffness = 800;
      theme.navReleaseDamping = 60;
      final firm = overshoot();
      expect(firm, lessThan(bouncy));
    });

    test('极端参数组合也稳定收敛，不出现 NaN/无穷或飞出去', () {
      for (final combo in [
        [100.0, 5.0, 50.0, 2.0],
        [1200.0, 2.0, 800.0, 2.0],
        [1200.0, 80.0, 800.0, 60.0],
        [100.0, 80.0, 50.0, 60.0],
      ]) {
        theme.navFollowStiffness = combo[0];
        theme.navFollowDamping = combo[1];
        theme.navReleaseStiffness = combo[2];
        theme.navReleaseDamping = combo[3];
        final p = NavigatorLiquidPhysics();
        p.beginDrag();
        _frames(p, theme, 20, dxPerFrame: 0.06);
        expect(p.position.isFinite, true, reason: '$combo');
        // 低刚度低阻尼时胶囊会围着平衡点多晃几下，但绝不能数值发散。
        expect(p.position.abs(), lessThan(5.0), reason: '$combo');
        p.release(p.targetForRelease(4));
        var active = true;
        var frames = 0;
        while (active && frames < 3000) {
          active = p.tick(1 / 60, theme);
          frames++;
          expect(p.position.isFinite, true, reason: '$combo');
          expect(p.position.abs(), lessThan(5.0), reason: '$combo');
        }
        expect(active, false, reason: '$combo 应在 50 秒内收敛');
        expect(p.position, p.target.toDouble(), reason: '$combo');
        expect(p.velocity.abs(), lessThan(0.02), reason: '$combo');
      }
    });

    test('拉伸强度：速度越快胶囊拉得越长，0 则完全不拉伸，且有 1.32 封顶', () {
      expect(theme.navStretch, 0.045);
      expect(theme.navStretch, closeTo(0.045, 1e-9));
      final p = NavigatorLiquidPhysics();
      expect(p.stretchFor(0, theme), 1.0);
      expect(p.stretchFor(2, theme), closeTo(1.09, 1e-9));
      expect(p.stretchFor(100, theme), closeTo(1.32, 1e-9));
      theme.navStretch = 0.1;
      expect(p.stretchFor(2, theme), closeTo(1.2, 1e-9));
      theme.navStretch = 0;
      expect(p.stretchFor(50, theme), 1.0);
    });

    test('滑动时长：点击切页是定时 easeOutCubic，胶囊和页面位置同源', () {
      theme.navSlideMs = 320;
      final p = NavigatorLiquidPhysics();
      p.springTo(0);
      _frames(p, theme, 5);
      expect(p.position, 0.0);
      expect(p.isSettled, true);

      p.slideTo(2, theme);
      // 第 0 帧 dt=0 不前进。
      expect(p.tick(0, theme), true);
      expect(p.position, 0.0);
      // 推进到一半（160ms，每次 1ms）：easeOutCubic(0.5)=0.875，位置应到 2×0.875=1.75。
      for (var i = 0; i < 160; i++) {
        expect(p.tick(1 / 1000, theme), true);
      }
      expect(p.position, closeTo(1.75, 0.02));
      // 再推 0.2s 一定已经到终点并停下。
      var active = true;
      for (var i = 0; i < 30; i++) {
        active = p.tick(1 / 120, theme);
      }
      expect(active, false);
      expect(p.position, 2.0);
      expect(p.velocity, 0.0);

      // 时长参数实时变：改短后新一次点击在更短时间内到位。
      theme.navSlideMs = 100;
      p.slideTo(0, theme);
      for (var i = 0; i < 12; i++) {
        active = p.tick(1 / 120, theme);
      }
      expect(active, false);
      expect(p.position, 0.0);
    });

    test('点击动画中途被手指抓住：从当前位置继续拖，不跳回已选中的项', () {
      theme.navSlideMs = 320;
      final p = NavigatorLiquidPhysics();
      p.slideTo(2, theme);
      for (var i = 0; i < 16; i++) {
        p.tick(1 / 120, theme); // 滑到 1.75 左右
      }
      final atGrab = p.position;
      expect(atGrab, greaterThan(1.0));
      p.beginDrag();
      expect(p.position, atGrab);
      p.dragBy(-0.1, theme);
      p.tick(1 / 60, theme);
      expect(p.position, lessThan(atGrab));
      expect(p.rawPosition, lessThan(atGrab));
    });
  });

  group('生命周期与对齐', () {
    test('snapTo 直接对齐并清掉速度，无需帧循环', () {
      final p = NavigatorLiquidPhysics(position: 1.6);
      p.velocity = 5;
      p.snapTo(0);
      expect(p.position, 0.0);
      expect(p.velocity, 0);
      expect(p.isSettled, true);
      expect(p.alignFraction, -1.0);
    });

    test('点击另一页调用 slideTo 时若滑块目标与当前已一致则直接对齐；tick(0) 不报错', () {
      final p = NavigatorLiquidPhysics(position: 1);
      p.dragging = true;
      expect(p.tick(0, theme), true);
      p.slideTo(1, theme);
      expect(p.dragging, false);
      expect(p.position, 1.0);
      // 大间隔（后台回来）必须被截断，不能一帧把几步都弹出去。
      p.beginDrag();
      _frames(p, theme, 6, dxPerFrame: 0.05);
      p.release(1);
      final before = p.position;
      p.tick(10.0, theme); // 模拟卡了 10 秒的一帧
      expect(p.position.isFinite, true);
      expect((p.position - before).abs(), lessThan(0.2));
    });

    test('LiquidPagePhysics 关闭用户拖动且不做自动整页吸附', () {
      const physics = LiquidPagePhysics();
      expect(physics.allowUserScrolling, false);
      expect(physics.applyTo(const BouncingScrollPhysics()),
          isA<LiquidPagePhysics>());
    });
  });

  group('个性化参数', () {
    test('玻璃和底栏惯性忽略旧设置', () async {
      await Prefs.prefs!.setDouble('glass.navSlideMs', 800);
      final theme = ThemeProvider();
      expect(theme.glassBlur, 3.0);
      expect(theme.glassRimWidth, 0.0);
      expect(theme.glassRimAlpha, 0.38);
      expect(theme.glassHalo, 0.0);
      expect(theme.glassHaloSize, 50.0);
      expect(theme.glassWash, closeTo(0.15, 1e-9));
      expect(theme.glassShadow, 1.0);
      expect(theme.cardOpacity, 1.0);
      expect(theme.cardShine, 0.0);
      expect(theme.cardShade, 0.0);
      expect(theme.cardBorder, 0.0);
      expect(theme.navFollowStiffness, 100.0);
      expect(theme.navFollowDamping, 50.0);
      expect(theme.navReleaseStiffness, 465.0);
      expect(theme.navReleaseDamping, closeTo(54.0, 1e-9));
      expect(theme.navStretch, closeTo(0.045, 1e-9));
      expect(theme.navRubber, closeTo(2.44, 1e-9));
      expect(theme.navSlideMs, 315.0);
    });

    test('欠阻尼回弹 800/40.4 轻微过冲并精确停稳；测试时长 215ms 生效', () {
      final p = NavigatorLiquidPhysics();
      p.beginDrag();
      _frames(p, theme, 24, dxPerFrame: 1 / 24);
      expect(p.targetForRelease(p.velocity), 1);
      p.release(1);
      var maxBeyond = 0.0;
      var active = true;
      var frames = 0;
      while (active && frames < 600) {
        active = p.tick(1 / 60, theme);
        frames++;
        if (p.position - 1 > maxBeyond) maxBeyond = p.position - 1;
      }
      expect(active, false);
      expect(p.position, 1.0);
      expect(maxBeyond, greaterThan(0.008));
      expect(maxBeyond, lessThan(0.03));
      // 默认回弹比旧默认（200/14）收敛更快：不到 0.5 秒。
      expect(frames, lessThan(30));

      p.slideTo(2, theme);
      expect(p.tick(0, theme), true);
      for (var i = 0; i < 107; i++) {
        p.tick(1 / 1000, theme); // 107.5ms = 215ms 的一半
      }
      // easeOutCubic(0.5)=0.875 → 1 + 0.875 = 1.875。
      expect(p.position, closeTo(1.875, 0.03));
      for (var i = 0; i < 120; i++) {
        p.tick(1 / 1000, theme);
      }
      expect(p.position, 2.0);
      expect(p.isSettled, true);
    });
  });

  group('胶囊挤压不越界（不穿模）', () {
    NavigatorPillRect rectAt(double position, double speed,
        {double width = 300, double height = 40}) {
      return NavigatorPillLayout.forPose(
          position: position,
          speed: speed,
          trackWidth: width,
          trackHeight: height,
          theme: theme);
    }

    void expectInside(NavigatorPillRect r,
        {double width = 300, double height = 40}) {
      expect(r.left.isFinite, true);
      expect(r.top.isFinite, true);
      expect(r.width.isFinite, true);
      expect(r.height.isFinite, true);
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(width + 1e-9));
      expect(r.bottom, lessThanOrEqualTo(height + 1e-9));
      expect(r.width, greaterThanOrEqualTo(0));
      expect(r.height, greaterThanOrEqualTo(0));
    }

    test('静止时三等分，每格 100 宽、满高，左右贴边不超出', () {
      final l = rectAt(0, 0);
      expect(l.left, 0);
      expect(l.width, closeTo(100, 1e-9));
      expect(l.height, 40);
      expect(l.top, 0);
      final m = rectAt(1, 0);
      expect(m.left, closeTo(100, 1e-9));
      expect(m.width, closeTo(100, 1e-9));
      final r = rectAt(2, 0);
      expect(r.left, closeTo(200, 1e-9));
      expect(r.right, closeTo(300, 1e-9));
    });

    test('轨道内：中间项速度拉伸仍是变长变细、左右对称；靠近墙边拉伸平滑淡出', () {
      // 中间项位置 1、速度 5：拉伸 1.225 → 宽 122.5、高 40/1.225，中心 150 不漂移。
      final mid = rectAt(1, 5);
      expect(mid.width, closeTo(122.5, 1e-9));
      expect(mid.left, closeTo(150 - 61.25, 1e-9));
      expect(mid.right, closeTo(150 + 61.25, 1e-9));
      expect(mid.height, closeTo(40 / 1.225, 1e-9));
      expect(mid.top + mid.height / 2, closeTo(20, 1e-9));

      // 贴墙（位置 0 或 2）：无论速度多大都回到标准大小（拉伸淡出为 0）。
      for (final v in [0.0, 1.0, 5.0, 1000.0]) {
        final l = rectAt(0, v);
        expect(l.left, 0);
        expect(l.width, closeTo(100, 1e-9));
        expect(l.height, closeTo(40, 1e-9));
        final r = rectAt(2, v);
        expect(r.right, closeTo(300, 1e-9));
        expect(r.width, closeTo(100, 1e-9));
        expect(r.height, closeTo(40, 1e-9));
      }
      // 靠墙 0.125 项（半程）：拉伸只保留一半。速度 5 → 1 + 0.225×0.5 = 1.1125。
      final half = rectAt(0.125, 5);
      expect(half.width, closeTo(111.25, 1e-9));
      // 中心在 (0.125+0.5)×100=62.5，宽 111.25 → left=6.875，仍夹在轨道内。
      expect(half.left, closeTo(6.875, 1e-9));
      expectInside(half);
      // 靠近右墙同理。
      final halfR = rectAt(1.875, 5);
      expect(halfR.width, closeTo(111.25, 1e-9));
      // 中心 237.5，宽 111.25 → right=293.125，仍在轨道内。
      expect(halfR.right, closeTo(293.125, 1e-9));
      expectInside(halfR);
    });

    test('越界往左拉：像被墙压住一样只缩短长度、保持满高，左端固定不动', () {
      final rest = rectAt(0, 0);
      expect(rest.width, closeTo(100, 1e-9));
      expect(rest.height, closeTo(40, 1e-9));
      var lastWidth = rest.width;
      for (final over in [0.02, 0.05, 0.1, 0.2, 0.3, 0.4]) {
        for (final speed in [0.0, 0.5, 5.0, 20.0, 1e6]) {
          final r = rectAt(-over, speed);
          // 长度缩短（严格小于上一档、小于标准宽度）。
          expect(r.width, lessThan(lastWidth));
          expect(r.width, lessThan(100));
          // 保持满高，不再像中段那样变细。
          expect(r.height, closeTo(40, 1e-9));
          expect(r.top, 0);
          // 左墙为锚：left 恒为 0，right 就是缩短后的长度。
          expect(r.left, 0);
          expect(r.right, closeTo(r.width, 1e-9));
          // 越界后的长度与速度无关（手停、手抖、快拉都一样），不会因速度变化抽搐。
          expect(r.width, closeTo(rectAt(-over, 0).width, 1e-9));
          expectInside(r);
        }
        lastWidth = rectAt(-over, 0).width;
      }
    });

    test('越界往右拉：右端固定不动，只从右墙往左缩短，保持满高', () {
      var lastWidth = 100.0;
      for (final over in [0.02, 0.05, 0.1, 0.2, 0.3, 0.4]) {
        for (final speed in [0.0, 5.0, 1e6]) {
          final r = rectAt(2 + over, speed);
          expect(r.width, lessThan(lastWidth));
          expect(r.height, closeTo(40, 1e-9));
          expect(r.right, closeTo(300, 1e-9));
          expect(r.left, closeTo(300 - r.width, 1e-9));
          expect(r.width, closeTo(rectAt(2 + over, 0).width, 1e-9));
          expectInside(r);
        }
        lastWidth = rectAt(2 + over, 0).width;
      }
    });

    test('跨过墙边时宽度连续，不出现一帧跳变；极端越界有最短长度封顶', () {
      // 墙内 0.001 项（速度 5 → 拉伸几乎全淡出）与墙外 0.001 项（压缩刚开始）差 < 0.2px。
      final inside = rectAt(0.001, 5);
      final outside = rectAt(-0.001, 5);
      expect((inside.width - outside.width).abs(), lessThan(0.2));
      // 橡皮筋默认最多越界约 1/2.44≈0.41 项 → 长度约缩到 61%。
      final rubberMax = rectAt(-1 / theme.navRubber, 10);
      expect(rubberMax.width, closeTo(100 * (1 - 0.95 / theme.navRubber), 0.05));
      expect(rubberMax.width, greaterThan(55));
      expect(rubberMax.height, closeTo(40, 1e-9));
      // 再极端的越界也只缩到基础宽度的 55%，不会缩成一条线或负数。
      for (final over in [0.5, 1.0, 3.0, 50.0, 1e9]) {
        final l = rectAt(-over, 1e6);
        expect(l.width, closeTo(55, 1e-9));
        expect(l.left, 0);
        expect(l.height, closeTo(40, 1e-9));
        expectInside(l);
        final r = rectAt(2 + over, 1e6);
        expect(r.width, closeTo(55, 1e-9));
        expect(r.right, closeTo(300, 1e-9));
        expect(r.height, closeTo(40, 1e-9));
        expectInside(r);
      }
    });

    test('极端位置/速度都夹在轨道内，不产生 NaN 或负尺寸', () {
      for (final pos in [-50.0, -3.0, -0.4, -1e-9, 0.0, 0.125, 0.5, 1.0, 1.875, 1.9999, 2.0, 2.0001, 2.4, 3.0, 50.0, 1e9]) {
        for (final speed in [0.0, 0.5, 5.0, 20.0, 1e6]) {
          final r = rectAt(pos, speed);
          expectInside(r);
          expect(r.width, lessThanOrEqualTo(300 + 1e-9));
          expect(r.height, lessThanOrEqualTo(40 + 1e-9));
        }
      }
    });

    test('拉伸滑杆调到最大：中段仍封顶 1.32；越界仍只缩短不拉伸', () {
      theme.navStretch = 0.15; // 滑杆最大值
      for (final speed in [1e3, 1e9, double.maxFinite]) {
        final r = rectAt(1, speed);
        expect(r.width, closeTo(132, 1e-6)); // 100 × 1.32
        expect(r.height, closeTo(40 / 1.32, 1e-6));
        expectInside(r);
      }
      // 越界：拉伸滑杆调到最大也仍按位置缩短、满高。
      final edge = rectAt(-0.2, 1e9);
      expect(edge.width, closeTo(100 * (1 - 0.2 * 0.95), 1e-9));
      expect(edge.height, closeTo(40, 1e-9));
      // 拉伸强度为 0：中段也不拉伸，静止尺寸。
      theme.navStretch = 0;
      final r = rectAt(1, 1e9);
      expect(r.width, closeTo(100, 1e-9));
      expect(r.height, closeTo(40, 1e-9));
      expectInside(r);
    });

    test('持续往左边缘外拉：整段拖动里胶囊长度只减不增，不因速度先升后降而回弹抽搐', () {
      // 用与 App 相同的默认参数模拟：从首页（位置 0）按住向左匀速拖 1.5 秒，
      // 越界后被橡皮筋拉住，再停手 0.6 秒。每帧用真实速度算拉伸后的矩形。
      final p = NavigatorLiquidPhysics();
      p.beginDrag();
      var lastWidth = rectAt(0, 0).width;
      var widthIncreases = 0;
      var sawBeyond = false;
      for (var i = 0; i < 126; i++) {
        final pulling = i < 90;
        if (pulling) p.dragBy(-1.2 / 60, theme); // 1.2 项/秒，一直往左拖出边界
        final active = p.tick(1 / 60, theme);
        expect(active, true);
        final r = rectAt(p.position, p.velocity.abs());
        expectInside(r);
        if (p.position < -0.02) {
          sawBeyond = true;
          // 手指还按着、持续往左拉时，越界后速度再大也不允许比上一帧更长。
          if (pulling && r.width > lastWidth + 1e-6) widthIncreases++;
          // 越界后始终满高。
          expect(r.height, closeTo(40, 1e-9));
        }
        lastWidth = r.width;
      }
      expect(sawBeyond, true);
      expect(widthIncreases, 0);
      // 手停住后胶囊只在橡皮筋平衡点附近做极小的回弹（默认参数下宽度变化 < 1px），
      // 不会像之前那样随速度先升后降来回伸缩。
      var minW = 100.0;
      var maxW = 0.0;
      for (var i = 0; i < 60; i++) {
        p.dragBy(0, theme);
        p.tick(1 / 60, theme);
        final w = rectAt(p.position, p.velocity.abs()).width;
        if (w < minW) minW = w;
        if (w > maxW) maxW = w;
      }
      expect(maxW - minW, lessThan(1.0));
      // 松手回弹目标仍是首页。
      expect(p.targetForRelease(p.velocity), 0);
    });

    test('超窄轨道、极小高度、0 尺寸不产生负宽/NaN', () {
      for (final w in [0.0, 1.0, 10.0, 48.0, 600.0]) {
        for (final h in [0.0, 1.0, 8.0, 40.0]) {
          final r = rectAt(0, 50, width: w, height: h);
          expect(r.left.isFinite && r.top.isFinite, true);
          expect(r.width.isFinite && r.height.isFinite, true);
          expect(r.width, greaterThanOrEqualTo(0));
          expect(r.height, greaterThanOrEqualTo(0));
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(w + 1e-9));
          expect(r.bottom, lessThanOrEqualTo(h + 1e-9));
        }
      }
      final zero = rectAt(0, 10, width: 0, height: 0);
      expect(zero.width, 0);
      expect(zero.height, 0);
    });

    testWidgets('NavigatorPillLayer：越界往左拉时 Positioned 贴左墙缩短、满高，并带圆角裁剪兜底', (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Center(
                  child: SizedBox(
                      width: 300,
                      height: 40,
                      child: NavigatorPillLayer(
                          position: -0.2,
                          speed: 5,
                          theme: theme,
                          pill: const ColoredBox(color: Colors.teal)))))));
      final positioned = tester.widget<Positioned>(find.byType(Positioned));
      expect(positioned.left, 0);
      expect(positioned.width, closeTo(81, 1e-9)); // 100 × (1 - 0.2×0.95)
      expect(positioned.top, 0);
      expect(positioned.height, closeTo(40, 1e-9));
      final clip = tester.widget<ClipRRect>(find.byType(ClipRRect));
      expect(clip.borderRadius, BorderRadius.circular(24));
      // 右墙：right 不超过 300。
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Center(
                  child: SizedBox(
                      width: 300,
                      height: 40,
                      child: NavigatorPillLayer(
                          position: 2.2,
                          speed: 5,
                          theme: theme,
                          pill: const ColoredBox(color: Colors.teal)))))));
      final p2 = tester.widget<Positioned>(find.byType(Positioned));
      expect(p2.left! + p2.width!, closeTo(300, 1e-9));
      expect(p2.left, closeTo(300 - 81, 1e-9));
      expect(p2.height, closeTo(40, 1e-9));
    });
  });
}

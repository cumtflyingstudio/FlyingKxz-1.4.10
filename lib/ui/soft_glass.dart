import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flying_kxz/ui/theme.dart';
import 'package:provider/provider.dart';

class MovingTab extends InheritedWidget {
  final ValueNotifier<bool> moving;
  const MovingTab({required this.moving, required Widget child})
      : super(child: child);
  @override
  bool updateShouldNotify(MovingTab oldWidget) => moving != oldWidget.moving;
}

/// HyperOS 4「柔光玻璃」配方（与网页复刻同一套）：
/// 1. 底色：保持原有 tint，只叠一层很淡的自上而下白色衰减（光源在上），不把底色刷白
/// 2. 背景：BackdropFilter 模糊
/// 3. 柔光：外圈白色漫射晕（不是黑边阴影）+ 1px 渐变高光描边
/// 4. 投影：极淡的接触阴影 + 两层大半径环境阴影
/// 只在大面积面板采样背景，文字和图标在模糊层之后绘制。
/// 各项强度由 ThemeProvider 的 glass* 参数实时控制（我的 → 个性化）。
class SoftGlass extends StatelessWidget {
  final Widget child;
  final BorderRadius radius;
  final Color tint;
  const SoftGlass(
      {Key? key, required this.child, required this.radius, required this.tint})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final g = Provider.of<ThemeProvider>(context);
    final wash = g.glassWash.clamp(0.0, 1.0);
    final moving = context.dependOnInheritedWidgetOfExactType<MovingTab>()
        ?.moving;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(
      isComplex: true,
      painter: _SoftHaloPainter(
          radius: radius,
          halo: g.glassHalo,
          haloSize: g.glassHaloSize,
          rimAlpha: g.glassRimAlpha,
          shadow: g.glassShadow),
      )))),
      ClipRRect(
          borderRadius: radius,
          child: _GlassSurface(
            moving: moving,
            sigma: g.glassBlur,
            child: Stack(children: [
              Positioned.fill(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: tint,
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withOpacity(wash),
                                Colors.white.withOpacity(wash * .26),
                                Colors.white.withOpacity(wash * .16),
                                Colors.white.withOpacity(wash * .68)
                              ],
                              stops: const [
                                0,
                                .3,
                                .6,
                                1
                              ])))),
              child,
              Positioned.fill(
                  child: IgnorePointer(
                      child: CustomPaint(
                          painter: _SoftRimPainter(
                              radius: radius,
                              width: g.glassRimWidth,
                              alpha: g.glassRimAlpha)))),
            ]),
          )),
    ]);
  }
}

class _GlassSurface extends StatelessWidget {
  final ValueNotifier<bool>? moving;
  final double sigma;
  final Widget child;
  const _GlassSurface({required this.moving, required this.sigma, required this.child});

  @override
  Widget build(BuildContext context) {
    if (moving == null) {
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: child,
      );
    }
    return ValueListenableBuilder<bool>(
      valueListenable: moving!,
      child: RepaintBoundary(child: child),
      builder: (_, active, content) =>
          _PanelFilter(sigma: active ? 0 : sigma, child: content!),
    );
  }
}

// 保持同一渲染节点和子树，滑动时直接绘制内容，跳过背景采样。
class _PanelFilter extends SingleChildRenderObjectWidget {
  final double sigma;
  const _PanelFilter({required this.sigma, required Widget child}) : super(child: child);

  @override
  _PanelRenderFilter createRenderObject(BuildContext context) => _PanelRenderFilter(sigma);

  @override
  void updateRenderObject(BuildContext context, _PanelRenderFilter renderObject) {
    renderObject.sigma = sigma;
  }
}

class _PanelRenderFilter extends RenderBackdropFilter {
  double _sigma;
  _PanelRenderFilter(this._sigma)
      : super(filter: ImageFilter.blur(sigmaX: _sigma, sigmaY: _sigma));

  set sigma(double value) {
    if (_sigma == value) return;
    _sigma = value;
    if (value > 0) filter = ImageFilter.blur(sigmaX: value, sigmaY: value);
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_sigma > 0) {
      super.paint(context, offset);
    } else if (child != null) {
      context.paintChild(child!, offset);
    }
  }
}

/// 外圈柔光与投影。必须裁掉卡片内部再画：BoxShadow 会把阴影填满整个圆角矩形，
/// 而卡片本身是半透明的，那层白色会整片透出来变成「白底」。
class _SoftHaloPainter extends CustomPainter {
  final BorderRadius radius;
  final double halo;
  final double haloSize;
  final double rimAlpha;
  final double shadow;
  const _SoftHaloPainter(
      {required this.radius,
      required this.halo,
      required this.haloSize,
      required this.rimAlpha,
      required this.shadow});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = radius.toRRect(Offset.zero & size);
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTRB(-400, -400, size.width + 400, size.height + 400))
      ..addRRect(rrect);
    canvas.save();
    canvas.clipPath(outside);
    // 柔光：外圈白色漫射晕 + 极细的白色外环
    _glow(canvas, rrect, Colors.white.withOpacity(halo), haloSize, 4);
    _glow(canvas, rrect, Colors.white.withOpacity(.72 * rimAlpha), 1, .5);
    // 投影：接触阴影 + 两层环境阴影
    _glow(canvas, rrect, const Color(0xFF101828).withOpacity(.059 * shadow), 3,
        0, const Offset(0, 1));
    _glow(canvas, rrect, const Color(0xFF101828).withOpacity(.129 * shadow), 34,
        -12, const Offset(0, 14));
    _glow(canvas, rrect, const Color(0xFF101828).withOpacity(.157 * shadow), 84,
        -28, const Offset(0, 36));
    canvas.restore();
  }

  void _glow(Canvas canvas, RRect rrect, Color color, double blur, double spread,
      [Offset offset = Offset.zero]) {
    if (color.alpha == 0) return;
    if (blur <= 0 && spread == 0) {
      canvas.drawRRect(rrect.shift(offset), Paint()..color = color);
      return;
    }
    canvas.drawRRect(
        rrect.inflate(spread).shift(offset),
        Paint()
          ..color = color
          ..maskFilter =
              blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur / 2) : null);
  }

  @override
  bool shouldRepaint(_SoftHaloPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.halo != halo ||
      oldDelegate.haloSize != haloSize ||
      oldDelegate.rimAlpha != rimAlpha ||
      oldDelegate.shadow != shadow;
}

/// 渐变高光描边：上亮、中隐、下回
class _SoftRimPainter extends CustomPainter {
  final BorderRadius radius;
  final double width;
  final double alpha;
  const _SoftRimPainter(
      {required this.radius, required this.width, required this.alpha});

  @override
  void paint(Canvas canvas, Size size) {
    if (width <= 0 || alpha <= 0) return;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withOpacity(alpha),
                Colors.white.withOpacity(.42 * alpha),
                Colors.white.withOpacity(.18 * alpha),
                Colors.white.withOpacity(.75 * alpha)
              ],
              stops: const [
                0,
                .28,
                .58,
                1
              ])
          .createShader(rect);
    canvas.drawRRect(radius.toRRect(rect).deflate(width / 2), paint);
  }

  @override
  bool shouldRepaint(_SoftRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.width != width ||
      oldDelegate.alpha != alpha;
}

/// 课表的色彩由课程本身决定，合并块内部不描边。
BoxDecoration glassLesson(Color color, BorderRadius radius, bool merged,
    {bool opaque = false,
    double opacity = 1.0,
    double shine = 0.0,
    double shade = 0.0,
    double border = 0.0}) {
  final k = opacity.clamp(0.0, 1.0);
  final base = Color.lerp(color, const Color(0xff0b253b), shade)!;
  return BoxDecoration(
    borderRadius: radius,
    border: merged
        ? null
        : Border.all(
            color: Colors.white.withOpacity(border.clamp(0.0, 1.0)),
            width: .75),
    gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [
          0,
          .32,
          .74,
          1
        ],
        colors: [
          Color.lerp(color, Colors.white, shine)!.withOpacity(opaque ? 1 : .92 * k),
          color.withOpacity(opaque ? 1 : .83 * k),
          base.withOpacity(opaque ? 1 : .83 * k),
          Color.lerp(base, Colors.white, .19)!.withOpacity(opaque ? 1 : .91 * k)
        ]),
  );
}

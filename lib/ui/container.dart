// Modified by changan0617. See docs/campus-flow.md.
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flying_kxz/pages/background/background_provider.dart';
import 'package:flying_kxz/pages/background/background_view.dart';
import 'package:flying_kxz/ui/loading.dart';
import 'package:provider/provider.dart';

import 'theme.dart';
import 'soft_glass.dart';
import 'config.dart';

class FlyContainer extends StatefulWidget {
  final Widget? child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final Decoration? decoration;
  final double? width;
  final Key? key;
  final Color? backgroundColor;
  final double? transValue;
  FlyContainer(
      {@required this.child, this.margin, this.padding, this.decoration, this.key, this.width, this.transValue,this.backgroundColor});
  @override
  _FlyContainerState createState() => _FlyContainerState();
}

class _FlyContainerState extends State<FlyContainer> {
  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    if (themeProvider.softGlass && widget.decoration==null && widget.backgroundColor==null) {
      final opacity=widget.transValue??themeProvider.transCard;
      final base=themeProvider.simpleMode?Colors.white:const Color(0xff071c2e);
      return Container(key:widget.key,margin:widget.margin,width:widget.width,
        child:SoftGlass(radius:BorderRadius.circular(21),
          tint:base.withOpacity(themeProvider.simpleMode ? 0.56 + opacity * 0.36 : 0.13 + opacity * 0.44),
          child:Padding(padding:widget.padding??EdgeInsets.zero,child:widget.child)));
    }
    return Container(
      key: widget.key,
      margin: widget.margin,
      width: widget.width,
      padding: widget.padding,
      decoration: widget.decoration??BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadiusValue),
          color: widget.backgroundColor??Theme.of(context)
              .cardColor
              .withOpacity(widget.transValue??themeProvider.transCard),
          boxShadow: [
            boxShadowMain
          ]),
      child: widget.child,
    );
  }
}

class FlyNavBackground extends StatefulWidget {
  final Widget child;

  const FlyNavBackground({Key? key, required this.child}) : super(key: key);

  @override
  _FlyNavBackgroundState createState() => _FlyNavBackgroundState();
}

class _FlyNavBackgroundState extends State<FlyNavBackground> {
  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final aqua=themeProvider.aqua && context.watch<BackgroundProvider>().getBackgroundPath=="images/background.png";
    return Stack(
      children: [
        // 性能优化：背景图是静态的，用 ImageFiltered 预模糊 + RepaintBoundary 缓存，
        // 替代每帧全屏重算的 BackdropFilter（滑动翻页时模糊层不再重绘，消除跳帧）。
        // 注意：Positioned.fill 必须是 Stack 的直接子级，否则 release 下 ParentData
        // 应用失败会导致背景层每帧抛异常、渲染不出来（灰屏）。
        Positioned.fill(
          child: RepaintBoundary(
            child: aqua?Image.asset("images/background_aqua_ribbon.webp",fit:BoxFit.cover):themeProvider.blurBack > 0
                ? ImageFiltered(
                    imageFilter: ImageFilter.blur(
                        sigmaX: themeProvider.blurBack,
                        sigmaY: themeProvider.blurBack),
                    child: _plainBackgroundImage(context),
                  )
                : _plainBackgroundImage(context),
          ),
        ),
        Positioned.fill(
          child: FlyWidgetBuilder(
            whenFirst: themeProvider.simpleMode,
            firstChild: Container(
                color: Colors.white.withOpacity(themeProvider.transBack)),
            secondChild: Container(
              color: Colors.black.withOpacity(themeProvider.transBack),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }

  /// 纯背景图（不带 Positioned，便于嵌入 ImageFiltered 等非 Stack 父级）
  Widget _plainBackgroundImage(BuildContext context) {
    final backgroundProvider = Provider.of<BackgroundProvider>(context);
    final path = backgroundProvider.getBackgroundPath;
    final image = path == "images/background.png"
        ? Image.asset(path, fit: BoxFit.cover, gaplessPlayback: true)
        : Image.file(File(path), fit: BoxFit.cover, gaplessPlayback: true);
    return SizedBox.expand(child: image);
  }
}

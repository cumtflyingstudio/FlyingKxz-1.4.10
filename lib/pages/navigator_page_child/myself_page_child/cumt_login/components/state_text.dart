// Modified by changan0617. See docs/campus-flow.md.
import 'package:flutter/material.dart';
import 'package:flying_kxz/pages/navigator_page_child/myself_page_child/cumt_login/util/util.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:provider/provider.dart';
import '../../../../../util/logger/log.dart';

enum StateTextAnimationDirection {
  up,
  down,
}

class CumtLoginStateText extends StatefulWidget {
  final String defaultText;
  final StateTextAnimationDirection Function(String oldText) onDirection;

  CumtLoginStateText({required this.defaultText, required this.onDirection});

  @override
  CumtLoginStateTextState createState() => CumtLoginStateTextState();
}

class CumtLoginStateTextState extends State<CumtLoginStateText>
    with
        WidgetsBindingObserver,
        AutomaticKeepAliveClientMixin,
        SingleTickerProviderStateMixin {
  late String result;
  String oldResult = "";
  late ThemeProvider themeProvider;
  CumtLoginAccount? _pending;
  bool _wasInBackground = false;
  late AnimationController _controller;
  late Animation<double> _animation;
  StateTextAnimationDirection direction = StateTextAnimationDirection.down;
  @override
  void didUpdateWidget(covariant CumtLoginStateText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.defaultText != oldWidget.defaultText) {
      direction = widget.onDirection(oldWidget.defaultText);
      refreshText(widget.defaultText);
    }
  }

  @override
  void initState() {
    super.initState();
    result = widget.defaultText;
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 200),
    );

    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller.view);
    autoLogin();
  }

  void refreshText(String newText) {
    oldResult = result;
    result = newText;
    _controller.reset();
    _controller.forward();
  }

  Future<void> autoLogin() async {
    final account = CumtLoginAccount();
    if (account.isEmpty) {
      _pending = null;
      refreshText(widget.defaultText);
      return;
    }
    if (account == _pending) return;
    // 切换账号后可立即开始新请求，旧请求和延时回调都不再更新标题。
    _pending = account;
    refreshText("正在登录校园网...");
    try {
      final response = await CumtLogin.autoLogin(account: account);
      if (!mounted || !identical(_pending, account)) return;
      Logger.log("CumtLogin", "自动登录");
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted ||
          !identical(_pending, account) ||
          account != CumtLoginAccount()) return;
      refreshText(response);
      await Future.delayed(const Duration(milliseconds: 600));
    } catch (_) {
      // 系统网络状态查询也可能失败，仍需允许下次重试。
    } finally {
      if (identical(_pending, account)) {
        _pending = null;
        if (mounted) refreshText(widget.defaultText);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  /// 生命周期回调
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 短暂失焦（如通知栏）无需重新认证。
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _wasInBackground = true;
    } else if (state == AppLifecycleState.resumed && _wasInBackground) {
      _wasInBackground = false;
      autoLogin();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    themeProvider = Provider.of<ThemeProvider>(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return Stack(
          children: [
            Transform.translate(
              offset: Offset(
                  0.0, (-_animation.value * 10) * (direction.index * 2 - 1)),
              child: Opacity(
                opacity: 1 - _animation.value,
                child: Text(
                  oldResult,
                  style: TextStyle(color: themeProvider.colorNavText),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(
                  0.0, (1 - _animation.value) * 10 * (direction.index * 2 - 1)),
              child: Opacity(
                opacity: _animation.value,
                child: Text(
                  result,
                  style: TextStyle(color: themeProvider.colorNavText),
                ),
              ),
            )
          ],
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}

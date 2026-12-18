// Modified by changan0617. See docs/campus-flow.md.
import 'jw_login.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flying_kxz/ui/toast.dart';

import '../model/prefs.dart';
import 'appbar.dart';
import 'config.dart';
import 'dialog.dart';

class FlyWebViewAction {
  IconData iconData;
  VoidCallback? onPressed;

  FlyWebViewAction({required this.iconData, this.onPressed});
}

class FlyWebViewInApp extends StatefulWidget {
  final String initialUrl;
  final String title;
  final bool? autoLogin;
  final bool changeJw;
  final List<FlyWebViewAction>? actions;
  final List<Widget> stackChildren;
  final void Function(InAppWebViewController controller, WebUri url)?
      onLoadStart;
  final void Function(InAppWebViewController controller, WebUri url)?
      onLoadStop;
  final void Function(InAppWebViewController controller)? onWebViewCreated;

  const FlyWebViewInApp({
    Key? key,
    required this.initialUrl,
    required this.title,
    this.stackChildren = const <Widget>[],
    this.onLoadStart,
    this.onLoadStop,
    this.onWebViewCreated,
    this.actions,
    this.autoLogin = false,
    this.changeJw = false,
  }) : super(key: key);

  @override
  State<FlyWebViewInApp> createState() => _FlyWebViewState();
}

class _FlyWebViewState extends State<FlyWebViewInApp> {
  late InAppWebViewController controller;
  bool loadingWeb = false;
  bool redirected = false;
  double progress = 0;
  String? usernameJw;
  String? passwordJw;

  @override
  void dispose() {
    super.dispose();
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: FlyAppBar(context, loadingWeb ? "加载中……" : widget.title,
          actions: [
            IconButton(
                icon: Icon(
                  Icons.refresh,
                  color: Theme.of(context).primaryColor,
                ),
                onPressed: () async {
                  await InAppWebViewController.clearAllCache();
                  await _deleteAllCookies();
                  await controller.loadUrl(
                      urlRequest: URLRequest(url: WebUri(widget.initialUrl)));
                }),
            if (widget.actions != null)
              for (var action in widget.actions!)
                IconButton(
                  icon: Icon(
                    action.iconData,
                    color: Theme.of(context).primaryColor,
                  ),
                  onPressed: action.onPressed,
                )
          ],
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(3.0),
            child: LinearProgressIndicator(
              backgroundColor: Colors.white70.withOpacity(0),
              value: progress > 0.99 ? 0 : progress,
              valueColor: new AlwaysStoppedAnimation<Color>(colorMain),
            ),
          )),
      body: Stack(
        alignment: Alignment.center,
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri(widget.initialUrl)),
            onWebViewCreated: (InAppWebViewController controller) {
              if (widget.onWebViewCreated != null) {
                widget.onWebViewCreated!(controller);
              }
              this.controller = controller;
              if (widget.autoLogin == true) registerJwHandler();
            },
            onLoadStart: (InAppWebViewController controller, WebUri? url) {
              if (url == null) return;
              if (widget.onLoadStart != null) {
                widget.onLoadStart!(controller, url);
              }
              setState(() {
                loadingWeb = true;
              });
            },
            onLoadStop: (controller, url) async {
              if (url == null) return;
              setState(() {
                loadingWeb = false;
              });
              // 教务系统自动登录
              if (widget.autoLogin == true) {
                await loginJw(url.rawValue);
                if (!mounted) return;
                loginRh(url.rawValue);
                final target = Uri.tryParse(widget.initialUrl);
                if (!redirected &&
                    !widget.changeJw &&
                    url.host == 'jwxt.cumt.edu.cn' &&
                    url.path == '/jwglxt/xtgl/index_initMenu.html' &&
                    target?.host == url.host &&
                    const ['N305005', 'N2151', 'N358105']
                        .contains(target?.queryParameters['gnmkdm'])) {
                  redirected = true;
                  await controller.loadUrl(
                      urlRequest: URLRequest(url: WebUri(widget.initialUrl)));
                }
              }
              // 记住密码

              if (widget.onLoadStop != null) {
                widget.onLoadStop!(controller, url);
              }
            },
            onProgressChanged:
                (InAppWebViewController controller, int progress) {
              setState(() {
                this.progress = progress / 100;
              });
            },
          ),
          ...widget.stackChildren
        ],
      ),
    );
  }

  void loginRh(String? url) async {
    if (url == null) return;
    final uri = Uri.tryParse(url);
    if (Prefs.password != null &&
        uri?.scheme == 'https' &&
        uri?.host == 'authserver.cumt.edu.cn' &&
        uri?.path == '/authserver/login') {
      showToast("正在自动填充账号密码并登录……");
      await evaluateJs(
          'document.getElementById("username").value = ${jsonEncode(Prefs.username)};');
      await evaluateJs(
          'document.getElementById("password").value = ${jsonEncode(Prefs.password)};');
      await evaluateJs('document.getElementById("login_submit").click();');
    }
  }

  void registerJwHandler() {
    controller.addJavaScriptHandler(
      handlerName: 'inputValueHandler',
      callback: (args) async {
        if (!mounted || args.length != 2 || args[0] is! String ||
            args[1] is! String) return;
        final url = await controller.getUrl();
        if (!mounted || url == null || url.host != JwLogin.host ||
            url.path != JwLogin.path ||
            !['http', 'https'].contains(url.scheme)) return;
        final String user = args[0], pass = args[1];
        if (user.isEmpty || pass.isEmpty || JwLogin.looksEncrypted(pass)) {
          usernameJw = passwordJw = null;
          showToast('请重新输入教务密码');
          return;
        }
        usernameJw = user;
        passwordJw = pass;
      },
    );
  }

  Future<void> rememberAccount() async {
    final user = usernameJw, pass = passwordJw;
    usernameJw = passwordJw = null;
    if (user == null || pass == null || JwLogin.looksEncrypted(pass) ||
        (Prefs.passwordJw == pass && Prefs.usernameJw == user)) return;
    final confirm = await showDialogConfirm(context,
        title: "是否记住账号密码，下次登录时自动填充？");
    if (mounted && confirm == true) {
      Prefs.usernameJw = user;
      Prefs.passwordJw = pass;
      showToast("🎉已记住此账号！");
    }
  }

  Future<void> loginJw(String? url) async {
    final uri = Uri.tryParse(url ?? '');
    if (uri == null || uri.host != JwLogin.host ||
        !['http', 'https'].contains(uri.scheme)) return;
    if (uri.path == JwLogin.path) {
      usernameJw = passwordJw = null;
      final cleared = await JwLogin.cleanCache();
      if (!mounted) return;
      if (cleared) showToast('已清除异常教务密码，请重新输入一次');
      await evaluateJs(JwLogin.script(
          widget.changeJw ? null : Prefs.usernameJw ?? Prefs.username,
          widget.changeJw ? null : Prefs.passwordJw));
    } else if (uri.path == '/jwglxt/xtgl/index_initMenu.html' ||
        uri.path.startsWith('/jwglxt/cjcx/') ||
        uri.path.startsWith('/jwglxt/kbcx/') ||
        uri.path.startsWith('/jwglxt/kwgl/')) {
      await rememberAccount();
    }
  }
  // 删除所有Cookie
  Future<void> _deleteAllCookies() async {
    CookieManager cookieManager = CookieManager.instance();
    bool result = await cookieManager.deleteAllCookies();
    if (result) {
      print("所有Cookie已成功删除");
    } else {
      print("删除Cookie时出现问题");
    }
  }

  // 执行js
  Future<void> evaluateJs(String source) async {
    await controller.evaluateJavascript(source: source);
  }
}

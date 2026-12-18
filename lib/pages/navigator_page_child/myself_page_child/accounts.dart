import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/cumt/cumt.dart';
import 'package:flying_kxz/ui/ui.dart';
import 'package:flying_kxz/ui/webview_inapp.dart';
import 'package:provider/provider.dart';
import '../diy_page_child/book/spider.dart';
import 'power/utils/provider.dart';
import 'balance/provider.dart';

class Accounts extends StatefulWidget {
  const Accounts({Key? key}) : super(key: key);
  @override
  State<Accounts> createState() => _AccountsState();
}

class _AccountsState extends State<Accounts> {
  bool busy = false, visible = false;
  Future<void> change(bool portal, bool logout) async {
    if (busy) return;
    final user = TextEditingController(text: Prefs.username);
    final pass = TextEditingController();
    final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
                title:
                    Text((logout ? '退出' : '登录') + (portal ? '融合门户' : '教务系统')),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(portal
                      ? '切换或退出会清除校园卡、宿舍绑定和借阅缓存。课表、成绩、考试和教务账号保留在本机。'
                      : logout
                          ? '将清除教务登录信息，保留本地课表和成绩。'
                          : '请在教务网页登录，成功后选择记住账号。取消时保留原账号，可能需要重新登录。'),
                  if (portal && !logout) ...[
                    TextField(
                        controller: user,
                        decoration: const InputDecoration(labelText: '学号')),
                    TextField(
                        controller: pass,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: '融合门户密码')),
                  ]
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('取消')),
                  TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('继续'))
                ]));
    final id = user.text.trim(), password = pass.text;
    Future.delayed(const Duration(milliseconds: 500), () {
      user.dispose();
      pass.dispose();
    });
    if (confirm != true || !mounted) return;
    setState(() => busy = true);
    try {
      if (!portal) {
        for (final scheme in ['http', 'https']) {
          await CookieManager.instance().deleteCookies(
              url: WebUri('$scheme://jwxt.cumt.edu.cn/jwglxt/'),
              path: '/jwglxt');
          await CookieManager.instance()
              .deleteCookies(url: WebUri('$scheme://jwxt.cumt.edu.cn/'));
        }
        if (logout) {
          await Prefs.forgetJw();
        } else if (mounted) {
          await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const FlyWebViewInApp(
                      initialUrl:
                          'http://jwxt.cumt.edu.cn/jwglxt/xtgl/login_slogin.html',
                      title: '登录教务系统',
                      autoLogin: true,
                      changeJw: true)));
        }
        return;
      }
      Cumt? trial;
      Map<String, dynamic>? profile;
      if (!logout) {
        if (id.isEmpty || password.isEmpty) {
          showToast('请填写学号和密码');
          return;
        }
        if(!await Cumt.getInstance().loginCheckGet(context,username:id)||!mounted)return;
        trial = await Cumt.verifyPortal(id, password);
        if (trial == null) {
          showToast('验证失败，请检查网络和账号。原账号已保留');
          return;
        }
        profile = await trial.getNamePhone();
      }
      if (!mounted) return;
      final power = context.read<PowerProvider>(),
          balance = context.read<BalanceProvider>();
      await CookieManager.instance().deleteAllCookies();
      BookSpider.dispose();
      Cumt.getInstance()
          .replacePortal(trial, logout ? '' : id, logout ? '' : password);
      if (logout || Prefs.username != id) await Prefs.forgetPortal();
      if (!logout) {
        Prefs.username = id;
        Prefs.password = password;
        Prefs.name = profile?['name'] ?? '';
        Prefs.phone = profile?['phone'] ?? '';
        await Prefs.prefs!.remove('localMode');
      }
      power.resetAccount();
      balance.resetAccount();
      showToast(logout ? '已退出融合门户' : '已登录融合门户');
    } catch (_) {
      showToast('操作未完成，请检查网络并重试');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget panel(bool portal) {
    final id = portal ? Prefs.username : Prefs.usernameJw;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(portal ? Icons.account_balance : Icons.school),
                  title: Text(portal ? '融合门户' : '教务系统'),
                  subtitle: Text(portal ? '校园卡、宿舍电量、图书馆、研究生课表' : '本科课表、成绩、考试')),
              Text(id == null
                  ? '未保存账号'
                  : visible
                      ? id
                      : '••••••'),
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                TextButton(
                    onPressed: busy || (portal && id == null)
                        ? null
                        : () => change(portal, true),
                    child: const Text('退出登录')),
                FilledButton(
                    onPressed: busy ? null : () => change(portal, false),
                    child: Text(id == null ? '登录' : '更换账号'))
              ])
            ])));
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !busy,
      child: Scaffold(
          appBar: AppBar(
              centerTitle: true,
              foregroundColor: Theme.of(context).primaryColor,
              automaticallyImplyLeading: !busy,
              title: const Text('账号管理'),
              actions: [
                IconButton(
                    onPressed:
                        busy ? null : () => setState(() => visible = !visible),
                    icon:
                        Icon(visible ? Icons.visibility_off : Icons.visibility))
              ]),
          body: ListView(padding: const EdgeInsets.all(14), children: [
            if (busy) const LinearProgressIndicator(),
            panel(true),
            panel(false),
            if (Prefs.username != null)
              TextButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('复制门户学号'),
                  onPressed: busy
                      ? null
                      : () async {
                          await Clipboard.setData(
                              ClipboardData(text: Prefs.username!));
                          showToast('已复制学号');
                        }),
            const Text('本地课表和成绩由这台设备上的账号共用。切换门户会重置网页会话，教务账号仍保留。')
          ])));
}

// Modified by changan0617. See docs/campus-flow.md.
import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/cupertino.dart';
import 'package:flying_kxz/ui/webview_inapp.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/cumt/aes_parser.dart';
import 'package:flying_kxz/ui/toast.dart';
import 'package:html/parser.dart' as parser;
import 'package:url_launcher/url_launcher.dart';

class Cumt {
  static Cumt? _instance; //单例
  bool isLogin = false; //是否登录
  Cumt._internal();

  factory Cumt.getInstance() => _getInstance();

  static _getInstance() {
    if (_instance == null) {
      _instance = Cumt._internal();
    }
    return _instance;
  }

  String username = Prefs.username ?? '';
  String password = Prefs.password ?? '';
  late CookieJar cookieJar;
  Dio dio = Dio(BaseOptions(
    headers: {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0.4430.212 Safari/537.36',
      "X-Requested-With": "XMLHttpRequest"
    },
    validateStatus: (status) {
      return status! < 500;
    },
    sendTimeout: Duration(seconds: 4),
    receiveTimeout: Duration(seconds: 4),
    connectTimeout: Duration(seconds: 4),
  ));

  Future<void> init() async {
    cookieJar = new CookieJar();
    dio.interceptors.clear();
    dio.interceptors.add(new CookieManager(
      cookieJar,
    ));
    isLogin = false;
  }

  static Future<Cumt?> verifyPortal(String user, String pass) async {
    final trial = Cumt._internal();
    await trial.init();
    try {
      if (await trial.login(user, pass, persist: false)) return trial;
    } catch (_) {}
    trial.dio.close(force: true);
    return null;
  }

  void replacePortal(Cumt? trial, String user, String pass) {
    dio.close(force: true);
    username = user;
    password = pass;
    if (trial != null) {
      dio = trial.dio;
      cookieJar = trial.cookieJar;
      isLogin = true;
    } else {
      dio = Cumt._internal().dio;
      init();
    }
  }

  Future<void> clearCookie() async {
    try {
      await cookieJar.deleteAll();
    } catch (e) {
      print(e.toString());
    }
  }

  //获取登录json数据
  Future<bool> loginCheckGet(BuildContext context,
      {required String username,bool retry=true}) async {
    try {
      //配置dio信息
      var res = await dio.get(
        "https://authserver.cumt.edu.cn/authserver/checkNeedCaptcha.htl",
        queryParameters: {"username": username},
      );
      Map<String, dynamic> map = jsonDecode(res.toString());
      if (map['isNeedActive'] != null && map['isNeedActive']) {
        debugPrint("账号未激活");
        showToast("账号未激活\n\n3秒钟后将跳转至激活页面", duration: 4);
        Future.delayed(Duration(seconds: 3), () {
          launchUrl(Uri.parse(
              "http://authserver.cumt.edu.cn/retrieve-password/accountActivation/index.html"));
        });
      } else if (map['isNeed'] != null && map['isNeed']) {
        if(!context.mounted)return false;
        if(!retry){
          showToast('学校仍要求验证，请稍后重新登录');
          return false;
        }
        final done=await Navigator.push<bool>(context,CupertinoPageRoute(builder:(page)=>FlyWebViewInApp(
          title:'学校身份验证',
          initialUrl:'https://authserver.cumt.edu.cn/authserver/login',
          autoLogin:false,
          stackChildren:[Positioned(left:16,right:16,bottom:24,child:SafeArea(child:CupertinoButton.filled(
            onPressed:()=>Navigator.pop(page,true),child:const Text('已完成验证，重新检查'))))]
        )));
        if(done!=true||!context.mounted)return false;
        return loginCheckGet(context,username:username,retry:false);
      } else {
        return true;
      }

      return false;
    } catch (e) {
      showToast('连接失败（X_X)');
      return false;
    }
  }

  // 在每个需要融合门户的请求前都要调用一次
  Future<bool> loginDefault() async {
    if (username.isEmpty || password.isEmpty) return false;
    return await login(username, password, persist: false);
  }

  // 登录一卡通服务中心，需要在获取校园卡余额以及消费记录前调用一次
  Future<String> loginYkt() async {
    try {
      if (!await loginDefault()) return '';
      var url =
          "https://yktm.cumt.edu.cn/berserker-auth/cas/login/wisedu?targetUrl=https%3A//yktm.cumt.edu.cn/plat-pc/%3Fname%3DloginTransit";
      Response res;
      // 循环重定向
      while (true) {
        res = await dio.get(url, options: Options(followRedirects: false));
        var redirectUrl = res.headers.value('location');
        if (redirectUrl == null) {
          break; // 无重定向时跳出循环
        }
        url = redirectUrl;
      }
      // 提取出url中的synjones-auth字段,并返回
      String auth = extractSynjonesAuth(url, 'synjones-auth');
      return auth.isEmpty ? "" : "bearer ${auth}";
    } catch (e) {
      print("模拟登录一卡通服务中心失败\n${e.toString()}");
      return "";
    }
  }

  String extractSynjonesAuth(String url, String aim) {
    Uri uri = Uri.parse(url);
    return uri.queryParameters[aim] ?? '';
  }

  // 登录融合门户
  Future<bool> login(String username, String password,
      {bool persist = true}) async {
    if (isLogin) {
      return true;
    }
    try {
      String service = "http%3A%2F%2Fportal.cumt.edu.cn%2Fcasservice";
      var res = await dio.get(
          'https://authserver.cumt.edu.cn/authserver/login?service=$service',
          options: Options(
            followRedirects: true,
          ));
      // 注意：学校认证服务器改版后返回页面精简（约 16KB），旧阈值 35000 会导致永远登录失败
      if (res.toString().length > 5000) {
        //解析并登录
        var document = parser.parse(res.data);
        var pwdSalt = document.body
                ?.querySelector("#pwdEncryptSalt")
                ?.attributes['value'] ??
            '';
        var execution = document.body
                ?.querySelectorAll('#execution')[2]
                .attributes['value'] ??
            '';
        var newPassword = await _pwdAes(password, pwdSalt);
        var loginResponse = await dio.post(
          'https://authserver.cumt.edu.cn/authserver/login?service=$service',
          data: FormData.fromMap({
            'username': username,
            'password': newPassword,
            '_eventId': 'submit',
            'cllt': 'userNameLogin',
            'execution': execution,
          }),
          options: Options(followRedirects: false),
        );
        //检查单点登录
        if (loginResponse.statusCode == 200 &&
            loginResponse.headers.value('X-Frame-Options') == "DENY") {
          print('检测到登录冲突，正在注销其他设备登录态');
          var document = parser.parse(loginResponse.data);
          var execution = document.body
                  ?.querySelector("input[name='execution']")
                  ?.attributes['value'] ??
              '';
          loginResponse = await dio.post(
            'http://authserver.cumt.edu.cn/authserver/login?service=$service',
            data: FormData.fromMap({
              '_eventId': 'continue',
              'execution': execution,
            }),
            options: Options(followRedirects: false),
          );
        }
        if (loginResponse.statusCode == 401) {
          showToast('账号或密码错误');
          return false;
        }
        if (loginResponse.headers.value('location') != null &&
            loginResponse.headers.value('location')!.contains('improveInfo')) {
          showToast('登录失败\n密码包含了用户的敏感信息(如：帐户、手机号或邮箱等)，请前往融合门户修改密码',
              duration: 5);
          return false;
        }
        final result = await dio.get(loginResponse.headers.value('location')!,
            options: Options(followRedirects: false));
        if ((result.statusCode ?? 500) >= 400) return false;
        isLogin = true;
        if (persist) {
          this.username = Prefs.username = username;
          this.password = Prefs.password = password;
        }
        debugPrint("登录融合门户成功");
        return true;
      } else {
        return false;
      }
    } catch (_) {
      return false;
    }
  }

  // 登录服务大厅
  Future<bool> loginFWDT(String username, String password) async {
    try {
      String service = "http://ykt.cumt.edu.cn:8088/ias/prelogin?sysid=FWDT";
      var res = await dio.get(
          'https://authserver.cumt.edu.cn/authserver/login?service=$service',
          options: Options(
            followRedirects: true,
          ));
      var document2 = parser.parse(res.data);
      var ssoticketid = document2.body
              ?.querySelector("input[id='ssoticketid']")
              ?.attributes['value'] ??
          '';
      var res6 = await dio.post("http://ykt.cumt.edu.cn/cassyno/index",
          data: FormData.fromMap({
            "errorcode": "1",
            "continueurl": "",
            "ssoticketid": ssoticketid
          }),
          options: Options(followRedirects: false));

      return true;
    } on DioException catch (e) {
      return false;
    }
  }

  // 检查是否连接到内网
  static Future<bool> checkConnect(
      {bool showToasts = true, int timeout = 4}) async {
    try {
      showToasts ? showToast('正在检测内网环境……', duration: timeout) : null;
      Response res = await Dio(BaseOptions(
              connectTimeout: Duration(seconds: timeout),
              receiveTimeout: Duration(seconds: timeout),
              sendTimeout: Duration(seconds: timeout)))
          .get('http://jwxt.cumt.edu.cn/jwglxt/xtgl/login_slogin.html');
      if (res.statusCode == 200) {
        showToasts ? showToast('已连接内网！') : null;
      }
      return true;
    } catch (e) {
      showToasts ? showToast('未连接内网') : null;
      debugPrint(e.toString());
      return false;
    }
  }

  // 注销
  Future<void> logout() async {
    await dio.get('http://portal.cumt.edu.cn/portal/sso/logout');
  }

  //获取姓名手机号
  Future<Map<String, dynamic>> getNamePhone() async {
    Map<String, dynamic> result = {};
    try {
      var res = await dio
          .get('http://portal.cumt.edu.cn/portal/api/v2/infoplus/me/profile');
      // res = await dio.get('http://portal.cumt.edu.cn/portal/api/v1/api/http/8',);
      var map = jsonDecode(res.toString());
      map = map['results']['entities'][0];
      result = {'name': map['name'] ?? '', 'phone': map['phone'] ?? ''};
    } catch (e) {
      result = {'name': '', 'phone': ''};
    }
    return result;
  }

  /// 2020-2021 -> 2020   全部学年 -> ''
  /// 第1学期 -> 1   全部学期 -> ''
  static List<String> transYearTerm(String year, String term) {
    List<String> result = ['', ''];
    if (year == '全部学年') {
      result[0] = '';
    } else {
      result[0] = year.substring(0, 4);
    }
    //学期转换
    if (term == '全部学期') {
      result[1] = '';
    } else {
      result[1] = term.substring(1, 2);
    }
    return result;
  }

  Future<String> _pwdAes(String password, String salt) async =>
      pwdAes(password, salt);

}

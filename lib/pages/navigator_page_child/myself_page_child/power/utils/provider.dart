// Modified by changan0617. See docs/campus-flow.md.
import 'dart:convert';
import '../campus.dart';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flying_kxz/cumt/cumt.dart';
import 'package:flying_kxz/util/logger/log.dart';
import 'package:flying_kxz/pages/tip_page.dart';
import 'package:flying_kxz/ui/ui.dart';

import '../../../../../model/prefs.dart';

enum PowerRequestType { account, aid, power }

typedef PowerPostCallback = String Function(Map<String, dynamic> map);

class PowerProvider extends ChangeNotifier {
  double? power = Prefs.power;

  void resetAccount() {
    _powerRoomid = _powerBuilding = _requestDateTime = null;
    power = null;
    notifyListeners();
  }

  bool powerLoading = false;

  Map<PowerRequestType, String> _urls = {
    PowerRequestType.account: 'https://yktm.cumt.edu.cn/web/Common/Tsm.html',
    PowerRequestType.aid: 'https://yktm.cumt.edu.cn/web/NetWork/AppList.html',
    PowerRequestType.power: 'https://yktm.cumt.edu.cn/web/Common/Tsm.html'
  };

  Map<String, String> headers = {
    'Content-Type': 'application/x-www-form-urlencoded',
    'User-Agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/103.0.0.0 Safari/537.36'
  };

  // 预览信息
  String get previewTextAtDetailPage =>
      power == null ? "未绑定" : power.toString();
  double get percentAtDetailPage {
    if (power != null && power! > 0.0 && power! <= Prefs.power!) {
      return double.tryParse((power! / Prefs.powerMax!).toStringAsFixed(2)) ??
          0.0;
    }
    return 0.0;
  }

  //宿舍楼、宿舍号码
  String? _powerRoomid;
  String? _powerBuilding;
  String? get powerRoomid => _powerRoomid ?? Prefs.powerRoomid;
  String? get powerBuilding =>
      Campus.normalize(_powerBuilding ?? Prefs.powerBuilding);
  set powerRoomid(String? value) => this._powerRoomid = value ?? "";
  set powerBuilding(String? powerBuilding) {
    this._powerBuilding = powerBuilding ?? "";
    notifyListeners();
  }

  //更新时间
  String? _requestDateTime;

  Future<bool> getPreview() async {
    try {
      if (!powerLoading && Prefs.powerBuilding != null) {
        bool ok = await _get(Prefs.powerBuilding!, Prefs.powerRoomid!);
        if (ok) return true;
      }
      return false;
    } catch (e) {
      debugPrint("获取预览电量失败");
      return false;
    }
  }

  // 绑定宿舍信息
  void bindInfoAndGetPower(BuildContext context) async {
    FocusScope.of(context).requestFocus(FocusNode());
    powerLoading = true;
    notifyListeners();
    // 用 try/finally 保证 loading 一定复位，避免接口异常时按钮永久卡在"加载中"
    try {
      if ((powerBuilding ?? "").isNotEmpty &&
          powerRoomid != null &&
          powerRoomid!.isNotEmpty) {
        await _get(powerBuilding!, powerRoomid!, show: true);
      } else {
        showToast("请输入完整");
      }
    } catch (e) {
      showToast("获取电量失败，请检查网络或稍后重试", duration: 3);
    } finally {
      powerLoading = false;
      notifyListeners();
    }
  }

  Future<bool> _get(String building, String roomid, {bool show = false}) async {
    String power;
    try {
      if (Prefs.username == null) {
        if (show) showToast('请在账号管理中登录融合门户');
        return false;
      }
      final owner = Prefs.username;
      await Cumt.getInstance().loginDefault();
      if (owner != Prefs.username) return false;
      String account = await _getAccount(Prefs.username!);
      power = await _getPower(account, building, roomid);
      if (owner != Prefs.username) return false;
      RegExp regExp = new RegExp(r'([0-9]\d*\.?\d*)$');
      if (regExp.hasMatch(power)) {
        if (!show &&
            (powerLoading ||
                Prefs.powerBuilding != building ||
                Prefs.powerRoomid != roomid)) return false;
        this.power = double.tryParse(regExp.firstMatch(power)!.group(0)!);
        requestDateTime = DateTime.now().toString().substring(0, 16);
        _savePrefs(this.power!, building, roomid);
        notifyListeners();
        if (show) showToast("获取电量成功!");
        Logger.log("Power", "获取,成功");
        return true;
      } else {
        if (show) showToast("$power\n请核对校区、楼栋和大寝号", duration: 5);
        return false;
      }
    } on DioException catch (e) {
      if (show) {
        showToast("请求失败:" + (e.message ?? '') + "\n可能未连接校内网", duration: 4);
        toTipPage();
      }
      Logger.log("Power", "获取,失败");
      return false;
    } catch (e) {
      // 接口返回结构与预期不符（如"无访问权限"）时，避免异常逃逸导致 loading 卡死
      if (show) showToast("获取失败：$e", duration: 4);
      Logger.log("Power", "获取,异常");
      return false;
    }
  }

  Future<String> _postStepFunc(
      String url, data, PowerPostCallback callback) async {
    var res = await Cumt.getInstance()
        .dio
        .post(url, data: data, options: Options(headers: headers));
    var map = jsonDecode(res.toString()) as Map<String, dynamic>;
    var result = callback(map);
    return result;
  }

  // 获取一卡通账号（电费查询所需，注意它不是学号）
  // 旧的 Tsm.html query.card 接口已失效（返回"无访问权限！"），
  // 改为走校园卡余额同一套已验证可用的链路：loginYkt + Synjones-Auth。
  Future<String> _getAccount(String username) async {
    // 1) 优先使用已缓存的一卡通卡号（校园卡页面登录时写入 Prefs.cardNum）
    try {
      String? cached = Prefs.cardNum;
      if (cached != null && cached.isNotEmpty && !cached.contains('Error')) {
        return cached;
      }
    } catch (_) {}
    // 2) 通过校园卡余额接口取 account 字段
    var auth = await Cumt.getInstance().loginYkt();
    if (auth.isNotEmpty) {
      final res = await Cumt.getInstance().dio.get(
          'https://portal.cumt.edu.cn/ykt/balance',
          options: Options(headers: {'Synjones-Auth': auth}));
      if (Prefs.username != username) throw StateError('账号已切换');
      final account =
          jsonDecode(res.toString())['data']['card'][0]['account'].toString();
      Prefs.cardNum = account;
      return account;
    }
    // 3) 兜底：仍用学号（部分账号可能与卡号一致）
    return username;
  }

  Future<String> _getPower(
      String account, String building, String roomid) async {
    var url = _urls[PowerRequestType.power];
    var data = {
      'jsondata':
          jsonEncode(Campus.of(building).request(account, building, roomid)),
      'funname': 'synjones.onecard.query.elec.roominfo',
      'json': 'true'
    };
    return await _postStepFunc(url!, data, (map) {
      return map['query_elec_roominfo']['errmsg'];
    });
  }

  Future<bool> _savePrefs(double power, String building, String roomid) async {
    //没记录过最大电量，则初始化
    if (Prefs.powerMax == null) Prefs.powerMax = power;
    if (Prefs.power == null) Prefs.power = 0.0;
    //当电量比上次多时，保存最大电量
    if (power > Prefs.power!) {
      Prefs.powerMax = power;
    }
    //如果更换了绑定信息，则重新统计
    if (building != Prefs.powerBuilding || roomid != Prefs.powerRoomid) {
      Prefs.powerMax = power;
    }
    //保存电量
    Prefs.power = power;
    //保存绑定信息
    Prefs.powerBuilding = building;
    Prefs.powerRoomid = roomid;
    return true;
  }

  set requestDateTime(String value) {
    Prefs.powerRequestDate = value;
    _requestDateTime = value;
  }

  String get requestDateTime {
    if (_requestDateTime == null) {
      if (Prefs.powerRequestDate != null) {
        _requestDateTime = Prefs.powerRequestDate;
      } else {
        _requestDateTime = "……";
      }
    }
    return _requestDateTime!;
  }
}

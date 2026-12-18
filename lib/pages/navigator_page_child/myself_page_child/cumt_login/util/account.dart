// Modified by changan0617. See docs/campus-flow.md.
import 'dart:convert';

import 'locations.dart';
import 'methods.dart';
import 'prefs.dart';

/// 每次登录使用一份独立快照。读取历史或编辑表单时不改动当前账号。
class CumtLoginAccount {
  String username;
  String password;
  CumtLoginLocation cumtLoginLocation;
  CumtLoginMethod cumtLoginMethod;

  CumtLoginAccount()
      : this.fill(
          CumtLoginPrefs.cumtLoginUsername,
          CumtLoginPrefs.cumtLoginPassword,
          _location(CumtLoginPrefs.cumtLoginLocation),
          _method(CumtLoginPrefs.cumtLoginMethod),
        );

  CumtLoginAccount.fill(this.username, this.password, this.cumtLoginLocation,
      this.cumtLoginMethod);

  CumtLoginAccount.fromJson(Map<String, dynamic> json)
      : this.fill(
          json['username'] ?? '',
          json['password'] ?? '',
          _location(json['location']),
          _method(json['method']),
        );

  static CumtLoginLocation _location(String? name) => CumtLoginLocation.values
      .firstWhere((v) => v.name == name, orElse: () => CumtLoginLocation.nh);

  static CumtLoginMethod _method(String? name) => CumtLoginMethod.values
      .firstWhere((v) => v.name == name, orElse: () => CumtLoginMethod.cumt);

  static List<CumtLoginAccount> get list {
    final encoded = CumtLoginPrefs.cumtLoginAccountList;
    if (encoded.isEmpty) return [];
    final rows = jsonDecode(encoded) as List;
    return rows.map((row) => CumtLoginAccount.fromJson(row)).toList();
  }

  static void addList(CumtLoginAccount account) {
    final history = list;
    if (history.contains(account)) return;
    history.add(account);
    CumtLoginPrefs.cumtLoginAccountList = jsonEncode(history);
  }

  static void removeList(CumtLoginAccount account) {
    final history = list;
    if (!history.remove(account)) return;
    if (account == CumtLoginAccount() || history.isEmpty) {
      CumtLoginPrefs.clear();
    }
    if (history.isNotEmpty) {
      CumtLoginPrefs.cumtLoginAccountList = jsonEncode(history);
    }
  }

  CumtLoginAccount clone() => CumtLoginAccount.fill(
      username, password, cumtLoginLocation, cumtLoginMethod);

  Map<String, dynamic> toJson() => {
        'username': username,
        'password': password,
        'location': cumtLoginLocation.name,
        'method': cumtLoginMethod.name,
      };

  bool get isEmpty => username.trim().isEmpty || password.isEmpty;

  void refreshAccountPrefs() {
    CumtLoginPrefs.cumtLoginUsername = username;
    CumtLoginPrefs.cumtLoginPassword = password;
    CumtLoginPrefs.cumtLoginLocation = cumtLoginLocation.name;
    CumtLoginPrefs.cumtLoginMethod = cumtLoginMethod.name;
  }

  @override
  bool operator ==(Object other) =>
      other is CumtLoginAccount &&
      other.username == username &&
      other.password == password &&
      other.cumtLoginLocation == cumtLoginLocation &&
      other.cumtLoginMethod == cumtLoginMethod;

  @override
  int get hashCode =>
      username.hashCode ^
      password.hashCode ^
      cumtLoginLocation.hashCode ^
      cumtLoginMethod.hashCode;
}

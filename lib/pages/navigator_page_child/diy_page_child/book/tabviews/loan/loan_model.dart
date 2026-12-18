// Modified by changan0617. See docs/campus-flow.md.
import 'dart:convert';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flutter/cupertino.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/book/spider.dart';
import 'package:flying_kxz/pages/navigator_page_child/diy_page_child/book/tabviews/loan/entity/loan_entity.dart';

import 'entity/renew_entity.dart';

class LoanModel {
  LoanEntity? loanEntity;
  List<String?> coverUrls = [];

  // 一键续约
  Future<RenewDialogInfo> renewAll() async {
    if (cachedAt != null || loanEntity == null)
      return RenewDialogInfo(title: "请先获取借阅数据");
    List<int?>? loanIds =
        loanEntity?.data?.searchResult?.map((item) => item?.loanId).toList();
    RenewEntity? entity = await BookSpider.reNew(loanIds: loanIds);
    if (entity != null) {
      return RenewDialogInfo(
          title: "成功续借${entity.data?.success}本，失败${entity.data?.fail}本",
          resultList: entity.data?.result?.keys.map((key) {
            return "$key\n${entity.data?.result?[key]}";
          }).toList());
    } else {
      return RenewDialogInfo(title: "续借失败");
    }
  }

  // 获取借阅数据
  Future<MapEntry<List<String?>, LoanEntity?>?> getData(
      BuildContext context, LoanType? loanType) async {
    final user = Prefs.username;
    if (user == null) return null;
    final key = 'loanCache.$user.$loanType';
    try {
      loanEntity = await BookSpider.getLoan(loanType)
          .timeout(const Duration(seconds: 12));
      if (Prefs.username != user) return null;
      if (loanEntity?.data?.searchResult == null) throw FormatException();
      final json = jsonEncode({
        'time': DateTime.now().toString().substring(0, 16),
        'loan': loanEntity!.toJson()
      });
      Prefs.prefs?.setString(key, json);
      final items = loanEntity!.data!.searchResult!;
      coverUrls = await Future.wait(items.map((item) async {
        try {
          return await BookSpider.getBookCoverUrl(
                  isbn: item?.isbn,
                  title: item?.title,
                  recordID: item?.recordId)
              .timeout(const Duration(seconds: 4));
        } catch (_) {
          return null;
        }
      }));
    } catch (_) {
      if (Prefs.username != user) return null;
      final cached = jsonDecode(Prefs.prefs?.getString(key) ?? 'null');
      if (cached == null) return null;
      loanEntity = LoanEntity.fromJson(cached['loan']);
      cachedAt = cached['time'];
      coverUrls =
          List<String?>.filled(loanEntity!.data!.searchResult!.length, null);
    }
    return MapEntry(coverUrls, loanEntity);
  }

  String? cachedAt;
}

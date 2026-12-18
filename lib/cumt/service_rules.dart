import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flying_kxz/model/prefs.dart';

class ServiceRules {
  static const sources = ['campus-service', 'jwxt-import'];
  static final _data = <String, Map>{};
  static final _key = SimplePublicKey(
      base64Decode('t6/m8MZb8CAfmcVEscETPvALCtQPUrAmdwDWxG8tHdo='),
      type: KeyPairType.ed25519);
  static dynamic _canonical(dynamic x) {
    if (x is List) return x.map(_canonical).toList();
    if (x is Map)
      return {
        for (final k in (x.keys.cast<String>().toList()..sort()))
          k: _canonical(x[k])
      };
    return x;
  }

  static Future<Map> verify(String raw, String source) async {
    if (raw.length > 262144) throw FormatException();
    final bundle = jsonDecode(raw) as Map;
    final signature =
        Signature(base64Decode(bundle.remove('signature')), publicKey: _key);
    if (bundle['keyId'] != 'primary-v1' ||
        bundle['enabled'] != true ||
        ![1, 2].contains(bundle['schemaVersion']) ||
        bundle['version'] is! String ||
        !await Ed25519().verify(utf8.encode(jsonEncode(_canonical(bundle))),
            signature: signature)) throw FormatException();
    final flows = bundle['workflows'] as Map;
    if (source == 'campus-service') {
      for (final id in ['campusCardRecharge', 'electricRecharge']) {
        final flow = flows[id];
        if (flow['target']['host'] != 'yktm.cumt.edu.cn' ||
            !['manual', 'automatic'].contains(flow['mode']))
          throw FormatException();
      }
    } else {
      if (flows['score']['target']['host'] != 'jwxt.cumt.edu.cn')
        throw FormatException();
      final page = flows['score']['pagination'];
      for (final name in ['firstPage', 'nextPage', 'loading', 'grid']) {
        if (!RegExp(r'^#[a-zA-Z0-9_-]{1,64}$')
            .hasMatch(page['selectors'][name])) throw FormatException();
      }
      if (page['maxPages'] is! int ||
          page['maxPages'] < 1 ||
          page['maxPages'] > 100) throw FormatException();
    }
    return bundle;
  }

  static Map? get pager =>
      _data['jwxt-import']?['workflows']['score']['pagination'];
  static bool manual(bool card) =>
      _data['campus-service']?['workflows']
          [card ? 'campusCardRecharge' : 'electricRecharge']['mode'] ==
      'manual';
  static String get summary => sources
      .map((s) =>
          (s == 'campus-service' ? '校园服务' : '成绩分页') +
          ' · ' +
          (_data[s]?['version'] ?? '内置'))
      .join('\n');
  static Future<int>? _pending;
  static Future<int> update({bool force = false}) =>
      _pending ??= _run(force).whenComplete(() {
        _pending = null;
      });
  static Future<int> _run(bool force) async {
    final prefs = Prefs.prefs!;
    int count = 0;
    final client = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
        followRedirects: false));
    for (final source in sources) {
      final key = 'verifiedRules.$source';
      final cached = prefs.getString(key);
      if (cached != null && !_data.containsKey(source)) {
        try {
          _data[source] = await verify(cached, source);
        } catch (_) {}
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!force &&
          _data.containsKey(source) &&
          now - (prefs.getInt('$key.time') ?? 0) < 21600000) continue;
      try {
        final res = await client.get<String>('https://atengmu.cn/rules/$source',
            options: Options(responseType: ResponseType.plain));
        final raw = res.data!;
        final parsed = await verify(raw, source);
        await prefs.setString(key, raw);
        await prefs.setInt('$key.time', now);
        _data[source] = parsed;
        count++;
      } catch (_) {/* 网络异常或签名无效时继续使用已验证的缓存。 */}
    }
    client.close();
    return count;
  }
}

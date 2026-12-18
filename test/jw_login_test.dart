import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/ui/jw_login.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('清除旧密文且不动其他数据，重复执行安全', () async {
    SharedPreferences.setMockInitialValues({});
    Prefs.prefs = await SharedPreferences.getInstance();
    Prefs.usernameJw = 'demo';
    Prefs.courseData = 'course';
    Prefs.scoreMap = 'score';
    for (final size in [64, 128, 192, 256, 384, 512]) {
      final cipher = base64Encode(List.filled(size, 251));
      Prefs.passwordJw = cipher;
      expect(JwLogin.script('demo', cipher), isNot(contains(cipher)));
      expect(await JwLogin.cleanCache(), isTrue);
      expect(await JwLogin.cleanCache(), isFalse);
      expect(Prefs.passwordJw, isNull);
      expect(Prefs.usernameJw, 'demo');
      expect(Prefs.courseData, 'course');
      expect(Prefs.scoreMap, 'score');
    }
  });
  test('正常密码不变，特殊字符按 JSON 转义', () async {
    SharedPreferences.setMockInitialValues({});
    Prefs.prefs = await SharedPreferences.getInstance();
    const sample = r"""demo'"\!中文+=""";
    Prefs.passwordJw = sample;
    expect(await JwLogin.cleanCache(), isFalse);
    expect(Prefs.passwordJw, sample);
    expect(JwLogin.script('demo', sample), contains(jsonEncode(sample)));
    expect(JwLogin.script(null, null), endsWith('(null,null);'));
  });
}

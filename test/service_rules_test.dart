import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flying_kxz/cumt/service_rules.dart';

void main() {
  for (final pair
      in {'campus-service': 'rules-check', 'jwxt-import': 'jw-live'}.entries) {
    final file = File('test/fixtures/${pair.value}.json');
    test('签名与篡改检测 ${pair.key}', () async {
      final raw = file.readAsStringSync();
      expect((await ServiceRules.verify(raw, pair.key))['enabled'], true);
      await expectLater(
          ServiceRules.verify(
              raw.replaceFirst('cumt.edu.cn', 'invalid.local'), pair.key),
          throwsFormatException);
    });
  }
}

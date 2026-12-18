// Modified by changan0617. See docs/campus-flow.md.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  testWidgets('本地文件目录使用系统提供的应用文档路径', (tester) async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    const path = '/mock/app/documents';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        expect(call.method, 'getApplicationDocumentsDirectory');
        return path;
      },
    );
    expect((await getApplicationDocumentsDirectory()).path, path);
  });
}

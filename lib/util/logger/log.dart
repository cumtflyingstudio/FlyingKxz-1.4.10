// Modified by changan0617. See docs/campus-flow.md.
import 'package:flutter/foundation.dart';

/// 仅在调试构建中记录页面和操作名。这里不接收业务数据，也不进行网络上报。
class Logger {
  static void log(String page, String action) {
    if (kDebugMode) debugPrint('[$page] $action');
  }
}

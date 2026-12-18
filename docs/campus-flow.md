# 校园功能适配说明

本补丁由 [changan0617](https://github.com/changan0617) 整理并借助 AI 开发和测试。以翔工作室公开的 [1.4.10](https://github.com/cumtflyingstudio/FlyingKxz-1.4.10/tree/e756f334f5b4bc775fa8d7e9007d06748b3e90d3) 为目标，移植 [后续公开代码](https://github.com/VaIOReTto1/FlyingKxz/tree/c4c9de5a96ba8e3c9850da34f4acf895697ad488) 和 [个人分支 1.6.35](https://github.com/changan0617/FlyingKxz/tree/8f3c40406330edf48a22ffc47e22567db4edbd53) 的功能。贡献沿用根目录 Apache-2.0 许可，原作者和第三方权利声明继续适用。

## 审阅顺序

1. 构建与迁移。检查 pubspec.yaml、android 和 ios 中的依赖、空安全迁移、Flutter 插件加载和平台配置。应用名、包名、版本号、默认背景和签名身份沿用目标仓库，未带入个人介绍、头像或分叉的升级渠道。关于页沿用后续公开版本的项目组资料。
2. 课表。查看 lib/pages/navigator_page_child/course_table。通过周次拖选、跨天框选和再次打开时的高亮确认范围。验证自定义块按当前查看周删除，其他周保留。课程缺少备注的修复与 PR #1 有交集。
3. 界面。查看 lib/ui/soft_glass.dart、lib/ui/navigator_liquid.dart 和 lib/pages/navigator_page.dart。柔光玻璃可关闭，切页时保留状态。
4. 校园功能。查看 lib/ui/jw_login.dart、lib/ui/webview_inapp.dart 和 lib/cumt/service_rules.dart。检查课程、成绩和考试导入，校园卡、电量、校园网、账号切换和借阅缓存。切换账号前留意本地课表和成绩共用的提示。

## 验证

使用 Flutter 3.24.5、Dart 3.5.4、JDK 17、Android SDK 35 和 Node.js 运行以下命令。

~~~sh
flutter pub get
flutter test --no-pub
node test/jw_login_web.cjs
flutter build apk --release --no-pub
~~~

未提供 android/key.properties 时生成未签名 release 包。正式发布需由维护者配置自己的密钥和版本号。公开版 1.4.10 的更新检查默认不联网；维护者确认接口可用后可在构建时加 --dart-define=KXZ_ENABLE_UPDATES=true，启用登录页、主页和手动检查。

## 合并前请核对

- 教务入口部分沿用 HTTP，记住密码仍使用本地偏好存储。模拟测试仅验证表单事件和缓存逻辑，未使用真实账号。建议核实学校 HTTPS 支持和凭据存储方式。
- 校园规则默认访问 atengmu.cn/rules，校验签名后缓存。请确认域名、公钥、充值流程和隐私说明符合维护方要求。未执行真实缴费。
- 未在 macOS 或 iOS 设备验证。请在合并前用目标 Xcode 和 CocoaPods 环境核对插件及签名设置。

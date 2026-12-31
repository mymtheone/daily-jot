// 回归测试：确保班表主界面在无界高度约束下完整渲染，不再因无限高 stretch 变空白。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_jot/widgets/main_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('班表主界面完整渲染', (tester) async {
    // 使用空的本地存储模拟首次打开 App
    SharedPreferences.setMockInitialValues({});
    final errors = <FlutterErrorDetails>[];
    // 记录渲染异常的同时保留默认控制台输出（FlutterError.presentError），
    // 保证 CI 日志能看到真实异常；此前只吞不打印会导致帧管线卡住、
    // 测试挂起 10 分钟直到超时，且日志里看不到根因。
    final originalOnError = FlutterError.onError;
    // 测试结束后恢复全局异常处理器，避免污染后续测试
    addTearDown(() => FlutterError.onError = originalOnError);
    FlutterError.onError = (details) {
      errors.add(details);
      FlutterError.presentError(details); // 保留默认控制台输出
    };

    // 按常见手机尺寸渲染主壳，等待异步排班数据加载完成
    await tester.binding.setSurfaceSize(const Size(393, 852));
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
    await tester.pump(const Duration(seconds: 2));

    // 不应出现渲染库断言（例如 BoxConstraints forces an infinite height）
    expect(errors, isEmpty, reason: '渲染不应产生布局异常');
    // 顶部日期、「现在值班」卡片与星期行都应可见
    expect(find.text('现在值班'), findsOneWidget);
    expect(find.text('今日分段'), findsOneWidget);
    expect(find.text('一'), findsOneWidget);
    // 显式设置 3 分钟超时：若再挂起可快速失败并打印已完成部分
  }, timeout: const Timeout(Duration(minutes: 3)));
}

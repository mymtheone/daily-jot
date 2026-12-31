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
    FlutterError.onError = errors.add;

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
  });
}

// 回归测试：确保班表主界面在无界高度约束下完整渲染，不再因无限高 stretch 变空白。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_jot/widgets/main_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('班表主界面完整渲染', (tester) async {
    // 使用空的本地存储模拟首次打开 App。
    // 注意：不要劫持 FlutterError.onError —— 自定义处理器会把异常管道
    // 与测试框架的 _pendingExceptionDetails 状态弄乱（binding 断言失败后
    // 测试挂死到超时且看不到根因）。不劫持时框架默认行为会在出现
    // 布局异常时立即打印真实异常并让测试快速失败，这正是我们想要的。
    SharedPreferences.setMockInitialValues({});

    // 按常见手机尺寸渲染主壳
    await tester.binding.setSurfaceSize(const Size(393, 852));
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
    // 放行真实异步：测试假时钟不推进真实 Future（本地存储/HTTP 快速失败），
    // TodayOverview 的排班加载必须靠 runAsync 真实等待才能完成
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // 顶部日期、「现在值班」卡片与星期行都应可见；
    // 若渲染中抛出布局异常，上面的 pump 会直接失败并打印真实异常。
    expect(find.text('现在值班'), findsOneWidget);
    expect(find.text('今日分段'), findsOneWidget);
    expect(find.text('一'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

// 临时诊断测试：复现主界面首帧与异步加载后的渲染异常，输出完整 FlutterError 堆栈。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:daily_jot/widgets/main_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('diagnose blank calendar', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final errors = <String>[];
    FlutterError.onError = (details) {
      errors.add(details.toString());
    };
    await tester.binding.setSurfaceSize(const Size(393, 852));
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
    await tester.pump(const Duration(seconds: 2));
    debugPrint('DIAG_COUNT=${errors.length}');
    for (var i = 0; i < errors.length; i++) {
      debugPrint('DIAG_ERROR_$i=${errors[i]}');
    }
    final text = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data)
        .toList();
    debugPrint('DIAG_TEXTS=$text');
  });
}

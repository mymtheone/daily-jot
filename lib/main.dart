import 'package:flutter/material.dart';

import 'widgets/main_shell.dart';

/// App 入口：底部「今日 / 班表 / 设置」三栏，节假日从网上获取（不申请日历权限）。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JotApp());
}

class JotApp extends StatelessWidget {
  const JotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '值班表',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: const MainShell(),
    );
  }
}

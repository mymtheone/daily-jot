import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'pages/home_page.dart';

/// App 入口。不引路由框架、不引状态管理框架，直接把首页挂给 MaterialApp。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  // device_calendar 4.x 的事件时间是 TZDateTime，需初始化时区库
  tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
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
      home: const HomePage(),
    );
  }
}

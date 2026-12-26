import 'package:flutter/material.dart';
import 'package:flutter_native_timezone/flutter_native_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'pages/home_page.dart';

/// App 入口。V1 不引路由框架、不引状态管理框架，直接把首页挂给 MaterialApp。
Future<void> main() async {
  // shared_preferences / device_calendar / flutter_native_timezone 都走平台通道。
  WidgetsFlutterBinding.ensureInitialized();
  await _initTimeZone();
  runApp(const JotApp());
}

/// device_calendar 4.x 的 Event.start/end 是 TZDateTime，
/// 必须初始化时区库并把 local 设成设备时区，否则写进系统日历的时间会偏移。
Future<void> _initTimeZone() async {
  tzdata.initializeTimeZones();
  try {
    final name = await FlutterNativeTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(name));
  } catch (_) {
    // 取不到设备时区时降级到东八区（国内值班场景）
    tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
  }
}

class JotApp extends StatelessWidget {
  const JotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '值班表',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: const HomePage(),
    );
  }
}

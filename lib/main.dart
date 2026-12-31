// 应用入口：初始化绑定、持久化与中文本地化后启动「福报」。

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/phone_calendar_service.dart';
import 'widgets/main_shell.dart';

/// App 入口：底部「今日 / 班表 / 设置」三栏，节假日从网上获取，
/// 农历 / 节气 / 节日优先从手机日历读取（只读权限），本地表兜底。
/// 微信清爽配色 + iOS 液态玻璃质感；强制中文时区/日历本地化，showDatePicker 显示中文。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PhoneCalendarService().applyCached();
  runApp(const JotApp());
}

/// 应用根组件：配置中文材质本地化、主题和主壳。
class JotApp extends StatelessWidget {
  const JotApp({super.key});

  @override
  /// 构建 MaterialApp，启用中文地区设置并加载 MainShell。
  Widget build(BuildContext context) {
    const seed = Color(0xFF3B6EF6);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      surface: const Color(0xFFF5F7FC),
      surfaceContainerLow: const Color(0xFFFFFFFF),
    );
    return MaterialApp(
      title: '福报',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF4F6FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xA8FFFFFF),
          foregroundColor: Color(0xFF1D212B),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: Color(0xFF1D212B),
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xB8FFFFFF),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.9)),
          ),
        ),
        dividerTheme: DividerThemeData(
          color: const Color(0x1F8C93A4),
          space: 1,
          thickness: 1,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: seed,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: seed,
            side: BorderSide(color: seed.withValues(alpha: 0.28)),
            backgroundColor: Colors.white.withValues(alpha: 0.75),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(vertical: 11),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.82),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: const Color(0x338C93A4)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: const Color(0x338C93A4)),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Color(0xE6FFFFFF),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
        // 二级页面 / 弹层统一微信清爽风：白玻璃底、细白边、大圆角、蓝色强调
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white.withValues(alpha: 0.78),
          selectedColor: seed,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.95)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF303644)),
          deleteIconColor: const Color(0xFF9AA1B0),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xF5FFFFFF),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titleTextStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2C3140),
          ),
        ),
        datePickerTheme: DatePickerThemeData(
          backgroundColor: const Color(0xF7FFFFFF),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xF5FFFFFF),
          contentTextStyle: const TextStyle(
            fontSize: 13,
            color: Color(0xFF303644),
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: seed,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        listTileTheme: const ListTileThemeData(
          iconColor: Color(0xFF8C93A4),
          textColor: Color(0xFF303644),
        ),
      ),
      home: const MainShell(),
    );
  }
}

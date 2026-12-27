import 'package:flutter/material.dart';

import '../pages/calendar_page.dart';
import '../pages/home_page.dart';
import '../pages/settings_page.dart';
import '../services/schedule_service.dart';

/// 底部导航栏：今日 / 班表 / 设置（与模拟器一致）。
/// 半透明玻璃底栏 + 胶囊高亮（微信清爽风 + iOS 液态玻璃），三个页面用 IndexedStack 保状态。
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _rebuildKey = 0;
  final ScheduleService _service = ScheduleService();

  void _switchTab(int index) {
    setState(() => _index = index);
  }

  Future<void> _refreshAll() async {
    await _service.refreshHolidays();
    if (!mounted) return;
    setState(() => _rebuildKey++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        key: ValueKey(_rebuildKey),
        index: _index,
        children: [
          HomePage(onSwitchTab: _switchTab),
          CalendarPage(onSwitchTab: _switchTab),
          SettingsPage(onSwitchTab: _switchTab, onHolidayUpdated: _refreshAll),
        ],
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.74),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
          boxShadow: [
            BoxShadow(
              color: const Color(0x1A2A3464),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              indicatorColor: const Color(0x223B6EF6),
              indicatorShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              height: 66,
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final selected = states.contains(WidgetState.selected);
                return TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected
                      ? const Color(0xFF3B6EF6)
                      : const Color(0xFF8B92A3),
                );
              }),
              iconTheme: WidgetStateProperty.resolveWith((states) {
                final selected = states.contains(WidgetState.selected);
                return IconThemeData(
                  size: 22,
                  color: selected
                      ? const Color(0xFF3B6EF6)
                      : const Color(0xFF8B92A3),
                );
              }),
            ),
            child: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _switchTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: '今日',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: '班表',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: '设置',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

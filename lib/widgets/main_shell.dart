import 'package:flutter/material.dart';

import '../pages/calendar_page.dart';
import '../pages/home_page.dart';
import '../pages/settings_page.dart';
import '../services/schedule_service.dart';

/// 底部导航栏：今日 / 班表 / 设置（与模拟器一致）。
/// 三个页面用 IndexedStack 保持各自状态；设置页刷新节假日后整体重建以同步排班。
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
      body: IndexedStack(
        key: ValueKey(_rebuildKey),
        index: _index,
        children: [
          HomePage(onSwitchTab: _switchTab),
          CalendarPage(onSwitchTab: _switchTab),
          SettingsPage(onSwitchTab: _switchTab, onHolidayUpdated: _refreshAll),
        ],
      ),
      bottomNavigationBar: NavigationBar(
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
    );
  }
}

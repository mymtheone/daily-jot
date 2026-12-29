import 'package:flutter/material.dart';

import '../pages/calendar_page.dart';
import '../pages/home_page.dart';
import '../pages/settings_page.dart';
import '../services/phone_calendar_service.dart';
import '../services/schedule_service.dart';

/// 底部导航栏：今日 / 班表 / 设置（与模拟器一致）。
/// 微信风平铺底栏（无椭圆外框、固定贴底），三页用 PageView 保状态并支持左右滑动切换。
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _rebuildKey = 0;
  final ScheduleService _service = ScheduleService();
  late final PageController _pageController = PageController(initialPage: _index);

  @override
  void initState() {
    super.initState();
    _autoSyncPhoneCalendar();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// 自动从手机日历（只读）获取农历 / 节气 / 节日，完成后重建各页以应用新数据。
  Future<void> _autoSyncPhoneCalendar() async {
    await PhoneCalendarService().sync();
    if (mounted) setState(() => _rebuildKey++);
  }

  /// 底部导航切页也用滑动过渡，与手势滑动观感一致（微信风）。
  void _switchTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _refreshAll() async {
    await _service.refreshHolidays();
    if (!mounted) return;
    setState(() => _rebuildKey++);
  }

  @override
  Widget build(BuildContext context) {
    const tabs = <(IconData, IconData, String)>[
      (Icons.home_outlined, Icons.home, '今日'),
      (Icons.calendar_month_outlined, Icons.calendar_month, '班表'),
      (Icons.settings_outlined, Icons.settings, '设置'),
    ];
    return Scaffold(
      // PageView 自带左右滑动切页 + 页面跟随手指的过渡动画（微信风），同时保状态。
      body: PageView(
        key: ValueKey(_rebuildKey),
        controller: _pageController,
        onPageChanged: (i) => setState(() => _index = i),
        children: [
          const HomePage(),
          const CalendarPage(),
          SettingsPage(onHolidayUpdated: _refreshAll),
        ],
      ),
      // 微信风平铺底栏：无椭圆外框、无胶囊高亮，固定在页面最下方。
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xF5FFFFFF),
          border: Border(
            top: BorderSide(color: Color(0x268C93A4), width: 0.6),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(
                    child: _tabButton(
                      index: i,
                      outlined: tabs[i].$1,
                      filled: tabs[i].$2,
                      label: tabs[i].$3,
                      selected: _index == i,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabButton({
    required int index,
    required IconData outlined,
    required IconData filled,
    required String label,
    required bool selected,
  }) {
    final color = selected
        ? const Color(0xFF3B6EF6)
        : const Color(0xFF8B92A3);
    return InkWell(
      onTap: () => _switchTab(index),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(selected ? filled : outlined, size: 22, color: color),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// 主壳：单页班表容器，负责手机日历同步、排班锚点与二级设置弹层。

import 'dart:ui';

import 'package:flutter/material.dart';

import '../pages/calendar_page.dart';
import '../pages/settings_page.dart';
import '../services/phone_calendar_service.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/focus_person_sheet.dart';

/// 主壳：只保留「班表」单页，无底栏、无左右切页与左右滑动动画。
/// 设置从班表页右上角弹出二级面板；上下滑动切月由班表页自己的竖向 PageView 负责。
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _reloadToken = 0;
  String? _focusPerson;
  bool _focusOnly = false;
  final ScheduleService _service = ScheduleService();
  final LocalStore _store = LocalStore();

  @override
  void initState() {
    super.initState();
    // 启动时恢复上次退出前的高亮/只看聚焦状态
    _restoreFocus();
    _autoSyncPhoneCalendar();
  }

  /// 从本地存储恢复聚焦人员与显示模式。
  Future<void> _restoreFocus() async {
    final person = await _store.loadFocusPerson();
    final only = await _store.loadFocusOnly();
    if (!mounted) return;
    setState(() {
      _focusPerson = person;
      _focusOnly = only;
    });
  }

  /// 自动从手机日历（只读）获取农历 / 节气 / 节日，完成后刷新班表数据。
  Future<void> _autoSyncPhoneCalendar() async {
    await PhoneCalendarService().sync();
    if (mounted) setState(() => _reloadToken++);
  }

  /// 点「保存」才把排班锚点更新为当天并重排；平时打开 App 沿用已锁定的锚点。
  /// 只刷新当前月数据，保持所在月份与页面不变。
  Future<void> _refreshAll() async {
    await _service.lockAnchorToToday();
    if (!mounted) return;
    setState(() => _reloadToken++);
  }

  /// 班表页「只看人员」弹层，选中状态直接作用于班表，并持久化（重启后保留）。
  Future<void> _openFocusSheet(List<String> people) async {
    final choice = await showFocusPersonSheet(
      context,
      people: people,
      current: _focusPerson,
      only: _focusOnly,
    );
    if (choice == null || !mounted) return;
    setState(() {
      _focusPerson = choice.person;
      _focusOnly = choice.only;
    });
    // 聚焦状态落盘：重启 App 后沿用
    await _store.saveFocusPerson(choice.person);
    await _store.saveFocusOnly(choice.only);
  }

  /// 从班表页右上角「设置」弹出设置面板（与其他二级页面一致的玻璃弹层）。
  Future<void> _openSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            height: MediaQuery.of(sheetContext).size.height * 0.86,
            color: Colors.white.withValues(alpha: 0.9),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                  // 头部仅标题；关闭按钮已删除，点遮罩空白处或下拉关闭
                  child: const Text(
                    '设置',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C3140),
                    ),
                  ),
                ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: sheetContext,
                    removeTop: true,
                    removeBottom: true,
                    child: SettingsPage(
                      onHolidayUpdated: _refreshAll,
                      onSaved: () => Navigator.pop(sheetContext),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  /// 构建单页主界面：仅承载 CalendarPage，通过 reloadToken 原地刷新。
  Widget build(BuildContext context) {
    return Scaffold(
      body: CalendarPage(
        reloadToken: _reloadToken,
        focusPerson: _focusPerson,
        focusOnly: _focusOnly,
        onOpenFocus: _openFocusSheet,
        onOpenSettings: _openSettingsSheet,
      ),
    );
  }
}

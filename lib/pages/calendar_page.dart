// 唯一主页面·班表页：日期农历、竖向切月日历、随月页滑动的现在值班（无背景）与更多菜单。

import 'dart:ui';

import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import 'home_page.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/day_detail_sheet.dart';
import '../widgets/duty_pay_sheet.dart';
import '../widgets/glass_button.dart';
import '../widgets/month_picker_sheet.dart';
import '../widgets/name_display.dart';
import '../utils/lunar_calendar.dart';

/// 唯一主页面 · 班表页：自绘 7 列月历（微信清爽风 + iOS 液态玻璃）。
/// 左上角显示当天日期与农历，右侧「今天 / 更多」玻璃胶囊，长按「今天」进入隐藏的值班费计算；
/// 上下滑动用竖向 PageView 跟手切月（26px 轻移淡入），月份栏与星期行固定不参与滑动。
/// 日期格子用固定较小行高，所有月份高度一致、不铺满屏幕；现在值班无背景，
/// 放在月页内日历网格下方，随月页一起滑动，仅今天所在月显示。
/// 界面不显示任何值班费信息与颜色图例。
/// 节假日 / 调休从网上获取，农历 / 节气 / 节日自动从手机日历只读获取；只排当月及之后，今天之前按今天的人员倒推。
class CalendarPage extends StatefulWidget {
  final int reloadToken;
  final String? focusPerson;
  final bool focusOnly;
  final Future<void> Function(List<String> people) onOpenFocus;
  final VoidCallback onOpenSettings;

  const CalendarPage({
    super.key,
    this.reloadToken = 0,
    required this.focusPerson,
    required this.focusOnly,
    required this.onOpenFocus,
    required this.onOpenSettings,
  });

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final _store = LocalStore();
  final _service = ScheduleService();
  static const int _centerPage = 240; // 以打开时的月份为中心，前后各 20 年
  static const int _totalPages = _centerPage * 2 + 1;

  late final DateTime _baseMonth;
  late final PageController _monthController;
  int _page = _centerPage;
  int _todayRefreshKey = 0; // 手动覆盖后联动刷新日历下方今日模块
  final Map<String, ScheduleBundle> _monthBundles = {};
  final Map<String, Map<String, List<DutySlot>>> _monthDays = {};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _baseMonth = DateTime(now.year, now.month, 1);
    _monthController = PageController(initialPage: _centerPage);
    _preload(_centerPage);
  }

  @override
  void didUpdateWidget(covariant CalendarPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reloadToken != oldWidget.reloadToken) {
      _reload();
      if (mounted) setState(() => _todayRefreshKey++);
    }
  }

  @override
  void dispose() {
    _monthController.dispose();
    super.dispose();
  }

  /// 把竖向 PageView 页码换算为月份，以打开时的月份为中心。
  DateTime _monthAt(int page) => DateTime(
        _baseMonth.year,
        _baseMonth.month + page - _centerPage,
        1,
      );

  /// 月份缓存键（year-month）。
  String _monthKey(DateTime m) => '${m.year}-${m.month}';

  /// 当前停留月份。
  DateTime get _currentMonth => _monthAt(_page);

  /// 预载当前及前后一个月的排班，保证跟手切月时相邻页数据已就绪。
  Future<void> _preload(int page) async {
    for (final delta in const [0, -1, 1]) {
      final p = page + delta;
      if (p < 0 || p >= _totalPages) continue;
      final m = _monthAt(p);
      final key = _monthKey(m);
      if (_monthBundles.containsKey(key)) continue;
      final bundle = await _service.fromMonthStartTo(
        DateTime(m.year, m.month + 1, 0),
      );
      if (!mounted) return;
      final byDay = <String, List<DutySlot>>{};
      for (final s in bundle.slots) {
        byDay.putIfAbsent(DutySlot.dayKey(s.date), () => []).add(s);
      }
      _monthBundles[key] = bundle;
      _monthDays[key] = byDay;
      setState(() {});
    }
  }

  /// 清空月份缓存并按当前页重新计算排班。
  Future<void> _reload() async {
    _monthBundles.clear();
    _monthDays.clear();
    await _preload(_page);
  }

  /// 跳转到指定年月并把页码裁剪到有效范围。
  /// 近距离（≤3 页）直接平滑滚动到目标页；远距离先即时落到目标页相邻页，
  /// 再平滑滑入最后一页——保留滚动动画观感，又避免长距离逐页渲染卡顿。
  /// 动画结束后双重校验：若动画中途被切月残留惯性（fling）打断带偏，
  /// 强制拉回目标页，保证点「当月 / 前往」必然停在同一个月。
  void _jumpTo(int year, int month) {
    var target = _centerPage +
        (year - _baseMonth.year) * 12 +
        (month - _baseMonth.month);
    if (target < 0) target = 0;
    if (target >= _totalPages) target = _totalPages - 1;
    if (target == _page) return;
    if (!_monthController.hasClients) return;
    setState(() => _page = target);
    final cur = _monthController.page?.round() ?? _page;
    // 校验兜底：动画结束后页面必须停在目标页，否则拉回
    void verify() {
      if (!mounted || !_monthController.hasClients) return;
      if (_monthController.page?.round() != target) {
        _monthController.jumpToPage(target);
      }
    }

    // 动画收尾后下一帧与 350ms 各校验一次
    void guardedAnimate(int from, int to, int ms) {
      _monthController.animateToPage(
        to,
        duration: Duration(milliseconds: ms),
        curve: Curves.easeOutCubic,
      ).whenComplete(() {
        WidgetsBinding.instance.addPostFrameCallback((_) => verify());
        Future.delayed(const Duration(milliseconds: 350), verify);
      });
    }

    if (cur == target) {
      // 当前页与目标页一致（可能是惯性中途），直接停住
      _monthController.jumpToPage(target);
    } else if ((target - cur).abs() <= 3) {
      guardedAnimate(cur, target, 300);
    } else {
      // 远距离：即时落到目标页相邻页，再平滑滑入目标页
      final near = (target + (target > cur ? -1 : 1)).clamp(0, _totalPages - 1);
      if (near == target) {
        _monthController.jumpToPage(target);
      } else {
        _monthController.jumpToPage(near);
        guardedAnimate(near, target, 260);
      }
    }
  }

  /// 回到今天所在月份。
  void _goToday() {
    final now = DateTime.now();
    _jumpTo(now.year, now.month);
  }

  /// 弹出「前往」年月面板，选中后跳转对应月份。
  Future<void> _openMonthPicker() async {
    final picked = await showMonthPickerSheet(
      context,
      year: _currentMonth.year,
      month: _currentMonth.month,
    );
    if (picked == null || !mounted) return;
    _jumpTo(picked.year, picked.month);
  }

  /// 打开「只看」人员选择面板。
  Future<void> _openFocus() => widget.onOpenFocus(
        _monthBundles[_monthKey(_currentMonth)]?.pickNames ?? const [],
      );

  /// 右上角「更多」收纳菜单：只看 / 前往 / 设置，与其他二级页面同款玻璃弹层。
  /// 隐藏的值班费计算入口已移到「今天」按钮长按，菜单项只响应短按。
  Future<void> _openMoreSheet() async {
    final items = <(String, String)>[
      (
        'focus',
        widget.focusPerson == null
            ? '只看'
            : '${displayName(widget.focusPerson!)}${widget.focusOnly ? ' · 只看' : ' · 高亮'}',
      ),
      ('go', '前往'),
      ('settings', '设置'),
    ];
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.9),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 「更多」标题已删除；点弹层外空白处关闭
                // 菜单项均为纯短按；隐藏的值班费入口已转移到「今天」按钮长按
                for (final e in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => Navigator.pop(sheetContext, e.$1),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.74),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.95),
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0F2A3464),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Text(
                              e.$2,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2C3140),
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: Color(0xFF3B6EF6),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'focus') {
      await _openFocus();
    } else if (choice == 'go') {
      await _openMonthPicker();
    } else if (choice == 'settings') {
      widget.onOpenSettings();
    }
  }

  /// 手动覆盖某班次的值班人并刷新日历与今日模块。
  Future<void> _onPersonChanged(DutySlot slot, String? name) async {
    slot.personName = name;
    if (name == null) {
      await _store.clearOverride(slot.id);
    } else {
      await _store.setOverride(slot.id, name);
    }
    await _reload();
    if (mounted) setState(() => _todayRefreshKey++);
  }

  /// 打开当天详情二级弹层，支持逐班次覆盖/恢复。
  Future<void> _openDay(
    DateTime d,
    ScheduleBundle bundle,
    Map<String, List<DutySlot>> byDay,
  ) async {
    await showDayDetailSheet(
      context,
      date: d,
      slots: byDay[DutySlot.dayKey(d)] ?? [],
      people: bundle.pickNames,
      // 实时读最新 bundle，恢复自动后不再残留「已手动覆盖」
      hasOverride: (id) =>
          _monthBundles[_monthKey(_currentMonth)]?.overrides.containsKey(id) ??
          false,
      onPersonChanged: _onPersonChanged,
      onRefresh: () async =>
          _monthDays[_monthKey(_currentMonth)]?[DutySlot.dayKey(d)] ?? [],
    );
  }

  @override
  /// 构建单页班表：日期农历与按钮栏、星期行、竖向切月日历（现在值班在当月页内随页滑动）。
  Widget build(BuildContext context) {
    final cm = _currentMonth;
    final now = DateTime.now();
    final todayKey = DutySlot.dayKey(now);
    final atThisMonth = cm.year == now.year && cm.month == now.month;
    final todayLunar = LunarCalendar.of(now);
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    // 星期行高度：日历网格用固定行高，不再按屏幕高度铺满
    const weekH = 28.0;

    // Stack：底层为正常班表页面，顶层为底部悬浮「今天」按钮（仅浏览其他月份时显示）
    return SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
        children: [
          // 顶部一行：左「当天日期 + 星期 + 农历」，右「更多」玻璃胶囊
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          // 左上角标题：当月显示完整年月日，跳转到其他月份显示该月年月
                          Text(
                            atThisMonth
                                ? '${now.year}年${now.month}月${now.day}日'
                                : '${cm.year}年${cm.month}月',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D212B),
                            ),
                          ),
                          // 星期仅当月显示（其他月份没有对应的今天星期）
                          if (atThisMonth) ...[
                            const SizedBox(width: 6),
                            Text(
                              '星期${weekdays[now.weekday - 1]}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF8C93A4),
                              ),
                            ),
                          ],
                        ],
                      ),
                      // 农历行仅当月显示（描述的是今天，跳转到其他月份时不适用）
                      if (atThisMonth && todayLunar != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${todayLunar.detailLabel} · '
                          '${todayLunar.ganZhiYear}${todayLunar.zodiac}年',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF3B6EF6),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 顶部只保留「更多」；「今天」移到页面底部悬浮（浏览当月时隐藏）。
                    // 长按「更多」保留值班费隐藏入口，保证当月也能进入。
                    GlassMiniButton(
                      icon: Icons.more_horiz,
                      horizontalPadding: 8,
                      // 聚焦（高亮/只看）生效后不再把「更多」变蓝胶囊，保持普通玻璃样式
                      foreground: const Color(0xFF3B6EF6),
                      onPressed: _openMoreSheet,
                      onLongPress: () => showDutyPaySheet(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // 星期行固定；竖向切月网格与现在值班（当月页）一起参与滑动
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: weekH,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Text('一'),
                      Text('二'),
                      Text('三'),
                      Text('四'),
                      Text('五'),
                      Text('六'),
                      Text('日'),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    scrollDirection: Axis.vertical,
                    controller: _monthController,
                    onPageChanged: (p) {
                      setState(() => _page = p);
                      _preload(p);
                    },
                    itemCount: _totalPages,
                    itemBuilder: (ctx, p) {
                      final m = _monthAt(p);
                      final key = _monthKey(m);
                      final bundle = _monthBundles[key];
                      final byDay = _monthDays[key] ?? {};
                      if (bundle == null) {
                        return const Center(
                            child: CircularProgressIndicator());
                      }
                      // 只有今天所在月才在网格下方显示现在值班，随月页一起滑动
                      final pageIsToday =
                          m.year == now.year && m.month == now.month;
                      return SingleChildScrollView(
                        child: Column(
                          children: [
                            _buildMonthGrid(m, bundle, byDay, todayKey),
                            if (pageIsToday)
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 8, 12, 6),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: TodayOverview(
                                    key: ValueKey(_todayRefreshKey),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
          ),
          // 顶层：右下角悬浮「当月」玻璃胶囊，浏览其他月份时淡入显示，
          // 回到当月淡出隐藏（同时忽略点击避免误触）；值班费隐藏入口只在「更多」长按
          Positioned(
            right: 16,
            bottom: 16,
            child: AnimatedOpacity(
                opacity: atThisMonth ? 0 : 1,
                duration: const Duration(milliseconds: 180),
                child: AnimatedScale(
                  scale: atThisMonth ? 0.8 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: IgnorePointer(
                    ignoring: atThisMonth,
                    // 手指从「当月」按钮上起手稍有位移时，竖向拖动手势由按钮
                    // 自己接管（空实现），不再漏给下方日历翻页产生大惯性滚动
                    child: GestureDetector(
                      onVerticalDragUpdate: (_) {},
                      onVerticalDragEnd: (_) {},
                      child: GlassMiniButton(
                        // 按钮文案「当月」：回到今天所在月份
                        label: '当月',
                        onPressed: _goToday,
                        horizontalPadding: 18,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 单月网格：固定行高（84px，容纳日期/农历/节日与最多 3 行班次不外漏），
  /// 所有月份高度一致，不铺满屏幕；内容超出格子时裁剪显示，避免重叠。
  Widget _buildMonthGrid(
    DateTime month,
    ScheduleBundle bundle,
    Map<String, List<DutySlot>> byDay,
    String todayKey,
  ) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month, 1);
    final leading = first.weekday - 1; // 周一 = 0
    final days = DateTime(month.year, month.month + 1, 0).day;
    final cells = ((leading + days) / 7).ceil() * 7;
    // 固定日期格子高度：84px 可完整容纳日期、农历/节日与最多 3 行班次，各月完全一致
    const cellExtent = 84.0;

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        mainAxisExtent: cellExtent,
      ),
      itemCount: cells,
      itemBuilder: (ctx, i) {
        final n = i - leading + 1;
        if (n < 1 || n > days) {
          return const SizedBox.shrink();
        }
        final d = DateTime(month.year, month.month, n);
        final key = DutySlot.dayKey(d);
        final list = byDay[key] ?? [];
        final isToday = key == todayKey;
        final type = list.isEmpty
            ? bundle.holidays.isHoliday(key)
                ? DayType.holiday
                : (bundle.holidays.isMakeUpDay(key)
                      ? DayType.makeUpWorkday
                      : (d.weekday == DateTime.saturday ||
                                d.weekday == DateTime.sunday
                            ? DayType.weekend
                            : DayType.workday))
            : list.first.dayType;
        final bg = dayBackground(cs, type);
        final holidayName = type == DayType.holiday
            ? LunarCalendar.holidayDisplayLabel(
                d,
                bundle.holidays.holidayName(key),
              )
            : null;
        final lunar = LunarCalendar.cellLabel(
          d,
          holidayName: holidayName,
        );
        final lunarColor = lunar.kind == 'festival'
            ? const Color(0xFFE25B59)
            : (lunar.kind == 'term'
                  ? const Color(0xFF2FA36B)
                  : const Color(0xFF8C93A4));
        return InkWell(
          onTap: () => _openDay(d, bundle, byDay),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 3, 3),
            // 固定行高后内容可能超格，裁剪避免与相邻格子重叠
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              // 当天在原底色（节假日/周末/补班/白）上向蓝混合一档，
              // 让整格有淡蓝着色而不只靠外框突出，也不覆盖日类型原色
              color: isToday
                  ? Color.lerp(
                      bg ?? Colors.white.withValues(alpha: 0.68),
                      const Color(0xFF3B6EF6),
                      0.10,
                    )
                  : (bg ?? Colors.white.withValues(alpha: 0.68)),
              border: Border.all(
                // 当天蓝描边；节假日 / 周末 / 补班日用同色系描边增强辨识度；普通日白描边
                color: isToday
                    ? const Color(0xFF3B6EF6)
                    : _typeBorderColor(type),
                width: isToday ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: isToday
                      ? const Color(0x403B6EF6)
                      : const Color(0x0F2A3464),
                  blurRadius: isToday ? 10 : 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 日期行：当天为蓝色圆形徽章，其余为普通数字；
                // 调休上班日的「班」字固定在日期同一行的最右端（不再单独占一行）
                Row(
                  children: [
                    if (isToday)
                      Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF3B6EF6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$n',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      )
                    else
                      Text(
                        '$n',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: _dateColor(type),
                        ),
                      ),
                    const Spacer(),
                    if (type == DayType.makeUpWorkday)
                      const Text(
                        '班',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2FA36B),
                        ),
                      ),
                  ],
                ),
                if (lunar.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      lunar.text,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: lunarColor,
                        height: 1.15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (type == DayType.holiday &&
                    holidayName != null &&
                    holidayName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      holidayName,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFFE25B59),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                // 班次行区域：占满格子剩余固定高度（84px 行高），内容超出时
                // 硬裁剪（不可滚动），避免 RenderFlex 溢出报错——测试用大字体
                // 或极端内容时不再把整帧渲染弄挂
                Expanded(
                  child: ClipRect(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(top: 1),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _slotLines(list.take(3), type),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 月历格里的班次行：「上下晚」标签缩小、人名放大并等比缩放不裁全名。
  /// 周末 / 节假日的全天班把姓名放到「全」的下一行，缩进与工作日「下 姓名」里的姓名起始位置一致。
  /// 聚焦某人时，命中行高亮；其余行在高亮模式下淡化、在只看模式下隐藏（保留占位）。
  List<Widget> _slotLines(Iterable<DutySlot> slots, DayType dayType) {
    const blue = Color(0xFF3B6EF6);
    final lines = <Widget>[];
    for (final s in slots) {
      final hit = widget.focusPerson != null && s.personName == widget.focusPerson;
      final labelStyle = TextStyle(
        fontSize: 8.5,
        color: hit ? blue : _partColor(s.part, dayType),
        fontWeight: hit
            ? FontWeight.w700
            : (dayType == DayType.workday ? FontWeight.w500 : FontWeight.w600),
      );
      final nameStyle = TextStyle(
        fontSize: 13,
        fontWeight: hit ? FontWeight.w700 : FontWeight.w500,
        color: hit ? blue : const Color(0xFF303644),
      );

      /// 统一包裹班次行的内边距；命中高亮只改文字颜色与加粗，不加胶囊底/描边。
      Widget wrap(Widget content) {
        Widget w = Padding(
          padding: const EdgeInsets.only(top: 0.5),
          child: content,
        );
        if (widget.focusPerson != null && !hit) {
          // 只看此人时透明度 0（占位不消失，格子高度不变）
          w = Opacity(opacity: widget.focusOnly ? 0 : 0.42, child: w);
        }
        return w;
      }

      /// 姓名在窄格子里等比缩小到刚好放得下，保证三字全名不会被裁掉。
      Widget fittedName(String name) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(name, style: nameStyle, maxLines: 1, softWrap: false),
      );

      if (s.part == ShiftPart.allDay) {
        // 全天班不再显示「全」字，姓名单行居中
        lines.add(
          wrap(
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  displayNameOrNull(s.personName) ?? '—',
                  style: nameStyle,
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ),
        );
      } else {
        lines.add(
          wrap(
            Row(
              children: [
                Text('${s.partShort} ', style: labelStyle),
                Expanded(
                  child: fittedName(displayNameOrNull(s.personName) ?? '—'),
                ),
              ],
            ),
          ),
        );
      }
    }
    return lines;
  }

  /// 按日类型返回日期数字颜色。
  Color _dateColor(DayType type) {
    switch (type) {
      case DayType.holiday:
        return const Color(0xFFE25B59);
      case DayType.weekend:
        return const Color(0xFF5C6ACB);
      case DayType.makeUpWorkday:
        return const Color(0xFF2FA36B);
      case DayType.workday:
        return const Color(0xFF2C3140);
    }
  }

  /// 普通日白描边；节假日 / 周末 / 补班日用各自色系半透明描边（alpha≈.32），
  /// 与加深的底色搭配，让三类格子与白底工作日一眼区分。
  Color _typeBorderColor(DayType type) {
    switch (type) {
      case DayType.holiday:
        return const Color(0x52E25B59);
      case DayType.weekend:
        return const Color(0x527084FA);
      case DayType.makeUpWorkday:
        return const Color(0x522FA36B);
      case DayType.workday:
        return Colors.white.withValues(alpha: 0.92);
    }
  }

  /// 「上 / 下 / 晚 / 全」标签色：周末 / 假期 / 补班日的柔和底色上加深一档，
  /// 与整体微信清爽风色板（珊瑚 / 靛蓝 / 薄荷）保持清晰对比。
  Color _partColor(ShiftPart part, DayType dayType) {
    final tinted = dayType != DayType.workday;
    switch (part) {
      case ShiftPart.afternoon:
        return tinted ? const Color(0xFFB8763A) : const Color(0xFFC9863B);
      case ShiftPart.night:
        return tinted ? const Color(0xFF5F64BE) : const Color(0xFF7A6BD6);
      case ShiftPart.allDay:
        return const Color(0xFFDC5B58);
      case ShiftPart.morning:
        return tinted ? const Color(0xFF7C8599) : const Color(0xFF8C93A4);
    }
  }
}

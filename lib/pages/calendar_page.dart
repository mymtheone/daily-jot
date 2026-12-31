// 唯一主页面·班表页：日期农历、现在值班卡片、竖向切月日历与更多菜单。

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
/// 左上角显示当天日期与农历，右侧「只看 / 今天 / 前往 / 设置」玻璃胶囊；
/// 上下滑动用竖向 PageView 跟手切月（26px 轻移淡入），月份栏与星期行固定不参与滑动。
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
  void _jumpTo(int year, int month) {
    var target = _centerPage +
        (year - _baseMonth.year) * 12 +
        (month - _baseMonth.month);
    if (target < 0) target = 0;
    if (target >= _totalPages) target = _totalPages - 1;
    _monthController.animateToPage(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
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
  /// 长按「只看」仍是隐藏的值班费计算入口。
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
                Row(
                  children: [
                    const Text(
                      '更多',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2C3140),
                      ),
                    ),
                    const Spacer(),
                    GlassMiniButton(
                      label: '关闭',
                      onPressed: () => Navigator.pop(sheetContext),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final e in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GestureDetector(
                      onLongPress: e.$1 == 'focus'
                          ? () {
                              Navigator.pop(sheetContext);
                              WidgetsBinding.instance.addPostFrameCallback(
                                (_) => showDutyPaySheet(context),
                              );
                            }
                          : null,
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
  /// 构建单页班表：日期农历与按钮栏、现在值班、星期行、竖向切月日历。
  Widget build(BuildContext context) {
    final cm = _currentMonth;
    final now = DateTime.now();
    final todayKey = DutySlot.dayKey(now);
    final atThisMonth = cm.year == now.year && cm.month == now.month;
    final todayLunar = LunarCalendar.of(now);
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    // 日历网格按剩余高度自适应行高；现在值班卡片在日历上方
    final leading = DateTime(cm.year, cm.month, 1).weekday - 1;
    final daysInMonth = DateTime(cm.year, cm.month + 1, 0).day;
    final rows = ((leading + daysInMonth) / 7).ceil();

    return SafeArea(
      child: Column(
        children: [
          // 顶部一行：左「当天日期 + 星期 + 农历」，右「今天 / 更多」玻璃胶囊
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
                          Text(
                            '${now.month}月${now.day}日',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D212B),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '星期${weekdays[now.weekday - 1]}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF8C93A4),
                            ),
                          ),
                        ],
                      ),
                      if (todayLunar != null) ...[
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
                    GlassMiniButton(
                      label: '今天',
                      dimmed: atThisMonth,
                      onPressed: _goToday,
                      horizontalPadding: 10,
                    ),
                    const SizedBox(width: 5),
                    GlassMiniButton(
                      icon: Icons.more_horiz,
                      horizontalPadding: 8,
                      background: widget.focusPerson == null
                          ? null
                          : const Color(0xFF3B6EF6),
                      foreground: widget.focusPerson == null
                          ? const Color(0xFF3B6EF6)
                          : Colors.white,
                      onPressed: _openMoreSheet,
                    ),
                  ],
                ),
              ],
            ),
          ),
          // 日历上方：现在值班（左侧姓名 + 右侧今日分段）
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: SizedBox(
              width: double.infinity,
              child: TodayOverview(
                key: ValueKey(_todayRefreshKey),
                focusPerson: widget.focusPerson,
                focusOnly: widget.focusOnly,
              ),
            ),
          ),
          // 星期行与竖向切月网格填满剩余高度
          Expanded(
            child: LayoutBuilder(
              builder: (context, cons) {
                const weekH = 28.0;
                const gap = 4.0;
                const bottomPad = 4.0;
                final cellExtent =
                    ((cons.maxHeight - weekH - bottomPad - gap * (rows - 1)) /
                            rows)
                        .clamp(84.0, 220.0)
                        .toDouble();
                return Column(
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
                    SizedBox(
                      height: cellExtent * rows + gap * (rows - 1) + bottomPad,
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
                          return Align(
                            alignment: Alignment.topCenter,
                            child: _buildMonthGrid(
                              m,
                              bundle,
                              byDay,
                              todayKey,
                              cellExtent,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 单月网格：行高按可用高度自适应，填满日历上方卡片以外的空间。
  Widget _buildMonthGrid(
    DateTime month,
    ScheduleBundle bundle,
    Map<String, List<DutySlot>> byDay,
    String todayKey,
    double cellExtent,
  ) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month, 1);
    final leading = first.weekday - 1; // 周一 = 0
    final days = DateTime(month.year, month.month + 1, 0).day;
    final cells = ((leading + days) / 7).ceil() * 7;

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
            decoration: BoxDecoration(
              color: bg ?? Colors.white.withValues(alpha: 0.68),
              border: Border.all(
                color: isToday
                    ? const Color(0xFF3B6EF6)
                    : Colors.white.withValues(alpha: 0.92),
                width: isToday ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: isToday
                      ? const Color(0x333B6EF6)
                      : const Color(0x0F2A3464),
                  blurRadius: isToday ? 10 : 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 突出当天日期：蓝色圆形日期徽章 + 蓝色描边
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
                if (type == DayType.makeUpWorkday)
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Text(
                      '班',
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(0xFF2FA36B),
                      ),
                    ),
                  ),
                const SizedBox(height: 1),
                ..._slotLines(list.take(3), type),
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

      /// 统一包裹班次行的内边距与圆角底色。
      Widget wrap(Widget content) {
        Widget w = Padding(
          padding: const EdgeInsets.only(top: 0.5),
          child: content,
        );
        if (hit) {
          w = Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: blue.withValues(alpha: 0.17),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: blue.withValues(alpha: 0.38)),
            ),
            child: w,
          );
        }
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

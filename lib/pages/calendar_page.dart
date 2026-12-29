import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/day_detail_sheet.dart';
import '../widgets/duty_pay_sheet.dart';
import '../widgets/focus_person_sheet.dart';
import '../widgets/glass_button.dart';
import '../widgets/month_picker_sheet.dart';
import '../widgets/name_display.dart';
import '../utils/lunar_calendar.dart';

/// 页面 2 · 班表页：自绘 7 列月历（微信清爽风 + iOS 液态玻璃）。
/// 顶部左侧显示年月，右侧「只看 / 今天 / 前往」三个玻璃胶囊：短按「只看」可选人高亮 / 只看此人，
/// 长按「只看」打开隐藏的值班费计算；「今天」回到本月，「前往」跳转指定年月；
/// 上下滑动用竖向 PageView 跟手切月（与左右切页动画一致），月份栏与星期行固定不参与滑动。
/// 界面不显示任何值班费信息与颜色图例。
/// 节假日 / 调休从网上获取，农历 / 节气 / 节日自动从手机日历只读获取；只排当月及之后，今天之前按今天的人员倒推。
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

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
  final Map<String, ScheduleBundle> _monthBundles = {};
  final Map<String, Map<String, List<DutySlot>>> _monthDays = {};
  String? _focusPerson;
  bool _focusOnly = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _baseMonth = DateTime(now.year, now.month, 1);
    _monthController = PageController(initialPage: _centerPage);
    _preload(_centerPage);
  }

  @override
  void dispose() {
    _monthController.dispose();
    super.dispose();
  }

  DateTime _monthAt(int page) => DateTime(
        _baseMonth.year,
        _baseMonth.month + page - _centerPage,
        1,
      );

  String _monthKey(DateTime m) => '${m.year}-${m.month}';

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

  Future<void> _reload() async {
    _monthBundles.clear();
    _monthDays.clear();
    await _preload(_page);
  }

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

  void _goToday() {
    final now = DateTime.now();
    _jumpTo(now.year, now.month);
  }

  Future<void> _openMonthPicker() async {
    final picked = await showMonthPickerSheet(
      context,
      year: _currentMonth.year,
      month: _currentMonth.month,
    );
    if (picked == null || !mounted) return;
    _jumpTo(picked.year, picked.month);
  }

  Future<void> _openFocusSheet() async {
    final bundle = _monthBundles[_monthKey(_currentMonth)];
    if (bundle == null) return;
    final choice = await showFocusPersonSheet(
      context,
      people: bundle.pickNames,
      current: _focusPerson,
      only: _focusOnly,
    );
    if (choice == null || !mounted) return;
    setState(() {
      _focusPerson = choice.person;
      _focusOnly = choice.only;
    });
  }

  Future<void> _onPersonChanged(DutySlot slot, String? name) async {
    slot.personName = name;
    if (name == null) {
      await _store.clearOverride(slot.id);
    } else {
      await _store.setOverride(slot.id, name);
    }
    await _reload();
  }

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
      hasOverride: (id) => bundle.overrides.containsKey(id),
      onPersonChanged: _onPersonChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cm = _currentMonth;
    final todayKey = DutySlot.dayKey(DateTime.now());
    final gz = LunarCalendar.yearGanZhiZodiac(cm.year, cm.month);

    return SafeArea(
      child: Column(
        children: [
          // 顶部一行：左「年月」，右「只看 / 今天 / 前往」三个玻璃胶囊
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '${cm.year} 年 ${cm.month} 月',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3140),
                          ),
                        ),
                        if (gz.isNotEmpty)
                          TextSpan(
                            text: '  $gz',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              color: Color(0xFF8C93A4),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: _openFocusSheet,
                      // 长按「只看」是隐藏入口，界面不露出任何费用信息
                      onLongPress: () => showDutyPaySheet(context),
                      child: GlassMiniButton(
                        label: _focusPerson == null
                            ? '只看'
                            : '${displayName(_focusPerson!)}${_focusOnly ? ' · 只看' : ' · 高亮'}',
                        horizontalPadding: 10,
                        background: _focusPerson == null
                            ? null
                            : const Color(0xFF3B6EF6),
                        foreground: _focusPerson == null
                            ? const Color(0xFF3B6EF6)
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 5),
                    GestureDetector(
                      onTap: _goToday,
                      child: const GlassMiniButton(
                        label: '今天',
                        horizontalPadding: 10,
                      ),
                    ),
                    const SizedBox(width: 5),
                    GlassMiniButton(
                      label: '前往',
                      horizontalPadding: 10,
                      onPressed: _openMonthPicker,
                    ),
                  ],
                ),
              ],
            ),
          ),
          // 星期行与月份栏留出间距
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 10),
            child: Row(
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
          // 竖向 PageView：与左右切页完全一致的跟手滑动过渡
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
                  return const Center(child: CircularProgressIndicator());
                }
                return Align(
                  alignment: Alignment.topCenter,
                  child: _buildMonthGrid(m, bundle, byDay, todayKey),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 单月网格：格子按内容高度（104px）排布，不拉伸铺满整屏。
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

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        mainAxisExtent: 104,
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

  /// 月历格里的班次行：人名统一 12px、等比缩放不裁全名。
  /// 周末 / 节假日的全天班把姓名放到「全」的下一行，缩进与工作日「下 姓名」里的姓名起始位置一致。
  /// 聚焦某人时，命中行高亮；其余行在高亮模式下淡化、在只看模式下隐藏（保留占位）。
  List<Widget> _slotLines(Iterable<DutySlot> slots, DayType dayType) {
    const blue = Color(0xFF3B6EF6);
    final lines = <Widget>[];
    for (final s in slots) {
      final hit = _focusPerson != null && s.personName == _focusPerson;
      final labelStyle = TextStyle(
        fontSize: 10,
        color: hit ? blue : _partColor(s.part, dayType),
        fontWeight: hit
            ? FontWeight.w700
            : (dayType == DayType.workday ? FontWeight.w500 : FontWeight.w600),
      );
      final nameStyle = TextStyle(
        fontSize: 12,
        fontWeight: hit ? FontWeight.w700 : FontWeight.w500,
        color: hit ? blue : const Color(0xFF303644),
      );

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
        if (_focusPerson != null && !hit) {
          // 只看此人时透明度 0（占位不消失，格子高度不变）
          w = Opacity(opacity: _focusOnly ? 0 : 0.42, child: w);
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
        lines.add(wrap(Text('${s.partShort} ', style: labelStyle)));
        // 固定 12px 缩进占位，与工作日「下 姓名」里的姓名起始位置一致
        lines.add(
          wrap(
            Row(
              children: [
                const SizedBox(width: 12),
                Expanded(
                  child: fittedName(displayNameOrNull(s.personName) ?? '—'),
                ),
              ],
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

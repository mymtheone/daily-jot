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
/// 长按「只看」打开隐藏的值班费计算；「今天」回到本月，「前往」跳转指定年月；上下滑动日历网格切月，
/// 月份栏固定不参与滑动。界面不显示任何值班费信息与颜色图例。
/// 节假日 / 调休从网上获取，农历 / 节气 / 节日自动从手机日历只读获取；只排当月及之后，今天之前按今天的人员倒推。
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final _store = LocalStore();
  final _service = ScheduleService();
  late int _year;
  late int _month;
  ScheduleBundle? _bundle;
  Map<String, List<DutySlot>> _byDay = {};
  int _monthDelta = 1; // 切月过渡方向：+1 看下月、-1 看上月
  int _dataRev = 0; // 新月份数据就绪后递增，避免用旧数据提前触发切月动画
  String? _focusPerson;
  bool _focusOnly = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _load();
  }

  Future<void> _load() async {
    // 从当月 1 号连续排到当前查看月份的月底，今天之前按今天的人员倒推
    final bundle = await _service.fromMonthStartTo(
      DateTime(_year, _month + 1, 0),
    );
    final byDay = <String, List<DutySlot>>{};
    for (final s in bundle.slots) {
      byDay.putIfAbsent(DutySlot.dayKey(s.date), () => []).add(s);
    }
    if (!mounted) return;
    setState(() {
      _bundle = bundle;
      _byDay = byDay;
      _dataRev++;
    });
  }

  void _changeMonth(int delta) {
    final d = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = d.year;
      _month = d.month;
      _monthDelta = delta;
    });
    _load(); // 保留旧网格直到新数据到达，切月不再闪 loading
  }

  void _jumpTo(int year, int month) {
    if (year == _year && month == _month) return;
    final forward = DateTime(year, month).isAfter(DateTime(_year, _month));
    setState(() {
      _year = year;
      _month = month;
      _monthDelta = forward ? 1 : -1;
    });
    _load();
  }

  void _goToday() {
    final now = DateTime.now();
    _jumpTo(now.year, now.month);
  }

  Future<void> _openMonthPicker() async {
    final picked = await showMonthPickerSheet(
      context,
      year: _year,
      month: _month,
    );
    if (picked == null || !mounted) return;
    _jumpTo(picked.year, picked.month);
  }

  Future<void> _openFocusSheet() async {
    final bundle = _bundle;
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
    await _load();
  }

  Future<void> _openDay(DateTime d) async {
    final bundle = _bundle;
    if (bundle == null) return;
    await showDayDetailSheet(
      context,
      date: d,
      slots: _byDay[DutySlot.dayKey(d)] ?? [],
      people: bundle.pickNames,
      hasOverride: (id) => bundle.overrides.containsKey(id),
      onPersonChanged: _onPersonChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(_year, _month, 1);
    final leading = first.weekday - 1; // 周一 = 0
    final days = DateTime(_year, _month + 1, 0).day;
    final cells = ((leading + days) / 7).ceil() * 7;
    final bundle = _bundle;

    return SafeArea(
      child: bundle == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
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
                                text: '$_year 年 $_month 月',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF2C3140),
                                ),
                              ),
                              if (LunarCalendar.yearGanZhiZodiac(
                                _year,
                                _month,
                              ).isNotEmpty)
                                TextSpan(
                                  text:
                                      '  ${LunarCalendar.yearGanZhiZodiac(_year, _month)}',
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
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 2, 4, 4),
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
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, cons) {
                      // 删除图例后让格子自适应填满剩余高度，避免底部一大片空白
                      final rows = cells ~/ 7;
                      final cellW = (cons.maxWidth - 8 - 6 * 4) / 7;
                      final cellH =
                          (cons.maxHeight - 4 - (rows - 1) * 4) / rows;
                      final ratio = cellH > 0 ? cellW / cellH : 0.46;
                      return GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        // 上下滑动切换月份；月份栏固定不参与滑动
                        onVerticalDragEnd: (details) {
                          final v = details.primaryVelocity;
                          if (v == null || v.abs() < 180) return;
                          _changeMonth(v < 0 ? 1 : -1);
                        },
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeOutCubic,
                          // 上下切月：新网格淡入并从对应方向轻移进入，旧网格反向淡出
                          transitionBuilder: (child, animation) {
                            final begin = Offset(
                              0,
                              _monthDelta > 0 ? 0.06 : -0.06,
                            );
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: begin,
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: GridView.builder(
                            key: ValueKey('grid-$_year-$_month-$_dataRev'),
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 7,
                                  mainAxisSpacing: 4,
                                  crossAxisSpacing: 4,
                                  childAspectRatio: ratio,
                                ),
                            itemCount: cells,
                            itemBuilder: (ctx, i) {
                              final n = i - leading + 1;
                              if (n < 1 || n > days) {
                                return const SizedBox.shrink();
                              }
                              final d = DateTime(_year, _month, n);
                              final key = DutySlot.dayKey(d);
                              final list = _byDay[key] ?? [];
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
                                onTap: () => _openDay(d),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(4, 5, 3, 4),
                                  decoration: BoxDecoration(
                                    color: bg ?? Colors.white.withValues(alpha: 0.68),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.92),
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0x0F2A3464),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            '$n',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              color: _dateColor(type),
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
                                      if (type == DayType.makeUpWorkday)
                                        const Padding(
                                          padding: EdgeInsets.only(top: 1),
                                          child: Text(
                                            '调休上班',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF2FA36B),
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 2),
                                      ..._slotLines(list.take(3), type),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      ),
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
    );
  }

  /// 月历格里的班次行：人名统一 12px、不换行。
  /// 周末 / 节假日的全天班把姓名放到「全」的下一行，缩进与工作日「下午」姓名位置一致。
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
          padding: const EdgeInsets.only(top: 1),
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

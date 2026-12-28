import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/day_detail_sheet.dart';
import '../widgets/duty_pay_sheet.dart';
import '../widgets/focus_person_sheet.dart';
import '../widgets/glass_button.dart';
import '../widgets/name_display.dart';
import '../utils/lunar_calendar.dart';

/// 页面 2 · 班表页：自绘 7 列月历（微信清爽风 + iOS 液态玻璃）。
/// 月份栏下方左侧「只看」+ 右侧「今天」两个同风格玻璃按钮：短按「只看」可选人高亮 / 只看此人，
/// 长按「只看」打开隐藏的值班费计算；「今天」只负责回到本月。界面不显示任何值班费信息。
/// 节假日 / 调休从网上获取，不读取手机日历；只排当月及之后，今天之前按今天的人员倒推。
class CalendarPage extends StatefulWidget {
  final void Function(int tab)? onSwitchTab;
  const CalendarPage({super.key, this.onSwitchTab});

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
  bool _loading = true;
  bool _rulesOpen = false;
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
      _loading = false;
    });
  }

  void _changeMonth(int delta) {
    final d = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = d.year;
      _month = d.month;
      _loading = true;
    });
    _load();
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _year = now.year;
      _month = now.month;
      _loading = true;
    });
    _load();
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

  String _rotatorSummary(ScheduleBundle b) {
    if (b.rotating.isEmpty || b.rotatingConfigs.isEmpty) {
      return '轮替人员未设置。';
    }
    final parts = <String>[];
    for (
      var i = 0;
      i < b.rotating.length && i < b.rotatingConfigs.length;
      i++
    ) {
      final c = b.rotatingConfigs[i];
      parts.add(
        '${displayName(b.rotating[i])}（${c.enabled ? c.rotateStart : '未设起始日'} / 每 ${c.rotateCycle} 天）',
      );
    }
    return '轮替人员各自按「首个轮替日 + 周期」顶班：${parts.join('、')}。';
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
      child: _loading || bundle == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // 月份切换
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _monthButton(Icons.chevron_left, () => _changeMonth(-1)),
                      RichText(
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
                                    _year, _month)
                                .isNotEmpty)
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
                      _monthButton(Icons.chevron_right, () => _changeMonth(1)),
                    ],
                  ),
                ),
                // 月份下方：左「只看」、右「今天」，同为玻璃胶囊按钮
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: _openFocusSheet,
                        // 长按「只看」是隐藏入口，界面不露出任何费用信息
                        onLongPress: () => showDutyPaySheet(context),
                        child: GlassMiniButton(
                          label: _focusPerson == null
                              ? '只看'
                              : '${displayName(_focusPerson!)}${_focusOnly ? ' · 只看' : ' · 高亮'}',
                          horizontalPadding: 13,
                          background: _focusPerson == null
                              ? null
                              : const Color(0xFF3B6EF6),
                          foreground: _focusPerson == null
                              ? const Color(0xFF3B6EF6)
                              : Colors.white,
                        ),
                      ),
                      GestureDetector(
                        onTap: _goToday,
                        child: const GlassMiniButton(
                          label: '今天',
                          horizontalPadding: 13,
                        ),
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
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                          childAspectRatio: 0.46,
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
                      final holidayName = bundle.holidays.holidayName(key);
                      final lunar = LunarCalendar.cellLabel(
                        d,
                        holidayName:
                            type == DayType.holiday ? holidayName : null,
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
                              if (type == DayType.holiday)
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Text(
                                    holidayName ?? '节假日',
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
                              ..._slotLines(list.take(3)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // 图例 + 折叠的规则说明（默认折叠，把空间让给更大的日历格子）
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.68),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        dayColorLegend(context),
                        const SizedBox(height: 5),
                        InkWell(
                          onTap: () => setState(() => _rulesOpen = !_rulesOpen),
                          child: Row(
                            children: [
                              const Text(
                                '规则说明与统计',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF6B7284),
                                ),
                              ),
                              Icon(
                                _rulesOpen
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                                size: 16,
                                color: const Color(0xFF8B92A3),
                              ),
                            ],
                          ),
                        ),
                        if (_rulesOpen) ...[
                          const SizedBox(height: 6),
                          Text(
                            '工作日 上午 08:00–12:00；下午 10–4 月 12:00–17:30、5–9 月 12:00–18:00；晚上 10–4 月 17:30–次日 08:00、5–9 月 18:00–次日 08:00。周末与节假日全天 08:00–次日 08:00。\n'
                            '节假日与调休从网上获取（国务院放假安排，无需日历权限），已识别 ${bundle.holidays.holidayCount} 个放假日 / ${bundle.holidays.makeUpCount} 个调休上班日。\n'
                            '${_rotatorSummary(bundle)}只排当月及之后（今天之前按今天的值班人员倒推），下个月自动延续上个月的顺序；点格子可单段微调。\n'
                            '点月份栏下方左侧「只看」可选一人，把他当月的排班高亮显示，或隐藏其他人、只显示他的排班；右侧「今天」回到本月。',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: const Color(0xFF7E8596),
                                  height: 1.6,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  /// 月历格里的班次行：人名统一 12px、不换行。
  /// 周末 / 节假日的全天班把姓名放到「全」的下一行，缩进与工作日「下午」姓名位置一致。
  /// 聚焦某人时，命中行高亮；其余行在高亮模式下淡化、在只看模式下隐藏（保留占位）。
  List<Widget> _slotLines(Iterable<DutySlot> slots) {
    const blue = Color(0xFF3B6EF6);
    final lines = <Widget>[];
    for (final s in slots) {
      final hit = _focusPerson != null && s.personName == _focusPerson;
      final labelStyle = TextStyle(
        fontSize: 10,
        color: hit ? blue : _partColor(s.part),
        fontWeight: hit ? FontWeight.w700 : FontWeight.w500,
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

      Widget rich(List<TextSpan> spans) => Text.rich(
        TextSpan(children: spans),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
      );

      if (s.part == ShiftPart.allDay) {
        lines.add(wrap(rich([TextSpan(text: '${s.partShort} ', style: labelStyle)])));
        // 固定 12px 缩进占位，与工作日「下 姓名」里的姓名起始位置一致
        lines.add(
          wrap(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 12),
                Text(
                  displayNameOrNull(s.personName) ?? '—',
                  style: nameStyle,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                ),
              ],
            ),
          ),
        );
      } else {
        lines.add(
          wrap(
            rich([
              TextSpan(text: '${s.partShort} ', style: labelStyle),
              TextSpan(
                text: displayNameOrNull(s.personName) ?? '—',
                style: nameStyle,
              ),
            ]),
          ),
        );
      }
    }
    return lines;
  }

  Widget _monthButton(IconData icon, VoidCallback onTap) {
    return GlassMiniButton(
      icon: icon,
      onPressed: onTap,
      foreground: const Color(0xFF5B6273),
      height: 32,
      horizontalPadding: 8,
    );
  }

  Color _dateColor(DayType type) {
    switch (type) {
      case DayType.holiday:
        return const Color(0xFFE25B59);
      case DayType.weekend:
        return const Color(0xFF6576DB);
      case DayType.makeUpWorkday:
        return const Color(0xFF2FA36B);
      case DayType.workday:
        return const Color(0xFF2C3140);
    }
  }

  Color _partColor(ShiftPart part) {
    switch (part) {
      case ShiftPart.afternoon:
        return const Color(0xFFC9863B);
      case ShiftPart.night:
        return const Color(0xFF7A6BD6);
      case ShiftPart.allDay:
        return const Color(0xFFE25B59);
      case ShiftPart.morning:
        return const Color(0xFF8C93A4);
    }
  }
}

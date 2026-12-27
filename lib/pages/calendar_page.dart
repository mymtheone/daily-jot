import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/day_detail_sheet.dart';
import '../widgets/duty_pay_sheet.dart';

/// 页面 2 · 班表页：自绘 7 列月历。
/// 右上角「今天」短按回到本月，长按打开值班费计算；不再有「同步到手机日历」按钮。
/// 节假日 / 调休从网上获取，不读取手机日历；只排今天及之后、跨月连续。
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

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _load();
  }

  Future<void> _load() async {
    // 从今天连续排到当前查看月份的月底，保证跨月轮换顺序与轮替日连续
    final bundle = await _service.fromTodayTo(DateTime(_year, _month + 1, 0));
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
        '${b.rotating[i]}（${c.enabled ? c.rotateStart : '未设起始日'} / 每 ${c.rotateCycle} 天）',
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

    return Scaffold(
      appBar: AppBar(
        title: Text('$_year 年 $_month 月值班表'),
        actions: [
          GestureDetector(
            onTap: _goToday,
            onLongPress: () => showDutyPaySheet(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text(
                  '今天',
                  style: TextStyle(
                    color: cs.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading || bundle == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        onPressed: () => _changeMonth(-1),
                        icon: const Icon(Icons.chevron_left),
                        tooltip: '上月',
                      ),
                      Text(
                        '$_year 年 $_month 月',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      IconButton(
                        onPressed: () => _changeMonth(1),
                        icon: const Icon(Icons.chevron_right),
                        tooltip: '下月',
                      ),
                    ],
                  ),
                  const Row(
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
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.all(4),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            childAspectRatio: 0.72,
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
                        return InkWell(
                          onTap: () => _openDay(d),
                          child: Container(
                            margin: const EdgeInsets.all(1),
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: bg,
                              border: Border.all(
                                color: cs.outlineVariant.withValues(alpha: 0.5),
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$n',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                if (type == DayType.holiday)
                                  Text(
                                    holidayName ?? '节假日',
                                    style: const TextStyle(fontSize: 8),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                if (type == DayType.makeUpWorkday)
                                  const Text(
                                    '调休上班',
                                    style: TextStyle(fontSize: 8),
                                  ),
                                const SizedBox(height: 2),
                                ...list
                                    .take(3)
                                    .map(
                                      (s) => Text(
                                        '${s.partLabel} ${s.personName ?? "—"}',
                                        style: const TextStyle(fontSize: 9),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        dayColorLegend(context),
                        const SizedBox(height: 6),
                        Text(
                          '工作日 上午 08:00–12:00；下午 10–4 月 12:00–17:30、5–9 月 12:00–18:00；晚上 10–4 月 17:30–次日 08:00、5–9 月 18:00–次日 08:00。周末与节假日全天 08:00–次日 08:00。已识别 ${bundle.holidays.holidayCount} 个节假日 / ${bundle.holidays.makeUpCount} 个调休上班日（从网上获取，无需日历权限）。${_rotatorSummary(bundle)}只排今天及之后，下个月自动延续上个月的顺序；点格子可单段微调，长按右上角「今天」计算值班费。',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

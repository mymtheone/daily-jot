import 'package:flutter/material.dart';
import '../engine/auto_scheduler.dart';
import '../engine/schedule_engine.dart';
import '../models/duty_slot.dart';
import '../services/calendar_sync.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/day_detail_sheet.dart';

/// 页面 2 · 班表页：自绘 7 列月历 + 重新排表 + 同步到手机日历。
/// 【已确认】班表页不再展示手机日历事件：手机日历只用于识别节假日 / 调休 + 同步班次。
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final _store = LocalStore();
  late int _year;
  late int _month;
  List<DutySlot> _slots = [];
  Map<String, List<DutySlot>> _byDay = {};
  List<String> _people = [];
  List<String> _rotating = [];
  int _cycleDays = 7;
  Map<String, String> _overrides = {};
  bool _loading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _load();
  }

  Future<void> _load() async {
    final people = await _store.loadPeople();
    final rotating = await _store.loadRotatingPeople();
    final cycleDays = await _store.loadCycleDays();
    final overrides = await _store.loadOverrides();
    // 读取手机日历只为识别节假日 / 调休（不再保存/展示日历事件）
    final data = await CalendarSync().retrieveCalendarData(_year, _month);
    final engine = ScheduleEngine(holidays: data.holidays);

    // 多取前后各 1 天，用于显示跨天夜班边界与相邻月份衔接
    final all = engine.range(
        DateTime(_year, _month, 0), DateTime(_year, _month + 1, 1));
    // 只排今天及之后的日期；今天之前留空，且不占轮换序号。
    // 轮替人员按周期顶替晚班（周末 / 节假日顶全天），手动覆盖优先。
    AutoScheduler.assign(
      all,
      people: people,
      overrides: overrides,
      fromDate: DateTime.now(),
      rotatingPeople: rotating,
      rotateCycleDays: cycleDays,
    );

    final byDay = <String, List<DutySlot>>{};
    for (final s in all) {
      byDay.putIfAbsent(DutySlot.dayKey(s.date), () => []).add(s);
    }
    if (!mounted) return;
    setState(() {
      _slots = all;
      _byDay = byDay;
      _people = people;
      _rotating = rotating;
      _cycleDays = cycleDays;
      _overrides = overrides;
      _loading = false;
    });
  }

  /// 手动覆盖可选的姓名：正式人员 + 轮替人员（去重）
  List<String> get _pickNames {
    final out = <String>[..._people];
    for (final r in _rotating) {
      if (!out.contains(r)) out.add(r);
    }
    return out;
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

  /// 按当前人员名单 + 轮替人员重算整月（名单存在本地，不落盘整表）
  Future<void> _reschedule() async {
    await _load();
    if (!mounted) return;
    final extra = _rotating.isEmpty ? '' : '，轮替 ${_rotating.length} 人';
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已按 ${_people.length} 人重新排表$extra')));
  }

  /// 弹层里改人后：就地改对象（弹层立刻刷新），再重载页面数据。
  /// name 传 null 表示「恢复自动」。
  Future<void> _onPersonChanged(DutySlot slot, String? name) async {
    slot.personName = name;
    if (name == null) {
      await _store.clearOverride(slot.id);
    } else {
      await _store.setOverride(slot.id, name);
    }
    await _load();
  }

  Future<void> _sync() async {
    setState(() => _syncing = true);
    final events = await _store.loadCalendarEvents();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthly = _slots
        .where((s) =>
            s.date.year == _year &&
            s.date.month == _month &&
            !s.date.isBefore(today))
        .toList();
    final r = await CalendarSync().sync(
      slots: monthly,
      events: events,
      protectBefore: today, // 历史上已同步的事件不删除
      onCreated: (id, eid) => _store.setCalendarEvent(id, eid),
      onDeleted: (id) => _store.removeCalendarEvent(id),
    );
    if (!mounted) return;
    setState(() => _syncing = false);
    final msg = r.error ??
        '同步完成：新增 ${r.created} / 更新 ${r.updated} / 删除 ${r.deleted}；${r.unassigned} 个未安排已跳过';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openDay(DateTime d) async {
    await showDayDetailSheet(
      context,
      date: d,
      slots: _byDay[DutySlot.dayKey(d)] ?? [],
      people: _pickNames,
      hasOverride: (id) => _overrides.containsKey(id),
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

    return Scaffold(
      appBar: AppBar(
        title: Text('$_year 年 $_month 月值班表'),
        actions: [
          _syncing
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : TextButton(
                  onPressed: _sync,
                  child: const Text('同步到手机日历'),
                ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                          onPressed: () => _changeMonth(-1),
                          icon: const Icon(Icons.chevron_left),
                          tooltip: '上月'),
                      TextButton(onPressed: _goToday, child: const Text('今天')),
                      IconButton(
                          onPressed: () => _changeMonth(1),
                          icon: const Icon(Icons.chevron_right),
                          tooltip: '下月'),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _reschedule,
                            child: Text(
                                '重新排表（${_people.length} 人${_rotating.isEmpty ? '' : ' · 轮替 ${_rotating.length} 人'}）'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Text('一'), Text('二'), Text('三'),
                      Text('四'), Text('五'), Text('六'), Text('日'),
                    ],
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.all(4),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7, childAspectRatio: 0.72),
                      itemCount: cells,
                      itemBuilder: (ctx, i) {
                        final n = i - leading + 1;
                        if (n < 1 || n > days) {
                          return const SizedBox.shrink();
                        }
                        final d = DateTime(_year, _month, n);
                        final list = _byDay[DutySlot.dayKey(d)] ?? [];
                        final type = list.isEmpty
                            ? DayType.workday
                            : list.first.dayType;
                        final bg = dayBackground(cs, type);
                        return InkWell(
                          onTap: () => _openDay(d),
                          child: Container(
                            margin: const EdgeInsets.all(1),
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: bg,
                              border: Border.all(
                                  color: cs.outlineVariant.withOpacity(0.5)),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('$n',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12)),
                                const SizedBox(height: 2),
                                ...list.take(3).map((s) => Text(
                                      '${s.partLabel} ${s.personName ?? "—"}',
                                      style: const TextStyle(fontSize: 9),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    )),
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
                          '工作日：上午 08:00–12:00 / 下午 12:00–17:30 / 晚上 17:30–次日 08:00；周末与节假日全天 00:00–24:00 不分。节假日 / 放假 / 调休来自手机系统日历，不联网。轮替人员每 $_cycleDays 天顶一次晚班（周末 / 节假日顶全天）。只排今天及之后，点格子可单段微调。',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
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

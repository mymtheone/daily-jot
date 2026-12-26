import 'package:flutter/material.dart';
import '../engine/auto_scheduler.dart';
import '../engine/schedule_engine.dart';
import '../services/calendar_sync.dart';
import '../models/duty_slot.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/person_sheet.dart';
import 'calendar_page.dart';
import 'settings_page.dart';

/// 页面 1 · 首页「今日值班」：当前时段值班人 + 今日分段 + 两个入口。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _store = LocalStore();
  List<DutySlot> _today = [];
  DutySlot? _current;
  List<String> _people = [];
  List<String> _rotating = [];
  Map<String, String> _overrides = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final people = await _store.loadPeople();
    final rotating = await _store.loadRotatingPeople();
    final cycleDays = await _store.loadCycleDays();
    final overrides = await _store.loadOverrides();
    // 节假日 / 调休 / 放假安排从手机系统日历读取（零联网）
    final data = await CalendarSync().retrieveCalendarData(now.year, now.month);
    final engine = ScheduleEngine(holidays: data.holidays);
    // 往前多取 2 天，才能命中「昨天 17:30 开始的跨天夜班」
    final around = engine.range(
        now.subtract(const Duration(days: 2)),
        now.add(const Duration(days: 1)));
    // 与班表页用同一个自动排班引擎（含轮替人员），保证同一段显示同一个人
    AutoScheduler.assign(
      around,
      people: people,
      overrides: overrides,
      fromDate: now,
      rotatingPeople: rotating,
      rotateCycleDays: cycleDays,
    );

    final key = DutySlot.dayKey(now);
    if (!mounted) return;
    setState(() {
      _today =
          around.where((s) => DutySlot.dayKey(s.date) == key).toList();
      _current = ScheduleEngine.currentSlot(now, around);
      _people = people;
      _rotating = rotating;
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

  /// 首页点某段 → 手动覆盖弹层 → 落盘并刷新。
  Future<void> _editPerson(DutySlot slot) async {
    final name = await showPersonSheet(
      context,
      title: '${slot.partLabel} ${slot.timeDetail}',
      people: _pickNames,
      hasOverride: _overrides.containsKey(slot.id),
      initial: slot.personName ?? '',
    );
    if (name == null) return;
    if (name.isEmpty) {
      await _store.clearOverride(slot.id); // 恢复自动
    } else {
      await _store.setOverride(slot.id, name);
    }
    await _load();
  }

  Future<void> _go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    await _load(); // 从班表页/设置页回来后按最新名单重算
  }

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    final name = (cur?.personName == null || cur!.personName!.isEmpty)
        ? '未安排'
        : cur.personName!;
    final subtitle =
        cur == null ? '当前无班次' : '${cur.partLabel} · ${cur.timeDetail}';
    final cs = Theme.of(context).colorScheme;
    final heroColor = _today.isEmpty
        ? cs.primaryContainer
        : (dayBackground(cs, _today.first.dayType) ?? cs.primaryContainer);

    return Scaffold(
      appBar: AppBar(title: const Text('今日值班')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      color: heroColor,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('现在值班'),
                            const SizedBox(height: 6),
                            Text(name,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium),
                            const SizedBox(height: 4),
                            Text(subtitle,
                                style: Theme.of(context).textTheme.bodyMedium),
                            const SizedBox(height: 6),
                            Text(
                                '已按 ${_people.length} 人自动排表（今天及之后）'
                                '${_rotating.isEmpty ? '' : ' · 轮替 ${_rotating.length} 人'}',
                                style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                            child: Text('今日分段',
                                style: Theme.of(context).textTheme.titleMedium),
                          ),
                          ..._today.map((s) => ListTile(
                                title: Text(s.partLabel),
                                subtitle: Text(
                                    '${s.personName ?? '未安排'} · ${s.timeDetail}' +
                                        (_overrides.containsKey(s.id)
                                            ? ' · 已手动覆盖'
                                            : '')),
                                trailing: TextButton(
                                  onPressed: () => _editPerson(s),
                                  child: const Text('修改'),
                                ),
                                onTap: () => _editPerson(s),
                              )),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => _go(const CalendarPage()),
                      child: const Text('查看整月班表'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => _go(const SettingsPage()),
                      child: const Text('人员 / 节假日 / 设置'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

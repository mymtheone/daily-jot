import 'package:flutter/material.dart';

import '../engine/schedule_engine.dart';
import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/glass_button.dart';
import '../widgets/name_display.dart';
import '../widgets/person_sheet.dart';

/// 页面 1 · 首页「今日值班」：当前时段值班人 + 今日分段 + 两个入口。
class HomePage extends StatefulWidget {
  final void Function(int tab)? onSwitchTab;
  const HomePage({super.key, this.onSwitchTab});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _store = LocalStore();
  final _service = ScheduleService();
  List<DutySlot> _today = [];
  DutySlot? _current;
  ScheduleBundle? _bundle;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    // 与班表页共用排班服务（当月 1 号起、含今天之前倒推、跨月延续、含轮替人员）
    final bundle = await _service.fromMonthStartTo(
      DateTime(now.year, now.month, now.day + 1),
    );
    final key = DutySlot.dayKey(now);
    final today = bundle.slots
        .where((s) => DutySlot.dayKey(s.date) == key)
        .toList();
    final current = ScheduleEngine.currentSlot(now, bundle.slots);
    if (!mounted) return;
    setState(() {
      _bundle = bundle;
      _today = today;
      _current = current;
      _loading = false;
    });
  }

  /// 首页点某段 → 手动覆盖弹层 → 落盘并刷新。
  Future<void> _editPerson(DutySlot slot) async {
    final bundle = _bundle;
    if (bundle == null) return;
    final name = await showPersonSheet(
      context,
      title: '${slot.partLabel} ${slot.timeDetail}',
      people: bundle.pickNames,
      hasOverride: bundle.overrides.containsKey(slot.id),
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

  void _go(int tab) {
    final cb = widget.onSwitchTab;
    if (cb != null) {
      cb(tab); // 通过底部导航栏切换
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = _current;
    final name = (cur?.personName == null || cur!.personName!.isEmpty)
        ? '未安排'
        : cur.personName!;
    final subtitle = cur == null
        ? '当前无班次'
        : '${cur.partLabel} · ${cur.timeDetail}';
    final cs = Theme.of(context).colorScheme;
    final heroColor = _today.isEmpty
        ? cs.primaryContainer
        : (dayBackground(cs, _today.first.dayType) ?? cs.primaryContainer);
    final bundle = _bundle;
    final rotText = (bundle != null && bundle.hasActiveRotating)
        ? ' · 轮替 ${bundle.rotating.length} 人'
        : '';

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
                            Text(
                              displayName(name),
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '已按 ${bundle?.people.length ?? 0} 人自动排表（当月及之后）$rotText',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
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
                            child: Text(
                              '今日分段',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          ..._today.map(
                            (s) => ListTile(
                              title: Text(s.partLabel),
                              subtitle: Text(
                                '${displayNameOrNull(s.personName) ?? '未安排'} · ${s.timeDetail}' +
                                    ((bundle?.overrides.containsKey(s.id) ??
                                            false)
                                        ? ' · 已手动覆盖'
                                        : ''),
                              ),
                              trailing: GlassMiniButton(
                                label: '修改',
                                onPressed: () => _editPerson(s),
                              ),
                              onTap: () => _editPerson(s),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => _go(1),
                      child: const Text('查看整月班表'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => _go(2),
                      child: const Text('人员 / 节假日 / 设置'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

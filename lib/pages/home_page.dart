import 'dart:async';

import 'package:flutter/material.dart';

import '../engine/schedule_engine.dart';
import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../utils/lunar_calendar.dart';
import '../widgets/day_colors.dart';
import '../widgets/name_display.dart';
import '../widgets/person_sheet.dart';

/// 页面 1 · 首页「今日值班」：当天日期与农历 + 当前时段值班人 + 今日分段。
class HomePage extends StatefulWidget {
  final String? focusPerson;
  final bool focusOnly;

  const HomePage({
    super.key,
    required this.focusPerson,
    required this.focusOnly,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _store = LocalStore();
  final _service = ScheduleService();
  List<DutySlot> _today = [];
  DutySlot? _current;
  ScheduleBundle? _bundle;
  bool _loading = true;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 打开 App 立即读取系统时间，并定时/回到前台刷新「现在值班」
    _load();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _load();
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

    return Scaffold(
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, cons) {
                  // 内容在可用高度内垂直居中，避免「上面挤、下面一大片空白」
                  final minH = cons.maxHeight > 104 ? cons.maxHeight - 104 : 0.0;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: minH),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _todayBar(),
                          const SizedBox(height: 12),
                          _glassCard(
                            tint: heroColor,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                24,
                                20,
                                26,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 4,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF3B6EF6),
                                          borderRadius:
                                              BorderRadius.circular(2),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        '现在值班',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF6B78A8),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  _focusPill(
                                    text: displayName(name),
                                    person: cur?.personName,
                                    style: Theme.of(context)
                                            .textTheme
                                            .displaySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: const Color(0xFF2C3140),
                                            ) ??
                                        const TextStyle(
                                          fontSize: 34,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF2C3140),
                                        ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 1,
                                    ),
                                    radius: BorderRadius.circular(16),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    subtitle,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF6B78A8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _glassCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    16,
                                    18,
                                    6,
                                  ),
                                  child: Text(
                                    '今日分段',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                ..._today.map((s) {
                                  final hit = widget.focusPerson != null &&
                                      s.personName == widget.focusPerson;
                                  final tile = ListTile(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    title: Text(
                                      s.partLabel,
                                      style: hit
                                          ? const TextStyle(
                                              color: Color(0xFF3B6EF6),
                                              fontWeight: FontWeight.w600,
                                            )
                                          : null,
                                    ),
                                    subtitle: Text(
                                      '${displayNameOrNull(s.personName) ?? '未安排'} · ${s.timeDetail}' +
                                          ((bundle?.overrides.containsKey(
                                                    s.id,
                                                  ) ??
                                                  false)
                                              ? ' · 已手动覆盖'
                                              : ''),
                                      style: hit
                                          ? const TextStyle(
                                              color: Color(0xFF3B6EF6),
                                            )
                                          : null,
                                    ),
                                    onTap: () => _editPerson(s),
                                  );
                                  Widget row = hit
                                      ? Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF3B6EF6)
                                                .withValues(alpha: 0.13),
                                            border: Border.all(
                                              color: const Color(0xFF3B6EF6)
                                                  .withValues(alpha: 0.3),
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: tile,
                                        )
                                      : tile;
                                  if (widget.focusPerson != null && !hit) {
                                    row = Opacity(
                                      opacity: widget.focusOnly ? 0 : 0.42,
                                      child: row,
                                    );
                                  }
                                  return row;
                                }),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  /// 当天日期与农历条：公历、星期、农历 / 节气 / 节日 / 干支生肖。
  Widget _todayBar() {
    final d = DateTime.now();
    final lunar = LunarCalendar.of(d);
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF3B6EF6).withValues(alpha: 0.07),
        border: Border.all(color: Colors.white.withValues(alpha: 0.92)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F2A3464),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${d.month}月${d.day}日',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1D212B),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '星期${weekdays[d.weekday - 1]}',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF8C93A4),
                ),
              ),
            ],
          ),
          if (lunar != null) ...[
            const SizedBox(height: 3),
            Text(
              '${lunar.detailLabel} · ${lunar.ganZhiYear}${lunar.zodiac}年',
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF3B6EF6),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 「只看」命中时给姓名加淡蓝小胶囊，未命中按只看/高亮模式淡化或隐藏。
  Widget _focusPill({
    required String text,
    required String? person,
    required TextStyle style,
    required EdgeInsets padding,
    required BorderRadius radius,
  }) {
    if (widget.focusPerson == null) {
      return Text(text, style: style);
    }
    if (person == widget.focusPerson) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0xFF3B6EF6).withValues(alpha: 0.15),
          border: Border.all(
            color: const Color(0xFF3B6EF6).withValues(alpha: 0.38),
          ),
          borderRadius: radius,
        ),
        child: Text(
          text,
          style: style.copyWith(color: const Color(0xFF3B6EF6)),
        ),
      );
    }
    return Opacity(
      opacity: widget.focusOnly ? 0 : 0.42,
      child: Text(text, style: style),
    );
  }

  /// 微信清爽风玻璃卡片：半透明白 + 细白边 + 柔和阴影，主卡片带日期类型的淡色渐变。
  Widget _glassCard({required Widget child, Color? tint}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: tint == null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tint.withValues(alpha: 0.92),
                  Colors.white.withValues(alpha: 0.78),
                ],
              ),
        color: tint == null ? Colors.white.withValues(alpha: 0.72) : null,
        border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x142A3464),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: child,
      ),
    );
  }
}

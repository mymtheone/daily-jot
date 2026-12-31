// 今日概览组件：现在值班姓名与今日分段，可点击覆盖值班人员。

import 'dart:async';

import 'package:flutter/material.dart';

import '../engine/schedule_engine.dart';
import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/day_colors.dart';
import '../widgets/name_display.dart';
import '../widgets/person_sheet.dart';

/// 班表页日历网格下方的今日信息模块：当前时段值班人 + 今日分段（合并卡片）。
/// 当天日期与农历显示在班表页左上角。
class TodayOverview extends StatefulWidget {
  final String? focusPerson;
  final bool focusOnly;
  /// 班表页下方区域略紧凑，便于填满空白区。
  final bool compact;

  const TodayOverview({
    super.key,
    required this.focusPerson,
    required this.focusOnly,
    this.compact = true,
  });

  @override
  State<TodayOverview> createState() => _TodayOverviewState();
}

class _TodayOverviewState extends State<TodayOverview>
    with WidgetsBindingObserver {
  final _store = LocalStore();
  final _service = ScheduleService();
  List<DutySlot> _today = [];
  DutySlot? _current;
  ScheduleBundle? _bundle;
  bool _loading = true;
  Timer? _clockTimer;

  @override
  /// 注册应用生命周期监听并加载今日排班。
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
  /// 注销生命周期监听，避免内存泄漏。
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  /// 回到前台时重新读取今日排班，保证覆盖与跨天状态最新。
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _load();
  }

  /// 读取今天（含跨夜班次）的排班与当前时段。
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
  /// 构建左右布局：左为现在值班，右为今日分段。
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

    if (_loading) {
      return const SizedBox(height: 120);
    }
    // 直接返回自适应高度的玻璃卡片：父级 Column 的高度约束是无界的，
    // 若在 Row 中使用 crossAxisAlignment.stretch 会把无限高传给子组件导致整帧布局失败。
    return _glassCard(
      tint: heroColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          // 顶部对齐，左右两列高度由内容决定，避免无限高 stretch
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                // 左：现在值班
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 14,
                            decoration: BoxDecoration(
                              color: const Color(0xFF3B6EF6),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            '现在值班',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF6B78A8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _focusPill(
                        text: displayName(name),
                        person: cur?.personName,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2C3140),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 1,
                        ),
                        radius: BorderRadius.circular(16),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6B78A8),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  color: const Color(0x298C93A4),
                ),
                const SizedBox(width: 12),
                // 右：今日分段
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '今日分段',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6B78A8),
                        ),
                      ),
                      ..._today.map((s) => _segRow(s, bundle)),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
  }

  /// 右侧今日分段单行：点击即可修改该段人员。
  Widget _segRow(DutySlot s, ScheduleBundle? bundle) {
    final hit = widget.focusPerson != null &&
        s.personName == widget.focusPerson;
    final overridden = bundle?.overrides.containsKey(s.id) ?? false;
    Widget row = InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _editPerson(s),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${s.partLabel} · ${displayNameOrNull(s.personName) ?? '未安排'}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: hit ? FontWeight.w600 : FontWeight.w500,
                    color: hit ? const Color(0xFF3B6EF6) : const Color(0xFF1D212B),
                  ),
                ),
                if (overridden) ...[
                  const SizedBox(width: 4),
                  const Text(
                    '已覆盖',
                    style: TextStyle(fontSize: 9, color: Color(0xFF3B6EF6)),
                  ),
                ],
              ],
            ),
            Text(
              s.timeDetail,
              style: const TextStyle(fontSize: 10, color: Color(0xFF8C93A4)),
            ),
          ],
        ),
      ),
    );
    if (hit) {
      row = Container(
        decoration: BoxDecoration(
          color: const Color(0xFF3B6EF6).withValues(alpha: 0.13),
          border: Border.all(
            color: const Color(0xFF3B6EF6).withValues(alpha: 0.3),
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: row,
      );
    }
    if (widget.focusPerson != null && !hit) {
      row = Opacity(opacity: widget.focusOnly ? 0 : 0.42, child: row);
    }
    return row;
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


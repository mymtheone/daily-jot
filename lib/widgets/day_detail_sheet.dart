import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../utils/lunar_calendar.dart';
import 'day_colors.dart';
import 'glass_button.dart';
import 'name_display.dart';
import 'person_sheet.dart';

/// 当日详情底部弹层：列出当天所有班次，每行可手动覆盖。
/// 【已确认】不读取手机日历，节假日 / 调休从网上获取。
Future<void> showDayDetailSheet(
  BuildContext context, {
  required DateTime date,
  required List<DutySlot> slots,
  required List<String> people,
  required bool Function(String slotId) hasOverride,
  required Future<void> Function(DutySlot slot, String? name) onPersonChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _DayDetailSheet(
      date: date,
      slots: slots,
      people: people,
      hasOverride: hasOverride,
      onPersonChanged: onPersonChanged,
    ),
  );
}

class _DayDetailSheet extends StatefulWidget {
  final DateTime date;
  final List<DutySlot> slots;
  final List<String> people;
  final bool Function(String slotId) hasOverride;
  final Future<void> Function(DutySlot slot, String? name) onPersonChanged;

  const _DayDetailSheet({
    required this.date,
    required this.slots,
    required this.people,
    required this.hasOverride,
    required this.onPersonChanged,
  });

  @override
  State<_DayDetailSheet> createState() => _DayDetailSheetState();
}

class _DayDetailSheetState extends State<_DayDetailSheet> {
  @override
  Widget build(BuildContext context) {
    final type = widget.slots.isEmpty ? '' : widget.slots.first.typeLabel;
    final d = widget.date;
    final lunar = LunarCalendar.of(d);
    final cs = Theme.of(context).colorScheme;
    final barColor = widget.slots.isEmpty
        ? cs.primaryContainer
        : (dayBackground(cs, widget.slots.first.dayType) ??
              cs.primaryContainer);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              height: 4,
              child: Container(
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${d.month}月${d.day}日 · $type',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (lunar != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '${lunar.detailLabel} · ${lunar.ganZhiYear}${lunar.zodiac}年',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8C93A4),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            ...widget.slots.map((s) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${s.partLabel}　${displayNameOrNull(s.personName) ?? '未安排'}',
                ),
                subtitle: Text(
                  s.timeDetail +
                      (s.isOvernight ? ' · 跨天' : '') +
                      (widget.hasOverride(s.id) ? ' · 已手动覆盖' : ''),
                ),
                trailing: GlassMiniButton(
                  label: '修改',
                  onPressed: () async {
                    final name = await showPersonSheet(
                      context,
                      title: '${s.partLabel} ${s.timeDetail}',
                      people: widget.people,
                      hasOverride: widget.hasOverride(s.id),
                      initial: s.personName ?? '',
                    );
                    if (name == null) return;
                    await widget.onPersonChanged(s, name.isEmpty ? null : name);
                    if (mounted) setState(() {});
                  },
                ),
              );
            }),
            const SizedBox(height: 8),
            Text(
              '工作日：上午 08:00–12:00；下午 10–4 月 12:00–17:30、5–9 月 12:00–18:00；晚上 10–4 月 17:30–次日 08:00、5–9 月 18:00–次日 08:00。周末与节假日全天 08:00–次日 08:00 不分。前一天下午与第二天上午、晚上为同一人；轮替人员按各自「首个轮替日 + 周期」顶替晚班（周末 / 节假日顶全天）；节假日 / 放假 / 调休从网上获取，不读取手机日历；只排当月及之后（今天之前按今天的人员倒推）、跨月连续，这里可单段微调。',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Color(0xFF8C93A4)),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: GlassMiniButton(
                label: '关闭',
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

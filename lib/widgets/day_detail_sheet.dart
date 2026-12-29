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
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        // 限制高度并可滚动，避免手机上内容过高导致弹层溢出或按钮被顶出屏幕
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${d.month}月${d.day}日 · $type',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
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
                ...widget.slots.map(
                  (s) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${s.partLabel}　${displayNameOrNull(s.personName) ?? '未安排'}',
                    ),
                    subtitle: Text(
                      s.timeDetail +
                          (s.isOvernight ? ' · 跨天' : '') +
                          (widget.hasOverride(s.id) ? ' · 已手动覆盖' : ''),
                    ),
                    // 微信风：整行点击修改，不额外占宽度的「修改」按钮
                    onTap: () async {
                      final name = await showPersonSheet(
                        context,
                        title: '${s.partLabel} ${s.timeDetail}',
                        people: widget.people,
                        hasOverride: widget.hasOverride(s.id),
                        initial: s.personName ?? '',
                      );
                      if (name == null) return;
                      await widget.onPersonChanged(
                        s,
                        name.isEmpty ? null : name,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                ),
                const SizedBox(height: 8),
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
        ),
      ),
    );
  }
}

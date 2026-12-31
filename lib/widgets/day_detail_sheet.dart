// 当天详情二级弹层：展示当日各班次并支持覆盖/恢复人员。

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
  /// 覆盖 / 恢复后取回最新排班，避免弹层沿用旧 slot 显示「未安排 · 已手动覆盖」。
  required Future<List<DutySlot>> Function() onRefresh,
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
      onRefresh: onRefresh,
    ),
  );
}

class _DayDetailSheet extends StatefulWidget {
  final DateTime date;
  final List<DutySlot> slots;
  final List<String> people;
  final bool Function(String slotId) hasOverride;
  final Future<void> Function(DutySlot slot, String? name) onPersonChanged;
  final Future<List<DutySlot>> Function() onRefresh;

  const _DayDetailSheet({
    required this.date,
    required this.slots,
    required this.people,
    required this.hasOverride,
    required this.onPersonChanged,
    required this.onRefresh,
  });

  @override
  State<_DayDetailSheet> createState() => _DayDetailSheetState();
}

class _DayDetailSheetState extends State<_DayDetailSheet> {
  late List<DutySlot> _slots = widget.slots;

  @override
  /// 构建当天详情内容与操作列表。
  Widget build(BuildContext context) {
    final type = _slots.isEmpty ? '' : _slots.first.typeLabel;
    final d = widget.date;
    final lunar = LunarCalendar.of(d);
    final cs = Theme.of(context).colorScheme;
    final barColor = _slots.isEmpty
        ? cs.primaryContainer
        : (dayBackground(cs, _slots.first.dayType) ?? cs.primaryContainer);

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
                ..._slots.map(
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
                      // 恢复自动后直接用重算后的排班刷新，显示恢复后的人员
                      final fresh = await widget.onRefresh();
                      if (mounted) setState(() => _slots = fresh);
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

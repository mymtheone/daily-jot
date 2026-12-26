import 'package:flutter/material.dart';
import '../models/duty_slot.dart';

/// 日期类型统一配色：节假日 / 周末 / 补班日三色明显区分。
/// 首页卡片、班表页格子、当日详情弹层与图例共用这里，避免各处颜色不一致。
Color? dayBackground(ColorScheme cs, DayType type) {
  switch (type) {
    case DayType.holiday:
      return cs.errorContainer.withOpacity(0.65);
    case DayType.weekend:
      return cs.secondaryContainer.withOpacity(0.6);
    case DayType.makeUpWorkday:
      return cs.tertiaryContainer.withOpacity(0.7);
    case DayType.workday:
      return null;
  }
}

/// 三色图例。
Widget dayColorLegend(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  Widget item(String label, DayType type) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: dayBackground(cs, type),
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      );
  return Wrap(
    spacing: 14,
    runSpacing: 6,
    children: [
      item('节假日', DayType.holiday),
      item('周末', DayType.weekend),
      item('补班日（按工作日排）', DayType.makeUpWorkday),
    ],
  );
}

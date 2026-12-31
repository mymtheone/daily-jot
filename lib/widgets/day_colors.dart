// 日类型配色：休息日、调休日等日历底色与图例。

import 'package:flutter/material.dart';

import '../models/duty_slot.dart';

/// 日期类型统一配色（微信清爽风）：节假日 / 周末 / 补班日三色明显区分。
/// 首页卡片、班表页格子、当日详情弹层与图例共用这里，避免各处颜色不一致。
Color? dayBackground(ColorScheme cs, DayType type) {
  switch (type) {
    case DayType.holiday:
      return const Color(0xFFFFEFEC);
    case DayType.weekend:
      return const Color(0xFFEDF0FF);
    case DayType.makeUpWorkday:
      return const Color(0xFFE7F7EE);
    case DayType.workday:
      return null;
  }
}

/// 三色图例：节假日 / 周末 / 补班日。
Widget dayColorLegend(BuildContext context) {
  /// 构建单个图例项（色块 + 名称）。
  Widget item(String label, DayType type) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: dayBackground(Theme.of(context).colorScheme, type),
          border: Border.all(color: Colors.white, width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      const SizedBox(width: 5),
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: Color(0xFF5D6475)),
      ),
    ],
  );
  return Wrap(
    spacing: 12,
    runSpacing: 6,
    children: [
      item('节假日', DayType.holiday),
      item('周末', DayType.weekend),
      item('补班日（按工作日排）', DayType.makeUpWorkday),
    ],
  );
}

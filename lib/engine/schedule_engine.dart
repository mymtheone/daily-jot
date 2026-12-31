// 班表生成引擎：按季节/日类型展开每日班次并支持当前班次定位。

import '../models/duty_slot.dart';
import 'calendar_holidays.dart';

/// 纯 Dart 规则引擎：只切时间段 + 标段名，不分配值班人。
///
/// 规则：
///   工作日 / 调休上班日：
///     上午 08:00–12:00；
///     下午 10–4 月 12:00–17:30、5–9 月 12:00–18:00；
///     晚上 10–4 月 17:30–次日 08:00、5–9 月 18:00–次日 08:00（跨天，归起始日）。
///   周末与节假日：全天 08:00–次日 08:00（归起始日），不分时段。
/// 判定顺序：调休上班日 > 节假日 > 周末 > 工作日。
/// 节假日 / 放假 / 调休安排从网上获取并缓存（断网时用内置官方数据兜底）。
/// 值班人由 AutoScheduler 按人员名单 + 轮替配置自动分配。
class ScheduleEngine {
  final CalendarHolidays holidays;

  ScheduleEngine({CalendarHolidays? holidays})
    : holidays =
          holidays ?? CalendarHolidays().withBuiltinMakeUp(DateTime.now().year);

  DayType typeOf(DateTime day) {
    final key = DutySlot.dayKey(day);
    if (holidays.isMakeUpDay(key)) return DayType.makeUpWorkday;
    if (holidays.isHoliday(key)) return DayType.holiday;
    if (day.weekday == DateTime.saturday || day.weekday == DateTime.sunday) {
      return DayType.weekend;
    }
    return DayType.workday;
  }

  /// 生成某一天的所有班次骨架。
  List<DutySlot> day(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final type = typeOf(d);

    // 周末 / 节假日：全天班 08:00 → 次日 08:00（归起始日）
    if (type == DayType.weekend || type == DayType.holiday) {
      return [
        DutySlot(
          date: d,
          start: DateTime(d.year, d.month, d.day, 8, 0),
          end: DateTime(d.year, d.month, d.day + 1, 8, 0),
          dayType: type,
          part: ShiftPart.allDay,
        ),
      ];
    }

    // 工作日 / 调休上班日：随季节确定下午与晚班起点
    final summer = DutySlot.isSummer(d);
    final afternoonEnd = summer ? 18 : 17;
    final afternoonMin = summer ? 0 : 30;
    /// 构造当天指定时分的 DateTime。
    DateTime at(int h, int m) => DateTime(d.year, d.month, d.day, h, m);
    return [
      DutySlot(
        date: d,
        start: at(8, 0),
        end: at(12, 0),
        dayType: type,
        part: ShiftPart.morning,
      ),
      DutySlot(
        date: d,
        start: at(12, 0),
        end: at(afternoonEnd, afternoonMin),
        dayType: type,
        part: ShiftPart.afternoon,
      ),
      DutySlot(
        date: d,
        start: at(afternoonEnd, afternoonMin),
        end: DateTime(d.year, d.month, d.day + 1, 8, 0),
        dayType: type,
        part: ShiftPart.night,
        isOvernight: true,
      ),
    ];
  }

  /// 生成闭区间 [start, end] 内所有班次。
  List<DutySlot> range(DateTime start, DateTime end) {
    final out = <DutySlot>[];
    var d = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!d.isAfter(last) && out.length < 30000) {
      out.addAll(day(d));
      d = d.add(const Duration(days: 1));
    }
    return out;
  }

  /// 生成整月班次（day=0 在 Dart 中表示上月最后一天）。
  List<DutySlot> month(int year, int month) =>
      range(DateTime(year, month, 1), DateTime(year, month + 1, 0));

  /// 当前时刻落在哪个班次；传入范围要含前一天，才能命中跨天夜班。
  static DutySlot? currentSlot(DateTime now, List<DutySlot> around) {
    for (final s in around) {
      if (s.contains(now)) return s;
    }
    return null;
  }
}

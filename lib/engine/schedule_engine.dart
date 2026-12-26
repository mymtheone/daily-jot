import '../models/duty_slot.dart';
import 'calendar_holidays.dart';

/// 纯 Dart 规则引擎：只切时间段 + 标段名，不分配值班人。
///
/// 规则（用户原话）：
///   工作日 上午 08:00–12:00 / 下午 12:00–17:30 / 晚上 17:30–次日 08:00（跨天）
///   周末与节假日 全天 00:00–24:00，不再分时段
/// 【已确认】节假日/放假/调休安排来自手机系统日历（内置表只补调休上班日），
/// 判定顺序：调休上班日 > 节假日 > 周末 > 工作日。
/// 跨天夜班按「班次起始日」归属；值班人由 AutoScheduler 按人员名单自动分配。
class ScheduleEngine {
  final CalendarHolidays holidays;

  ScheduleEngine({CalendarHolidays? holidays})
      : holidays = holidays ?? CalendarHolidays().withBuiltinMakeUp(DateTime.now().year);

  DayType typeOf(DateTime day) {
    final key = DutySlot.dayKey(day);
    if (holidays.isMakeUpDay(key)) return DayType.makeUpWorkday;
    if (holidays.isHoliday(key)) return DayType.holiday;
    if (day.weekday == DateTime.saturday ||
        day.weekday == DateTime.sunday) {
      return DayType.weekend;
    }
    return DayType.workday;
  }

  /// 生成某一天的所有班次骨架。
  List<DutySlot> day(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final type = typeOf(d);

    // 周末 / 节假日：整天一段，00:00 到次日 00:00（即 24:00）
    if (type == DayType.weekend || type == DayType.holiday) {
      return [
        DutySlot(
          date: d,
          start: d,
          end: d.add(const Duration(days: 1)),
          dayType: type,
          part: ShiftPart.allDay,
        ),
      ];
    }

    // 工作日 / 调休上班日：上午 / 下午 / 晚上 3 段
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
        end: at(17, 30),
        dayType: type,
        part: ShiftPart.afternoon,
      ),
      DutySlot(
        date: d,
        start: at(17, 30),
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
    while (!d.isAfter(last) && out.length < 10000) {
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

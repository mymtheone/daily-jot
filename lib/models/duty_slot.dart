/// 日期类型：决定当天切成几段。
enum DayType { workday, weekend, holiday, makeUpWorkday }

/// 班次段名（界面主文案）：上午 / 下午 / 晚上 / 全天。
enum ShiftPart { morning, afternoon, night, allDay }

/// 一个班次。
/// ScheduleEngine 只生成「时间段骨架 + 段名」，值班人由 AutoScheduler 自动分配。
class DutySlot {
  /// 归属日（班次起始日，只精确到天）
  final DateTime date;
  final DateTime start;
  final DateTime end;
  final bool isOvernight;
  final DayType dayType;
  final ShiftPart part;

  /// null = 名单为空、尚未自动排班
  String? personName;

  DutySlot({
    required this.date,
    required this.start,
    required this.end,
    required this.dayType,
    required this.part,
    this.isOvernight = false,
    this.personName,
  });

  /// 稳定 ID：手动覆盖表、已同步日历事件表都用它去重。
  String get id => '${dayKey(date)}|${hhmm(start)}|${hhmm(end)}';

  String get partLabel {
    switch (part) {
      case ShiftPart.morning:
        return '上午';
      case ShiftPart.afternoon:
        return '下午';
      case ShiftPart.night:
        return '晚上';
      case ShiftPart.allDay:
        return '全天';
    }
  }

  /// 具体时间小字，也用于日历事件标题
  String get timeDetail {
    switch (part) {
      case ShiftPart.morning:
        return '08:00–12:00';
      case ShiftPart.afternoon:
        return '12:00–17:30';
      case ShiftPart.night:
        return '17:30–次日 08:00';
      case ShiftPart.allDay:
        return '00:00–24:00';
    }
  }

  String get typeLabel {
    switch (dayType) {
      case DayType.workday:
        return '工作日';
      case DayType.weekend:
        return '周末';
      case DayType.holiday:
        return '节假日';
      case DayType.makeUpWorkday:
        return '补班日（按工作日排）';
    }
  }

  /// 写进手机日历的事件标题，如「值班 张三（上午 08:00–12:00）」
  String get eventTitle => '值班 ${personName ?? '未安排'}（$partLabel $timeDetail）';

  /// 左闭右开，避免相邻班次在同一秒重复命中
  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';
}

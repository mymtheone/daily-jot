/// 从手机系统日历识别出的「节假日 / 放假」与「调休上班」日期集，
/// 交给 ScheduleEngine 判定日期类型。
///
/// 【已确认】放假日完全来自手机日历（读不到就只按周末判定，不用内置放假表）；
/// 内置表只保留 11 个调休上班日，用于补齐日历里通常不标的补班日。
/// 依据：国办发明电〔2025〕7号（2026）、2027 年安排（2026-11-05 公布）。
class CalendarHolidays {
  /// 'yyyy-MM-dd' -> 节假日名称（来自手机日历全天事件的标题）
  final Map<String, String> offDays;

  /// 调休上班日（日历识别 + 内置补齐）
  final Set<String> makeUpDays;

  CalendarHolidays({Map<String, String>? offDays, Set<String>? makeUpDays})
    : offDays = offDays ?? <String, String>{},
      makeUpDays = makeUpDays ?? <String>{};

  bool isHoliday(String dayKey) => offDays.containsKey(dayKey);
  bool isMakeUpDay(String dayKey) => makeUpDays.contains(dayKey);
  String? holidayName(String dayKey) => offDays[dayKey];
  int get holidayCount => offDays.length;
  int get makeUpCount => makeUpDays.length;

  /// 内置调休上班日（唯一保留的内置数据）。
  static const List<String> builtinMakeUpDays = [
    '2026-01-04',
    '2026-02-14',
    '2026-02-28',
    '2026-05-09',
    '2026-09-20',
    '2026-10-10',
    '2027-01-31',
    '2027-02-14',
    '2027-05-08',
    '2027-09-26',
    '2027-10-09',
  ];

  /// 补齐某一年内置调休上班日（只有 2026/2027 有数据，其它年份原样返回）。
  CalendarHolidays withBuiltinMakeUp(int year) {
    final m = Set<String>.from(makeUpDays);
    for (final k in builtinMakeUpDays) {
      if (k.startsWith('$year-')) m.add(k);
    }
    return CalendarHolidays(offDays: offDays, makeUpDays: m);
  }

  /// 【AI建议·已确认】识别关键词：先判调休再判放假。
  /// 「春节前补班」同时含「春节」和「补班」，必须先命中调休，否则会被误判成放假。
  static const List<String> makeUpKeywords = ['调休', '补班', '上班', '班'];
  static const List<String> offKeywords = [
    '放假',
    '休假',
    '休',
    '假',
    '节',
    '元旦',
    '春节',
    '清明',
    '劳动节',
    '端午',
    '中秋',
    '国庆',
  ];

  static bool isMakeUpTitle(String title) =>
      makeUpKeywords.any((k) => title.contains(k));

  static bool isOffTitle(String title) =>
      offKeywords.any((k) => title.contains(k));

  /// 显示用的节假日名：优先取命中的节日名，否则用事件标题。
  static String nameOf(String title) {
    for (final k in ['元旦', '春节', '清明节', '劳动节', '端午节', '中秋节', '国庆节']) {
      if (title.contains(k)) return k;
    }
    return title.length > 8 ? title.substring(0, 8) : title;
  }
}

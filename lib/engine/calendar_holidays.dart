/// 节假日 / 放假 与 调休上班日期集，交给 ScheduleEngine 判定日期类型。
///
/// 【已确认】不再读取手机系统日历、不申请日历权限；
/// 节假日优先从网上获取（国务院办公厅放假安排，holiday-cn 数据源），
/// 断网或请求失败时使用下方内置 2026–2027 官方数据兜底。
class CalendarHolidays {
  /// 'yyyy-MM-dd' -> 节假日名称
  final Map<String, String> offDays;

  /// 调休上班日（按工作日排 3 段）
  final Set<String> makeUpDays;

  /// 是否至少有一个年份成功联网获取
  final bool online;

  CalendarHolidays({
    Map<String, String>? offDays,
    Set<String>? makeUpDays,
    this.online = false,
  }) : offDays = offDays ?? <String, String>{},
       makeUpDays = makeUpDays ?? <String>{};

  bool isHoliday(String dayKey) => offDays.containsKey(dayKey);
  bool isMakeUpDay(String dayKey) => makeUpDays.contains(dayKey);
  String? holidayName(String dayKey) => offDays[dayKey];
  int get holidayCount => offDays.length;
  int get makeUpCount => makeUpDays.length;

  /// 内置官方节假日数据（2026 / 2027），用于断网兜底。
  /// 来源：国务院办公厅放假安排（NateScarlet/holiday-cn）。
  static const Map<int, Map<String, List<String>>> _builtinByYear = {
    2026: {
      'off': [
        '元旦:2026-01-01',
        '元旦:2026-01-02',
        '元旦:2026-01-03',
        '春节:2026-02-15',
        '春节:2026-02-16',
        '春节:2026-02-17',
        '春节:2026-02-18',
        '春节:2026-02-19',
        '春节:2026-02-20',
        '春节:2026-02-21',
        '春节:2026-02-22',
        '春节:2026-02-23',
        '清明节:2026-04-04',
        '清明节:2026-04-05',
        '清明节:2026-04-06',
        '劳动节:2026-05-01',
        '劳动节:2026-05-02',
        '劳动节:2026-05-03',
        '劳动节:2026-05-04',
        '劳动节:2026-05-05',
        '端午节:2026-06-19',
        '端午节:2026-06-20',
        '端午节:2026-06-21',
        '中秋节:2026-09-25',
        '中秋节:2026-09-26',
        '中秋节:2026-09-27',
        '国庆节:2026-10-01',
        '国庆节:2026-10-02',
        '国庆节:2026-10-03',
        '国庆节:2026-10-04',
        '国庆节:2026-10-05',
        '国庆节:2026-10-06',
        '国庆节:2026-10-07',
      ],
      'makeUp': [
        '2026-01-04',
        '2026-02-14',
        '2026-02-28',
        '2026-05-09',
        '2026-09-20',
        '2026-10-10',
      ],
    },
    2027: {
      'off': [
        '元旦:2027-01-01',
        '元旦:2027-01-02',
        '元旦:2027-01-03',
        '春节:2027-02-05',
        '春节:2027-02-06',
        '春节:2027-02-07',
        '春节:2027-02-08',
        '春节:2027-02-09',
        '春节:2027-02-10',
        '春节:2027-02-11',
        '春节:2027-02-12',
        '春节:2027-02-13',
        '清明节:2027-04-03',
        '清明节:2027-04-04',
        '清明节:2027-04-05',
        '劳动节:2027-05-01',
        '劳动节:2027-05-02',
        '劳动节:2027-05-03',
        '劳动节:2027-05-04',
        '劳动节:2027-05-05',
        '端午节:2027-06-09',
        '中秋节:2027-09-15',
        '国庆节:2027-10-01',
        '国庆节:2027-10-02',
        '国庆节:2027-10-03',
        '国庆节:2027-10-04',
        '国庆节:2027-10-05',
        '国庆节:2027-10-06',
        '国庆节:2027-10-07',
      ],
      'makeUp': [
        '2027-01-31',
        '2027-02-14',
        '2027-05-08',
        '2027-09-26',
        '2027-10-09',
      ],
    },
  };

  /// 内置调休上班日（与模拟器保持一致）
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

  /// 返回内置全量节假日（2026 + 2027），用于离线兜底。
  factory CalendarHolidays.builtin() {
    final off = <String, String>{};
    final makeUp = <String>{};
    _builtinByYear.forEach((_, data) {
      for (final item in data['off'] ?? <String>[]) {
        final i = item.indexOf(':');
        if (i > 0) off[item.substring(i + 1)] = item.substring(0, i);
      }
      makeUp.addAll(data['makeUp'] ?? <String>[]);
    });
    return CalendarHolidays(offDays: off, makeUpDays: makeUp);
  }

  /// 保留兼容：补齐某一年内置调休上班日
  CalendarHolidays withBuiltinMakeUp(int year) {
    final m = Set<String>.from(makeUpDays);
    for (final k in builtinMakeUpDays) {
      if (k.startsWith('$year-')) m.add(k);
    }
    return CalendarHolidays(offDays: offDays, makeUpDays: m, online: online);
  }

  /// 用某一年在线数据替换内置数据（按年份整年覆盖，避免旧缓存残留）
  CalendarHolidays withYear(
    int year,
    Map<String, String> off,
    List<String> makeUp,
  ) {
    final o = Map<String, String>.from(offDays);
    final m = Set<String>.from(makeUpDays);
    o.removeWhere((k, _) => k.startsWith('$year-'));
    m.removeWhere((k) => k.startsWith('$year-'));
    o.addAll(off);
    m.addAll(makeUp);
    return CalendarHolidays(offDays: o, makeUpDays: m, online: true);
  }
}

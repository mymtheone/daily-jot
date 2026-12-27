import 'package:device_calendar/device_calendar.dart';

import '../engine/calendar_holidays.dart';
import '../models/duty_slot.dart';

/// 从手机系统日历读到的事件（只读，用于 App 内展示、冲突标记与节假日识别）。
/// 【已确认】读取绝不修改/删除系统日历里的原有事件。
class CalendarEventInfo {
  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String calendarId;

  const CalendarEventInfo({
    required this.title,
    required this.start,
    required this.end,
    this.allDay = false,
    this.calendarId = '',
  });

  /// 与某个值班班次时间是否重叠（左闭右开，与 DutySlot.contains 语义一致）
  bool overlaps(DutySlot s) => start.isBefore(s.end) && end.isAfter(s.start);

  String get timeLabel =>
      '${start.month}/${start.day} '
      '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}'
      '–${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
}

/// 一次读取的结果：本月展示用事件 + 整年识别出的排班规则数据。
class CalendarData {
  final List<CalendarEventInfo> events;
  final CalendarHolidays holidays;

  CalendarData({required this.events, required this.holidays});

  /// 权限被拒 / 无日历账户 / 读取失败时的降级：
  /// 放假日为空（只按周末判定），仍补齐内置调休上班日。
  static CalendarData empty(int year) => CalendarData(
    events: <CalendarEventInfo>[],
    holidays: CalendarHolidays().withBuiltinMakeUp(year),
  );
}

/// 只从手机系统日历读取全天事件，用于识别节假日 / 放假 / 调休（不写入、不修改日历）。
/// Android 底层是 CalendarContract，只需 READ_CALENDAR 运行时权限。
/// 【已确认】不申请 INTERNET 权限，节假日数据完全来自手机系统日历。
class CalendarSync {
  final DeviceCalendarPlugin _plugin = DeviceCalendarPlugin();

  /// 已授权直接返回 true；否则弹系统权限申请，用户拒绝返回 false（App 其余功能照常）。
  Future<bool> ensurePermission() async {
    final has = await _plugin.hasPermissions();
    if (has.isSuccess && (has.data ?? false)) return true;
    final req = await _plugin.requestPermissions();
    return req.isSuccess && (req.data ?? false);
  }

  /// 一次读取完成两件事：
  ///  1) 本月非自身事件 → 班表页展示 / 冲突标记；
  ///  2) 整年全天事件按标题关键词识别节假日与调休 → 交给 ScheduleEngine 排班。
  /// 【AI建议·已确认】只认全天事件，先判调休再判放假（「春节前补班」不能误判成放假）。
  Future<CalendarData> retrieveCalendarData(int year, int month) async {
    if (!await ensurePermission()) return CalendarData.empty(year);
    final cals = await _plugin.retrieveCalendars();
    if (!cals.isSuccess || cals.data == null || cals.data!.isEmpty) {
      return CalendarData.empty(year);
    }

    final yearStart = DateTime(year, 1, 1);
    final yearEnd = DateTime(year + 1, 1, 1);
    final monthStart = DateTime(year, month, 1);
    final monthEnd = DateTime(year, month + 1, 1);
    final off = <String, String>{};
    final makeUp = <String>{};
    final shown = <CalendarEventInfo>[];

    for (final c in cals.data!) {
      if (c.id == null) continue;
      final res = await _plugin.retrieveEvents(
        c.id!,
        RetrieveEventsParams(startDate: yearStart, endDate: yearEnd),
      );
      if (!res.isSuccess || res.data == null) continue;
      for (final e in res.data!) {
        final title = e.title ?? '';
        final desc = e.description ?? '';
        // 排除本 App 自己同步进去的值班事件，避免「自己和自己冲突」
        if (title.startsWith('值班 ') || desc.contains('daily_jot 班次')) {
          continue;
        }
        final s = e.start, en = e.end;
        if (s == null || en == null) continue;
        final info = CalendarEventInfo(
          title: title.isEmpty ? '(无标题)' : title,
          start: s,
          end: en,
          allDay: e.allDay ?? false,
          calendarId: c.id!,
        );

        // 展示：与本月有交集的事件
        if (s.isBefore(monthEnd) && en.isAfter(monthStart)) shown.add(info);

        // 识别：只认全天事件 + 标题关键词
        if (!info.allDay) continue;
        if (CalendarHolidays.isMakeUpTitle(title)) {
          _eachDay(s, en, (k) {
            makeUp.add(k);
          });
        } else if (CalendarHolidays.isOffTitle(title)) {
          final name = CalendarHolidays.nameOf(title);
          _eachDay(s, en, (k) => off[k] = name);
        }
      }
    }
    shown.sort((a, b) => a.start.compareTo(b.start));
    // 调休上班日用内置表补齐（放假日完全来自手机日历）
    final holidays = CalendarHolidays(
      offDays: off,
      makeUpDays: makeUp,
    ).withBuiltinMakeUp(year);
    return CalendarData(events: shown, holidays: holidays);
  }

  /// 全天事件 [start, end) 按天展开（左闭右开，全天事件 end 通常为次日 00:00）。
  static void _eachDay(
    DateTime s,
    DateTime e,
    void Function(String dayKey) apply,
  ) {
    var d = DateTime(s.year, s.month, s.day);
    final last = DateTime(e.year, e.month, e.day);
    var guard = 0;
    while (d.isBefore(last) && guard++ < 400) {
      apply(DutySlot.dayKey(d));
      d = d.add(const Duration(days: 1));
    }
  }
}

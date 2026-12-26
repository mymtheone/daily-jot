import 'package:device_calendar/device_calendar.dart';
import 'package:timezone/timezone.dart' as tz;
import '../engine/calendar_holidays.dart';
import '../models/duty_slot.dart';

class SyncResult {
  final int created;
  final int updated;
  final int deleted;
  final int unassigned;
  final String? error;

  SyncResult({
    this.created = 0,
    this.updated = 0,
    this.deleted = 0,
    this.unassigned = 0,
    this.error,
  });
}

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

/// 把已填好值班人的班次写进手机系统日历；并从手机日历读取已有事件与节假日安排。
/// Android 底层是 CalendarContract，需要 READ_CALENDAR / WRITE_CALENDAR 运行时权限。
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
    final holidays =
        CalendarHolidays(offDays: off, makeUpDays: makeUp).withBuiltinMakeUp(year);
    return CalendarData(events: shown, holidays: holidays);
  }

  /// 全天事件 [start, end) 按天展开（左闭右开，全天事件 end 通常为次日 00:00）。
  static void _eachDay(
      DateTime s, DateTime e, void Function(String dayKey) apply) {
    var d = DateTime(s.year, s.month, s.day);
    final last = DateTime(e.year, e.month, e.day);
    var guard = 0;
    while (d.isBefore(last) && guard++ < 400) {
      apply(DutySlot.dayKey(d));
      d = d.add(const Duration(days: 1));
    }
  }

  /// 找一个可写的日历账户；设备没日历账户时返回 null。
  Future<Calendar?> _writableCalendar() async {
    final res = await _plugin.retrieveCalendars();
    if (!res.isSuccess || res.data == null || res.data!.isEmpty) return null;
    for (final c in res.data!) {
      if (c.isReadOnly != true && c.id != null) return c;
    }
    return null;
  }

  /// 一次同步同时处理「新增 / 更新 / 删除」，避免重复建事件。
  /// [events] 是 slotId -> 系统日历 eventId 的本地映射，由调用方负责保存变更。
  Future<SyncResult> sync({
    required List<DutySlot> slots,
    required Map<String, String> events,
    DateTime? protectBefore,
    required Future<void> Function(String slotId, String eventId) onCreated,
    required Future<void> Function(String slotId) onDeleted,
  }) async {
    if (!await ensurePermission()) {
      return SyncResult(
          error: '未获得日历权限，已跳过同步；App 内班表照常可用');
    }
    final cal = await _writableCalendar();
    if (cal == null) {
      return SyncResult(
          error: '手机上没有可用的日历账户，请先在系统日历里添加账户');
    }

    var created = 0, updated = 0, deleted = 0, unassigned = 0;
    final byId = {for (final s in slots) s.id: s};

    // 1) 有人的班次：新建或更新日历事件
    for (final s in slots) {
      final name = s.personName;
      if (name == null || name.trim().isEmpty) {
        unassigned++;
        continue;
      }
      final existing = events[s.id];
      final event = Event(
        cal.id,
        eventId: existing,
        title: s.eventTitle,
        description: 'daily_jot 班次 ${s.id}｜${s.typeLabel}',
        // Event 要求 TZDateTime；把「设备本地时间字段」解释成设备时区的本地时间，
        // 不做时刻换算，保证日历里显示的就是 08:00 / 17:30 这些本地钟点。
        start: tz.TZDateTime.from(s.start, tz.local),
        end: tz.TZDateTime.from(s.end, tz.local),
      );
      final res = await _plugin.createOrUpdateEvent(event);
      if (!res.isSuccess) continue;
      if (existing == null) {
        final newId = res.data;
        if (newId != null) {
          await onCreated(s.id, newId);
          created++;
        }
      } else {
        updated++;
      }
    }

    // 2) 本地已同步但班次已不存在 / 人员被清空：删掉对应日历事件
    //    protectBefore 之前的历史事件一律保留，避免"只排未来"时误删系统日历旧记录。
    final protected = protectBefore == null
        ? null
        : DateTime(protectBefore.year, protectBefore.month, protectBefore.day);
    for (final entry in events.entries.toList()) {
      if (protected != null) {
        final day = DateTime.tryParse(entry.key.split('|').first);
        if (day != null && day.isBefore(protected)) continue;
      }
      final s = byId[entry.key];
      final gone = s == null ||
          s.personName == null ||
          s.personName!.trim().isEmpty;
      if (gone) {
        final ok = await _plugin.deleteEvent(cal.id, entry.value);
        if (ok.isSuccess) {
          await onDeleted(entry.key);
          deleted++;
        }
      }
    }

    return SyncResult(
        created: created,
        updated: updated,
        deleted: deleted,
        unassigned: unassigned);
  }
}

import '../engine/auto_scheduler.dart';
import '../engine/calendar_holidays.dart';
import '../engine/schedule_engine.dart';
import '../models/duty_slot.dart';
import '../models/rotator_config.dart';
import '../store/local_store.dart';
import 'calendar_sync.dart';

/// 一次排班结果：班次骨架 + 已分配的值班人 + 当前配置（供页面/值班费弹层复用）。
class ScheduleBundle {
  final List<DutySlot> slots;
  final List<String> people;
  final List<String> rotating;
  final List<RotatorConfig> rotatingConfigs;
  final Map<String, String> overrides;
  final CalendarHolidays holidays;

  ScheduleBundle({
    required this.slots,
    required this.people,
    required this.rotating,
    required this.rotatingConfigs,
    required this.overrides,
    required this.holidays,
  });

  /// 手动覆盖可选的姓名：正式人员 + 轮替人员（去重）
  List<String> get pickNames {
    final out = <String>[...people];
    for (final r in rotating) {
      if (!out.contains(r)) out.add(r);
    }
    return out;
  }

  bool get hasActiveRotating {
    if (rotating.isEmpty) return false;
    for (var i = 0; i < rotatingConfigs.length && i < rotating.length; i++) {
      if (rotatingConfigs[i].enabled) return true;
    }
    return false;
  }
}

/// 统一排班入口：从「今天」起连续排到指定日期，保证跨月顺序延续、轮替日跨月连续。
/// 今天之前留空、不占轮换序号；节假日 / 调休只从手机系统日历读取（零联网）。
class ScheduleService {
  final LocalStore _store;
  final CalendarSync _sync;
  CalendarHolidays? _holidayCache;

  ScheduleService({LocalStore? store, CalendarSync? sync})
    : _store = store ?? LocalStore(),
      _sync = sync ?? CalendarSync();

  /// 重新读取手机日历前清空缓存
  void clearCache() => _holidayCache = null;

  Future<CalendarHolidays> _loadHolidays(int fromYear, int toYear) async {
    if (_holidayCache != null) return _holidayCache!;
    final off = <String, String>{};
    final makeUp = <String>{};
    final years = <int>{};
    for (var y = fromYear; y <= toYear && years.length < 4; y++) {
      years.add(y);
    }
    for (final y in years) {
      final data = await _sync.retrieveCalendarData(y, 1);
      off.addAll(data.holidays.offDays);
      makeUp.addAll(data.holidays.makeUpDays);
    }
    var h = CalendarHolidays(offDays: off, makeUpDays: makeUp);
    for (final y in years) {
      h = h.withBuiltinMakeUp(y);
    }
    _holidayCache = h;
    return h;
  }

  Future<ScheduleBundle> fromTodayTo(DateTime endDay) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = endDay.isBefore(today) ? today : endDay;

    final people = await _store.loadPeople();
    final rotating = await _store.loadRotatingPeople();
    final rotatingConfigs = await _store.loadRotatingConfigs();
    final cycleDays = await _store.loadCycleDays();
    final overrides = await _store.loadOverrides();
    final holidays = await _loadHolidays(today.year, end.year);

    final engine = ScheduleEngine(holidays: holidays);
    final slots = engine.range(today, end);
    AutoScheduler.assign(
      slots,
      people: people,
      overrides: overrides,
      fromDate: today,
      rotatingPeople: rotating,
      rotatingConfigs: rotatingConfigs,
      rotateCycleDays: cycleDays,
    );

    return ScheduleBundle(
      slots: slots,
      people: people,
      rotating: rotating,
      rotatingConfigs: rotatingConfigs,
      overrides: overrides,
      holidays: holidays,
    );
  }
}

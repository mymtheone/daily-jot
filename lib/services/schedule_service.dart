// 排班服务：组合节假日、手机日历与锚点日期，生成月/区间班表缓存。

import '../engine/auto_scheduler.dart';
import '../engine/calendar_holidays.dart';
import '../engine/schedule_engine.dart';
import '../models/duty_slot.dart';
import '../models/rotator_config.dart';
import '../store/local_store.dart';
import 'holiday_fetcher.dart';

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

/// 统一排班入口：以「今天」为锚点，向前倒推、向后顺延，保证跨月顺序延续、轮替日跨月连续。
/// 只排当月及之后；节假日 / 调休从网上获取并缓存，不读取手机日历。
class ScheduleService {
  final LocalStore _store;
  final HolidayFetcher _fetcher;
  CalendarHolidays? _holidayCache;

  ScheduleService({LocalStore? store, HolidayFetcher? fetcher})
    : _store = store ?? LocalStore(),
      _fetcher = fetcher ?? HolidayFetcher();

  /// 清空内存缓存
  void clearCache() => _holidayCache = null;

  /// 强制从网上刷新节假日安排
  Future<CalendarHolidays> refreshHolidays() async {
    final h = await _fetcher.load(force: true);
    _holidayCache = h;
    return h;
  }

  /// 读取节假日缓存或回退到本地数据。
  Future<CalendarHolidays> _loadHolidays() async {
    if (_holidayCache != null) return _holidayCache!;
    final h = await _fetcher.load();
    _holidayCache = h;
    return h;
  }

  /// 取排班锚点日：首次使用时以当天为锚点并立即锁定；
  /// 之后跨天打开 App 只要没点「保存」就沿用该锚点，不重排已有班表。
  Future<DateTime> _anchorDay() async {
    final saved = await _store.loadScheduleAnchor();
    if (saved != null) return DateTime(saved.year, saved.month, saved.day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await _store.saveScheduleAnchor(today);
    return today;
  }

  /// 点「保存」时调用：把锚点更新为当天并刷新节假日，之后按新的今天重新排班。
  Future<void> lockAnchorToToday() async {
    final now = DateTime.now();
    await _store.saveScheduleAnchor(DateTime(now.year, now.month, now.day));
    await refreshHolidays();
  }

  /// 从锚点日起排到指定日期（首页、节假日状态查询用）。
  Future<ScheduleBundle> fromTodayTo(DateTime endDay) async {
    final anchor = await _anchorDay();
    return _build(anchor, endDay, anchorDay: anchor);
  }

  /// 从锚点所在月 1 号起排到指定日期；锚点之前按锚点日的值班人员倒推排上。
  /// 只排锚点所在月及之后，上个月不排；未在「保存」中重新锚定时跨天保持不变。
  Future<ScheduleBundle> fromMonthStartTo(DateTime endDay) async {
    final anchor = await _anchorDay();
    return _build(DateTime(anchor.year, anchor.month, 1), endDay, anchorDay: anchor);
  }

  /// 内部构建：读取配置与覆盖表后生成班次并应用手动覆盖。
  Future<ScheduleBundle> _build(
    DateTime fromDay,
    DateTime endDay, {
    required DateTime anchorDay,
  }) async {
    final start = DateTime(fromDay.year, fromDay.month, fromDay.day);
    final end = endDay.isBefore(start) ? start : endDay;

    final people = await _store.loadPeople();
    final rotating = await _store.loadRotatingPeople();
    final rotatingConfigs = await _store.loadRotatingConfigs();
    final overrides = await _store.loadOverrides();
    final holidays = await _loadHolidays();

    final engine = ScheduleEngine(holidays: holidays);
    final slots = engine.range(start, end);
    AutoScheduler.assign(
      slots,
      people: people,
      overrides: overrides,
      anchorDate: anchorDay,
      rotatingPeople: rotating,
      rotatingConfigs: rotatingConfigs,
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

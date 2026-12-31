// 网络节假日服务：拉取并缓存指定年份的放假调休数据，失败时回退缓存。

import 'dart:convert';
import 'dart:io';

import '../engine/calendar_holidays.dart';
import '../store/local_store.dart';

/// 从网上获取国务院放假安排（节假日 + 调休上班日），缓存在本机。
/// 主源 jsDelivr CDN，备源 GitHub raw；双失败时降级到内置 2026–2027 官方数据。
/// 【已确认】不申请 READ_CALENDAR，不读取手机系统日历。
class HolidayFetcher {
  final LocalStore _store;
  CalendarHolidays? _memory;
  bool _busy = false;

  HolidayFetcher({LocalStore? store}) : _store = store ?? LocalStore();

  /// 按数据源构造指定年份的节假日接口地址。
  static String _api(int year, int source) => source == 0
      ? 'https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/$year.json'
      : 'https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/$year.json';

  /// 读取节假日：优先本机缓存，无缓存时联网拉取；联网失败自动用内置数据。
  /// [force] 为 true 时强制联网刷新并更新缓存。
  Future<CalendarHolidays> load({bool force = false}) async {
    if (_busy) return _memory ?? CalendarHolidays.builtin();
    _busy = true;
    try {
      var h = CalendarHolidays.builtin();
      final cache = await _store.loadHolidayCache();
      cache.forEach((y, data) {
        final off = (data['off'] as Map?)?.cast<String, String>() ?? {};
        final makeUp =
            (data['makeUp'] as List?)?.map((e) => e.toString()).toList() ??
            <String>[];
        h = h.withYear(int.parse(y), off, makeUp);
      });

      if (!force && _memory != null) return _memory!;
      if (!force && cache.isNotEmpty) {
        _memory = h;
        return h;
      }

      final now = DateTime.now();
      var ok = 0;
      for (final y in <int>{now.year, now.year + 1}) {
        final fetched = await _fetchYear(y);
        if (fetched == null) continue;
        h = h.withYear(y, fetched.off, fetched.makeUp);
        cache['$y'] = {'off': fetched.off, 'makeUp': fetched.makeUp};
        ok++;
      }
      if (ok > 0) {
        await _store.saveHolidayCache(cache);
      }
      _memory = h;
      return h;
    } finally {
      _busy = false;
    }
  }

  /// 请求单个年份的节假日数据并解析。
  Future<_YearData?> _fetchYear(int year) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      for (var source = 0; source < 2; source++) {
        try {
          final req = await client
              .getUrl(Uri.parse(_api(year, source)))
              .timeout(const Duration(seconds: 6));
          final resp = await req.close().timeout(const Duration(seconds: 8));
          if (resp.statusCode != 200) continue;
          final text = await utf8.decoder.bind(resp).join();
          final data = jsonDecode(text) as Map<String, dynamic>;
          final days = data['days'] as List<dynamic>?;
          if (days == null || days.isEmpty) continue;
          final off = <String, String>{};
          final makeUp = <String>[];
          for (final item in days) {
            final e = item as Map<String, dynamic>;
            final date = e['date']?.toString() ?? '';
            if (date.isEmpty) continue;
            if (e['isOffDay'] == true) {
              off[date] = e['name']?.toString() ?? '节假日';
            } else {
              makeUp.add(date);
            }
          }
          if (off.isEmpty && makeUp.isEmpty) continue;
          return _YearData(off, makeUp);
        } catch (_) {
          continue;
        }
      }
    } finally {
      client.close(force: true);
    }
    return null;
  }
}

/// 单年节假日解析结果：放假日期、调休日期与节日名称。
class _YearData {
  final Map<String, String> off;
  final List<String> makeUp;
  const _YearData(this.off, this.makeUp);
}

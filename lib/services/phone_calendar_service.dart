// 手机日历只读服务：通过 MethodChannel 读取农历/节气/节日事件并缓存。

import 'package:flutter/services.dart';

import '../store/local_store.dart';
import '../utils/lunar_calendar.dart';

/// 从手机系统日历（只读）获取中国农历、二十四节气与传统 / 公历节日事件。
/// 与 Android 原生 MethodChannel 'daily_jot/phone_calendar' 通信；
/// 只需 READ_CALENDAR 权限，读取结果缓存到本机并优先用于日历显示，
/// 未读到的日期继续由 LunarCalendar 内置 1900–2100 查表兜底。
class PhoneCalendarResult {
  final bool granted;
  final int count;
  final Map<String, Map<String, String>> days;

  const PhoneCalendarResult({
    required this.granted,
    required this.count,
    required this.days,
  });
}

/// 手机日历只读服务：读取系统日历中的农历、节气与节日事件。
class PhoneCalendarService {
  static const _channel = MethodChannel('daily_jot/phone_calendar');
  final _store = LocalStore();

  static const List<String> _terms = <String>[
    '小寒',
    '大寒',
    '立春',
    '雨水',
    '惊蛰',
    '春分',
    '清明',
    '谷雨',
    '立夏',
    '小满',
    '芒种',
    '夏至',
    '小暑',
    '大暑',
    '立秋',
    '处暑',
    '白露',
    '秋分',
    '寒露',
    '霜降',
    '立冬',
    '小雪',
    '大雪',
    '冬至',
  ];

  static const List<String> _festivals = <String>[
    '元旦节',
    '春节',
    '元宵节',
    '龙抬头',
    '情人节',
    '妇女节',
    '植树节',
    '愚人节',
    '清明节',
    '劳动节',
    '青年节',
    '端午节',
    '儿童节',
    '七夕',
    '中元节',
    '建党节',
    '建军节',
    '中秋节',
    '教师节',
    '重阳节',
    '烈士纪念日',
    '国庆节',
    '平安夜',
    '圣诞节',
    '腊八节',
    '小年',
    '除夕',
  ];

  /// 解析手机日历事件标题中的农历日期 / 节气 / 节日。
  static Map<String, String> parseTitle(String rawTitle) {
    final title = rawTitle.trim();
    final out = <String, String>{};

    final lunar = RegExp(
      r'(闰?[正一二三四五六七八九十冬腊]月)(初[一二三四五六七八九十]|三十|二十|廿[一二三四五六七八九]|十[一二三四五六七八九]|十|[一二三四五六七八九])',
    ).firstMatch(title);
    if (lunar != null) out['lunarLabel'] = '${lunar.group(1)}${lunar.group(2)}';

    for (final t in _terms) {
      if (title.contains(t)) {
        out['solarTerm'] = t;
        if (t == '清明') out['festival'] = '清明节';
        break;
      }
    }

    for (final f in _festivals) {
      if (title.contains(f)) {
        out['festival'] = f;
        break;
      }
    }
    // 兼容标题只写「清明」「元旦」等简称
    if (out['festival'] == null || out['festival']!.isEmpty) {
      if (title.contains('元旦')) out['festival'] = '元旦节';
    }
    return out;
  }

  /// 读取当年及前后各一年的手机日历事件，提取农历 / 节气 / 节日并缓存。
  Future<PhoneCalendarResult> sync({int? year}) async {
    final y = year ?? DateTime.now().year;
    final start = DateTime(y - 1, 1, 1).millisecondsSinceEpoch;
    final end = DateTime(y + 2, 1, 1).millisecondsSinceEpoch;

    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'readLunarEvents',
        {'start': start, 'end': end},
      );
      final days = <String, Map<String, String>>{};
      for (final item in raw ?? const <dynamic>[]) {
        if (item is! Map) continue;
        final date = item['date']?.toString() ?? '';
        final title = item['title']?.toString() ?? '';
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) continue;
        final parsed = parseTitle(title);
        if (parsed.isEmpty) continue;
        days.putIfAbsent(date, () => <String, String>{});
        parsed.forEach((k, v) {
          days[date]![k] = v;
        });
      }
      await _store.savePhoneLunarCache(days);
      LunarCalendar.setPhoneCalendarData(days);
      return PhoneCalendarResult(granted: true, count: days.length, days: days);
    } on PlatformException catch (e) {
      if (e.code == 'DENIED') {
        return const PhoneCalendarResult(granted: false, count: 0, days: {});
      }
      return PhoneCalendarResult(granted: false, count: 0, days: {});
    } catch (_) {
      return const PhoneCalendarResult(granted: false, count: 0, days: {});
    }
  }

  /// 启动时加载已缓存的手机日历数据，避免每次打开都要重新授权。
  Future<int> applyCached() async {
    final cached = await _store.loadPhoneLunarCache();
    LunarCalendar.setPhoneCalendarData(cached);
    return cached.length;
  }
}

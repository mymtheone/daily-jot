/// 农历 / 二十四节气 / 传统节日（1900–2100 本地查表，零联网、零权限）。
/// 数据表为公开 1900–2100 农历闰月大小表与 24 节气日期表；
/// 已与天文算法交叉校验 2024–2030 全量日期（2557 天农历 + 168 个节气）完全一致。
class LunarDayInfo {
  final int lunarYear;
  final int lunarMonth;
  final int lunarDay;
  final bool isLeap;
  final String solarTerm;
  final String lunarMonthName;
  final String lunarDayName;
  final String lunarLabel;
  final String festival;
  final String zodiac;
  final String ganZhiYear;

  const LunarDayInfo({
    required this.lunarYear,
    required this.lunarMonth,
    required this.lunarDay,
    required this.isLeap,
    required this.solarTerm,
    required this.lunarMonthName,
    required this.lunarDayName,
    required this.lunarLabel,
    required this.festival,
    required this.zodiac,
    required this.ganZhiYear,
  });

  /// 当日详情用完整描述，例如「农历腊月十九 · 冬至」。
  String get detailLabel {
    final parts = <String>['农历$lunarLabel'];
    if (festival.isNotEmpty) parts.add(festival);
    if (solarTerm.isNotEmpty && !festival.contains(solarTerm)) {
      parts.add(solarTerm);
    }
    return parts.join(' · ');
  }
}

/// 月历格子中「农历 / 节气 / 传统节日」的显示文本与类型。
/// kind: normal（农历日期，灰）| term（节气，青绿）| festival（传统节日，珊瑚红）
class LunarLabel {
  final String text;
  final String kind;
  const LunarLabel(this.text, this.kind);
}

/// 农历计算入口：优先采用手机日历只读数据，缺失时用 1900–2100 本地表推算。
class LunarCalendar {
  /// 从手机日历读取到的农历 / 节气 / 节日覆盖数据（'yyyy-MM-dd' -> {lunarLabel, solarTerm, festival}）。
  /// 命中时优先采用手机日历数据，未覆盖的字段继续用内置 1900–2100 查表兜底。
  static Map<String, Map<String, String>> _phoneData = const {};

  /// 注入从手机日历读取的农历/节气/节日事件缓存。
  static void setPhoneCalendarData(Map<String, Map<String, String>> data) {
    _phoneData = data;
  }

  static bool get hasPhoneCalendarData => _phoneData.isNotEmpty;

  /// 1900–2100 每年一个 17-bit 整数：低 4 位闰月，0x10000 闰月大小，其余 12 个月大小。
  static const List<String> _lunarHex = <String>[
    '0x4bd8',
    '0x4ae0',
    '0xa570',
    '0x54d5',
    '0xd260',
    '0xd950',
    '0x16554',
    '0x56a0',
    '0x9ad0',
    '0x55d2',
    '0x4ae0',
    '0xa5b6',
    '0xa4d0',
    '0xd250',
    '0x1d255',
    '0xb540',
    '0xd6a0',
    '0xada2',
    '0x95b0',
    '0x14977',
    '0x4970',
    '0xa4b0',
    '0xb4b5',
    '0x6a50',
    '0x6d40',
    '0x1ab54',
    '0x2b60',
    '0x9570',
    '0x52f2',
    '0x4970',
    '0x6566',
    '0xd4a0',
    '0xea50',
    '0x6e95',
    '0x5ad0',
    '0x2b60',
    '0x186e3',
    '0x92e0',
    '0x1c8d7',
    '0xc950',
    '0xd4a0',
    '0x1d8a6',
    '0xb550',
    '0x56a0',
    '0x1a5b4',
    '0x25d0',
    '0x92d0',
    '0xd2b2',
    '0xa950',
    '0xb557',
    '0x6ca0',
    '0xb550',
    '0x15355',
    '0x4da0',
    '0xa5b0',
    '0x14573',
    '0x52b0',
    '0xa9a8',
    '0xe950',
    '0x6aa0',
    '0xaea6',
    '0xab50',
    '0x4b60',
    '0xaae4',
    '0xa570',
    '0x5260',
    '0xf263',
    '0xd950',
    '0x5b57',
    '0x56a0',
    '0x96d0',
    '0x4dd5',
    '0x4ad0',
    '0xa4d0',
    '0xd4d4',
    '0xd250',
    '0xd558',
    '0xb540',
    '0xb6a0',
    '0x195a6',
    '0x95b0',
    '0x49b0',
    '0xa974',
    '0xa4b0',
    '0xb27a',
    '0x6a50',
    '0x6d40',
    '0xaf46',
    '0xab60',
    '0x9570',
    '0x4af5',
    '0x4970',
    '0x64b0',
    '0x74a3',
    '0xea50',
    '0x6b58',
    '0x55c0',
    '0xab60',
    '0x96d5',
    '0x92e0',
    '0xc960',
    '0xd954',
    '0xd4a0',
    '0xda50',
    '0x7552',
    '0x56a0',
    '0xabb7',
    '0x25d0',
    '0x92d0',
    '0xcab5',
    '0xa950',
    '0xb4a0',
    '0xbaa4',
    '0xad50',
    '0x55d9',
    '0x4ba0',
    '0xa5b0',
    '0x15176',
    '0x52b0',
    '0xa930',
    '0x7954',
    '0x6aa0',
    '0xad50',
    '0x5b52',
    '0x4b60',
    '0xa6e6',
    '0xa4e0',
    '0xd260',
    '0xea65',
    '0xd530',
    '0x5aa0',
    '0x76a3',
    '0x96d0',
    '0x4afb',
    '0x4ad0',
    '0xa4d0',
    '0x1d0b6',
    '0xd250',
    '0xd520',
    '0xdd45',
    '0xb5a0',
    '0x56d0',
    '0x55b2',
    '0x49b0',
    '0xa577',
    '0xa4b0',
    '0xaa50',
    '0x1b255',
    '0x6d20',
    '0xada0',
    '0x14b63',
    '0x9370',
    '0x49f8',
    '0x4970',
    '0x64b0',
    '0x168a6',
    '0xea50',
    '0x6b20',
    '0x1a6c4',
    '0xaae0',
    '0xa2e0',
    '0xd2e3',
    '0xc960',
    '0xd557',
    '0xd4a0',
    '0xda50',
    '0x5d55',
    '0x56a0',
    '0xa6d0',
    '0x55d4',
    '0x52d0',
    '0xa9b8',
    '0xa950',
    '0xb4a0',
    '0xb6a6',
    '0xad50',
    '0x55a0',
    '0xaba4',
    '0xa5b0',
    '0x52b0',
    '0xb273',
    '0x6930',
    '0x7337',
    '0x6aa0',
    '0xad50',
    '0x14b55',
    '0x4b60',
    '0xa570',
    '0x54e4',
    '0xd160',
    '0xe968',
    '0xd520',
    '0xdaa0',
    '0x16aa6',
    '0x56d0',
    '0x4ae0',
    '0xa9d4',
    '0xa2d0',
    '0xd150',
    '0xf252',
    '0xd520',
  ];

  /// 1900–2100 每年 24 个节气的公历日期，每位 base36 字符表示一天（小寒起，每月两节气）。
  static const List<String> _solarTermDays = <String>[
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m7m8o8o8o9o8n8n',
    '6l5k7m6l7m7m8o9o9o9o8n8n',
    '7l5k6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m6m8o8o8o9o8n8n',
    '6l5k7m6l7m7m8o9o9o9o8n8n',
    '7l5k6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m6m8o8o8o9o8n8n',
    '6l5k7m6l7m7m8o9o9o9o8n8n',
    '7l5k6l5k6l6m7n8n8n9o8n7m',
    '6k4j6l5l6m6m8n8o8o9o8n8m',
    '6l4j6l5l6m6m8o8o8o9o8n8n',
    '6l5k6m6l6m7m8o8o9o9o8n8n',
    '6l5k6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5l6l6m8n8o8n9o8n7m',
    '6l4j6l5l6m6m8o8o8o9o8n8m',
    '6l5k6m6l6m7m8o8o9o9o8n8n',
    '6l5k6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5k6l6m8n8o8n9o8n7m',
    '6l4j6l5l6m6m8o8o8o9o8n8m',
    '6l5j6l6l6m7m8o8o9o9o8n8n',
    '6l5k6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5k6l6m8n8o8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m7m8o8o8o9o8n8n',
    '6l5k6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m7m8o8o8o9o8n8n',
    '6l5k6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m6m8o8o8o9o8n8n',
    '6l5k6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m6m8o8o8o9o8n8n',
    '6l5k6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j6l6l6m6m8o8o8o9o8n8n',
    '6l5k6l5k5l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5l6m6m8n8o8n9o8n8m',
    '6l4j6l5l6m6m8o8o8o9o8n8n',
    '6l5k5l5k5l6l7n7n8n8n7m7m',
    '5k4j6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5k6l6m8n8o8n9o8n8m',
    '6l4j6l5l6m6m8o8o8o9o8n8n',
    '6l5k5l5k5l6l7n7n8n8n7m7m',
    '5k4j6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5k6l6m8n8o8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5k5k5k5l6l7n7n8n8n7m7m',
    '5k4j6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j5k5k5l6l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j5k5k5l6l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8o9o8n8m',
    '6l5j5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j6l5l6m6m8n8o8n9o8n8m',
    '6l5j5k4k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n8o8n7m',
    '6l4j6l5l6l6m8n8o8n9o8n8m',
    '6l5j5k4k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5k6l6m8n8o8n9o8n8m',
    '6l4j5k4k5l5l7m7n7n8n7m7m',
    '5k4j5l5k5l6l7n7n8n8n7m7m',
    '5k4j6l5k6l6m7n8n8n8o8m7m',
    '6k4j6l5k6l6m7n8o8n9o8n7m',
    '6l4j5k4k5l5l7m7n7n8n7m7l',
    '5k4j5k5k5l6l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8o8m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l6l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n9o8n7m',
    '6l4j5k4k5l5l7m7n7m8n7m7l',
    '5k4i5k4k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n8o8n7m',
    '6l4j5k4k5k5l7m7n7m8n7m7l',
    '5k4i5k4k5l5l7m7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j6l5k6l6m7n8n8n8o8m7m',
    '6k4j5k4j5k5l7m7n7m8n7m7l',
    '5k3i5k4k5l5l7m7n7n8n7m7m',
    '5k4j5l5k5l6l7n7n8n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8o8m7m',
    '6k4j5k4j5k5l6m7m7m8n7m7l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4j5k5k5l6l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8o8m7m',
    '6k4j5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k6l6l7n8n8n8n7m7m',
    '6k4j5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5k5l7m7n7m8n7m7l',
    '5k4i5k4k5l5l7n7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j5k4j5k5l6m7m7m7n7m6l',
    '5k3i5k4j5k5l7m7n7m8n7m7l',
    '5k4i5k4k5l5l7m7n7n8n7m7m',
    '5k4j6l5k5l6l7n7n8n8n7m7m',
    '6k4j5k4j5k5k6m7m7m7n7l6l',
    '5j3i5k4j5k5l6m7m7m8n7m7l',
    '5k3i5k4k5l5l7m7n7n8n7m7m',
    '5k4j5k5k5l6l7n7n7n8n7m7m',
    '5k4j5k4j5k5k6m7m7m7n7l6l',
    '5j3i5k4j5k5l6m7m7m8n7m7l',
    '5k3i5k4k5l5l7m7n7n8n7m7m',
    '5k4j5k5k5l5l7n7n7n8n7m7m',
    '5k4j5k4j5k5k6m7m7m7n7l6l',
    '5j3i5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4j5k5k5l5l7n7n7n8n7m7m',
    '5k4j5k4j5k5k6m7m7m7m6l6l',
    '5j3i5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j5k4j5k5k6m7m7m7m6l6l',
    '5j3i5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j5k4j4k5k6m6m7m7m6l6l',
    '5j3i5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5k5l7m7n7m8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
    '5k4j5k4j4k5k6m6m7m7m6l6l',
    '5j3i5k4j5k5l6m7m7m7n7m6l',
    '5k3i5k4k5k5l7m7n7m8n7m7l',
    '5k4i5k4k5l5l7m7n7n8n7m7m',
    '5k4j5k4j4k5k6m6m7m7m6l6l',
    '5j3i5k4j5k5l6m7m7m7n7m6l',
    '5k3i5k4j5k5l6m7n7m8n7m7l',
    '5k4i5k4k5l5l7m7n7n8n7m7m',
    '5k4j5k4j4k5k6m6m7m7m6l6l',
    '5j3i5k4j5k5k6m7m7m7n7l6l',
    '5k3i5k4j5k5l6m7m7m8n7m7l',
    '5k3i5k4k5l5l7m7n7n8n7m7m',
    '5k4j4j4j4k5k6m6m6m7m6l6l',
    '4j3i5k4j5k5k6m7m7m7n7l6l',
    '5j3i5k4j5k5l6m7m7m8n7m7l',
    '5k3i5k4k5l5l7m7n7n8n7m7m',
    '5k4j4j4j4k4k6m6m6m7m6l6l',
    '4j3i5k4j5k5k6m7m7m7n7l6l',
    '5j3i5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4j4j4j4k4k6m6m6m7m6l6l',
    '4j3i5k4j5k5k6m7m7m7m6l6l',
    '5j3i5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i4j4j4k4k6m6m6m7m6l6l',
    '4j3i5k4j5k5k6m6m7m7m6l6l',
    '5j3i5k4j5k5l6m7m7m8n7m6l',
    '5k3i5k4k5l5l7m7n7n8n7m7l',
    '5k4i5k5k5l5l7n7n7n8n7m7m',
  ];

  static const List<String> solarTerms = <String>[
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
  static const List<String> _monthChars = <String>[
    '',
    '正',
    '二',
    '三',
    '四',
    '五',
    '六',
    '七',
    '八',
    '九',
    '十',
    '冬',
    '腊',
  ];
  static const List<String> _dayPrefix = <String>['初', '十', '廿', '卅'];
  static const List<String> _dayDigit = <String>[
    '',
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '七',
    '八',
    '九',
  ];
  static const List<String> _stems = <String>[
    '甲',
    '乙',
    '丙',
    '丁',
    '戊',
    '己',
    '庚',
    '辛',
    '壬',
    '癸',
  ];
  static const List<String> _branches = <String>[
    '子',
    '丑',
    '寅',
    '卯',
    '辰',
    '巳',
    '午',
    '未',
    '申',
    '酉',
    '戌',
    '亥',
  ];
  static const List<String> _zodiac = <String>[
    '鼠',
    '牛',
    '虎',
    '兔',
    '龙',
    '蛇',
    '马',
    '羊',
    '猴',
    '鸡',
    '狗',
    '猪',
  ];
  static const Map<String, String> _festivals = <String, String>{
    '1-1': '春节',
    '1-15': '元宵节',
    '2-2': '龙抬头',
    '5-5': '端午节',
    '7-7': '七夕',
    '7-15': '中元节',
    '8-15': '中秋节',
    '9-9': '重阳节',
    '12-8': '腊八节',
    '12-23': '小年',
  };

  /// 公历节日（'月-日' -> 名称），仅标注在节日当天，不蔓延到整个假期。
  static const Map<String, String> _solarFestivals = <String, String>{
    '1-1': '元旦节',
    '2-14': '情人节',
    '3-8': '妇女节',
    '3-12': '植树节',
    '4-1': '愚人节',
    '5-1': '劳动节',
    '5-4': '青年节',
    '6-1': '儿童节',
    '7-1': '建党节',
    '8-1': '建军节',
    '9-10': '教师节',
    '9-30': '烈士纪念日',
    '10-1': '国庆节',
    '12-24': '平安夜',
    '12-25': '圣诞节',
  };

  /// 读取指定年份的农历编码（十六进制位 packing）。
  static int _info(int y) => int.parse(_lunarHex[y - 1900]);
  /// 该年的闰月月份（0 表示无闰月）。
  static int _leapMonth(int y) => _info(y) & 0xf;
  /// 该年闰月的天数（29 或 30）。
  static int _leapDays(int y) =>
      _leapMonth(y) > 0 ? ((_info(y) & 0x10000) != 0 ? 30 : 29) : 0;
  /// 该年该农历月的天数（29 或 30）。
  static int _monthDays(int y, int m) =>
      (_info(y) & (0x10000 >> m)) != 0 ? 30 : 29;

  /// 该农历年的总天数。
  static int _yearDays(int y) {
    var sum = 348;
    for (var i = 0x8000; i > 0x8; i >>= 1) {
      if ((_info(y) & i) != 0) sum++;
    }
    return sum + _leapDays(y);
  }

  /// 把初一至三十转换为中文日名。
  static String _dayName(int d) {
    if (d == 10) return '初十';
    if (d == 20) return '二十';
    if (d == 30) return '三十';
    return '${_dayPrefix[d ~/ 10]}${_dayDigit[d % 10]}';
  }

  /// 按公历日期查询二十四节气名称。
  static String _solarTerm(int y, int m, int d) {
    if (y < 1900 || y > 2100) return '';
    final s = _solarTermDays[y - 1900];
    for (var k = 0; k < 2; k++) {
      final idx = (m - 1) * 2 + k;
      if (int.parse(s[idx], radix: 36) == d) return solarTerms[idx];
    }
    return '';
  }

  /// 公历日期 → 农历信息；超出 1900-01-31 ~ 2100-12-31 返回 null。
  static LunarDayInfo? of(DateTime date) {
    final y = date.year, m = date.month, d = date.day;
    if (y < 1900 || y > 2100) return null;
    if (y == 1900 && m == 1 && d < 31) return null;

    var offset = DateTime.utc(
      y,
      m,
      d,
    ).difference(DateTime.utc(1900, 1, 31)).inDays;
    var ly = 1900, temp = 0;
    while (ly <= 2100 && offset > 0) {
      temp = _yearDays(ly);
      offset -= temp;
      ly++;
    }
    if (offset < 0) {
      offset += temp;
      ly--;
    }

    final leap = _leapMonth(ly);
    var isLeap = false;
    var i = 1;
    while (i < 13 && offset > 0) {
      if (leap > 0 && i == leap + 1 && !isLeap) {
        i--;
        isLeap = true;
        temp = _leapDays(ly);
      } else {
        temp = _monthDays(ly, i);
      }
      if (isLeap && i == leap + 1) isLeap = false;
      offset -= temp;
      i++;
    }
    if (offset == 0 && leap > 0 && i == leap + 1) {
      if (isLeap) {
        isLeap = false;
      } else {
        isLeap = true;
        i--;
      }
    }
    if (offset < 0) {
      offset += temp;
      i--;
    }

    final lm = i, ld = offset + 1;
    final monthName = '${isLeap ? '闰' : ''}${_monthChars[lm]}月';
    final dayName = _dayName(ld);
    final term = _solarTerm(y, m, d);
    // 清明既是节气也是节日；农历传统节日优先于公历节日（如春节 / 中秋）
    var festival = term == '清明'
        ? '清明节'
        : (isLeap ? '' : (_festivals['$lm-$ld'] ?? ''));
    if (!isLeap && festival.isEmpty && lm == 12 && ld == _monthDays(ly, 12)) {
      festival = '除夕';
    }
    if (festival.isEmpty) {
      festival = _solarFestivals['$m-$d'] ?? '';
    }
    // 手机日历读到的农历 / 节气 / 节日优先；未读到的字段沿用内置查表
    var label = '$monthName$dayName';
    var finalTerm = term;
    var finalFestival = festival;
    final phone = _phoneData['$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}'];
    if (phone != null) {
      final pl = phone['lunarLabel'];
      if (pl != null && pl.isNotEmpty) label = pl;
      final pt = phone['solarTerm'];
      if (pt != null && pt.isNotEmpty) finalTerm = pt;
      final pf = phone['festival'];
      if (pf != null && pf.isNotEmpty) {
        finalFestival = pf;
      } else if (finalTerm == '清明') {
        finalFestival = '清明节';
      }
    }
    final gan = _stems[(ly - 4) % 10], zhi = _branches[(ly - 4) % 12];
    return LunarDayInfo(
      lunarYear: ly,
      lunarMonth: lm,
      lunarDay: ld,
      isLeap: isLeap,
      solarTerm: finalTerm,
      lunarMonthName: monthName,
      lunarDayName: dayName,
      lunarLabel: label,
      festival: finalFestival,
      zodiac: _zodiac[(ly - 4) % 12],
      ganZhiYear: '$gan$zhi',
    );
  }

  /// 月历格子的农历短标签：初一显示农历月名（十一月→冬月、十二月→腊月），
  /// 其余只显示初几 / 十几 / 廿几；手机日历覆盖的「冬月初一」「腊月十九」同样归一化。
  static String _shortCellLunar(LunarDayInfo info) {
    final m = RegExp(r'^(闰?[正一二三四五六七八九十冬腊]月)(.+)$')
        .firstMatch(info.lunarLabel);
    if (info.lunarDay == 1) return m?.group(1) ?? info.lunarMonthName;
    return m?.group(2) ?? info.lunarDayName;
  }

  /// 月历格子的农历/节气/节日短标签（含公历节日）。
  /// 法定假期行已显示节日名时，农历行补农历日期避免重复。
  static LunarLabel cellLabel(DateTime date, {String? holidayName}) {
    final info = of(date);
    if (info == null) return const LunarLabel('', 'normal');
    final holiday = holidayName ?? '';
    if (info.festival.isNotEmpty && !holiday.contains(info.festival)) {
      return LunarLabel(info.festival, 'festival');
    }
    if (info.solarTerm.isNotEmpty && !holiday.contains(info.solarTerm)) {
      return LunarLabel(info.solarTerm, 'term');
    }
    return LunarLabel(_shortCellLunar(info), 'normal');
  }

  /// 法定假期行的显示名：只有「节日正日」显示节日名，假期其余日期返回空串
  /// （靠假期底色区分，不再标注「XX假期」）。
  /// 例如 1/1 显示「元旦节」，1/2、1/3 留空；春节正月初一显示「春节」，其余留空。
  static String holidayDisplayLabel(DateTime date, String? holidayName) {
    final raw = (holidayName ?? '').trim();
    if (raw.isEmpty || !_isFestivalMainDay(date, raw, of(date))) return '';
    return raw == '元旦' ? '元旦节' : raw;
  }

  /// 判断是否为农历节日的正日（避免前后日重复标注）。
  static bool _isFestivalMainDay(
    DateTime date,
    String raw,
    LunarDayInfo? info,
  ) {
    if (raw.contains('元旦')) return date.month == 1 && date.day == 1;
    if (raw.contains('春节')) {
      return info != null &&
          !info.isLeap &&
          info.lunarMonth == 1 &&
          info.lunarDay == 1;
    }
    if (raw.contains('清明')) return info?.solarTerm == '清明';
    if (raw.contains('劳动')) return date.month == 5 && date.day == 1;
    if (raw.contains('端午')) {
      return info != null &&
          !info.isLeap &&
          info.lunarMonth == 5 &&
          info.lunarDay == 5;
    }
    if (raw.contains('中秋')) {
      return info != null &&
          !info.isLeap &&
          info.lunarMonth == 8 &&
          info.lunarDay == 15;
    }
    if (raw.contains('国庆')) return date.month == 10 && date.day == 1;
    return false;
  }

  /// 月份栏的干支生肖年，例如「丙午马年」。
  static String yearGanZhiZodiac(int year, int month) {
    final info = of(DateTime(year, month, 15)) ?? of(DateTime(year, month, 1));
    return info == null ? '' : '${info.ganZhiYear}${info.zodiac}年';
  }
}

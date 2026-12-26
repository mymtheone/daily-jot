import '../models/duty_slot.dart';

/// 自动排班引擎：输入有序人员名单 + 班次骨架 → 按「绑定单元」规则分配值班人。
///
/// 规则（用户确认）：前一天的下午班 与 第二天的上午、晚上 是同一个人。
/// 结构化后：第 j 个待排日期的「上午 + 晚上」= people[j % N]，
///          「下午」= people[(j+1) % N]，周末/节假日「全天」= people[j % N]。
/// 于是相邻两个工作日自动满足 D 下午 = D+1 上午 = D+1 晚上，
/// 且每天只出现 2 个人、只换 1 次人。
/// 【已确认】fromDate 含当天：只给 >= fromDate 的日期排人，更早的日期留空。
///
/// 【轮替人员】rotatingPeople + rotateCycleDays：
///   自然月内从 1 号起每 N 天是一个「轮替日」（1 号、1+N 号、1+2N 号…）；
///   今天之前的轮替日不排、不占名额；今天及之后第 1 个轮替日由轮替名单第 1 人顶，
///   之后依次轮（用完从头）；轮替日即使被手动覆盖，也算走过一个轮替名额；
///   工作日轮替日只把「晚上 17:30–次日 08:00」换成轮替人员，
///   周末 / 节假日轮替日把「全天 00:00–24:00」换成轮替人员；
///   轮替不改变正式人员的轮换顺序，也不改变轮换序号。
/// 优先级：手动覆盖 > 轮替人员 > 正式人员自动轮换；轮替名单为空时该功能关闭。
/// 跨月连续轮换、避免连续夜班等约束放 V2。
class AutoScheduler {
  static List<DutySlot> assign(
    List<DutySlot> slots, {
    required List<String> people,
    required Map<String, String> overrides,
    DateTime? fromDate,
    List<String> rotatingPeople = const [],
    int rotateCycleDays = 7,
  }) {
    final start = fromDate == null
        ? null
        : DateTime(fromDate.year, fromDate.month, fromDate.day);

    // 按归属月份分组：每个自然月独立从名单第 1 人重新开始，结果可预测。
    final byMonth = <String, List<DutySlot>>{};
    for (final s in slots) {
      final key =
          '${s.date.year}-${s.date.month.toString().padLeft(2, '0')}';
      byMonth.putIfAbsent(key, () => []).add(s);
    }

    final rotators =
        rotatingPeople.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final cycle = rotateCycleDays < 1 ? 1 : rotateCycleDays;

    for (final group in byMonth.values) {
      group.sort((a, b) => a.start.compareTo(b.start));
      // 月内按归属日分组，保持日期顺序
      final dayKeys = <String>[];
      final byDay = <String, List<DutySlot>>{};
      for (final s in group) {
        final k = DutySlot.dayKey(s.date);
        if (!byDay.containsKey(k)) {
          dayKeys.add(k);
          byDay[k] = [];
        }
        byDay[k]!.add(s);
      }

      // 只统计「实际排班」的日期；历史留空不占轮换序号，输入名单后第 1 段即名单第 1 人。
      var unit = 0;
      var rotateSeq = 0; // 本月「今天及之后」的第几个轮替日
      for (final k in dayKeys) {
        final list = byDay[k]!;
        final day = list.first.date;
        if (start != null && day.isBefore(start)) {
          for (final s in list) {
            s.personName = null;
          }
          continue;
        }

        // 1) 正式人员按「绑定单元」自动轮换；手动覆盖优先
        final n = people.length;
        for (final s in list) {
          final ov = overrides[s.id];
          if (ov != null && ov.trim().isNotEmpty) {
            s.personName = ov.trim(); // 手动覆盖优先
            continue;
          }
          if (n == 0) {
            s.personName = null;
            continue;
          }
          // 下午段取下一单元的人；上午 / 晚上 / 全天取本单元的人
          final idx = (s.part == ShiftPart.afternoon ? unit + 1 : unit) % n;
          s.personName = people[idx].trim();
        }
        unit++;

        // 2) 轮替人员顶班：自然月内从 1 号起每 N 天一个轮替日
        if (rotators.isNotEmpty && (day.day - 1) % cycle == 0) {
          // 周末 / 节假日只有一段「全天」→ 顶全天；工作日 / 调休上班日 → 顶「晚上」段
          DutySlot? target;
          if (list.length == 1 && list.first.part == ShiftPart.allDay) {
            target = list.first;
          } else {
            for (final s in list) {
              if (s.part == ShiftPart.night) target = s;
            }
          }
          if (target != null) {
            final ov = overrides[target.id];
            if (ov == null || ov.trim().isEmpty) {
              target.personName = rotators[rotateSeq % rotators.length];
            }
          }
          rotateSeq++;
        }
      }
    }
    return slots;
  }
}

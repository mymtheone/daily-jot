// 自动排班核心：按锚点日期与日类型把上中晚/全天班次分配给固定人员或轮替人员。

import '../models/duty_slot.dart';
import '../models/rotator_config.dart';

/// 自动排班引擎：输入有序人员名单 + 班次骨架 → 按「绑定单元」规则分配值班人。
///
/// 规则：前一天的下午班 与 第二天的上午、晚上 是同一个人。
/// 结构化后：第 j 个待排日期的「上午 + 晚上」= people[j % N]，
///          「下午」= people[(j+1) % N]，周末/节假日「全天」= people[j % N]。
/// 于是相邻两个工作日自动满足 D 下午 = D+1 上午 = D+1 晚上，
/// 且每天只出现 2 个人、只换 1 次人。
///
/// 【跨月连续】以 anchorDate（今天）为锚点，unit=0 对应今天，
/// 今天之前用负 unit 倒推、之后逐天顺延；下个月自动延续上个月的顺序。
/// 排班范围仅限当月 1 号及之后，不排上个月。
///
/// 【轮替人员】每位轮替人员可单独设置「首个轮替日」和「轮替周期」：
///   从各自的 rotateStart 起每 rotateCycle 天一个轮替日，向前倒推、向后顺延，跨月连续；
///   未设置首个轮替日时该人员不生效；
///   工作日轮替日只把「晚上」换成轮替人员，周末 / 节假日把「全天」换成轮替人员；
///   轮替不改变正式人员的轮换顺序；
/// 优先级：手动覆盖 > 轮替人员 > 正式人员自动轮换；轮替名单为空时该功能关闭。
class AutoScheduler {
  /// 为给定班次列表分配值班人并返回带姓名的班次。
  static List<DutySlot> assign(
    List<DutySlot> slots, {
    required List<String> people,
    required Map<String, String> overrides,
    DateTime? anchorDate,
    List<String> rotatingPeople = const [],
    List<RotatorConfig> rotatingConfigs = const [],
  }) {
    // 所有月份合在一起按归属日升序逐天推进，保证跨月连续轮换
    final byDay = <String, List<DutySlot>>{};
    for (final s in slots) {
      byDay.putIfAbsent(DutySlot.dayKey(s.date), () => []).add(s);
    }
    final dayKeys = byDay.keys.toList()..sort();

    final rotators = rotatingPeople
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    // 首位轮替人员默认周期 = 值班人员数量 + 1；之后每位在前一位基础上 + 1 天
    // 无配置兜底时按此递推：第 i 位 = 值班人员数量 + 1 + i
    final defaultRotateCycle = people.length + 1;

    // 今天对应 unit=0；今天之前为负，保证「根据今天的值班人员倒推」且今天人员不变
    final anchorKey = anchorDate == null
        ? null
        : DutySlot.dayKey(
            DateTime(anchorDate.year, anchorDate.month, anchorDate.day),
          );
    final anchorIdx = anchorKey == null ? -1 : dayKeys.indexOf(anchorKey);
    var unit = anchorIdx >= 0 ? -anchorIdx : 0;

    for (final k in dayKeys) {
      final list = byDay[k]!;
      final day = list.first.date;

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

      // 2) 轮替人员顶班：每人独立「首个轮替日 + 周期」
      // 缺失配置时按「首位 = 值班人数 + 1，后一位 = 前一位 + 1」递推兜底
      var prevCycle = defaultRotateCycle - 1;
      for (var rIdx = 0; rIdx < rotators.length; rIdx++) {
        final fallbackCycle = prevCycle + 1;
        final config = rIdx < rotatingConfigs.length
            ? rotatingConfigs[rIdx]
            : RotatorConfig(rotateCycle: fallbackCycle);
        if (config.rotateCycle >= 1) prevCycle = config.rotateCycle;
        if (!config.enabled) continue;
        final anchor = DateTime.tryParse(config.rotateStart);
        if (anchor == null) continue;
        final cycle = config.rotateCycle < 1 ? fallbackCycle : config.rotateCycle;
        final diff = DateTime.utc(day.year, day.month, day.day)
            .difference(DateTime.utc(anchor.year, anchor.month, anchor.day))
            .inDays;
        if (diff % cycle != 0) continue;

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
            target.personName = rotators[rIdx % rotators.length];
          }
        }
      }
    }
    return slots;
  }
}

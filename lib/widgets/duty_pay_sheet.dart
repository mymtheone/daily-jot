// 值班费计算弹层：按人员与月份统计班次金额。

import 'package:flutter/material.dart';

import '../engine/calendar_holidays.dart';
import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import 'glass_button.dart';
import 'name_display.dart';

/// 隐藏入口：长按「更多」按钮打开的值班费计算弹层，不在常规界面露出任何费用信息。
/// 弹层外壳与年月网格均与「前往」弹层（month_picker_sheet）完全同款。
Future<void> showDutyPaySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    // 透明背景：由内部玻璃容器自行呈现，与「前往」弹层一致
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const _DutyPaySheet(),
  );
}

/// 单个人员某月的班次与值班费汇总。
class _PayDetail {
  final DateTime date;
  final String shift;
  final String detail;
  final String type;
  final int pay;

  const _PayDetail({
    required this.date,
    required this.shift,
    required this.detail,
    required this.type,
    required this.pay,
  });
}

class _DutyPaySheet extends StatefulWidget {
  const _DutyPaySheet();

  @override
  State<_DutyPaySheet> createState() => _DutyPaySheetState();
}

class _DutyPaySheetState extends State<_DutyPaySheet> {
  static const Color _blue = Color(0xFF3B6EF6);
  final _service = ScheduleService();
  final _store = LocalStore();
  final _now = DateTime.now();

  late int _year;
  late int _month;
  String? _person;
  List<String> _names = [];
  List<_PayDetail>? _details;
  int _totalPay = 0;
  bool _loading = false;

  @override
  /// 初始化年份、月份与人员选择状态。
  void initState() {
    super.initState();
    _year = _now.year;
    _month = _now.month;
    _loadNames();
  }

  /// 从本地存储读取可选人员名单。
  Future<void> _loadNames() async {
    final people = await _store.loadPeople();
    final rotating = await _store.loadRotatingPeople();
    final out = <String>[...people];
    for (final r in rotating) {
      if (!out.contains(r)) out.add(r);
    }
    if (!mounted) return;
    setState(() => _names = out);
  }

  /// 按班次时段与日类型计算单个班次的值班费。
  int _payOf(DutySlot s, CalendarHolidays holidays) {
    switch (s.dayType) {
      case DayType.workday:
      case DayType.makeUpWorkday:
        if (s.part == ShiftPart.afternoon) return 50;
        if (s.part == ShiftPart.night) return 100;
        return 0;
      case DayType.weekend:
        return s.part == ShiftPart.allDay ? 400 : 0;
      case DayType.holiday:
        if (s.part != ShiftPart.allDay) return 0;
        // 仅每年 13 天法定节假日 ¥600；放假区间其余日子（含周末）均为 ¥400
        return holidays.isStatutoryHoliday(DutySlot.dayKey(s.date)) ? 600 : 400;
    }
  }

  /// 按选定年月与人员统计班次明细与金额。
  Future<void> _calc() async {
    final person = _person;
    if (person == null || person.isEmpty) return;
    setState(() {
      _loading = true;
      _details = null;
    });
    final bundle = await _service.fromMonthStartTo(
      DateTime(_year, _month + 1, 0),
    );
    final rows = bundle.slots
        .where(
          (s) =>
              s.date.year == _year &&
              s.date.month == _month &&
              s.personName == person,
        )
        .map(
          (s) => _PayDetail(
            date: s.date,
            shift: s.partLabel,
            detail: s.timeDetail,
            type: s.typeLabel,
            pay: _payOf(s, bundle.holidays),
          ),
        )
        .toList();
    var total = 0;
    for (final r in rows) {
      total += r.pay;
    }
    if (!mounted) return;
    setState(() {
      _details = rows;
      _totalPay = total;
      _loading = false;
    });
  }

  @override
  /// 构建年月/人员选择与金额明细界面。
  /// 外壳（玻璃容器、顶部拖拽条、标题）与年月网格均与「前往」弹层完全同款。
  Widget build(BuildContext context) {
    const blue = Color(0xFF3B6EF6);
    final years = List<int>.generate(
      5,
      (i) => _now.year - 2 + i,
      growable: false,
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          22 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.88),
            border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(24),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0x142A3464),
                blurRadius: 24,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 顶部拖拽条：与「前往」弹层一致
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0x338C93A4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // 头部仅标题；关闭按钮已删除，点遮罩空白处关闭
                const Text(
                  '值班费',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2C3140),
                  ),
                ),
                const SizedBox(height: 14),
                // 年份网格：与「前往」同款 4 列玻璃胶囊（无「年份」小标签）
                _grid(
                  count: years.length,
                  itemBuilder: (i) {
                    final y = years[i];
                    final selected = y == _year;
                    return GlassMiniButton(
                      label: '$y',
                      height: 40,
                      horizontalPadding: 8,
                      fontSize: 13,
                      background: selected
                          ? blue
                          : Colors.white.withValues(alpha: 0.78),
                      foreground: selected ? Colors.white : blue,
                      onPressed: () => setState(() {
                        _year = y;
                        _details = null;
                      }),
                    );
                  },
                ),
                const SizedBox(height: 10),
                // 月份网格：与「前往」同款 4 列玻璃胶囊，文字同样为「X 月」
                _grid(
                  count: 12,
                  itemBuilder: (i) {
                    final m = i + 1;
                    final selected = m == _month;
                    return GlassMiniButton(
                      label: '$m 月',
                      height: 40,
                      horizontalPadding: 8,
                      fontSize: 13,
                      background: selected
                          ? blue
                          : Colors.white.withValues(alpha: 0.78),
                      foreground: selected ? Colors.white : blue,
                      onPressed: () => setState(() {
                        _month = m;
                        _details = null;
                      }),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _smallLabel('人员'),
                if (_names.isEmpty)
                  const Text(
                    '请先在「设置」里添加人员',
                    style: TextStyle(color: Color(0xFF8C93A4), fontSize: 12),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _names
                        .map(
                          (n) => _glassChip(
                            label: displayName(n),
                            selected: n == _person,
                            onTap: () => setState(() {
                              _person = n;
                              _details = null;
                            }),
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: 16),
                _glassAction(
                  label: _loading ? '计算中…' : '计算',
                  filled: true,
                  onTap: (_person == null || _person!.isEmpty || _loading)
                      ? null
                      : _calc,
                ),
                // 结果区可能很长：用 Flexible + 滚动承接，超出容器高度时内部滚动
                if (_details != null)
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          _resultCard(),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建值班费明细与合计结果卡片。
  Widget _resultCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _blue.withValues(alpha: 0.06),
        border: Border.all(color: Colors.white.withValues(alpha: 0.92)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F2A3464),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${displayName(_person ?? '')} 在 $_year 年 $_month 月的值班情况：',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          if (_details!.isEmpty)
            const Text(
              '该月无班次记录。',
              style: TextStyle(
                color: Color(0xFF8C93A4),
                fontSize: 12,
              ),
            )
          else
            ..._details!.map(
              (d) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${d.date.month}/${d.date.day} · ${d.shift} · ${d.type}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          Text(
                            d.detail,
                            style: const TextStyle(
                              color: Color(0xFF8C93A4),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '¥${d.pay}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _blue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Divider(height: 1),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '合计',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '¥$_totalPay',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 年份与月份共用的 4 列网格，参数与「前往」弹层完全一致。
  Widget _grid({
    required int count,
    required Widget Function(int) itemBuilder,
  }) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.7,
      ),
      itemCount: count,
      itemBuilder: (ctx, i) => itemBuilder(i),
    );
  }

  /// 构建小号标签文字。
  Widget _smallLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, color: Color(0xFF7E8596)),
        ),
      );

  /// 与「只看」/「手动覆盖」弹层名单同款的玻璃小胶囊；选中蓝底白字。
  Widget _glassChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? _blue.withValues(alpha: 0.94)
                : Colors.white.withValues(alpha: 0.78),
            border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F2A3464),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? Colors.white : const Color(0xFF303644),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建玻璃质感操作按钮。
  Widget _glassAction({
    required String label,
    required bool filled,
    VoidCallback? onTap,
  }) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: filled
                  ? _blue.withValues(alpha: 0.94)
                  : Colors.white.withValues(alpha: 0.78),
              border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F2A3464),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: filled ? Colors.white : _blue,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

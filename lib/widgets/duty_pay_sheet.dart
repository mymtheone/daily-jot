import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';

/// 长按「今天」按钮打开的值班费计算弹层。
/// 规则：上午不计费；工作日下午 ¥50、晚上 ¥100；周末全天 ¥400；
/// 法定节假日全天 ¥600（放假区间内恰逢周六/日按周末 ¥400）；调休上班日按工作日计费。
Future<void> showDutyPaySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _DutyPaySheet(),
  );
}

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
  void initState() {
    super.initState();
    _year = _now.year;
    _month = _now.month;
    _loadNames();
  }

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

  int _payOf(DutySlot s) {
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
        // 放假区间内恰逢周六 / 日按周末 400，其余按法定节假日 600
        if (s.date.weekday == DateTime.saturday ||
            s.date.weekday == DateTime.sunday) {
          return 400;
        }
        return 600;
    }
  }

  Future<void> _calc() async {
    final person = _person;
    if (person == null || person.isEmpty) return;
    setState(() {
      _loading = true;
      _details = null;
    });
    final bundle = await _service.fromTodayTo(DateTime(_year, _month + 1, 0));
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
            pay: _payOf(s),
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
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final years = List<int>.generate(
      5,
      (i) => _now.year - 2 + i,
      growable: false,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('值班费计算', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text(
                '选择年份、月份与人员后，计算该人在当月的所有班次和总费用。',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 34,
                    child: Text('年份', style: TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: _year,
                      items: years
                          .map(
                            (y) => DropdownMenuItem<int>(
                              value: y,
                              child: Text('$y 年'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _year = v;
                          _details = null;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  const SizedBox(
                    width: 34,
                    child: Text('月份', style: TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: _month,
                      items: List<int>.generate(12, (i) => i + 1)
                          .map(
                            (m) => DropdownMenuItem<int>(
                              value: m,
                              child: Text('$m 月'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _month = v;
                          _details = null;
                        });
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const SizedBox(
                    width: 34,
                    child: Text('人员', style: TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: (_person != null && _names.contains(_person))
                          ? _person
                          : null,
                      hint: const Text('— 选择人员 —'),
                      items: _names
                          .map(
                            (n) => DropdownMenuItem<String>(
                              value: n,
                              child: Text(n),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _person = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: (_person == null || _person!.isEmpty || _loading)
                    ? null
                    : _calc,
                child: Text(_loading ? '计算中…' : '计算'),
              ),
              if (_details != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLow,
                    border: Border.all(color: cs.outlineVariant),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_person 在 $_year 年 $_month 月的值班情况：',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_details!.isEmpty)
                        const Text(
                          '该月无班次记录。',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        )
                      else
                        ..._details!.map(
                          (d) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${d.date.month}/${d.date.day} · ${d.shift} · ${d.type}',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                      Text(
                                        d.detail,
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '¥${d.pay}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: cs.primary,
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
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: cs.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '说明：工作日下午 ¥50、晚上 ¥100；周末全天 ¥400；法定节假日全天 ¥600；调休上班日按工作日标准计费；上午不计费。',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

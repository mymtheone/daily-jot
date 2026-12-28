import 'package:flutter/material.dart';

import 'glass_button.dart';

/// 「前往」年月选择弹层：选择年份后点月份立即跳转。
/// 风格与班表页一致（微信清爽风 + iOS 液态玻璃）。
Future<DateTime?> showMonthPickerSheet(
  BuildContext context, {
  required int year,
  required int month,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _MonthPickerSheet(initialYear: year, initialMonth: month),
  );
}

class _MonthPickerSheet extends StatefulWidget {
  final int initialYear;
  final int initialMonth;
  const _MonthPickerSheet({
    required this.initialYear,
    required this.initialMonth,
  });

  @override
  State<_MonthPickerSheet> createState() => _MonthPickerSheetState();
}

class _MonthPickerSheetState extends State<_MonthPickerSheet> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
    _month = widget.initialMonth;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final years = <int>[for (var y = now.year - 10; y <= now.year + 10; y++) y];
    if (!years.contains(_year)) years.add(_year);
    years.sort();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.88),
            border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: const Color(0x142A3464),
                blurRadius: 24,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6DCE8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '前往年月',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C3140),
                    ),
                  ),
                  GlassMiniButton(
                    label: '取消',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  GlassMiniButton(
                    icon: Icons.chevron_left,
                    foreground: const Color(0xFF5B6273),
                    onPressed: () => setState(() => _year--),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.72),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.95),
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _year,
                          isExpanded: true,
                          icon: const Icon(
                            Icons.keyboard_arrow_down,
                            size: 18,
                            color: Color(0xFF8B92A3),
                          ),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3140),
                          ),
                          items: years
                              .map(
                                (y) => DropdownMenuItem<int>(
                                  value: y,
                                  child: Text('$y 年'),
                                ),
                              )
                              .toList(),
                          onChanged: (y) {
                            if (y != null) setState(() => _year = y);
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GlassMiniButton(
                    icon: Icons.chevron_right,
                    foreground: const Color(0xFF5B6273),
                    onPressed: () => setState(() => _year++),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.7,
                ),
                itemCount: 12,
                itemBuilder: (ctx, i) {
                  final m = i + 1;
                  final selected = m == _month;
                  return GlassMiniButton(
                    label: '$m 月',
                    height: 38,
                    horizontalPadding: 8,
                    fontSize: 13,
                    background: selected
                        ? const Color(0xFF3B6EF6)
                        : Colors.white.withValues(alpha: 0.72),
                    foreground: selected
                        ? Colors.white
                        : const Color(0xFF3B6EF6),
                    onPressed: () => Navigator.pop(context, DateTime(_year, m)),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

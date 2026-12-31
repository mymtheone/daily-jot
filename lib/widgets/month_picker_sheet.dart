// 「前往」年月选择弹层：直接列出 2026 年及以后年份与月份，同款胶囊网格。

import 'package:flutter/material.dart';

import 'glass_button.dart';

/// 「前往」年月选择弹层：直接显示 2026 年及以后的年份列表，选年份后点月份立即跳转。
/// 年份与月份使用同一套玻璃胶囊 UI 与配色，不再有左右切换按钮与年份弹出按钮。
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
  static const int _minYear = 2026;
  late int _year;
  late int _month;

  @override
  /// 初始化所选年份（不小于 2026）与月份。
  void initState() {
    super.initState();
    _year = widget.initialYear < _minYear ? _minYear : widget.initialYear;
    _month = widget.initialMonth;
  }

  List<int> get _years {
    final maxYear = DateTime.now().year + 10;
    final hi = maxYear > _year ? maxYear : _year;
    return [for (var y = _minYear; y <= hi; y++) y];
  }

  @override
  /// 构建与月份同款的年份/月份胶囊网格，无箭头切换。
  Widget build(BuildContext context) {
    const blue = Color(0xFF3B6EF6);
    final years = _years;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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
                    color: const Color(0x338C93A4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '前往',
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
                    foreground: selected
                        ? Colors.white
                        : blue,
                    onPressed: () => setState(() => _year = y),
                  );
                },
              ),
              const SizedBox(height: 10),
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
                    foreground: selected
                        ? Colors.white
                        : blue,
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

  /// 年份与月份共用的 4 列玻璃胶囊网格，保证 UI 与配色完全一致。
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
}

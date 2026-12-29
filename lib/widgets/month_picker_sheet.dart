import 'package:flutter/material.dart';

import 'glass_button.dart';

/// 「前往」年月选择弹层：选择年份后点月份立即跳转。
/// 只显示 2026 年及以后；点击年份胶囊带动画展开年份面板（微信清爽风 + iOS 液态玻璃）。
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

class _MonthPickerSheetState extends State<_MonthPickerSheet>
    with SingleTickerProviderStateMixin {
  static const int _minYear = 2026;
  late int _year;
  late int _month;
  bool _yearsOpen = false;
  late final AnimationController _anim;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear < _minYear ? _minYear : widget.initialYear;
    _month = widget.initialMonth;
    // 年份面板沿用与其他二级页面（底部弹层）一致的「从下轻移 + 淡入」动画
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _fade = Tween<double>(begin: 0.4, end: 1)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  List<int> get _years {
    final maxYear = DateTime.now().year + 10;
    final hi = maxYear > _year ? maxYear : _year;
    return [for (var y = _minYear; y <= hi; y++) y];
  }

  void _toggleYears() {
    setState(() => _yearsOpen = !_yearsOpen);
    if (_yearsOpen) _anim.forward(from: 0);
  }

  void _setYear(int y) {
    setState(() {
      _year = y;
      _yearsOpen = false;
    });
  }

  void _shiftYear(int delta) {
    final years = _years;
    final next = _year + delta;
    if (next < years.first || next > years.last) return;
    setState(() => _year = next);
    if (_yearsOpen) _anim.forward(from: 0);
  }

  @override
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
              Row(
                children: [
                  GlassMiniButton(
                    icon: Icons.chevron_left,
                    height: 34,
                    radius: 17,
                    foreground: const Color(0xFF5D6475),
                    onPressed: _year > years.first ? () => _shiftYear(-1) : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _yearTrigger(blue)),
                  const SizedBox(width: 8),
                  GlassMiniButton(
                    icon: Icons.chevron_right,
                    height: 34,
                    radius: 17,
                    foreground: const Color(0xFF5D6475),
                    onPressed: _year < years.last ? () => _shiftYear(1) : null,
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _yearsOpen
                    ? SlideTransition(
                        position: _slide,
                        child: FadeTransition(
                          opacity: _fade,
                          child: _yearPanel(blue),
                        ),
                      )
                    : const SizedBox(width: double.infinity, height: 0),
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

  Widget _yearTrigger(Color blue) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _toggleYears,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.78),
            border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
            borderRadius: BorderRadius.circular(17),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F2A3464),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$_year 年',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C3140),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                _yearsOpen
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                size: 18,
                color: blue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _yearPanel(Color blue) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: blue.withValues(alpha: 0.06),
        border: Border.all(color: Colors.white.withValues(alpha: 0.94)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F2A3464),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _years
            .map(
              (y) => _yearChip(
                year: y,
                selected: y == _year,
                blue: blue,
                onTap: () => _setYear(y),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _yearChip({
    required int year,
    required bool selected,
    required Color blue,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? blue.withValues(alpha: 0.94)
                : Colors.white.withValues(alpha: 0.82),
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
            '$year',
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
}

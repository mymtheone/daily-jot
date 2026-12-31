// 首个轮替日选择弹层：与「前往」同款玻璃二级页面，7 列日期胶囊网格，无年月下拉。

import 'package:flutter/material.dart';

import 'glass_button.dart';

/// 打开中文日历选择首个轮替日。
/// 返回 DateTime 表示选中日期，返回字符串 'clear' 表示清空，null 表示取消。
Future<Object?> showDatePickerSheet(
  BuildContext context, {
  DateTime? initialDate,
}) {
  return showModalBottomSheet<Object>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _DatePickerSheet(initialDate: initialDate),
  );
}

/// 首个轮替日日历：年月仅用胶囊箭头翻页，日期与「前往」共用玻璃胶囊样式。
class _DatePickerSheet extends StatefulWidget {
  final DateTime? initialDate;
  const _DatePickerSheet({this.initialDate});

  @override
  State<_DatePickerSheet> createState() => _DatePickerSheetState();
}

class _DatePickerSheetState extends State<_DatePickerSheet> {
  late int _year;
  late int _month;
  // 已选日期 yyyy-MM-dd，空串表示尚未设置首个轮替日
  late String _selected;

  @override
  /// 初始化年月与已选日期：未设置时落在今天所在月。
  void initState() {
    super.initState();
    final d = widget.initialDate ?? DateTime.now();
    _year = d.year;
    _month = d.month;
    _selected = widget.initialDate == null ? '' : _key(d.year, d.month, d.day);
  }

  /// 统一日期键格式，与排班数据的 yyyy-MM-dd 一致。
  String _key(int y, int m, int d) =>
      '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

  /// 前后翻月：仅胶囊箭头，不提供年份 / 月份下拉选择项。
  void _shift(int delta) {
    final d = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = d.year;
      _month = d.month;
    });
  }

  @override
  /// 与「前往」同款玻璃弹层：标题栏 + 年月箭头 + 星期行 + 日期胶囊网格。
  Widget build(BuildContext context) {
    const blue = Color(0xFF3B6EF6);
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final leading = DateTime(_year, _month, 1).weekday - 1; // 周一 = 0
    final days = DateTime(_year, _month + 1, 0).day;
    final now = DateTime.now();
    final todayKey = _key(now.year, now.month, now.day);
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
                    '首个轮替日',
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
              // 年月栏：只有玻璃胶囊翻页箭头，无年份 / 月份选择项
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GlassMiniButton(
                    icon: Icons.chevron_left,
                    horizontalPadding: 8,
                    onPressed: () => _shift(-1),
                  ),
                  Text(
                    '$_year 年 $_month 月',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C3140),
                    ),
                  ),
                  GlassMiniButton(
                    icon: Icons.chevron_right,
                    horizontalPadding: 8,
                    onPressed: () => _shift(1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: weekdays
                    .map(
                      (w) => Expanded(
                        child: Center(
                          child: Text(
                            w,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF8C93A4),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 4),
              _grid(leading, days, blue, todayKey),
              const SizedBox(height: 12),
              GlassMiniButton(
                label: '清空',
                onPressed: () => Navigator.pop(context, 'clear'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 7 列日期胶囊网格，与「前往」的年份 / 月份共用 GlassMiniButton 玻璃样式。
  Widget _grid(int leading, int days, Color blue, String todayKey) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.0,
      ),
      itemCount: leading + days,
      itemBuilder: (ctx, i) {
        if (i < leading) return const SizedBox.shrink();
        final n = i - leading + 1;
        final key = _key(_year, _month, n);
        final selected = key == _selected;
        final isToday = key == todayKey;
        final button = GlassMiniButton(
          label: '$n',
          height: 40,
          horizontalPadding: 4,
          fontSize: 13,
          radius: 13,
          background: selected
              ? blue
              : Colors.white.withValues(alpha: isToday ? 0.96 : 0.78),
          foreground: selected ? Colors.white : blue,
          onPressed: () => Navigator.pop(context, DateTime(_year, _month, n)),
        );
        // 今天额外加蓝色描边，与主日历的当天蓝框呼应
        if (!isToday || selected) return button;
        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: blue, width: 1.5),
            borderRadius: BorderRadius.circular(13),
          ),
          child: button,
        );
      },
    );
  }
}

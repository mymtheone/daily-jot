// 人员选择弹层：点击班次后覆盖值班人员或恢复自动排班。

import 'package:flutter/material.dart';

import 'name_display.dart';

/// 手动覆盖弹层（今日分段 / 班表日期详情共用）：直接从名单点选，或「恢复」自动轮换。
/// 返回：姓名字符串 = 覆盖；空串 = 恢复自动；null = 取消。
Future<String?> showPersonSheet(
  BuildContext context, {
  required String title,
  required List<String> people,
  required bool hasOverride,
  String initial = '',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _PersonSheet(
      title: title,
      people: people,
      hasOverride: hasOverride,
    ),
  );
}

class _PersonSheet extends StatefulWidget {
  final String title;
  final List<String> people;
  final bool hasOverride;

  const _PersonSheet({
    required this.title,
    required this.people,
    required this.hasOverride,
  });

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  @override
  /// 构建人员胶囊列表与恢复操作。
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.68,
          ),
          child: SingleChildScrollView(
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
                Text(
                  '手动覆盖 · ${widget.title}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 12),
                if (widget.people.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '暂无可选人员',
                      style: TextStyle(color: Color(0xFF8C93A4)),
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.people
                        .map(
                          (n) => _glassChoice(
                            label: displayName(n),
                            onTap: () => Navigator.pop(context, n),
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (widget.hasOverride) ...[
                      Expanded(
                        child: _glassAction(
                          label: '恢复',
                          onTap: () => Navigator.pop(context, ''),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: _glassAction(
                        label: '取消',
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 微信风名单选项：半透明白胶囊 + 细白边 + 柔和阴影。
  Widget _glassChoice({
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.78),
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
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF303644),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建恢复自动排班等操作按钮。
  Widget _glassAction({
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.78),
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
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF3B6EF6),
            ),
          ),
        ),
      ),
    );
  }
}

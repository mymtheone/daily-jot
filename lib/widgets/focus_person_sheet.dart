// 「只看」弹层：选择高亮或只显示某位人员，选择后直接生效无提示。

import 'package:flutter/material.dart';

import 'glass_button.dart';
import 'name_display.dart';

/// 班表页「只看」按钮的结果：person 为 null 表示取消只看。
class FocusChoice {
  final String? person;
  final bool only;
  const FocusChoice(this.person, this.only);
}

/// 选择某人，把当月排班高亮显示，或隐藏其他人只显示此人。
Future<FocusChoice?> showFocusPersonSheet(
  BuildContext context, {
  required List<String> people,
  required String? current,
  required bool only,
}) {
  return showModalBottomSheet<FocusChoice>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _FocusPersonSheet(
      people: people,
      current: current,
      only: only,
    ),
  );
}

class _FocusPersonSheet extends StatefulWidget {
  final List<String> people;
  final String? current;
  final bool only;

  const _FocusPersonSheet({
    required this.people,
    required this.current,
    required this.only,
  });

  @override
  State<_FocusPersonSheet> createState() => _FocusPersonSheetState();
}

class _FocusPersonSheetState extends State<_FocusPersonSheet> {
  late bool _only;

  @override
  /// 从当前状态初始化高亮/只看模式。
  void initState() {
    super.initState();
    _only = widget.only;
  }

  /// 已选中某人时切换显示方式直接生效并关闭弹层，不必再点一次人名。
  void _setMode(bool only) {
    if (widget.current != null) {
      Navigator.pop(context, FocusChoice(widget.current, only));
    } else {
      setState(() => _only = only);
    }
  }

  @override
  /// 构建纯文字标题与小胶囊人员列表。
  Widget build(BuildContext context) {
    const blue = Color(0xFF3B6EF6);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titleBar(),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text(
                '显示方式',
                style: TextStyle(fontSize: 12, color: Color(0xFF5D6475)),
              ),
              const SizedBox(width: 10),
              GlassMiniButton(
                label: '高亮显示',
                onPressed: () => _setMode(false),
                background: _only ? null : blue,
                foreground: _only ? blue : Colors.white,
              ),
              const SizedBox(width: 6),
              GlassMiniButton(
                label: '只看此人',
                onPressed: () => _setMode(true),
                background: _only ? blue : null,
                foreground: _only ? Colors.white : blue,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('选择人员', style: TextStyle(color: Color(0xFF8C93A4))),
          const SizedBox(height: 6),
          if (widget.people.isEmpty)
            const Text(
              '请先在「设置」里添加人员',
              style: TextStyle(fontSize: 12, color: Color(0xFF8C93A4)),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.people
                  .map(
                    (n) => _glassChoice(
                      label: displayName(n),
                      selected: n == widget.current,
                      onTap: () =>
                          Navigator.pop(context, FocusChoice(n, _only)),
                    ),
                  )
                  .toList(),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.current != null)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.pop(context, FocusChoice(null, _only)),
                    child: const Text('取消只看'),
                  ),
                ),
              if (widget.current != null) const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('关闭'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 顶部「只看」纯文字标题，与「前往」弹层标题位置、样式一致。
  Widget _titleBar() {
    return const Text(
      '只看',
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Color(0xFF2C3140),
      ),
    );
  }

  /// 与手动覆盖弹层、设置页名单同款的玻璃小胶囊；当前选中项蓝色高亮。
  Widget _glassChoice({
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF3B6EF6).withValues(alpha: 0.94)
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
              color: selected
                  ? Colors.white
                  : const Color(0xFF303644),
            ),
          ),
        ),
      ),
    );
  }
}

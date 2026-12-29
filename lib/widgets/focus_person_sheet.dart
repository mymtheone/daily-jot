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
  void initState() {
    super.initState();
    _only = widget.only;
  }

  @override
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
          Text(
            '只看人员',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            '选择一人，可把他当月的排班高亮显示，或隐藏其他人、只显示他的排班。',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Color(0xFF8C93A4)),
          ),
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
                onPressed: () => setState(() => _only = false),
                background: _only ? null : blue,
                foreground: _only ? blue : Colors.white,
              ),
              const SizedBox(width: 6),
              GlassMiniButton(
                label: '只看此人',
                onPressed: () => setState(() => _only = true),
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
              runSpacing: 6,
              children: widget.people
                  .map(
                    (n) => GlassMiniButton(
                      label: displayName(n),
                      onPressed: () =>
                          Navigator.pop(context, FocusChoice(n, _only)),
                      background: n == widget.current ? blue : null,
                      foreground: n == widget.current ? Colors.white : blue,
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
}

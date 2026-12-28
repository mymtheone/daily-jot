import 'package:flutter/material.dart';

import 'name_display.dart';

/// 手动覆盖弹层（微调某一段的值班人）。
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
      initial: initial,
    ),
  );
}

class _PersonSheet extends StatefulWidget {
  final String title;
  final List<String> people;
  final bool hasOverride;
  final String initial;

  const _PersonSheet({
    required this.title,
    required this.people,
    required this.hasOverride,
    required this.initial,
  });

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.hasOverride ? widget.initial : '',
    ); // 自动结果不预填，避免误以为手改过
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            '手动覆盖 · ${widget.title}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            '改这一段的人；「恢复自动」可回到名单轮换结果。',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '值班人姓名',
              hintText: '输入姓名，或从下面名单点选',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => Navigator.pop(context, _ctrl.text.trim()),
          ),
          if (widget.people.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('人员（正式 + 轮替）', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: widget.people
                  .map(
                    (n) => ActionChip(
                      label: Text(displayName(n)),
                      onPressed: () => Navigator.pop(context, n),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.hasOverride)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, ''), // 恢复自动
                    child: const Text('恢复自动'),
                  ),
                ),
              if (widget.hasOverride) const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
                  child: const Text('保存'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

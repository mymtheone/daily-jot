import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../models/rotator_config.dart';
import '../services/phone_calendar_service.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/glass_button.dart';
import '../widgets/name_display.dart';

/// 页面 3 · 设置页：值班人员（点姓名框直接改、框上 × 删人、↑↓ 调顺序）、
/// 轮替人员（每人单独设置「首个轮替日」和「轮替周期」）。
/// 农历 / 节气 / 节日自动从手机日历只读获取；点「保存」自动从网上更新节假日。
class SettingsPage extends StatefulWidget {
  final Future<void> Function()? onHolidayUpdated;

  const SettingsPage({super.key, this.onHolidayUpdated});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _store = LocalStore();
  final _service = ScheduleService();
  List<String> _people = [];
  List<String> _rotating = [];
  List<RotatorConfig> _configs = [];
  bool _refreshing = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final people = await _store.loadPeople();
    final rotating = await _store.loadRotatingPeople();
    final configs = await _store.loadRotatingConfigs();
    await PhoneCalendarService().applyCached();
    if (!mounted) return;
    setState(() {
      _people = people;
      _rotating = rotating;
      _configs = configs;
      _loading = false;
    });
  }

  Future<String?> _input(String title, String hint) {
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController();
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(hintText: hint),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// 点击编号就地输入数字（不弹框），把人员移动到该编号对应的位置。
  Future<void> _applyPersonNumber(int index, int raw, int max) async {
    final n = raw.clamp(1, max < 1 ? 1 : max) as int;
    if (n - 1 == index) return;
    await _store.movePerson(index, n - 1);
    await _load();
    _msg('已设为第 $n 号');
  }

  Future<void> _applyRotatingNumber(int index, int raw, int max) async {
    final n = raw.clamp(1, max < 1 ? 1 : max) as int;
    if (n - 1 == index) return;
    await _store.moveRotatingPerson(index, n - 1);
    await _load();
    _msg('轮替人员已设为第 $n 号');
  }

  Future<void> _addPerson() async {
    final n = await _input('添加人员', '输入姓名');
    if (n == null || n.isEmpty) return;
    await _store.addPerson(n);
    await _load();
  }

  Future<void> _addRotating() async {
    final n = await _input('添加轮替人员', '输入姓名');
    if (n == null || n.isEmpty) return;
    await _store.addRotatingPerson(n);
    await _load();
    _msg('已添加轮替人员「${displayName(n)}」，请在下方设置首个轮替日和周期');
  }

  Future<void> _renamePerson(String oldName, String newName) async {
    final ok = await _store.renamePerson(oldName, newName);
    if (!ok) {
      _msg('修改失败：新姓名为空或与现有人员重名');
      await _load();
      return;
    }
    await _load();
    _msg('已将「${displayName(oldName)}」改为「${displayName(newName)}」，班表已按新姓名重算');
  }

  Future<void> _renameRotating(String oldName, String newName) async {
    final ok = await _store.renameRotatingPerson(oldName, newName);
    if (!ok) {
      _msg('修改失败：新姓名为空或与现有轮替人员重名');
      await _load();
      return;
    }
    await _load();
    _msg('轮替人员「${displayName(oldName)}」已改为「${displayName(newName)}」');
  }

  Future<void> _deletePerson(String name) async {
    await _store.removePerson(name);
    await _load();
    _msg('已删除「${displayName(name)}」');
  }

  Future<void> _deleteRotating(String name) async {
    await _store.removeRotatingPerson(name);
    await _load();
    _msg('已删除轮替人员「${displayName(name)}」');
  }

  Future<void> _pickStartDate(int index) async {
    final current = index < _configs.length
        ? DateTime.tryParse(_configs[index].rotateStart)
        : null;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 10),
      helpText: '选择首个轮替日',
    );
    if (picked == null) return;
    final key = DutySlot.dayKey(picked);
    await _store.setRotatorStart(index, key);
    await _load();
    _msg('${displayName(_rotating[index])} 的首个轮替日已设为 $key');
  }

  Future<void> _saveCycle(int index, String text) async {
    final v = int.tryParse(text.trim());
    final c = (v == null || v < 1)
        ? await _store.defaultRotateCycleFor(index)
        : v;
    await _store.setRotatorCycle(index, c);
    await _load();
    _msg('${displayName(_rotating[index])} 的轮替周期已设为每 $c 天');
  }

  /// 「保存」：自动从手机日历只读获取农历 / 节气 / 节日，
  /// 并自动从网上更新节假日（重建各页数据），停留在当前页不返回。
  Future<void> _save() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    await PhoneCalendarService().sync();
    final cb = widget.onHolidayUpdated;
    if (cb != null) {
      await cb();
    } else {
      await _service.refreshHolidays();
    }
    if (!mounted) return;
    setState(() => _refreshing = false);
  }

  /// 正式人员一行：序号 + 姓名框（点一下直接改、点 × 删人）+ ↑↓ 调顺序。
  Widget _nameRow({
    required int index,
    required int total,
    required String name,
    required String keyPrefix,
    required Future<void> Function(String oldName, String newName) onRename,
    required Future<void> Function(String name) onDelete,
    required Future<void> Function(int from, int to) onMove,
    required void Function(int target) onSetNumber,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          GlassNumberBadge(index + 1, total, onSetNumber),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _NameChip(
                key: ValueKey('$keyPrefix-$index-$name'),
                name: name,
                onCommit: (v) => onRename(name, v),
                onDelete: () => onDelete(name),
              ),
            ),
          ),
          GlassMiniButton(
            icon: Icons.keyboard_arrow_up,
            onPressed: index == 0 ? null : () => onMove(index, index - 1),
            foreground: const Color(0xFF5B6273),
            horizontalPadding: 7,
          ),
          const SizedBox(width: 6),
          GlassMiniButton(
            icon: Icons.keyboard_arrow_down,
            onPressed: index == total - 1
                ? null
                : () => onMove(index, index + 1),
            foreground: const Color(0xFF5B6273),
            horizontalPadding: 7,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ---- 值班人员 ----
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '值班人员',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      GlassMiniButton(label: '添加', onPressed: _addPerson),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_people.isEmpty)
                    const Text(
                      '还没有人员，点「添加」输入姓名后即可自动排表',
                      style: TextStyle(color: Color(0xFF8C93A4)),
                    )
                  else
                    ...List.generate(
                      _people.length,
                      (i) => _nameRow(
                        index: i,
                        total: _people.length,
                        name: _people[i],
                        keyPrefix: 'p',
                        onRename: _renamePerson,
                        onDelete: _deletePerson,
                        onMove: (a, b) async {
                          await _store.movePerson(a, b);
                          await _load();
                        },
                        onSetNumber: (target) =>
                            _applyPersonNumber(i, target, _people.length),
                      ),
                    ),
                  const Divider(height: 32),

                  // ---- 轮替人员（每人独立起始日 + 周期） ----
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '轮替人员',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      GlassMiniButton(label: '添加', onPressed: _addRotating),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_rotating.isEmpty)
                    const Text(
                      '还没有轮替人员，添加后直接在姓名旁设置起始日和周期',
                      style: TextStyle(color: Color(0xFF8C93A4)),
                    )
                  else
                    ...List.generate(
                      _rotating.length,
                      (i) => _RotatorRow(
                        key: ValueKey('rot-$i-${_rotating[i]}'),
                        index: i,
                        total: _rotating.length,
                        name: _rotating[i],
                        config: i < _configs.length
                            ? _configs[i]
                            : const RotatorConfig(),
                        onRename: _renameRotating,
                        onDelete: _deleteRotating,
                        onMove: (a, b) async {
                          await _store.moveRotatingPerson(a, b);
                          await _load();
                        },
                        onPickStart: () => _pickStartDate(i),
                        onSaveCycle: (text) => _saveCycle(i, text),
                        onSetNumber: (target) =>
                            _applyRotatingNumber(i, target, _rotating.length),
                      ),
                    ),
                  const Divider(height: 32),

                  // 点「保存」自动从网上更新节假日，停留在当前页
                  FilledButton.icon(
                    onPressed: _save,
                    icon: _refreshing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('保存'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
      ),
    );
  }
}

/// 轮替人员一行：姓名框 + ↑↓ + 独立的「首个轮替日」和「轮替周期」输入。
class _RotatorRow extends StatefulWidget {
  final int index;
  final int total;
  final String name;
  final RotatorConfig config;
  final Future<void> Function(String oldName, String newName) onRename;
  final Future<void> Function(String name) onDelete;
  final Future<void> Function(int from, int to) onMove;
  final Future<void> Function() onPickStart;
  final Future<void> Function(String text) onSaveCycle;
  final void Function(int target) onSetNumber;

  const _RotatorRow({
    super.key,
    required this.index,
    required this.total,
    required this.name,
    required this.config,
    required this.onRename,
    required this.onDelete,
    required this.onMove,
    required this.onPickStart,
    required this.onSaveCycle,
    required this.onSetNumber,
  });

  @override
  State<_RotatorRow> createState() => _RotatorRowState();
}

class _RotatorRowState extends State<_RotatorRow> {
  late final TextEditingController _cycleCtrl;
  late final FocusNode _cycleFocus;

  @override
  void initState() {
    super.initState();
    _cycleCtrl = TextEditingController(text: '${widget.config.rotateCycle}');
    _cycleFocus = FocusNode();
  }

  @override
  void didUpdateWidget(covariant _RotatorRow old) {
    super.didUpdateWidget(old);
    if (!_cycleFocus.hasFocus &&
        widget.config.rotateCycle != old.config.rotateCycle) {
      _cycleCtrl.text = '${widget.config.rotateCycle}';
    }
  }

  @override
  void dispose() {
    _cycleCtrl.dispose();
    _cycleFocus.dispose();
    super.dispose();
  }

  void _commitCycle() {
    _cycleFocus.unfocus();
    widget.onSaveCycle(_cycleCtrl.text);
  }

  static String _fmtCN(String key) {
    final p = key.split('-');
    if (p.length != 3) return key;
    return '${p[0]}年${int.tryParse(p[1]) ?? p[1]}月${int.tryParse(p[2]) ?? p[2]}日';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.config;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlassNumberBadge(
            widget.index + 1,
            widget.total,
            widget.onSetNumber,
          ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _NameChip(
                    key: ValueKey('r-${widget.index}-${widget.name}'),
                    name: widget.name,
                    onCommit: (v) => widget.onRename(widget.name, v),
                    onDelete: () => widget.onDelete(widget.name),
                  ),
                ),
              ),
              GlassMiniButton(
                icon: Icons.keyboard_arrow_up,
                onPressed: widget.index == 0
                    ? null
                    : () => widget.onMove(widget.index, widget.index - 1),
                foreground: const Color(0xFF5B6273),
                horizontalPadding: 7,
              ),
              const SizedBox(width: 6),
              GlassMiniButton(
                icon: Icons.keyboard_arrow_down,
                onPressed: widget.index == widget.total - 1
                    ? null
                    : () => widget.onMove(widget.index, widget.index + 1),
                foreground: const Color(0xFF5B6273),
                horizontalPadding: 7,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 36),
            child: Row(
              children: [
                GlassMiniButton(
                  icon: Icons.calendar_today,
                  label: c.enabled
                      ? '首个轮替日 ${_fmtCN(c.rotateStart)}'
                      : '设置首个轮替日',
                  onPressed: widget.onPickStart,
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 62,
                  child: TextField(
                    controller: _cycleCtrl,
                    focusNode: _cycleFocus,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                    ),
                    onSubmitted: (_) => _commitCycle(),
                    onTapOutside: (_) => _commitCycle(),
                  ),
                ),
                const SizedBox(width: 4),
                const Text('天周期', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
          if (!c.enabled)
            const Padding(
              padding: EdgeInsets.only(left: 36, top: 2),
              child: Text(
                '⚠️ 未设置首个轮替日，该人员暂不生效',
                style: TextStyle(color: Colors.orange, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }
}

/// 姓名框：显示状态是一个 chip（点姓名进入编辑、点 × 删人）；编辑状态是内联输入框。
class _NameChip extends StatefulWidget {
  final String name;
  final ValueChanged<String> onCommit;
  final VoidCallback onDelete;

  const _NameChip({
    super.key,
    required this.name,
    required this.onCommit,
    required this.onDelete,
  });

  @override
  State<_NameChip> createState() => _NameChipState();
}

class _NameChipState extends State<_NameChip> {
  bool _editing = false;
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.name,
  );
  late final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(covariant _NameChip old) {
    super.didUpdateWidget(old);
    if (!_editing && widget.name != old.name) {
      _ctrl.text = widget.name;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _start() {
    _ctrl.text = widget.name;
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _ctrl.text.length,
      );
    });
  }

  void _commit() {
    if (!_editing) return;
    final v = _ctrl.text.trim();
    setState(() => _editing = false);
    _focus.unfocus();
    if (v.isNotEmpty && v != widget.name) {
      widget.onCommit(v);
    } else {
      _ctrl.text = widget.name; // 清空或没改 → 还原
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return SizedBox(
        width: 150,
        child: TextField(
          controller: _ctrl,
          focusNode: _focus,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _commit(),
          onTapOutside: (_) => _commit(),
          style: const TextStyle(fontSize: 14),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
        ),
      );
    }
    // 微信风：点姓名直接改，长按弹出「删除」操作表，姓名框上不再显示 ×
    return GestureDetector(
      onLongPress: _showDeleteSheet,
      child: InputChip(
        label: Text(displayName(widget.name)),
        onPressed: _start,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  /// 仿微信删除对话：长按姓名 → 底部操作表「删除 / 取消」。
  Future<void> _showDeleteSheet() async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  title: Center(
                    child: Text(
                      '删除「${displayName(widget.name)}」',
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFFE25B59),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, true),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  title: const Center(child: Text('取消')),
                  onTap: () => Navigator.pop(ctx, false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) widget.onDelete();
  }
}

/// 微信清爽风编号徽章：点一下就地把徽章变成输入框，直接输入数字（不弹框）。
class GlassNumberBadge extends StatefulWidget {
  final int number;
  final int max;
  final void Function(int target) onCommit;

  const GlassNumberBadge(this.number, this.max, this.onCommit, {super.key});

  @override
  State<GlassNumberBadge> createState() => _GlassNumberBadgeState();
}

class _GlassNumberBadgeState extends State<GlassNumberBadge> {
  bool _editing = false;
  late final TextEditingController _ctrl =
      TextEditingController(text: '${widget.number}');
  late final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(covariant GlassNumberBadge old) {
    super.didUpdateWidget(old);
    if (!_editing && widget.number != old.number) {
      _ctrl.text = '${widget.number}';
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _start() {
    _ctrl.text = '${widget.number}';
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _ctrl.text.length,
      );
    });
  }

  void _commit() {
    if (!_editing) return;
    final v = int.tryParse(_ctrl.text.trim()) ?? widget.number;
    setState(() => _editing = false);
    _focus.unfocus();
    widget.onCommit(v);
  }

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: Colors.white.withValues(alpha: 0.72),
      border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F2A3464),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ],
    );
    if (_editing) {
      return SizedBox(
        width: 30,
        height: 28,
        child: TextField(
          controller: _ctrl,
          focusNode: _focus,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 2,
          maxLines: 1,
          buildCounter: (
            _, {
            required currentLength,
            required isFocused,
            required maxLength,
          }) =>
              null,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF3B6EF6),
          ),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.zero,
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.92),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFF3B6EF6)),
            ),
          ),
          onSubmitted: (_) => _commit(),
          onTapOutside: (_) => _commit(),
        ),
      );
    }
    return GestureDetector(
      onTap: _start,
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: decoration,
        child: Text(
          '${widget.number}',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF3B6EF6),
          ),
        ),
      ),
    );
  }
}

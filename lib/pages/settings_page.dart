import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../models/rotator_config.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/glass_button.dart';
import '../widgets/name_display.dart';

/// 页面 3 · 设置页：人员名单（点姓名框直接改、框上 × 删人、↑↓ 调顺序）、
/// 轮替人员（每人单独设置「首个轮替日」和「轮替周期」）、网络节假日状态、规则说明。
/// 【已确认】节假日从网上获取（无需日历权限），不读取/写入手机系统日历。
class SettingsPage extends StatefulWidget {
  final void Function(int tab)? onSwitchTab;
  final Future<void> Function()? onHolidayUpdated;

  const SettingsPage({super.key, this.onSwitchTab, this.onHolidayUpdated});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _store = LocalStore();
  final _service = ScheduleService();
  List<String> _people = [];
  List<String> _rotating = [];
  List<RotatorConfig> _configs = [];
  int _holidayCount = 0;
  int _makeUpCount = 0;
  bool _holidayOnline = false;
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
    final holidays = await _service.fromTodayTo(DateTime.now());
    if (!mounted) return;
    setState(() {
      _people = people;
      _rotating = rotating;
      _configs = configs;
      _holidayCount = holidays.holidays.holidayCount;
      _makeUpCount = holidays.holidays.makeUpCount;
      _holidayOnline = holidays.holidays.online;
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

  Future<void> _refreshHolidays() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final h = await _service.refreshHolidays();
    if (!mounted) return;
    setState(() {
      _holidayCount = h.holidayCount;
      _makeUpCount = h.makeUpCount;
      _holidayOnline = h.online;
      _refreshing = false;
    });
    await widget.onHolidayUpdated?.call();
    _msg(
      _holidayOnline
          ? '已从网上更新节假日：$_holidayCount 个节假日 / $_makeUpCount 个调休上班日'
          : '联网获取失败，已使用内置 2026–2027 官方节假日数据',
    );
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
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
          ),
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
      appBar: AppBar(title: const Text('设置')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ---- 正式人员名单 ----
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '人员名单',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      GlassMiniButton(
                        label: '添加',
                        onPressed: _addPerson,
                      ),
                    ],
                  ),
                  const Text(
                    '系统按名单顺序自动排班；点姓名框直接改姓名，点框上的 × 删除人员，↑↓ 调整顺序。影响当月及之后（今天之前按今天的值班人员倒推），下个月自动延续上个月的顺序。',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  if (_people.isEmpty)
                    const Text(
                      '还没有人员，点「添加」输入姓名后即可自动排表',
                      style: TextStyle(color: Colors.grey),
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
                      GlassMiniButton(
                        label: '添加',
                        onPressed: _addRotating,
                      ),
                    ],
                  ),
                  const Text(
                    '按各自「首个轮替日 + 周期」顶替正式人员的晚班：工作日只把「晚上」换成轮替人员，周末 / 节假日则「全天」换成轮替人员；手动覆盖优先。未设置首个轮替日的人员暂不生效。',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  if (_rotating.isEmpty)
                    const Text(
                      '还没有轮替人员，添加后直接在姓名旁设置起始日和周期',
                      style: TextStyle(color: Colors.grey),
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
                      ),
                    ),
                  const Divider(height: 32),

                  // ---- 节假日来源：网络 ----
                  Text(
                    '节假日来源：网络（国务院放假安排）',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '已识别 $_holidayCount 个节假日 / $_makeUpCount 个调休上班日',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '自动从网上拉取年度放假与调休安排并缓存在本机；'
                    '${_holidayOnline ? '当前为联网数据' : '当前使用内置 2026–2027 官方数据兜底'}。'
                    '不读取手机日历，不需要日历权限。',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _refreshHolidays,
                    icon: const Icon(Icons.cloud_download),
                    label: Text(_refreshing ? '正在获取…' : '从网上更新节假日'),
                  ),
                  const Divider(height: 32),

                  Text(
                    '规则说明（只读）',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '工作日：上午 08:00–12:00；下午 10–4 月 12:00–17:30、5–9 月 12:00–18:00；晚上 10–4 月 17:30–次日 08:00、5–9 月 18:00–次日 08:00（跨天归起始日）。\n'
                    '周末与节假日：全天 08:00–次日 08:00，不分时段。\n'
                    '判定优先级：调休上班日 > 节假日 > 周末 > 工作日。\n'
                    '节假日 / 放假 / 调休安排从网上获取（国务院放假安排），不读取手机系统日历、不申请日历权限。\n'
                    '日历同时显示农历、二十四节气与传统节日（春节 / 元宵 / 端午 / 七夕 / 中秋 / 重阳 / 腊八 / 小年 / 除夕），本地计算，无需联网或日历权限。\n'
                    '只排当月及之后的日期；今天之前按今天的值班人员倒推排上，今天之后跨月连续轮换，下个月自动延续上个月的顺序。\n'
                    '轮换规则：前一天下午 与 第二天上午、晚上 为同一人；每天上午+晚上同一人、下午为下一人；周末与节假日全天段独立轮换。\n'
                    '轮替人员：每人单独设置「首个轮替日（中文日历）」与「轮替周期」，按周期向前倒推、向后顺延、跨月连续；默认首位周期 = 值班人员数量 + 1，后一位在前一位基础上 + 1 天；工作日轮替日只把「晚上」换成轮替人员，周末 / 节假日轮替日把「全天」换成轮替人员；手动覆盖优先于轮替。',
                    style: TextStyle(fontSize: 12),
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
              CircleAvatar(
                radius: 13,
                child: Text(
                  '${widget.index + 1}',
                  style: const TextStyle(fontSize: 12),
                ),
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
                      border: OutlineInputBorder(),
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
            border: OutlineInputBorder(),
          ),
        ),
      );
    }
    return InputChip(
      label: Text(displayName(widget.name)),
      onPressed: _start, // 点姓名框直接修改
      onDeleted: widget.onDelete, // 点框上的 × 删除人员
      deleteIcon: const Icon(Icons.close, size: 16),
      deleteButtonTooltipMessage: '删除',
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

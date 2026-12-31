// 设置页：人员、轮替、首个轮替日与周期编辑；改动仅存草稿，点保存才提交。

import 'package:flutter/material.dart';

import '../models/duty_slot.dart';
import '../models/rotator_config.dart';
import '../services/phone_calendar_service.dart';
import '../services/schedule_service.dart';
import '../store/local_store.dart';
import '../widgets/date_picker_sheet.dart';
import '../widgets/glass_button.dart';
import '../widgets/name_display.dart';

/// 页面 3 · 设置页：值班人员（点姓名框直接改、框上 × 删人、↑↓ 调顺序）、
/// 轮替人员（每人单独设置「首个轮替日」和「轮替周期」）。
/// 农历 / 节气 / 节日自动从手机日历只读获取；点「保存」自动从网上更新节假日。
class SettingsPage extends StatefulWidget {
  final Future<void> Function()? onHolidayUpdated;
  /// 保存完成后收起设置弹层（回到班表页，不跳转其他页面）。
  final VoidCallback? onSaved;

  const SettingsPage({super.key, this.onHolidayUpdated, this.onSaved});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _store = LocalStore();
  final _service = ScheduleService();
  List<String> _people = [];
  List<String> _rotating = [];
  List<RotatorConfig> _configs = [];
  Map<String, String> _pendingRenames = {}; // 草稿期间的改名，保存时才同步覆盖表
  bool _refreshing = false;
  bool _loading = true;
  String? _addingKind; // 'p' / 'r'：末尾刚新增、待输入姓名的占位行

  @override
  /// 首次进入时从正式配置初始化草稿。
  void initState() {
    super.initState();
    _load();
  }

  /// 从正式配置读取到页面草稿；仅在首次进入与点「保存」之后调用。
  Future<void> _load() async {
    _addingKind = null;
    _pendingRenames = {};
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

  /// 在页面底部显示轻量提示。
  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// 点击编号就地输入数字（不弹框），把人员移动到该编号对应的位置（只改草稿）。
  void _applyPersonNumber(int index, int raw, int max) {
    final n = raw.clamp(1, max < 1 ? 1 : max) as int;
    if (n - 1 == index) return;
    setState(() {
      final moved = _people.removeAt(index);
      _people.insert(n - 1, moved);
    });
    _msg('已设为第 $n 号');
  }

  /// 调整轮替人员顺序/编号并同步草稿列表。
  void _applyRotatingNumber(int index, int raw, int max) {
    final n = raw.clamp(1, max < 1 ? 1 : max) as int;
    if (n - 1 == index) return;
    setState(() {
      final moved = _rotating.removeAt(index);
      _rotating.insert(n - 1, moved);
      if (index < _configs.length) {
        final c = _configs.removeAt(index);
        _configs.insert(n - 1, c);
      }
    });
    _msg('轮替人员已设为第 $n 号');
  }

  /// 在草稿中移动固定人员位置。
  void _movePerson(int from, int to) {
    if (from < 0 || from >= _people.length || to < 0 || to >= _people.length) {
      return;
    }
    setState(() {
      final n = _people.removeAt(from);
      _people.insert(to, n);
    });
  }

  /// 在草稿中移动轮替人员位置。
  void _moveRotatingPerson(int from, int to) {
    if (from < 0 ||
        from >= _rotating.length ||
        to < 0 ||
        to >= _rotating.length) {
      return;
    }
    setState(() {
      final n = _rotating.removeAt(from);
      _rotating.insert(to, n);
      if (from < _configs.length) {
        final c = _configs.removeAt(from);
        _configs.insert(to, c);
      }
    });
  }

  /// 点「添加」不弹框：直接在名单末尾增加一行并进入内联编辑（只改草稿）。
  void _addPerson() {
    if (_people.contains('')) return;
    setState(() {
      _addingKind = 'p';
      _people.add('');
    });
  }

  /// 新增轮替人员草稿，并初始化其首个轮替日与周期。
  Future<void> _addRotating() async {
    if (_rotating.contains('')) return;
    final cycle = await _store.defaultRotateCycleFor(_configs.length);
    if (!mounted) return;
    setState(() {
      _addingKind = 'r';
      _rotating.add('');
      _configs.add(RotatorConfig(rotateCycle: cycle));
    });
  }

  /// 提交新增固定人员姓名到草稿（去重、去空）。
  void _commitNewPerson(String raw) {
    final v = raw.trim();
    if (v.isEmpty) {
      setState(() => _people.remove(''));
      return;
    }
    if (_people.any((e) => e.isNotEmpty && e == v)) {
      _msg('添加失败：已存在同名人员');
      setState(() => _people.remove(''));
      return;
    }
    setState(() {
      final i = _people.indexOf('');
      if (i >= 0) _people[i] = v;
    });
  }

  /// 提交新增轮替人员姓名到草稿（去重、去空）。
  void _commitNewRotating(String raw) {
    final v = raw.trim();
    if (v.isEmpty) {
      setState(() {
        final i = _rotating.indexOf('');
        if (i >= 0) {
          _rotating.removeAt(i);
          if (i < _configs.length) _configs.removeAt(i);
        }
      });
      return;
    }
    if (_rotating.any((e) => e.isNotEmpty && e == v)) {
      _msg('添加失败：已存在同名轮替人员');
      setState(() {
        final i = _rotating.indexOf('');
        if (i >= 0) {
          _rotating.removeAt(i);
          if (i < _configs.length) _configs.removeAt(i);
        }
      });
      return;
    }
    setState(() {
      final i = _rotating.indexOf('');
      if (i >= 0) _rotating[i] = v;
    });
    _msg('已添加轮替人员「${displayName(v)}」，请在下方设置首个轮替日和周期');
  }

  /// 取消当前新增输入。
  void _cancelNew() {
    setState(() {
      final i = _rotating.indexOf('');
      if (i >= 0) {
        _rotating.removeAt(i);
        if (i < _configs.length) _configs.removeAt(i);
      }
      _people.remove('');
    });
  }

  /// 草稿中重命名固定人员，记录改名映射用于同步手动覆盖。
  void _renamePerson(String oldName, String newName) {
    final n = newName.trim();
    if (n.isEmpty || _people.contains(n)) {
      _msg('修改失败：新姓名为空或与现有人员重名');
      return;
    }
    final i = _people.indexOf(oldName);
    if (i < 0) return;
    setState(() => _people[i] = n);
    _pendingRenames[oldName] = n;
    _msg('已将「${displayName(oldName)}」改为「${displayName(n)}」，点「保存」后同步班表');
  }

  /// 草稿中重命名轮替人员，记录改名映射用于同步手动覆盖。
  void _renameRotating(String oldName, String newName) {
    final n = newName.trim();
    if (n.isEmpty || _rotating.contains(n)) {
      _msg('修改失败：新姓名为空或与现有轮替人员重名');
      return;
    }
    final i = _rotating.indexOf(oldName);
    if (i < 0) return;
    setState(() => _rotating[i] = n);
    _pendingRenames[oldName] = n;
    _msg('轮替人员「${displayName(oldName)}」已改为「${displayName(n)}」');
  }

  /// 从草稿删除固定人员。
  void _deletePerson(String name) {
    setState(() => _people.remove(name));
    _msg('已删除「${displayName(name)}」，点「保存」后同步班表');
  }

  /// 从草稿删除轮替人员及其轮替配置。
  void _deleteRotating(String name) {
    final i = _rotating.indexOf(name);
    if (i < 0) return;
    setState(() {
      _rotating.removeAt(i);
      if (i < _configs.length) _configs.removeAt(i);
    });
    _msg('已删除轮替人员「${displayName(name)}」');
  }

  /// 打开与整体同款的玻璃中文日历，选择该轮替人员的首个轮替日（仅草稿）。
  Future<void> _pickStartDate(int index) async {
    final current = index < _configs.length
        ? DateTime.tryParse(_configs[index].rotateStart)
        : null;
    // 返回 DateTime 为选中日期，'clear' 为清空，null 为取消
    final result = await showDatePickerSheet(context, initialDate: current);
    if (!mounted || result == null) return;
    final key = result is DateTime ? DutySlot.dayKey(result) : '';
    setState(() {
      while (_configs.length <= index) {
        _configs.add(const RotatorConfig());
      }
      _configs[index] = RotatorConfig(
        rotateStart: key,
        rotateCycle: _configs[index].rotateCycle,
      );
    });
    _msg(key.isEmpty
        ? '已清空「${displayName(_rotating[index])}」的首个轮替日'
        : '${displayName(_rotating[index])} 的首个轮替日已设为 $key');
  }

  /// 解析并保存轮替周期天数到草稿。
  Future<void> _saveCycle(int index, String text) async {
    final v = int.tryParse(text.trim());
    final c = (v == null || v < 1)
        ? await _store.defaultRotateCycleFor(index)
        : v;
    if (!mounted) return;
    setState(() {
      while (_configs.length <= index) {
        _configs.add(RotatorConfig(rotateCycle: c));
      }
      _configs[index] = RotatorConfig(
        rotateStart: _configs[index].rotateStart,
        rotateCycle: c,
      );
    });
    _msg('${displayName(_rotating[index])} 的轮替周期已设为每 $c 天');
  }

  /// 「保存」：一次性提交设置页草稿到正式配置（班表此刻才同步更新），
  /// 同时把排班锚点重设为当天、从手机日历只读同步农历节气、从网上更新节假日，停留在当前页不返回。
  Future<void> _save() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    await _store.commitSettings(
      people: _people,
      rotating: _rotating,
      rotatingConfigs: _configs,
      renames: _pendingRenames,
    );
    _pendingRenames = {};
    await PhoneCalendarService().sync();
    final cb = widget.onHolidayUpdated;
    if (cb != null) {
      await cb();
    } else {
      await _service.lockAnchorToToday();
    }
    await _load();
    if (!mounted) return;
    setState(() => _refreshing = false);
    widget.onSaved?.call();
  }

  /// 正式人员一行：序号 + 姓名框（点一下直接改、点 × 删人）+ ↑↓ 调顺序。
  Widget _nameRow({
    required int index,
    required int total,
    required String name,
    required String keyPrefix,
    required void Function(String oldName, String newName) onRename,
    required void Function(String name) onDelete,
    required void Function(int from, int to) onMove,
    required void Function(int target) onSetNumber,
    required bool autoStart,
    required VoidCallback onCancel,
  }) {
    final isNew = name.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          GlassNumberBadge(index + 1, total, isNew ? (_) {} : onSetNumber),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _NameChip(
                key: ValueKey('$keyPrefix-$index-$name'),
                name: name,
                autoStart: autoStart,
                onCommit: (v) => isNew
                    ? _commitNewPerson(v)
                    : onRename(name, v),
                onDelete: () => isNew ? onCancel() : onDelete(name),
                onCancel: onCancel,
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
  /// 构建设置列表与底部「保存」按钮。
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
                        onMove: _movePerson,
                        onSetNumber: (target) =>
                            _applyPersonNumber(i, target, _people.length),
                        autoStart: _addingKind == 'p' &&
                            i == _people.length - 1,
                        onCancel: _cancelNew,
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
                        onRename: (old, v) => old.isEmpty
                            ? _commitNewRotating(v)
                            : _renameRotating(old, v),
                        onDelete: (n) =>
                            n.isEmpty ? _cancelNew() : _deleteRotating(n),
                        onMove: _moveRotatingPerson,
                        onPickStart: () => _pickStartDate(i),
                        onSaveCycle: (text) => _saveCycle(i, text),
                        onSetNumber: (target) =>
                            _applyRotatingNumber(i, target, _rotating.length),
                        autoStart: _addingKind == 'r' &&
                            i == _rotating.length - 1,
                        onCancel: _cancelNew,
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
  final void Function(String oldName, String newName) onRename;
  final void Function(String name) onDelete;
  final void Function(int from, int to) onMove;
  final Future<void> Function() onPickStart;
  final Future<void> Function(String text) onSaveCycle;
  final void Function(int target) onSetNumber;
  final bool autoStart;
  final VoidCallback onCancel;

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
    required this.autoStart,
    required this.onCancel,
  });

  @override
  State<_RotatorRow> createState() => _RotatorRowState();
}

/// 轮替人员行：姓名、首个轮替日与轮替周期。
class _RotatorRowState extends State<_RotatorRow> {
  late final TextEditingController _cycleCtrl;
  late final FocusNode _cycleFocus;

  @override
  /// 首次进入时从正式配置初始化草稿。
  void initState() {
    super.initState();
    _cycleCtrl = TextEditingController(text: '${widget.config.rotateCycle}');
    _cycleFocus = FocusNode()..addListener(() {
      if (mounted) setState(() {});
    });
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

  /// 提交周期输入并收起键盘。
  void _commitCycle() {
    _cycleFocus.unfocus();
    widget.onSaveCycle(_cycleCtrl.text);
  }

  /// 把 YYYY-MM-DD 格式化为中文日期显示。
  static String _fmtCN(String key) {
    final p = key.split('-');
    if (p.length != 3) return key;
    return '${p[0]}年${int.tryParse(p[1]) ?? p[1]}月${int.tryParse(p[2]) ?? p[2]}日';
  }

  @override
  /// 构建设置列表与底部「保存」按钮。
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
                widget.name.isEmpty ? (_) {} : widget.onSetNumber,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _NameChip(
                    key: ValueKey('r-${widget.index}-${widget.name}'),
                    name: widget.name,
                    autoStart: widget.autoStart,
                    onCommit: (v) => widget.onRename(widget.name, v),
                    onDelete: () => widget.onDelete(widget.name),
                    onCancel: widget.onCancel,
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
                Container(
                  width: 58,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: _cycleFocus.hasFocus ? 0.98 : 0.92),
                    border: Border.all(
                      color: _cycleFocus.hasFocus
                          ? const Color(0xFF3B6EF6)
                          : const Color(0xFF3B6EF6).withValues(alpha: 0.52),
                    ),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0F2A3464),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _cycleCtrl,
                    focusNode: _cycleFocus,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF3B6EF6),
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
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

/// 姓名框：显示状态是微信风玻璃胶囊（点姓名改、长按在姓名位置弹「删除」菜单）；
/// 编辑状态是同风格的内联玻璃输入框。
class _NameChip extends StatefulWidget {
  final String name;
  final ValueChanged<String> onCommit;
  final VoidCallback onDelete;
  final bool autoStart;
  final VoidCallback? onCancel;

  const _NameChip({
    super.key,
    required this.name,
    required this.onCommit,
    required this.onDelete,
    this.autoStart = false,
    this.onCancel,
  });

  @override
  State<_NameChip> createState() => _NameChipState();
}

/// 可点击进入内联重命名的姓名胶囊。
class _NameChipState extends State<_NameChip> {
  late bool _editing = widget.autoStart;
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.name,
  );
  late final FocusNode _focus = FocusNode();

  @override
  /// 首次进入时从正式配置初始化草稿。
  void initState() {
    super.initState();
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focus.requestFocus();
      });
    }
  }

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

  /// 进入内联编辑态并选中原姓名。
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

  /// 提交数字输入并归一化到合法范围。
  void _commit() {
    if (!_editing) return;
    final v = _ctrl.text.trim();
    setState(() => _editing = false);
    _focus.unfocus();
    if (v.isNotEmpty && v != widget.name) {
      widget.onCommit(v);
    } else if (widget.name.isEmpty) {
      // 新增占位行未填姓名 → 取消新增
      widget.onCancel?.call();
    } else {
      _ctrl.text = widget.name; // 没改 → 还原
    }
  }

  @override
  /// 构建设置列表与底部「保存」按钮。
  Widget build(BuildContext context) {
    if (_editing) {
      // 与序号编辑态同款的单层蓝边玻璃胶囊：不再有外层容器造成框中框
      return SizedBox(
          width: 140,
          height: 34,
          child: TextField(
            controller: _ctrl,
            focusNode: _focus,
            autofocus: widget.autoStart,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _commit(),
            onTapOutside: (_) => _commit(),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF303644),
            ),
            decoration: const InputDecoration(
              isDense: true,
              hintText: '输入姓名',
              hintStyle: TextStyle(fontSize: 13, color: Color(0xFFA0A6B4)),
              filled: true,
              fillColor: Color(0xEBFFFFFF),
              contentPadding: EdgeInsets.symmetric(horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(15)),
                borderSide: BorderSide(color: Color(0xFF3B6EF6), width: 1),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(15)),
                borderSide: BorderSide(color: Color(0xFF3B6EF6), width: 1),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(15)),
                borderSide: BorderSide(color: Color(0xFF3B6EF6), width: 1.4),
              ),
            ),
          ),
      );
    }
    // 微信风：点姓名直接改，长按在姓名位置弹「删除 / 取消」，姓名后无 ×
    return GestureDetector(
      onLongPress: _showDeleteAtName,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _start,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.74),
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
              widget.name.isEmpty ? '输入姓名' : displayName(widget.name),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: widget.name.isEmpty
                    ? const Color(0xFFA0A6B4)
                    : const Color(0xFF303644),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 仿微信长按消息：弹出菜单锚定在姓名正下方（不再从屏幕底部弹出）。
  Future<void> _showDeleteAtName() async {
    final box = context.findRenderObject() as RenderBox?;
    final local = box?.localToGlobal(Offset.zero) ?? Offset.zero;
    final size = box?.size ?? Size.zero;
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) {
        final screen = MediaQuery.of(ctx).size;
        final maxX = screen.width - 112 > 8 ? screen.width - 112 : 8.0;
        final maxY = screen.height - 92 > 8 ? screen.height - 92 : 8.0;
        final left = local.dx.clamp(8.0, maxX).toDouble();
        final top = (local.dy + size.height + 6).clamp(8.0, maxY).toDouble();
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.pop(ctx, false),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xF0262A36),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x3D141A2E),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => Navigator.pop(ctx, true),
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 9),
                            child: Center(
                              child: Text(
                                '删除',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFFFF837A),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => Navigator.pop(ctx, false),
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 9),
                            child: Center(
                              child: Text(
                                '取消',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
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

  /// 进入内联编辑态并选中原姓名。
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

  /// 提交数字输入并归一化到合法范围。
  void _commit() {
    if (!_editing) return;
    final v = int.tryParse(_ctrl.text.trim()) ?? widget.number;
    setState(() => _editing = false);
    _focus.unfocus();
    widget.onCommit(v);
  }

  @override
  /// 构建设置列表与底部「保存」按钮。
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
      return Container(
        width: 34,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xEBFFFFFF),
          border: Border.all(color: const Color(0xFF3B6EF6)),
          borderRadius: BorderRadius.circular(15),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F2A3464),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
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
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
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

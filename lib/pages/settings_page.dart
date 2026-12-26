import 'package:flutter/material.dart';
import '../services/calendar_sync.dart';
import '../store/local_store.dart';

/// 页面 3 · 设置页：人员名单（点姓名框直接改、框上 × 删人、↑↓ 调顺序）、
/// 轮替人员与轮替周期、手机日历节假日读取状态、日历同步状态、规则说明。
/// 【已确认】无自定义节假日/补班日、无联网权限；已去掉单独的「改名」「删除」按钮。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _store = LocalStore();
  final _cycleCtrl = TextEditingController();
  final _cycleFocus = FocusNode();
  List<String> _people = [];
  List<String> _rotating = [];
  int _cycleDays = 7;
  int _syncedCount = 0;
  int _holidayCount = 0;
  int _makeUpCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cycleCtrl.dispose();
    _cycleFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final people = await _store.loadPeople();
    final rotating = await _store.loadRotatingPeople();
    final cycle = await _store.loadCycleDays();
    final events = await _store.loadCalendarEvents();
    // 节假日 / 放假 / 调休全部从手机系统日历读取（零联网）
    final data =
        await CalendarSync().retrieveCalendarData(now.year, now.month);
    if (!mounted) return;
    setState(() {
      _people = people;
      _rotating = rotating;
      _cycleDays = cycle;
      if (!_cycleFocus.hasFocus) _cycleCtrl.text = '$cycle';
      _syncedCount = events.length;
      _holidayCount = data.holidays.holidayCount;
      _makeUpCount = data.holidays.makeUpCount;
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
              decoration: InputDecoration(hintText: hint)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                child: const Text('确定')),
          ],
        );
      },
    );
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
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
  }

  /// 改正式人员姓名：名单与手动覆盖表一起替换，下次同步日历事件标题也跟着更新。
  Future<void> _renamePerson(String oldName, String newName) async {
    final ok = await _store.renamePerson(oldName, newName);
    if (!ok) {
      _msg('修改失败：新姓名为空或与现有人员重名');
      await _load();
      return;
    }
    await _load();
    _msg('已将「$oldName」改为「$newName」，班表已按新姓名重算');
  }

  Future<void> _renameRotating(String oldName, String newName) async {
    final ok = await _store.renameRotatingPerson(oldName, newName);
    if (!ok) {
      _msg('修改失败：新姓名为空或与现有轮替人员重名');
      await _load();
      return;
    }
    await _load();
    _msg('轮替人员「$oldName」已改为「$newName」');
  }

  Future<void> _deletePerson(String name) async {
    await _store.removePerson(name);
    await _load();
    _msg('已删除「$name」');
  }

  Future<void> _deleteRotating(String name) async {
    await _store.removeRotatingPerson(name);
    await _load();
    _msg('已删除轮替人员「$name」');
  }

  Future<void> _saveCycle() async {
    final v = int.tryParse(_cycleCtrl.text.trim());
    final d = (v == null || v < 1) ? 7 : v;
    final prev = _cycleDays;
    _cycleCtrl.text = '$d';
    _cycleFocus.unfocus();
    if (d == prev) return;
    await _store.saveCycleDays(d);
    if (!mounted) return;
    setState(() => _cycleDays = d);
    _msg('轮替周期已设为每 $d 天');
  }

  Future<void> _readCalendar() async {
    await _load();
    _msg('已重新读取：$_holidayCount 个节假日 / $_makeUpCount 个调休上班日');
  }

  /// 一行姓名：序号 + 姓名框（点一下直接改、点 × 删人）+ ↑↓ 调顺序。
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
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_upward, size: 18),
            tooltip: '上移',
            onPressed: index == 0 ? null : () => onMove(index, index - 1),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_downward, size: 18),
            tooltip: '下移',
            onPressed: index == total - 1
                ? null
                : () => onMove(index, index + 1),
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
                      Text('人员名单',
                          style: Theme.of(context).textTheme.titleMedium),
                      TextButton.icon(
                          onPressed: _addPerson,
                          icon: const Icon(Icons.add),
                          label: const Text('添加')),
                    ],
                  ),
                  const Text(
                      '系统按名单顺序自动排班；点姓名框直接改姓名，点框上的 × 删除人员，↑↓ 调整顺序。名单变更只影响今天及之后。',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 8),
                  if (_people.isEmpty)
                    const Text('还没有人员，点「添加」输入姓名后即可自动排表',
                        style: TextStyle(color: Colors.grey))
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
                            )),
                  const Divider(height: 32),

                  // ---- 轮替人员 ----
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('轮替人员',
                          style: Theme.of(context).textTheme.titleMedium),
                      TextButton.icon(
                          onPressed: _addRotating,
                          icon: const Icon(Icons.add),
                          label: const Text('添加')),
                    ],
                  ),
                  const Text(
                      '按周期顶替正式人员的晚班：工作日只把「晚上 17:30–次日 08:00」换成轮替人员，周末 / 节假日则「全天 00:00–24:00」换成轮替人员；按名单顺序轮，手动覆盖优先。',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('轮替周期', style: TextStyle(fontSize: 13)),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 78,
                        child: TextField(
                          controller: _cycleCtrl,
                          focusNode: _cycleFocus,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 8, vertical: 8),
                            border: OutlineInputBorder(),
                            suffixText: '天',
                          ),
                          onSubmitted: (_) => _saveCycle(),
                          onTapOutside: (_) {
                            _cycleFocus.unfocus();
                            _saveCycle();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('自然月内从 1 号起每 N 天一个轮替日（1 号、1+N 号…）',
                            style: TextStyle(color: Colors.grey, fontSize: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_rotating.isEmpty)
                    const Text('还没有轮替人员，添加后生效（为空时不影响正式排班）',
                        style: TextStyle(color: Colors.grey))
                  else
                    ...List.generate(
                        _rotating.length,
                        (i) => _nameRow(
                              index: i,
                              total: _rotating.length,
                              name: _rotating[i],
                              keyPrefix: 'r',
                              onRename: _renameRotating,
                              onDelete: _deleteRotating,
                              onMove: (a, b) async {
                                await _store.moveRotatingPerson(a, b);
                                await _load();
                              },
                            )),
                  const Divider(height: 32),

                  // ---- 节假日来源：手机日历 ----
                  Text('节假日来源：手机日历',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('已读到 $_holidayCount 个节假日 / $_makeUpCount 个调休上班日',
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 4),
                  const Text(
                      '只认全天事件：标题含「放假/休/假/节/元旦/春节/清明/劳动节/端午/中秋/国庆」记节假日，含「调休/补班/上班/班」记调休上班日（先判调休）。调休上班日取不到时用内置 11 天补齐。',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                  if (_holidayCount == 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                          '未读到节假日，当前只按周末判定；可在手机自带日历里订阅节假日日历后重新读取。',
                          style: TextStyle(color: Colors.orange, fontSize: 12)),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _readCalendar,
                    icon: const Icon(Icons.event),
                    label: const Text('重新读取手机日历'),
                  ),
                  const Divider(height: 32),

                  // ---- 日历同步 ----
                  Text('手机日历',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('已同步 $_syncedCount 个班次到手机日历；手机日历仅用于识别节假日与同步班次，班表页不再展示日历事件。',
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  const Divider(height: 32),

                  Text('规则说明（只读）',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                    '工作日：上午 08:00–12:00 / 下午 12:00–17:30 / 晚上 17:30–次日 08:00（跨天按起始日归属）。\n'
                    '周末与节假日：全天 00:00–24:00，不分时段。\n'
                    '判定优先级：调休上班日 > 节假日 > 周末 > 工作日。\n'
                    '节假日 / 放假 / 调休安排来自手机系统日历，不联网、不自定义维护。\n'
                    '输入人员名单后只排今天及之后的日期，今天之前留空且不同步到手机日历。\n'
                    '轮换规则：前一天下午 与 第二天上午、晚上 为同一人；每天上午+晚上同一人、下午为下一人；周末与节假日全天段独立轮换。\n'
                    '轮替人员：自然月内从 1 号起每 N 天（默认 7 天，可在上方修改）为一个轮替日，今天及之后第 1 个轮替日从轮替名单第 1 人开始按顺序轮；'
                    '工作日轮替日只把「晚上」换成轮替人员，周末 / 节假日轮替日把「全天」换成轮替人员；手动覆盖优先于轮替。\n'
                    '可在班表页单段手动覆盖，或「恢复自动」回到轮换结果。',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('保存并返回首页（自动重排）'),
                  ),
                ],
              ),
      ),
    );
  }
}

/// 姓名框：显示状态是一个 chip（点姓名进入编辑、点 × 直接删人）；编辑状态是内联输入框，
/// 回车或失焦保存，清空则恢复原名。已去掉单独的「改名」「删除」按钮。
class _NameChip extends StatefulWidget {
  final String name;
  final ValueChanged<String> onCommit;
  final VoidCallback onDelete;

  const _NameChip(
      {super.key, required this.name, required this.onCommit, required this.onDelete});

  @override
  State<_NameChip> createState() => _NameChipState();
}

class _NameChipState extends State<_NameChip> {
  bool _editing = false;
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.name);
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
      _ctrl.selection =
          TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length);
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
      label: Text(widget.name),
      onPressed: _start, // 点姓名框直接修改
      onDeleted: widget.onDelete, // 点框上的 × 删除人员
      deleteIcon: const Icon(Icons.close, size: 16),
      deleteButtonTooltipMessage: '删除',
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

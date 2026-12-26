import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地存储层：页面不直接碰 shared_preferences。
/// 只存「正式人员名单 + 轮替人员名单 + 轮替周期 + 手动覆盖 + 日历事件 ID」，
/// 不落盘整张班表 —— 每次按名单+手机日历节假日重算，改动立刻生效。
/// 【已确认】自定义节假日与补班日、联网缓存均已去除，节假日来自手机系统日历。
class LocalStore {
  static const _peopleKey = 'duty_people_v1'; // 有序正式人员名单
  static const _rotatingKey = 'duty_rotating_people_v1'; // 有序轮替人员名单
  static const _cycleKey = 'duty_rotate_cycle_days_v1'; // 轮替周期（天），默认 7
  static const _overridesKey = 'duty_overrides_v1'; // slotId -> 手动覆盖姓名
  static const _eventsKey = 'duty_calendar_events_v1'; // slotId -> 系统日历 eventId

  Future<Map<String, String>> _readMap(String key) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(key);
    if (raw == null || raw.isEmpty) return {};
    return (jsonDecode(raw) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> _writeMap(String key, Map<String, String> m) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(key, jsonEncode(m));
  }

  Future<List<String>> _readList(String key) async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(key) ?? <String>[];
  }

  Future<void> _writeList(String key, List<String> l) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(key, l);
  }

  // ---- 正式人员名单（顺序决定排班顺序） ----
  Future<List<String>> loadPeople() => _readList(_peopleKey);

  Future<void> savePeople(List<String> list) => _writeList(_peopleKey, list);

  Future<void> addPerson(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    final l = await loadPeople();
    if (!l.contains(n)) l.add(n);
    await savePeople(l);
  }

  Future<void> removePerson(String name) async {
    final l = await loadPeople()..remove(name);
    await savePeople(l);
  }

  /// 上移 / 下移：to = index-1 或 index+1
  Future<void> movePerson(int from, int to) async {
    final l = await loadPeople();
    if (from < 0 || from >= l.length || to < 0 || to >= l.length) return;
    final n = l.removeAt(from);
    l.insert(to, n);
    await savePeople(l);
  }

  /// 修改姓名：名单里替换，并把手动覆盖表里等于旧名的记录一并改成新名，
  /// 避免「改名后某一段还显示旧名」。已同步的日历事件下次同步时按新名更新。
  Future<bool> renamePerson(String oldName, String newName) async {
    final o = oldName.trim(), n = newName.trim();
    if (o.isEmpty || n.isEmpty || o == n) return false;
    final l = await loadPeople();
    final i = l.indexOf(o);
    if (i < 0 || l.contains(n)) return false; // 不存在或重名
    l[i] = n;
    await savePeople(l);
    await _replaceOverrideName(o, n);
    return true;
  }

  // ---- 轮替人员名单（按周期顶替晚班 / 周末节假日全天） ----
  Future<List<String>> loadRotatingPeople() => _readList(_rotatingKey);

  Future<void> saveRotatingPeople(List<String> list) =>
      _writeList(_rotatingKey, list);

  Future<void> addRotatingPerson(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    final l = await loadRotatingPeople();
    if (!l.contains(n)) l.add(n);
    await saveRotatingPeople(l);
  }

  Future<void> removeRotatingPerson(String name) async {
    final l = await loadRotatingPeople()..remove(name);
    await saveRotatingPeople(l);
  }

  Future<void> moveRotatingPerson(int from, int to) async {
    final l = await loadRotatingPeople();
    if (from < 0 || from >= l.length || to < 0 || to >= l.length) return;
    final n = l.removeAt(from);
    l.insert(to, n);
    await saveRotatingPeople(l);
  }

  Future<bool> renameRotatingPerson(String oldName, String newName) async {
    final o = oldName.trim(), n = newName.trim();
    if (o.isEmpty || n.isEmpty || o == n) return false;
    final l = await loadRotatingPeople();
    final i = l.indexOf(o);
    if (i < 0 || l.contains(n)) return false; // 不存在或重名
    l[i] = n;
    await saveRotatingPeople(l);
    await _replaceOverrideName(o, n);
    return true;
  }

  /// 轮替周期（天）：未设置或非法时默认 7 天。
  Future<int> loadCycleDays() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getInt(_cycleKey);
    return (v == null || v < 1) ? 7 : v;
  }

  Future<void> saveCycleDays(int days) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_cycleKey, days < 1 ? 1 : days);
  }

  /// 手动覆盖表里等于旧名的记录改成新名（正式人员与轮替人员改名共用）。
  Future<void> _replaceOverrideName(String oldName, String newName) async {
    final ov = await loadOverrides();
    var changed = false;
    for (final k in ov.keys.toList()) {
      if (ov[k] == oldName) {
        ov[k] = newName;
        changed = true;
      }
    }
    if (changed) await _writeMap(_overridesKey, ov);
  }

  // ---- 手动覆盖（微调某一段，恢复自动即删除该键） ----
  Future<Map<String, String>> loadOverrides() => _readMap(_overridesKey);

  Future<void> setOverride(String slotId, String name) async {
    final m = await loadOverrides();
    final n = name.trim();
    if (n.isEmpty) {
      m.remove(slotId);
    } else {
      m[slotId] = n;
    }
    await _writeMap(_overridesKey, m);
  }

  Future<void> clearOverride(String slotId) async {
    final m = await loadOverrides()..remove(slotId);
    await _writeMap(_overridesKey, m);
  }

  // ---- 已同步到手机日历的事件（去重 / 更新 / 删除） ----
  Future<Map<String, String>> loadCalendarEvents() => _readMap(_eventsKey);

  Future<void> setCalendarEvent(String slotId, String eventId) async {
    final m = await loadCalendarEvents()..[slotId] = eventId;
    await _writeMap(_eventsKey, m);
  }

  Future<void> removeCalendarEvent(String slotId) async {
    final m = await loadCalendarEvents()..remove(slotId);
    await _writeMap(_eventsKey, m);
  }
}

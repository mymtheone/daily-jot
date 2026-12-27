import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/rotator_config.dart';

/// 本地存储层：页面不直接碰 shared_preferences。
/// 只存「正式人员名单 + 轮替人员名单 + 每位轮替人员的起始日/周期 + 手动覆盖 + 节假日缓存」，
/// 不落盘整张班表 —— 每次按名单+网上节假日重算，改动立刻生效。
/// 节假日从网上获取并缓存；不读取手机系统日历、不申请日历权限。
class LocalStore {
  static const _peopleKey = 'duty_people_v1'; // 有序正式人员名单
  static const _defaultPeople = ['孙', '陈', '张', '李'];
  static const _rotatingKey = 'duty_rotating_people_v1'; // 有序轮替人员名单
  static const _rotatingConfigKey = 'duty_rotating_config_v2'; // 每人独立起始日+周期
  static const _cycleKey = 'duty_rotate_cycle_days_v1'; // 基准周期（天），默认 7
  static const _overridesKey = 'duty_overrides_v1'; // slotId -> 手动覆盖姓名
  static const _holidayCacheKey = 'duty_holiday_cache_v1'; // 年 -> {off, makeUp}

  Future<Map<String, String>> _readMap(String key) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(key);
    if (raw == null || raw.isEmpty) return {};
    return (jsonDecode(raw) as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, v.toString()),
    );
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
  /// 首次安装时给默认名单：孙、陈、张、李。
  Future<List<String>> loadPeople() async {
    final p = await SharedPreferences.getInstance();
    if (!p.containsKey(_peopleKey)) return List<String>.from(_defaultPeople);
    return p.getStringList(_peopleKey) ?? <String>[];
  }

  Future<void> savePeople(List<String> list) => _writeList(_peopleKey, list);

  Future<void> addPerson(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    final l = await loadPeople();
    if (!l.contains(n)) l.add(n);
    await savePeople(l);
  }

  Future<void> removePerson(String name) async {
    final l = await loadPeople()
      ..remove(name);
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

  /// 修改姓名：名单里替换，并把手动覆盖表里等于旧名的记录一并改成新名。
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

  // ---- 轮替人员名单（每人独立「首个轮替日 + 周期」） ----
  Future<List<String>> loadRotatingPeople() => _readList(_rotatingKey);

  Future<void> saveRotatingPeople(List<String> list) =>
      _writeList(_rotatingKey, list);

  Future<List<RotatorConfig>> loadRotatingConfigs() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_rotatingConfigKey);
    final rotating = await loadRotatingPeople();
    final cycle = await loadCycleDays();
    List<RotatorConfig> list = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        list = decoded
            .map(
              (e) => RotatorConfig.fromJson(
                (e as Map<dynamic, dynamic>).cast<String, dynamic>(),
              ),
            )
            .toList();
      } catch (_) {
        list = [];
      }
    }
    while (list.length < rotating.length) {
      list.add(RotatorConfig(rotateCycle: cycle + 1));
    }
    return list.take(rotating.length).toList();
  }

  Future<void> _writeRotatingConfigs(List<RotatorConfig> list) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _rotatingConfigKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> setRotatorStart(int index, String start) async {
    final list = await loadRotatingConfigs();
    if (index < 0 || index >= list.length) return;
    list[index] = RotatorConfig(
      rotateStart: start.trim(),
      rotateCycle: list[index].rotateCycle,
    );
    await _writeRotatingConfigs(list);
  }

  Future<void> setRotatorCycle(int index, int cycle) async {
    final list = await loadRotatingConfigs();
    if (index < 0 || index >= list.length) return;
    list[index] = RotatorConfig(
      rotateStart: list[index].rotateStart,
      rotateCycle: cycle < 1 ? 7 : cycle,
    );
    await _writeRotatingConfigs(list);
  }

  Future<void> addRotatingPerson(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    final l = await loadRotatingPeople();
    if (l.contains(n)) return;
    final configs = await loadRotatingConfigs();
    final cycle = await loadCycleDays();
    l.add(n);
    configs.add(RotatorConfig(rotateCycle: cycle + 1));
    await saveRotatingPeople(l);
    await _writeRotatingConfigs(configs);
  }

  Future<void> removeRotatingPerson(String name) async {
    final l = await loadRotatingPeople();
    final i = l.indexOf(name);
    if (i < 0) return;
    final configs = await loadRotatingConfigs();
    l.removeAt(i);
    if (i < configs.length) configs.removeAt(i);
    await saveRotatingPeople(l);
    await _writeRotatingConfigs(configs);
  }

  Future<void> moveRotatingPerson(int from, int to) async {
    final l = await loadRotatingPeople();
    if (from < 0 || from >= l.length || to < 0 || to >= l.length) return;
    final configs = await loadRotatingConfigs();
    final n = l.removeAt(from);
    l.insert(to, n);
    if (from < configs.length) {
      final c = configs.removeAt(from);
      configs.insert(to, c);
    }
    await saveRotatingPeople(l);
    await _writeRotatingConfigs(configs);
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

  /// 基准周期（天）：新增轮替人员时的默认周期；未设置或非法时默认 7 天。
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
    final m = await loadOverrides()
      ..remove(slotId);
    await _writeMap(_overridesKey, m);
  }

  // ---- 网上节假日缓存 ----
  Future<Map<String, dynamic>> loadHolidayCache() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_holidayCacheKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {};
  }

  Future<void> saveHolidayCache(Map<String, dynamic> cache) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_holidayCacheKey, jsonEncode(cache));
  }
}

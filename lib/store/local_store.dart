// 本地持久化：人员名单、轮替配置、手动覆盖、排班锚点、节假日与农历缓存。

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/rotator_config.dart';

/// 本地存储层：页面不直接碰 shared_preferences。
/// 只存「正式人员名单 + 轮替人员名单 + 每位轮替人员的起始日/周期 + 手动覆盖 + 节假日缓存」，
/// 不落盘整张班表 —— 每次按名单+网上节假日重算，改动立刻生效。
/// 节假日从网上获取并缓存；农历 / 节气 / 节日可从手机日历读取并缓存。
class LocalStore {
  static const _peopleKey = 'duty_people_v1'; // 有序正式人员名单
  static const _defaultPeople = ['孙', '陈', '张', '李'];
  static const _rotatingKey = 'duty_rotating_people_v1'; // 有序轮替人员名单
  static const _rotatingConfigKey = 'duty_rotating_config_v2'; // 每人独立起始日+周期
  static const _cycleKey = 'duty_rotate_cycle_days_v1'; // 旧版基准周期（保留兼容，默认周期已改为首位=值班人数+1，后每位+1）
  static const _overridesKey = 'duty_overrides_v1'; // slotId -> 手动覆盖姓名
  static const _anchorKey = 'duty_schedule_anchor_v1'; // 排班锚点日：只在点「保存」时更新为当天
  static const _holidayCacheKey = 'duty_holiday_cache_v1'; // 年 -> {off, makeUp}
  static const _phoneLunarKey = 'duty_phone_calendar_lunar_v1'; // 手机日历农历/节气/节日缓存
  static const _focusPersonKey = 'duty_focus_person_v1'; // 只看/高亮聚焦人员（空 = 不聚焦）
  static const _focusOnlyKey = 'duty_focus_only_v1'; // 聚焦显示模式：true = 只看此人，false = 高亮此人

  /// 读取字符串映射表。
  Future<Map<String, String>> _readMap(String key) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(key);
    if (raw == null || raw.isEmpty) return {};
    return (jsonDecode(raw) as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, v.toString()),
    );
  }

  /// 写入字符串映射表。
  Future<void> _writeMap(String key, Map<String, String> m) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(key, jsonEncode(m));
  }

  /// 读取字符串列表。
  Future<List<String>> _readList(String key) async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(key) ?? <String>[];
  }

  /// 写入字符串列表。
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

  /// 保存固定值班人员名单。
  Future<void> savePeople(List<String> list) => _writeList(_peopleKey, list);

  /// 新增固定人员（去重）。
  Future<void> addPerson(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    final l = await loadPeople();
    if (!l.contains(n)) l.add(n);
    await savePeople(l);
  }

  /// 删除固定人员并清理其手动覆盖。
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

  /// 保存轮替人员名单。
  Future<void> saveRotatingPeople(List<String> list) =>
      _writeList(_rotatingKey, list);

  /// 首位轮替人员的默认轮替周期 = 值班人员数量 + 1
  Future<int> defaultRotateCycle() async {
    final people = await loadPeople();
    return people.length + 1;
  }

  /// 第 index 位轮替人员的默认周期：首位 = 值班人数 + 1，
  /// 后一位在前一位的周期上 + 1 天（前一位为默认时即 值班人数 + 1 + index）。
  int _defaultCycleAt(List<RotatorConfig> configs, int index, int base) {
    if (index <= 0) return base;
    final prev =
        index - 1 < configs.length && configs[index - 1].rotateCycle >= 1
        ? configs[index - 1].rotateCycle
        : base + index - 1;
    return prev + 1;
  }

  /// 取第 index 位轮替人员的默认周期（供设置页输入留空时兜底）。
  Future<int> defaultRotateCycleFor(int index) async {
    final configs = await loadRotatingConfigs();
    return _defaultCycleAt(configs, index, await defaultRotateCycle());
  }

  /// 读取所有轮替人员的首个轮替日与周期配置。
  Future<List<RotatorConfig>> loadRotatingConfigs() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_rotatingConfigKey);
    final rotating = await loadRotatingPeople();
    final defaultCycle = await defaultRotateCycle();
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
      list.add(
        RotatorConfig(
          rotateCycle: _defaultCycleAt(list, list.length, defaultCycle),
        ),
      );
    }
    return list.take(rotating.length).toList();
  }

  /// 写入轮替配置列表。
  Future<void> _writeRotatingConfigs(List<RotatorConfig> list) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _rotatingConfigKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  /// 设置指定轮替人员的首个轮替日。
  Future<void> setRotatorStart(int index, String start) async {
    final list = await loadRotatingConfigs();
    if (index < 0 || index >= list.length) return;
    list[index] = RotatorConfig(
      rotateStart: start.trim(),
      rotateCycle: list[index].rotateCycle,
    );
    await _writeRotatingConfigs(list);
  }

  /// 设置指定轮替人员的轮替周期。
  Future<void> setRotatorCycle(int index, int cycle) async {
    final list = await loadRotatingConfigs();
    if (index < 0 || index >= list.length) return;
    list[index] = RotatorConfig(
      rotateStart: list[index].rotateStart,
      rotateCycle: cycle < 1
          ? _defaultCycleAt(list, index, await defaultRotateCycle())
          : cycle,
    );
    await _writeRotatingConfigs(list);
  }

  /// 新增轮替人员并写入默认配置。
  Future<void> addRotatingPerson(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    final l = await loadRotatingPeople();
    if (l.contains(n)) return;
    final configs = await loadRotatingConfigs();
    final defaultCycle = await defaultRotateCycle();
    l.add(n);
    configs.add(
      RotatorConfig(
        rotateCycle: _defaultCycleAt(configs, configs.length, defaultCycle),
      ),
    );
    await saveRotatingPeople(l);
    await _writeRotatingConfigs(configs);
  }

  /// 删除轮替人员及其配置与覆盖。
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

  /// 调整轮替人员顺序。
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

  /// 重命名轮替人员并同步手动覆盖表中的姓名。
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

  /// 旧版基准周期（天）：仅保留读取兼容，轮替人员默认周期已改为「首位 = 值班人数 + 1，后每位 + 1」。
  Future<int> loadCycleDays() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getInt(_cycleKey);
    return (v == null || v < 1) ? 7 : v;
  }

  /// 保存全局轮替周期天数。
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

  /// 设置单个班次的手动覆盖人员。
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

  /// 清除单个班次的手动覆盖，恢复自动排班。
  Future<void> clearOverride(String slotId) async {
    final m = await loadOverrides()
      ..remove(slotId);
    await _writeMap(_overridesKey, m);
  }

  /// 一次性提交设置页草稿（点「保存」时调用），改动在此之前只停留在页面草稿里。
  /// 同时把草稿期间的改名同步到手动覆盖表。
  Future<void> commitSettings({
    required List<String> people,
    required List<String> rotating,
    required List<RotatorConfig> rotatingConfigs,
    Map<String, String> renames = const {},
  }) async {
    final p = await SharedPreferences.getInstance();
    final cleanPeople = people
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final cleanRotating = rotating
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final configs = rotatingConfigs.take(cleanRotating.length).toList();
    while (configs.length < cleanRotating.length) {
      configs.add(const RotatorConfig());
    }
    await p.setStringList(_peopleKey, cleanPeople);
    await p.setStringList(_rotatingKey, cleanRotating);
    await p.setString(
      _rotatingConfigKey,
      jsonEncode(configs.map((e) => e.toJson()).toList()),
    );
    if (renames.isNotEmpty) {
      final ov = await loadOverrides();
      var changed = false;
      for (final entry in renames.entries) {
        for (final k in ov.keys.toList()) {
          if (ov[k] == entry.key) {
            ov[k] = entry.value;
            changed = true;
          }
        }
      }
      if (changed) await _writeMap(_overridesKey, ov);
    }
  }

  // ---- 排班锚点日：未点「保存」时跨天不重排 ----
  Future<DateTime?> loadScheduleAnchor() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_anchorKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// 保存排班锚点日期。
  Future<void> saveScheduleAnchor(DateTime day) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _anchorKey,
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}',
    );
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

  /// 写入网络节假日缓存。
  Future<void> saveHolidayCache(Map<String, dynamic> cache) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_holidayCacheKey, jsonEncode(cache));
  }

  // ---- 手机日历农历 / 节气 / 节日缓存 ----
  Future<Map<String, Map<String, String>>> loadPhoneLunarCache() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_phoneLunarKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(
          k,
          (v as Map<String, dynamic>).map(
            (fk, fv) => MapEntry(fk, fv.toString()),
          ),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  /// 写入手机日历农历/节气缓存。
  Future<void> savePhoneLunarCache(
    Map<String, Map<String, String>> data,
  ) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_phoneLunarKey, jsonEncode(data));
  }

  // ---- 只看/高亮聚焦状态：重启 App 后沿用上次的聚焦人员与显示模式 ----
  /// 读取聚焦人员姓名；未设置或为空返回 null（不聚焦）。
  Future<String?> loadFocusPerson() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getString(_focusPersonKey);
    return (v == null || v.isEmpty) ? null : v;
  }

  /// 保存聚焦人员姓名（传 null 或空串即清除聚焦）。
  Future<void> saveFocusPerson(String? name) async {
    final p = await SharedPreferences.getInstance();
    final v = name?.trim() ?? '';
    if (v.isEmpty) {
      await p.remove(_focusPersonKey);
    } else {
      await p.setString(_focusPersonKey, v);
    }
  }

  /// 读取聚焦显示模式：true = 只看此人，false = 高亮此人。
  Future<bool> loadFocusOnly() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_focusOnlyKey) ?? false;
  }

  /// 保存聚焦显示模式。
  Future<void> saveFocusOnly(bool only) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_focusOnlyKey, only);
  }
}

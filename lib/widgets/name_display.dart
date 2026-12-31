/// 统一姓名显示格式：
/// 两字中文姓名在两字之间插入一个全角空格（U+3000），使首字与三字姓名的第一个字对齐、
/// 末字与三字姓名的第三个字对齐（例如「孙浩」显示为「孙　浩」，与「欧阳娜」同宽）。
/// 仅处理恰好两个汉字的姓名；三个及以上字、英文、带符号的名字原样显示。
/// 只用于展示，不改动存储与排班逻辑中的真实姓名。
final RegExp _twoHan = RegExp(r'^[\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF]{2}$');

/// 返回用于界面显示的姓名（两字姓名居中对齐处理）。
String displayName(String name) {
  final s = name.trim();
  if (s.length != 2 || !_twoHan.hasMatch(s)) return s;
  return '${s[0]}\u3000${s[1]}';
}

/// 可空版本的姓名展示处理。
String? displayNameOrNull(String? name) {
  if (name == null || name.isEmpty) return name;
  return displayName(name);
}

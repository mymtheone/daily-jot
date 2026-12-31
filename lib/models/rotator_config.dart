/// 每位轮替人员独立的「首个轮替日」和「轮替周期」。
/// rotateStart 为 'yyyy-MM-dd'，空字符串表示该人员暂不生效。
class RotatorConfig {
  final String rotateStart;
  final int rotateCycle;

  /// 新建轮替人员的默认周期由 LocalStore 计算：首位 = 值班人员数量 + 1，
  /// 后一位 = 前一位周期 + 1 天；这里的 5 仅作旧数据兜底。
  const RotatorConfig({this.rotateStart = '', this.rotateCycle = 5});

  bool get enabled => rotateStart.isNotEmpty;

  /// 序列化为本地存储可用的 JSON 对象。
  Map<String, dynamic> toJson() => {
    'rotateStart': rotateStart,
    'rotateCycle': rotateCycle,
  };

  factory RotatorConfig.fromJson(Map<String, dynamic> json) {
    final start = json['rotateStart'];
    final cycle = json['rotateCycle'];
    return RotatorConfig(
      rotateStart: start is String ? start : '',
      rotateCycle: (cycle is num && cycle >= 1) ? cycle.toInt() : 5,
    );
  }
}

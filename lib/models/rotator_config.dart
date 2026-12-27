/// 每位轮替人员独立的「首个轮替日」和「轮替周期」。
/// rotateStart 为 'yyyy-MM-dd'，空字符串表示该人员暂不生效。
class RotatorConfig {
  final String rotateStart;
  final int rotateCycle;

  const RotatorConfig({this.rotateStart = '', this.rotateCycle = 8});

  bool get enabled => rotateStart.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'rotateStart': rotateStart,
    'rotateCycle': rotateCycle,
  };

  factory RotatorConfig.fromJson(Map<String, dynamic> json) {
    final start = json['rotateStart'];
    final cycle = json['rotateCycle'];
    return RotatorConfig(
      rotateStart: start is String ? start : '',
      rotateCycle: (cycle is num && cycle >= 1) ? cycle.toInt() : 8,
    );
  }
}

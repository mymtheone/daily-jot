// 玻璃质感小按钮：通用二级页面操作胶囊。

import 'package:flutter/material.dart';

/// 与整体 iOS 液态玻璃风格统一的小按钮：
/// 固定高度 + 胶囊/圆形轮廓（箭头按钮自动为圆形，文字按钮为同高胶囊）。
class GlassMiniButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  /// 长按回调：用于承载隐藏入口（如「今天」长按进入值班费计算），不影响短按。
  final VoidCallback? onLongPress;
  final double height;
  final double horizontalPadding;
  final double fontSize;
  final Color foreground;
  final Color? background;
  final double? radius;
  /// 置灰态：不响应点击，但保持正常不透明度，只把文字与底色变灰（用于「今天」已在本月）。
  final bool dimmed;
  /// 纯文字态：不画胶囊底/描边/阴影，只保留文字（用于「高亮/只看」选中态，选中只变蓝字）。
  final bool plain;

  const GlassMiniButton({
    super.key,
    this.label,
    this.icon,
    this.onPressed,
    this.onLongPress,
    this.height = 30,
    this.horizontalPadding = 11,
    this.fontSize = 12,
    this.foreground = const Color(0xFF3B6EF6),
    this.background,
    this.radius,
    this.dimmed = false,
    this.plain = false,
  });

  @override
  /// 按 dimmed / plain 与 onPressed 状态渲染按钮外观。
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !dimmed;
    final fg = dimmed ? const Color(0xFF9AA1B0) : foreground;
    final bg = dimmed ? Colors.white.withValues(alpha: 0.52) : background;
    final r = radius ?? height / 2;
    final ic = icon;
    final txt = label;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ic != null) ...[
          Icon(ic, size: fontSize + 4, color: fg),
          if (txt != null) const SizedBox(width: 4),
        ],
        if (txt != null)
          Text(
            txt,
            style: TextStyle(
              color: fg,
              fontSize: fontSize,
              // 纯文字选中态加粗，与整体胶囊按钮区分
              fontWeight: plain ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
      ],
    );
    return Opacity(
      opacity: enabled || dimmed ? 1 : 0.45,
      child: SizedBox(
        height: height,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(r),
            child: plain
                // 纯文字态：不加任何胶囊装饰，保留点击区域
                ? Container(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                    alignment: Alignment.center,
                    child: content,
                  )
                : Container(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg ?? Colors.white.withValues(alpha: 0.68),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.95),
                      ),
                      borderRadius: BorderRadius.circular(r),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0x0F2A3464),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: content,
                  ),
          ),
        ),
      ),
    );
  }
}

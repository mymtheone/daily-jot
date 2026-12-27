import 'package:flutter/material.dart';

/// 与整体 iOS 液态玻璃风格统一的小按钮：
/// 固定高度 + 胶囊/圆形轮廓（箭头按钮自动为圆形，文字按钮为同高胶囊）。
class GlassMiniButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final double horizontalPadding;
  final double fontSize;
  final Color foreground;
  final Color? background;
  final double? radius;

  const GlassMiniButton({
    super.key,
    this.label,
    this.icon,
    this.onPressed,
    this.height = 30,
    this.horizontalPadding = 11,
    this.fontSize = 12,
    this.foreground = const Color(0xFF3B6EF6),
    this.background,
    this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final r = radius ?? height / 2;
    final ic = icon;
    final txt = label;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ic != null) ...[
          Icon(ic, size: fontSize + 4, color: foreground),
          if (txt != null) const SizedBox(width: 4),
        ],
        if (txt != null)
          Text(
            txt,
            style: TextStyle(
              color: foreground,
              fontSize: fontSize,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: SizedBox(
        height: height,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(r),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background ?? Colors.white.withValues(alpha: 0.68),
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
